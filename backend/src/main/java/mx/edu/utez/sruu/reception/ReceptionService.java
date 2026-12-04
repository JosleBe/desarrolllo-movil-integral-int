package mx.edu.utez.sruu.reception;

import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;
import mx.edu.utez.sruu.rental.QrSigner;
import mx.edu.utez.sruu.rental.Rental;
import mx.edu.utez.sruu.rental.RentalHistory;
import mx.edu.utez.sruu.rental.RentalRepository;
import mx.edu.utez.sruu.rental.RentalResponse;
import mx.edu.utez.sruu.rental.ReturnResponse;
import mx.edu.utez.sruu.user.UserService;

/**
 * Módulo de Recepción (Épica 4): valida el QR por fase (HU-17, HU-18), recibe
 * el artículo del Vendedor (HU-19), lo entrega al Rentador solo con QR válido
 * (HU-20, RN-05) y registra la devolución y el retorno (HU-21, HU-39).
 */
@Service
public class ReceptionService {

    /** El QR de devolución se acepta hasta 7 días después del vencimiento. */
    private static final java.time.Duration RETURN_GRACE = java.time.Duration.ofDays(7);

    private static final List<Rental.Status> QUEUE = List.of(
            Rental.Status.CONFIRMED, Rental.Status.IN_RECEPTION, Rental.Status.ON_RENT,
            Rental.Status.RETURNED);

    private final RentalRepository rentals;
    private final ListingRepository listings;
    private final UserService users;
    private final RentalHistory history;
    private final QrSigner signer;
    private final AuditService audit;
    private final NotificationService notifications;
    private final Clock clock;

    public ReceptionService(
            RentalRepository rentals,
            ListingRepository listings,
            UserService users,
            RentalHistory history,
            QrSigner signer,
            AuditService audit,
            NotificationService notifications,
            Clock clock) {
        this.rentals = rentals;
        this.listings = listings;
        this.users = users;
        this.history = history;
        this.signer = signer;
        this.audit = audit;
        this.notifications = notifications;
        this.clock = clock;
    }

    /** Rentas que requieren una acción de Recepción. */
    @Transactional(readOnly = true)
    public List<RentalResponse> queue(UUID operatorId) {
        users.requireReception(operatorId);
        return rentals.findByStatusInOrderByCreatedAtAsc(QUEUE).stream()
                .map(RentalResponse::summary).toList();
    }

    // ---------- HU-17 / HU-18 ----------

    @Transactional(readOnly = true)
    public QrValidationResponse validate(UUID operatorId, String payload) {
        users.requireReception(operatorId);
        final long started = System.nanoTime();
        final Validated valid = check(payload, null);
        final long millis = (System.nanoTime() - started) / 1_000_000;
        return QrValidationResponse.of(valid.rental(), valid.phase(), millis);
    }

    private record Validated(Rental rental, QrSigner.Phase phase) {}

    /**
     * Formato, firma, existencia, fase y vigencia/un solo uso. Si
     * {@code expected} no es nulo, el QR debe ser de esa fase.
     */
    private Validated check(String payload, QrSigner.Phase expected) {
        final QrSigner.Parsed parsed = signer.parse(payload);
        if (parsed == null) {
            throw reject("QR_MALFORMED", "El código no tiene un formato válido.");
        }
        if (!signer.verify(parsed)) {
            throw reject("QR_BAD_SIGNATURE", "La firma del código no es válida.");
        }
        final Rental rental = (parsed.phase() == QrSigner.Phase.PICKUP
                ? rentals.findByQrToken(parsed.token())
                : rentals.findByReturnQrToken(parsed.token()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "QR_NOT_FOUND",
                        "No se encontró la transacción del código."));
        if (expected != null && parsed.phase() != expected) {
            throw reject("QR_WRONG_PHASE", "El código no corresponde a esta fase.");
        }
        final Instant now = clock.instant();
        final boolean pickup = parsed.phase() == QrSigner.Phase.PICKUP;
        final boolean used = pickup
                ? rental.getQrUsedAt() != null || rental.isQrInvalidated()
                : rental.getReturnQrUsedAt() != null;
        if (used) {
            throw reject("QR_ALREADY_USED", "El código ya fue utilizado.");
        }
        final Instant expiresAt = pickup ? rental.getQrExpiresAt() : rental.getReturnQrExpiresAt();
        if (expiresAt != null && now.isAfter(expiresAt)) {
            throw reject("QR_EXPIRED", "El código está vencido.");
        }
        return new Validated(rental, parsed.phase());
    }

    private static ApiException reject(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, code, message);
    }

    // ---------- HU-19 ----------

    @Transactional
    public RentalResponse receive(UUID operatorId, UUID rentalId, String condition) {
        users.requireReception(operatorId);
        final Rental rental = load(rentalId);
        requireStatus(rental, Rental.Status.CONFIRMED,
                "La renta debe estar confirmada para recibir el artículo.");
        final String note = requireCondition(condition);
        rental.receive(operatorId, note, clock.instant());
        history.record(rental, operatorId, note);
        audit.record(operatorId, AuditAction.RENTAL_RECEIVED, "RENTAL", rentalId.toString(),
                Rental.Status.CONFIRMED.name(), rental.getStatus().name(), note);
        return RentalResponse.summary(rental);
    }

    // ---------- HU-20 ----------

    @Transactional
    public RentalResponse deliver(UUID operatorId, UUID rentalId, String payload) {
        users.requireReception(operatorId);
        final Rental rental = load(rentalId);
        final Validated valid = check(payload, QrSigner.Phase.PICKUP);
        if (!valid.rental().getId().equals(rentalId)) {
            throw reject("QR_OTHER_RENTAL", "El código pertenece a otra renta.");
        }
        requireStatus(rental, Rental.Status.IN_RECEPTION,
                "El artículo debe estar en Recepción para entregarse.");
        final Instant now = clock.instant();
        final UUID returnToken = UUID.randomUUID();
        rental.deliverMark(now);
        history.record(rental, operatorId, "QR verificado");
        rental.deliver(now, returnToken, signer.sign(returnToken, QrSigner.Phase.RETURN),
                RETURN_GRACE);
        history.record(rental, null, null);
        notifications.notifyUser(rental.getRenterId(), "Artículo entregado",
                "Recibiste \"" + rental.getListingTitle()
                        + "\". Devuélvelo a tiempo con tu QR de devolución.",
                NotificationType.RENTAL_UPDATE, "RENTAL", rentalId);
        audit.record(operatorId, AuditAction.RENTAL_DELIVERED, "RENTAL", rentalId.toString(),
                Rental.Status.IN_RECEPTION.name(), rental.getStatus().name(), null);
        return RentalResponse.summary(rental);
    }

    // ---------- HU-21 / HU-39 ----------

    /**
     * Devolución del Rentador: queda DEVUELTA con fecha, hora, estado del
     * artículo y el cargo por retraso. Si se envía el QR de devolución, se
     * valida y se consume.
     */
    @Transactional
    public ReturnResponse registerReturn(
            UUID operatorId, UUID rentalId, String payload, String condition, Instant returnedAt) {
        users.requireReception(operatorId);
        final Rental rental = load(rentalId);
        if (payload != null && !payload.isBlank()) {
            final Validated valid = check(payload, QrSigner.Phase.RETURN);
            if (!valid.rental().getId().equals(rentalId)) {
                throw reject("QR_OTHER_RENTAL", "El código pertenece a otra renta.");
            }
        }
        if (rental.getStatus() != Rental.Status.ON_RENT
                && rental.getStatus() != Rental.Status.DELIVERED) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_ACTIVE",
                    "La renta debe estar en curso para registrar la devolución.");
        }
        final Instant at = returnedAt == null ? clock.instant() : returnedAt;
        final String note = condition == null || condition.isBlank()
                ? "Sin observaciones" : condition.trim();
        final BigDecimal lateFee = lateFee(rental, at);
        final boolean withLateFee = lateFee.signum() > 0;
        rental.registerReturn(note, at, lateFee);
        history.record(rental, operatorId, note);
        final NotificationType type = withLateFee
                ? NotificationType.LATE_FEE : NotificationType.RETURN;
        final String title = withLateFee
                ? "Cargo por retraso en la devolución" : "Devolución registrada";
        final String message = withLateFee
                ? "La devolución se registró con un cargo de " + lateFee + "."
                : "La devolución de la renta fue registrada correctamente.";
        notifyParties(rental, title, message, type);
        audit.record(operatorId, AuditAction.RENTAL_RETURNED, "RENTAL", rentalId.toString(),
                null, rental.getStatus().name(), note);
        if (withLateFee) {
            audit.record(operatorId, AuditAction.LATE_FEE_CHARGED, "RENTAL",
                    rentalId.toString(), null, lateFee.toPlainString(), null);
        }
        return ReturnResponse.of(rental);
    }

    /** HU-21: el artículo vuelve al Vendedor y la renta queda FINALIZADA. */
    @Transactional
    public RentalResponse returnToSeller(UUID operatorId, UUID rentalId) {
        users.requireReception(operatorId);
        final Rental rental = load(rentalId);
        requireStatus(rental, Rental.Status.RETURNED,
                "El artículo debe estar devuelto para retornarlo al Vendedor.");
        rental.finish(clock.instant());
        history.record(rental, operatorId, "Retornado al Vendedor");
        if (rental.getOwnerId() != null) {
            notifications.notifyUser(rental.getOwnerId(), "Artículo retornado",
                    "Recoge \"" + rental.getListingTitle() + "\" en Recepción. Renta finalizada.",
                    NotificationType.RETURN, "RENTAL", rentalId);
        }
        audit.record(operatorId, AuditAction.RENTAL_FINISHED, "RENTAL", rentalId.toString(),
                Rental.Status.RETURNED.name(), rental.getStatus().name(), null);
        return RentalResponse.summary(rental);
    }

    // ---------- helpers ----------

    private BigDecimal lateFee(Rental rental, Instant returnedAt) {
        if (rental.getDueAt() == null || !returnedAt.isAfter(rental.getDueAt())) {
            return BigDecimal.ZERO;
        }
        final LocalDate due = LocalDate.ofInstant(rental.getDueAt(), ZoneOffset.UTC);
        final LocalDate returned = LocalDate.ofInstant(returnedAt, ZoneOffset.UTC);
        final long days = Math.max(1, ChronoUnit.DAYS.between(due, returned));
        final BigDecimal dailyFee = rental.getListingId() == null ? BigDecimal.ZERO
                : listings.findById(rental.getListingId())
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

    private static String requireCondition(String condition) {
        if (condition == null || condition.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "CONDITION_REQUIRED",
                    "Anota el estado del artículo.",
                    Map.of());
        }
        return condition.trim();
    }

    private static void requireStatus(Rental rental, Rental.Status expected, String message) {
        if (rental.getStatus() != expected) {
            throw new ApiException(HttpStatus.CONFLICT, "INVALID_RENTAL_STATUS", message);
        }
    }

    private Rental load(UUID rentalId) {
        return rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
    }
}
