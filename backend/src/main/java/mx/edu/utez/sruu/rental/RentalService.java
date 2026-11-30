package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.account.BalanceMovement;
import mx.edu.utez.sruu.account.BalanceMovementRepository;
import mx.edu.utez.sruu.account.BalanceService;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;

@Service
public class RentalService {

    private final RentalRepository rentals;
    private final ListingRepository listings;
    private final BalanceService balances;
    private final BalanceMovementRepository movements;
    private final AuditService audit;
    private final NotificationService notifications;
    private final Clock clock;

    public RentalService(
            RentalRepository rentals,
            ListingRepository listings,
            BalanceService balances,
            BalanceMovementRepository movements,
            AuditService audit,
            NotificationService notifications,
            Clock clock) {
        this.rentals = rentals;
        this.listings = listings;
        this.balances = balances;
        this.movements = movements;
        this.audit = audit;
        this.notifications = notifications;
        this.clock = clock;
    }

    @Transactional
    public ReturnResponse returnRental(UUID actorId, UUID rentalId, Instant returnedAt) {
        final Rental rental = load(rentalId);
        if (returnedAt == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "RETURN_DATE_REQUIRED",
                    "Indica la fecha de devolución.");
        }
        if (rental.getStatus() == Rental.Status.CANCELLED
                || Rental.COMPLETED_STATUSES.contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_ACTIVE",
                    "Esta renta ya fue cerrada.");
        }
        final BigDecimal lateFee = lateFee(rental, returnedAt);
        final boolean withLateFee = lateFee.signum() > 0;
        rental.markReturned(returnedAt, lateFee, withLateFee);
        final NotificationType type = withLateFee
                ? NotificationType.LATE_FEE : NotificationType.RETURN;
        final String title = withLateFee ? "Cargo por retraso en la devolución" : "Devolución registrada";
        final String message = withLateFee
                ? "La devolución se registró con un cargo de " + lateFee + "."
                : "La devolución de la renta fue registrada correctamente.";
        notifyParties(rental, title, message, type);
        audit.record(actorId, AuditAction.RENTAL_RETURNED, "RENTAL", rentalId.toString(),
                null, rental.getStatus().name(), null);
        if (withLateFee) {
            audit.record(actorId, AuditAction.LATE_FEE_CHARGED, "RENTAL", rentalId.toString(),
                    null, lateFee.toPlainString(), null);
        }
        return ReturnResponse.of(rental);
    }

    @Transactional
    public CancelResponse cancelBySeller(UUID actorId, UUID rentalId, String reason) {
        final Rental rental = load(rentalId);
        if (rental.getOwnerId() == null || !rental.getOwnerId().equals(actorId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el vendedor puede cancelar esta renta.");
        }
        if (!Rental.CANCELLABLE.contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_CANCELLABLE",
                    "Esta renta ya fue entregada y no se puede cancelar.");
        }
        final String trimmed = reason == null ? "" : reason.trim();
        if (trimmed.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
                    "Indica el motivo de la cancelación.");
        }
        final BigDecimal amount = rental.getPaymentAmount();
        rental.cancel(actorId, trimmed, clock.instant());
        if (amount.signum() > 0 && rental.getRenterId() != null) {
            balances.credit(rental.getRenterId(), rentalId, amount,
                    "Crédito por cancelación del vendedor: " + trimmed);
            notifications.notifyUser(
                    rental.getRenterId(),
                    "Crédito por cancelación",
                    "Se abonaron " + amount + " a tu saldo. Motivo: " + trimmed,
                    NotificationType.CREDIT,
                    "RENTAL",
                    rentalId);
            audit.record(actorId, AuditAction.CREDIT_GRANTED, "RENTAL", rentalId.toString(),
                    null, amount.toPlainString(), trimmed);
        }
        audit.record(actorId, AuditAction.RENTAL_CANCELLED, "RENTAL", rentalId.toString(),
                null, Rental.Status.CANCELLED.name(), trimmed);
        return CancelResponse.of(amount, rental.isQrInvalidated());
    }

    @Transactional
    public PayResponse pay(UUID actorId, UUID rentalId, boolean useBalance) {
        final Rental rental = load(rentalId);
        if (rental.getRenterId() == null || !rental.getRenterId().equals(actorId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el rentador puede pagar esta renta.");
        }
        if (rental.getStatus() == Rental.Status.CANCELLED
                || Rental.COMPLETED_STATUSES.contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_PAYABLE",
                    "Esta renta ya no admite pagos.");
        }
        final BigDecimal price = rental.getPaymentAmount();
        final BigDecimal available = balances.currentBalance(actorId);
        final BigDecimal balanceUsed = useBalance ? available.min(price) : BigDecimal.ZERO;
        if (balanceUsed.signum() > 0) {
            balances.debit(actorId, rentalId, balanceUsed, "Pago de la renta " + rental.getListingTitle());
        }
        final BigDecimal remainingBalance = available.subtract(balanceUsed);
        rental.markPaid(UUID.randomUUID());
        notifications.notifyUser(
                actorId,
                "Pago confirmado",
                "El pago de la renta fue registrado.",
                NotificationType.PAYMENT,
                "RENTAL",
                rentalId);
        if (balanceUsed.signum() > 0) {
            audit.record(actorId, AuditAction.CREDIT_USED, "RENTAL", rentalId.toString(),
                    null, balanceUsed.toPlainString(), null);
        }
        return PayResponse.of(price.subtract(balanceUsed), balanceUsed, remainingBalance);
    }

    @Transactional(readOnly = true)
    public DetailResponse detail(UUID rentalId) {
        final Rental rental = load(rentalId);
        final boolean creditApplied = movements.existsByRentalIdAndType(
                rentalId, BalanceMovement.Type.DEBIT);
        return DetailResponse.of(rental, creditApplied);
    }

    private BigDecimal lateFee(Rental rental, Instant returnedAt) {
        if (rental.getDueAt() == null || !returnedAt.isAfter(rental.getDueAt())) {
            return BigDecimal.ZERO;
        }
        final LocalDate due = LocalDate.ofInstant(rental.getDueAt(), ZoneOffset.UTC);
        final LocalDate returned = LocalDate.ofInstant(returnedAt, ZoneOffset.UTC);
        final long days = Math.max(0, ChronoUnit.DAYS.between(due, returned));
        final BigDecimal dailyFee = listings.findById(rental.getListingId())
                .map(Listing::getLateFee)
                .orElse(BigDecimal.ZERO);
        return dailyFee.multiply(BigDecimal.valueOf(days));
    }

    private void notifyParties(
            Rental rental, String title, String message, NotificationType type) {
        if (rental.getRenterId() != null) {
            notifications.notifyUser(
                    rental.getRenterId(), title, message, type, "RENTAL", rental.getId());
        }
        if (rental.getOwnerId() != null && !rental.getOwnerId().equals(rental.getRenterId())) {
            notifications.notifyUser(
                    rental.getOwnerId(), title, message, type, "RENTAL", rental.getId());
        }
    }

    private Rental load(UUID rentalId) {
        return rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
    }
}
