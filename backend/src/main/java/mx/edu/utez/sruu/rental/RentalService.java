package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.account.BalanceMovement;
import mx.edu.utez.sruu.account.BalanceMovementRepository;
import mx.edu.utez.sruu.account.BalanceService;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.listing.ListingStatus;
import mx.edu.utez.sruu.listing.RentalPeriod;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserService;

/**
 * Ciclo de la renta del lado del Rentador y del Vendedor: solicitud (HU-13),
 * aprobación o rechazo (HU-38), cancelación (HU-16, HU-40), pago con boleto
 * QR firmado (HU-14, HU-15), historial de pagos (HU-36) y ganancias (HU-37).
 * La operación en Recepción vive en {@code ReceptionService}.
 */
@Service
public class RentalService {

    /** El QR de devolución se acepta hasta 7 días después del vencimiento (HU-39). */
    static final Duration RETURN_GRACE = Duration.ofDays(7);

    private static final Logger log = LoggerFactory.getLogger(RentalService.class);

    private final RentalRepository rentals;
    private final ListingRepository listings;
    private final BalanceService balances;
    private final BalanceMovementRepository movements;
    private final AuditService audit;
    private final NotificationService notifications;
    private final UserService users;
    private final RentalHistory history;
    private final QrSigner signer;
    private final PaymentGateway gateway;
    private final StripePayments stripe;
    private final Clock clock;

    public RentalService(
            RentalRepository rentals,
            ListingRepository listings,
            BalanceService balances,
            BalanceMovementRepository movements,
            AuditService audit,
            NotificationService notifications,
            UserService users,
            RentalHistory history,
            QrSigner signer,
            PaymentGateway gateway,
            StripePayments stripe,
            Clock clock) {
        this.rentals = rentals;
        this.listings = listings;
        this.balances = balances;
        this.movements = movements;
        this.audit = audit;
        this.notifications = notifications;
        this.users = users;
        this.history = history;
        this.signer = signer;
        this.gateway = gateway;
        this.stripe = stripe;
        this.clock = clock;
    }

    // ---------- HU-13: solicitar ----------

    @Transactional
    public RentalResponse request(
            UUID renterId, UUID listingId, RentalPeriod period, Instant startAt, Instant endAt) {
        final User renter = users.requireRenter(renterId);
        if (startAt == null || endAt == null || !endAt.isAfter(startAt)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE_RANGE",
                    "La devolución debe ser posterior al inicio.");
        }
        if (startAt.isBefore(clock.instant().minus(Duration.ofMinutes(5)))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE_RANGE",
                    "La renta no puede empezar en el pasado.");
        }
        final Listing listing = listings.findById(listingId)
                .filter(l -> l.getStatus() == ListingStatus.ACTIVE)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_AVAILABLE",
                        "La publicación no existe o no está disponible."));
        if (renterId.equals(listing.getOwnerId())) {
            throw new ApiException(HttpStatus.CONFLICT, "OWN_LISTING",
                    "No puedes rentar tu propia publicación.");
        }
        final BigDecimal unitPrice = listing.priceFor(period);
        if (unitPrice == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "PERIOD_NOT_OFFERED",
                    "La publicación no ofrece ese periodo de renta.");
        }
        if (rentals.overlaps(listingId, Rental.BLOCKING, startAt, endAt)) {
            throw new ApiException(HttpStatus.CONFLICT, "DATE_OVERLAP",
                    "El artículo ya está reservado en esas fechas.");
        }
        final Rental rental = rentals.save(Rental.request(
                listing, renter, period, startAt, endAt, unitPrice, clock.instant()));
        history.record(rental, renterId, null);
        if (rental.getOwnerId() != null) {
            notifications.notifyUser(rental.getOwnerId(), "Nueva solicitud de renta",
                    renter.getFullName() + " quiere rentar \"" + listing.getTitle() + "\".",
                    NotificationType.RENTAL_REQUEST, "RENTAL", rental.getId());
        }
        audit.record(renterId, AuditAction.RENTAL_REQUESTED, "RENTAL", rental.getId().toString(),
                null, rental.getStatus().name(), null);
        return RentalResponse.summary(rental);
    }

    // ---------- HU-38: aprobar o rechazar ----------

    @Transactional
    public RentalResponse approve(UUID sellerId, UUID rentalId) {
        final Rental rental = ownedBySeller(sellerId, rentalId);
        requirePending(rental);
        rental.approve();
        history.record(rental, sellerId, null);
        notifications.notifyUser(rental.getRenterId(), "Solicitud aprobada",
                "Tu solicitud para \"" + rental.getListingTitle()
                        + "\" fue aprobada. Ya puedes realizar el pago.",
                NotificationType.APPROVED, "RENTAL", rentalId);
        audit.record(sellerId, AuditAction.RENTAL_APPROVED, "RENTAL", rentalId.toString(),
                Rental.Status.PENDING_APPROVAL.name(), rental.getStatus().name(), null);
        return RentalResponse.summary(rental);
    }

    @Transactional
    public RentalResponse reject(UUID sellerId, UUID rentalId, String reason) {
        final Rental rental = ownedBySeller(sellerId, rentalId);
        requirePending(rental);
        final String trimmed = reason == null || reason.isBlank() ? null : reason.trim();
        rental.reject(trimmed);
        history.record(rental, sellerId, trimmed);
        notifications.notifyUser(rental.getRenterId(), "Solicitud rechazada",
                "Tu solicitud para \"" + rental.getListingTitle() + "\" fue rechazada"
                        + (trimmed == null ? "." : ": " + trimmed),
                NotificationType.REJECTED, "RENTAL", rentalId);
        audit.record(sellerId, AuditAction.RENTAL_REJECTED, "RENTAL", rentalId.toString(),
                Rental.Status.PENDING_APPROVAL.name(), rental.getStatus().name(), trimmed);
        return RentalResponse.summary(rental);
    }

    /** HU-13: si el artículo deja de estar disponible, las solicitudes sin pagar se rechazan. */
    @Transactional
    public int rejectUnpaidForListing(UUID actorId, UUID listingId, String reason) {
        final List<Rental> pending = rentals.findByListingIdAndStatusIn(listingId, Rental.UNPAID);
        for (final Rental rental : pending) {
            rental.reject(reason);
            history.record(rental, actorId, reason);
            notifications.notifyUser(rental.getRenterId(), "Solicitud rechazada",
                    "Tu solicitud para \"" + rental.getListingTitle() + "\" fue rechazada: "
                            + reason,
                    NotificationType.REJECTED, "RENTAL", rental.getId());
        }
        return pending.size();
    }

    // ---------- HU-16: cancelar antes de pagar ----------

    @Transactional
    public RentalResponse cancel(UUID renterId, UUID rentalId) {
        final Rental rental = load(rentalId);
        if (!renterId.equals(rental.getRenterId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el Rentador puede cancelar su solicitud.");
        }
        if (!Rental.UNPAID.contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_CANCELLABLE",
                    "Solo puedes cancelar una solicitud que aún no pagas.");
        }
        rental.cancelByRenter(renterId, clock.instant());
        history.record(rental, renterId, null);
        if (rental.getOwnerId() != null) {
            notifications.notifyUser(rental.getOwnerId(), "Solicitud cancelada",
                    rental.getRenterName() + " canceló su solicitud de \""
                            + rental.getListingTitle() + "\".",
                    NotificationType.RENTAL_UPDATE, "RENTAL", rentalId);
        }
        audit.record(renterId, AuditAction.RENTAL_CANCELLED, "RENTAL", rentalId.toString(),
                null, rental.getStatus().name(), null);
        return RentalResponse.summary(rental);
    }

    /** HU-40: el Vendedor cancela una renta pagada antes de la entrega. */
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
        history.record(rental, actorId, trimmed);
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

    // ---------- HU-14 / HU-15: pagar y emitir el boleto ----------

    @Transactional
    public PayResponse pay(UUID actorId, UUID rentalId, boolean useBalance, boolean simulateFailure) {
        final Rental rental = payable(actorId, rentalId);
        final BigDecimal price = rental.getPaymentAmount();
        final BigDecimal available = balances.currentBalance(actorId);
        final BigDecimal balanceUsed = useBalance ? available.min(price) : BigDecimal.ZERO;
        final BigDecimal toCharge = price.subtract(balanceUsed);
        if (stripe.enabled() && toCharge.signum() > 0) {
            // Con Stripe activo el cobro con tarjeta solo se confirma por webhook.
            throw new ApiException(HttpStatus.CONFLICT, "CARD_PAYMENT_REQUIRED",
                    "Esta renta se paga con tarjeta.");
        }
        final PaymentGateway.Charge charge;
        try {
            charge = gateway.charge(rentalId, toCharge,
                    "Renta de " + rental.getListingTitle(), simulateFailure);
        } catch (PaymentGateway.Declined e) {
            // HU-14: si el pago falla, la renta sigue sin confirmar y se reintenta.
            throw new ApiException(HttpStatus.PAYMENT_REQUIRED, "PAYMENT_FAILED",
                    "El pago no se pudo procesar. Intenta de nuevo.");
        }
        return finalizePayment(rental, actorId, charge.reference(), price, balanceUsed, available);
    }

    /**
     * HU-14: inicia el pago. Si el saldo a favor cubre todo, o la pasarela es
     * la simulada, la renta queda pagada de inmediato; con Stripe devuelve el
     * {@code clientSecret} para que la app capture la tarjeta.
     */
    @Transactional
    public CheckoutResponse checkout(UUID actorId, UUID rentalId, boolean useBalance) {
        if (!stripe.enabled()) {
            return CheckoutResponse.paid(pay(actorId, rentalId, useBalance, false));
        }
        final Rental rental = payable(actorId, rentalId);
        final BigDecimal price = rental.getPaymentAmount();
        final BigDecimal available = balances.currentBalance(actorId);
        BigDecimal balanceUsed = useBalance ? available.min(price) : BigDecimal.ZERO;
        BigDecimal toCharge = price.subtract(balanceUsed);
        if (toCharge.signum() == 0) {
            return CheckoutResponse.paid(pay(actorId, rentalId, true, false));
        }
        if (toCharge.compareTo(StripePayments.MIN_AMOUNT) < 0) {
            if (price.compareTo(StripePayments.MIN_AMOUNT) < 0) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "AMOUNT_BELOW_MINIMUM",
                        "El pago con tarjeta debe ser de al menos $10 MXN.");
            }
            // Stripe no cobra menos de $10: se usa un poco menos de saldo a favor.
            toCharge = StripePayments.MIN_AMOUNT;
            balanceUsed = price.subtract(toCharge);
        }
        final var intent = stripe.intentFor(rentalId, actorId, rental.getPaymentIntentId(),
                toCharge, balanceUsed, "Renta de " + rental.getListingTitle());
        rental.attachPaymentIntent(intent.getId());
        return CheckoutResponse.card(intent.getClientSecret(), stripe.publishableKey(),
                toCharge, balanceUsed);
    }

    /** HU-14: Stripe confirmó el cobro (webhook). Idempotente. */
    @Transactional
    public void completeCardPayment(
            UUID rentalId, String intentId, BigDecimal amountReceived, BigDecimal balanceUsed) {
        final Rental rental = rentals.findById(rentalId).orElse(null);
        if (rental == null || intentId.equals(rental.getPaymentReference())) {
            return;
        }
        final UUID renterId = rental.getRenterId();
        if (rental.getStatus() != Rental.Status.APPROVED) {
            // Se cobró una renta que ya no admite pago (p. ej. se canceló mientras
            // se pagaba): el dinero queda como saldo a favor del Rentador.
            log.warn("Cobro {} recibido para la renta {} en estado {}; se abona como saldo",
                    intentId, rentalId, rental.getStatus());
            if (amountReceived.signum() > 0) {
                balances.credit(renterId, rentalId, amountReceived,
                        "Pago recibido de una renta no vigente: " + rental.getListingTitle());
            }
            return;
        }
        final BigDecimal available = balances.currentBalance(renterId);
        final BigDecimal used = balanceUsed.max(BigDecimal.ZERO).min(available);
        finalizePayment(rental, renterId, intentId, rental.getPaymentAmount(), used, available);
    }

    /** HU-14: Stripe rechazó el cobro; la renta sigue aprobada y se puede reintentar. */
    @Transactional
    public void cardPaymentFailed(UUID rentalId, String intentId) {
        rentals.findById(rentalId)
                .filter(r -> r.getStatus() == Rental.Status.APPROVED)
                .filter(r -> intentId.equals(r.getPaymentIntentId()))
                .ifPresent(r -> notifications.notifyUser(r.getRenterId(), "Pago rechazado",
                        "No se pudo cobrar la renta de \"" + r.getListingTitle()
                                + "\". Intenta de nuevo con otra tarjeta.",
                        NotificationType.PAYMENT, "RENTAL", rentalId));
    }

    private Rental payable(UUID actorId, UUID rentalId) {
        final Rental rental = load(rentalId);
        if (rental.getRenterId() == null || !rental.getRenterId().equals(actorId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el rentador puede pagar esta renta.");
        }
        if (rental.getStatus() == Rental.Status.PENDING_APPROVAL) {
            throw new ApiException(HttpStatus.CONFLICT, "APPROVAL_REQUIRED",
                    "El Vendedor debe aprobar la solicitud antes del pago.");
        }
        if (rental.getStatus() != Rental.Status.APPROVED) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_PAYABLE",
                    "Esta renta ya no admite pagos.");
        }
        return rental;
    }

    private PayResponse finalizePayment(
            Rental rental, UUID actorId, String reference, BigDecimal price,
            BigDecimal balanceUsed, BigDecimal available) {
        final UUID rentalId = rental.getId();
        if (balanceUsed.signum() > 0) {
            balances.debit(actorId, rentalId, balanceUsed,
                    "Pago de la renta " + rental.getListingTitle());
        }
        final Instant now = clock.instant();
        final UUID token = UUID.randomUUID();
        rental.markPaid(token);
        history.record(rental, actorId, "Ref. " + reference);
        rental.confirmPayment(reference, now, token,
                signer.sign(token, QrSigner.Phase.PICKUP),
                rental.getDueAt() == null ? now.plus(Duration.ofDays(1)) : rental.getDueAt());
        history.record(rental, null, "Boleto QR emitido");
        notifications.notifyUser(actorId, "Pago confirmado",
                "Tu pago para \"" + rental.getListingTitle() + "\" fue confirmado. "
                        + "Tu boleto QR ya está disponible.",
                NotificationType.PAYMENT, "RENTAL", rentalId);
        audit.record(actorId, AuditAction.RENTAL_PAID, "RENTAL", rentalId.toString(),
                Rental.Status.APPROVED.name(), rental.getStatus().name(), reference);
        if (balanceUsed.signum() > 0) {
            audit.record(actorId, AuditAction.CREDIT_USED, "RENTAL", rentalId.toString(),
                    null, balanceUsed.toPlainString(), null);
        }
        return PayResponse.of(price.subtract(balanceUsed), balanceUsed,
                available.subtract(balanceUsed), reference, rental.getStatus());
    }

    /** HU-15: el Rentador consulta su boleto vigente en cualquier momento. */
    @Transactional(readOnly = true)
    public TicketResponse ticket(UUID renterId, UUID rentalId) {
        final Rental rental = load(rentalId);
        if (!renterId.equals(rental.getRenterId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el Rentador puede ver su boleto.");
        }
        if (rental.getQrToken() == null || rental.getQrSignature() == null) {
            throw new ApiException(HttpStatus.NOT_FOUND, "TICKET_NOT_AVAILABLE",
                    "El boleto se genera al confirmarse el pago.");
        }
        final Instant now = clock.instant();
        if (rental.getReturnQrToken() != null) {
            return new TicketResponse(rentalId, QrSigner.Phase.RETURN,
                    signer.payload(rental.getReturnQrToken(), QrSigner.Phase.RETURN,
                            rental.getReturnQrSignature()),
                    rental.getReturnQrExpiresAt(),
                    state(rental.getReturnQrUsedAt() != null, false,
                            rental.getReturnQrExpiresAt(), now),
                    rental.getPaymentReference());
        }
        return new TicketResponse(rentalId, QrSigner.Phase.PICKUP,
                signer.payload(rental.getQrToken(), QrSigner.Phase.PICKUP,
                        rental.getQrSignature()),
                rental.getQrExpiresAt(),
                state(rental.getQrUsedAt() != null, rental.isQrInvalidated(),
                        rental.getQrExpiresAt(), now),
                rental.getPaymentReference());
    }

    private static TicketResponse.State state(
            boolean used, boolean invalidated, Instant expiresAt, Instant now) {
        if (used || invalidated) {
            return TicketResponse.State.USED;
        }
        if (expiresAt != null && now.isAfter(expiresAt)) {
            return TicketResponse.State.EXPIRED;
        }
        return TicketResponse.State.VALID;
    }

    // ---------- Consultas ----------

    /** Detalle con historial para las partes, Recepción y Administración (HU-23). */
    @Transactional(readOnly = true)
    public RentalResponse detail(UUID actorId, UUID rentalId) {
        final Rental rental = load(rentalId);
        final User actor = users.find(actorId);
        if (!rental.involves(actorId) && !actor.hasPermission(PermissionCodes.RENTAL_VIEW_ANY)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "No participas en esta renta.");
        }
        final boolean creditApplied = movements.existsByRentalIdAndType(
                rentalId, BalanceMovement.Type.DEBIT);
        return RentalResponse.of(rental, creditApplied, history.of(rentalId));
    }

    /** Todas las rentas: métricas del Administrador (HU-47) y cola de Recepción. */
    @Transactional(readOnly = true)
    public List<RentalResponse> all(UUID actorId) {
        final User actor = users.find(actorId);
        if (!actor.hasPermission(PermissionCodes.RENTAL_VIEW_ANY)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "No tienes permiso para esta acción.");
        }
        return rentals.findAll().stream()
                .sorted(Comparator.comparing(Rental::getCreatedAt).reversed())
                .map(RentalResponse::summary)
                .toList();
    }

    /** Rentas del Rentador (HU-13 a HU-16). */
    @Transactional(readOnly = true)
    public List<RentalResponse> mine(UUID renterId) {
        return rentals.findByRenterIdOrderByCreatedAtDesc(renterId).stream()
                .map(RentalResponse::summary).toList();
    }

    /** HU-12/38: rentas de los artículos del Vendedor, filtrables por estado. */
    @Transactional(readOnly = true)
    public List<RentalResponse> received(UUID sellerId, Rental.Status status) {
        final List<Rental> found = status == null
                ? rentals.findByOwnerIdOrderByCreatedAtDesc(sellerId)
                : rentals.findByOwnerIdAndStatusOrderByCreatedAtDesc(sellerId, status);
        return found.stream().map(RentalResponse::summary).toList();
    }

    /** HU-36: pagos del Rentador con fecha, monto, referencia y estado. */
    @Transactional(readOnly = true)
    public List<RentalResponse> payments(UUID renterId) {
        return rentals.findByRenterIdAndPaidAtIsNotNullOrderByPaidAtDesc(renterId).stream()
                .map(RentalResponse::summary).toList();
    }

    /** HU-37: ingresos por periodo y por artículo; las canceladas se reembolsaron. */
    @Transactional(readOnly = true)
    public EarningsResponse earnings(UUID sellerId, EarningsResponse.Period period, UUID listingId) {
        final Instant now = clock.instant();
        final Instant since = switch (period == null ? EarningsResponse.Period.ALL : period) {
            case WEEK -> now.minus(7, ChronoUnit.DAYS);
            case MONTH -> now.minus(30, ChronoUnit.DAYS);
            case YEAR -> now.minus(365, ChronoUnit.DAYS);
            case ALL -> null;
        };
        final List<Rental> paid = rentals.findByOwnerIdOrderByCreatedAtDesc(sellerId).stream()
                .filter(r -> r.getPaidAt() != null)
                .filter(r -> r.getStatus() != Rental.Status.CANCELLED)
                .filter(r -> since == null || !r.getPaidAt().isBefore(since))
                .filter(r -> listingId == null || listingId.equals(r.getListingId()))
                .sorted(Comparator.comparing(Rental::getPaidAt))
                .toList();
        final Map<UUID, EarningsResponse.ByListing> byListing = new LinkedHashMap<>();
        final Map<String, BigDecimal> byDay = new TreeMap<>();
        BigDecimal total = BigDecimal.ZERO;
        for (final Rental r : paid) {
            total = total.add(r.getPaymentAmount());
            byListing.merge(r.getListingId(),
                    new EarningsResponse.ByListing(r.getListingId(), r.getListingTitle(),
                            r.getPaymentAmount(), 1),
                    (a, b) -> new EarningsResponse.ByListing(a.listingId(), a.listingTitle(),
                            a.total().add(b.total()), a.rentals() + b.rentals()));
            byDay.merge(LocalDate.ofInstant(r.getPaidAt(), ZoneOffset.UTC).toString(),
                    r.getPaymentAmount(), BigDecimal::add);
        }
        return new EarningsResponse(total, paid.size(),
                byListing.values().stream()
                        .sorted(Comparator.comparing(EarningsResponse.ByListing::total).reversed())
                        .toList(),
                byDay.entrySet().stream()
                        .map(e -> new EarningsResponse.Point(e.getKey(), e.getValue()))
                        .toList());
    }

    /** HU-11: ids de publicaciones ocupadas en el lapso. */
    @Transactional(readOnly = true)
    public Set<UUID> busyListingIds(Instant from, Instant to) {
        return Set.copyOf(rentals.busyListingIds(Rental.OCCUPYING, from, to));
    }

    /** HU-07, RN-04: rentas activas o pendientes impiden borrar la publicación. */
    @Transactional(readOnly = true)
    public boolean hasBlockingRentals(UUID listingId) {
        return rentals.existsByListingIdAndStatusIn(listingId, Rental.BLOCKING);
    }

    // ---------- helpers ----------

    private Rental ownedBySeller(UUID sellerId, UUID rentalId) {
        final Rental rental = load(rentalId);
        if (rental.getOwnerId() == null || !rental.getOwnerId().equals(sellerId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el Vendedor del artículo puede responder esta solicitud.");
        }
        return rental;
    }

    private static void requirePending(Rental rental) {
        if (rental.getStatus() != Rental.Status.PENDING_APPROVAL
                && rental.getStatus() != Rental.Status.REQUESTED) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_PENDING",
                    "Solo se pueden responder solicitudes pendientes.");
        }
    }

    Rental load(UUID rentalId) {
        return rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
    }
}
