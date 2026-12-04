package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.RentalPeriod;
import mx.edu.utez.sruu.user.User;

@Entity
@Table(name = "rentals")
public class Rental {

    /** Ciclo de vida de la renta (DFR sección 9, HU-13 a HU-22, HU-38). */
    public enum Status {
        PENDING_APPROVAL, APPROVED, REJECTED,
        REQUESTED, PAID, CONFIRMED, IN_RECEPTION, DELIVERED, ON_RENT, RETURNED, COMPLETED, CANCELLED,
        INCIDENT
    }

    /** Solicitudes aún sin pagar: el Rentador puede cancelarlas (HU-16). */
    public static final List<Status> UNPAID = List.of(
            Status.PENDING_APPROVAL, Status.APPROVED, Status.REQUESTED);

    /** Estados que apartan el artículo en su lapso (RN-04, HU-13). */
    public static final List<Status> BLOCKING = List.of(
            Status.PENDING_APPROVAL, Status.APPROVED, Status.REQUESTED, Status.PAID,
            Status.CONFIRMED, Status.IN_RECEPTION, Status.DELIVERED, Status.ON_RENT);

    /** Estados en los que el artículo ya está ocupado: no disponible (HU-11). */
    public static final List<Status> OCCUPYING = List.of(
            Status.PAID, Status.CONFIRMED, Status.IN_RECEPTION, Status.DELIVERED, Status.ON_RENT);

    public static final List<Status> CANCELLABLE = List.of(
            Status.PAID, Status.CONFIRMED, Status.IN_RECEPTION);

    public static final List<Status> PAID_STATUSES = List.of(
            Status.PAID, Status.CONFIRMED, Status.IN_RECEPTION, Status.DELIVERED,
            Status.ON_RENT, Status.RETURNED, Status.COMPLETED);

    public static final List<Status> COMPLETED_STATUSES = List.of(
            Status.RETURNED, Status.COMPLETED);

    @Id
    private UUID id;

    @Column(name = "renter_id")
    private UUID renterId;

    @Column(name = "owner_id")
    private UUID ownerId;

    @Column(name = "listing_id")
    private UUID listingId;

    @Column(name = "listing_title", length = 120)
    private String listingTitle;

    @Column(name = "renter_name", length = 120)
    private String renterName;

    @Column(name = "owner_name", length = 120)
    private String ownerName;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private Status status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "payment_amount", nullable = false)
    private BigDecimal paymentAmount;

    @Column(name = "due_at")
    private Instant dueAt;

    @Column(name = "returned_at")
    private Instant returnedAt;

    @Column(name = "late_fee_charged", nullable = false)
    private BigDecimal lateFeeCharged;

    @Column(name = "qr_token")
    private UUID qrToken;

    @Column(name = "qr_invalidated", nullable = false)
    private boolean qrInvalidated;

    @Column(name = "cancelled_at")
    private Instant cancelledAt;

    @Column(name = "cancelled_by")
    private UUID cancelledBy;

    @Column(name = "cancellation_reason")
    private String cancellationReason;

    @Column(name = "completed_at")
    private Instant completedAt;

    @Enumerated(EnumType.STRING)
    @Column(length = 10)
    private RentalPeriod period;

    @Column(name = "start_at")
    private Instant startAt;

    @Column(name = "unit_price")
    private BigDecimal unitPrice;

    @Column(name = "rejection_reason", length = 500)
    private String rejectionReason;

    @Column(name = "payment_reference", length = 40)
    private String paymentReference;

    @Column(name = "payment_intent_id", length = 64)
    private String paymentIntentId;

    @Column(name = "paid_at")
    private Instant paidAt;

    @Column(name = "qr_signature", length = 64)
    private String qrSignature;

    @Column(name = "qr_expires_at")
    private Instant qrExpiresAt;

    @Column(name = "qr_used_at")
    private Instant qrUsedAt;

    @Column(name = "return_qr_token")
    private UUID returnQrToken;

    @Column(name = "return_qr_signature", length = 64)
    private String returnQrSignature;

    @Column(name = "return_qr_expires_at")
    private Instant returnQrExpiresAt;

    @Column(name = "return_qr_used_at")
    private Instant returnQrUsedAt;

    @Column(name = "received_by")
    private UUID receivedBy;

    @Column(name = "received_at")
    private Instant receivedAt;

    @Column(name = "received_condition", length = 500)
    private String receivedCondition;

    @Column(name = "delivered_at")
    private Instant deliveredAt;

    @Column(name = "return_condition", length = 500)
    private String returnCondition;

    protected Rental() {}

    /** HU-13/38: la solicitud nace pendiente de la aprobación del Vendedor. */
    public static Rental request(
            Listing listing,
            User renter,
            RentalPeriod period,
            Instant startAt,
            Instant endAt,
            BigDecimal unitPrice,
            Instant now) {
        final Rental rental = new Rental();
        rental.id = UUID.randomUUID();
        rental.listingId = listing.getId();
        rental.listingTitle = listing.getTitle();
        rental.ownerId = listing.getOwnerId();
        rental.ownerName = listing.getOwnerName();
        rental.renterId = renter.getId();
        rental.renterName = renter.getFullName();
        rental.period = period;
        rental.startAt = startAt;
        rental.dueAt = endAt;
        rental.unitPrice = unitPrice;
        rental.paymentAmount = unitPrice.multiply(BigDecimal.valueOf(period.units(startAt, endAt)));
        rental.lateFeeCharged = BigDecimal.ZERO;
        rental.status = Status.PENDING_APPROVAL;
        rental.createdAt = now;
        return rental;
    }

    public boolean involves(UUID userId) {
        return userId != null && (userId.equals(renterId) || userId.equals(ownerId));
    }

    public void approve() {
        this.status = Status.APPROVED;
    }

    public void reject(String reason) {
        this.status = Status.REJECTED;
        this.rejectionReason = reason;
    }

    public void cancelByRenter(UUID actorId, Instant at) {
        this.status = Status.CANCELLED;
        this.cancelledAt = at;
        this.cancelledBy = actorId;
    }

    /** HU-14/15: pago exitoso; el boleto de entrega queda listo y la renta CONFIRMADA. */
    public void confirmPayment(
            String reference, Instant at, UUID token, String signature, Instant expiresAt) {
        this.paymentReference = reference;
        this.paidAt = at;
        this.qrToken = token;
        this.qrSignature = signature;
        this.qrExpiresAt = expiresAt;
        this.qrInvalidated = false;
        this.status = Status.CONFIRMED;
    }

    /** HU-19: Recepción resguarda el artículo que entrega el Vendedor. */
    public void receive(UUID operatorId, String condition, Instant at) {
        this.receivedBy = operatorId;
        this.receivedCondition = condition;
        this.receivedAt = at;
        this.status = Status.IN_RECEPTION;
    }

    /** HU-20: primer paso de la entrega, ENTREGADA (el QR de entrega vence). */
    public void deliverMark(Instant at) {
        this.qrUsedAt = at;
        this.deliveredAt = at;
        this.status = Status.DELIVERED;
    }

    /** HU-20: entrega tras el QR válido; vence el QR de entrega y emite el de devolución. */
    public void deliver(Instant at, UUID returnToken, String returnSignature, Duration returnGrace) {
        this.qrUsedAt = at;
        this.deliveredAt = at;
        this.returnQrToken = returnToken;
        this.returnQrSignature = returnSignature;
        this.returnQrExpiresAt = (dueAt == null ? at : dueAt).plus(returnGrace);
        this.status = Status.ON_RENT;
    }

    /** HU-21/39: el Rentador devuelve en Recepción; queda DEVUELTA. */
    public void registerReturn(String condition, Instant at, BigDecimal lateFee) {
        this.returnCondition = condition;
        this.returnedAt = at;
        this.lateFeeCharged = lateFee == null ? BigDecimal.ZERO : lateFee;
        if (returnQrToken != null && returnQrUsedAt == null) {
            this.returnQrUsedAt = at;
        }
        this.status = Status.RETURNED;
    }

    /** HU-21: el artículo vuelve al Vendedor; la renta queda FINALIZADA. */
    public void finish(Instant at) {
        this.completedAt = at;
        this.status = Status.COMPLETED;
    }

    /** HU-22: un reporte de incidencia congela la renta. */
    public void markIncident() {
        this.status = Status.INCIDENT;
    }

    public UUID getId() {
        return id;
    }

    public UUID getRenterId() {
        return renterId;
    }

    public UUID getOwnerId() {
        return ownerId;
    }

    public UUID getListingId() {
        return listingId;
    }

    public String getListingTitle() {
        return listingTitle;
    }

    public Status getStatus() {
        return status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public BigDecimal getPaymentAmount() {
        return paymentAmount == null ? BigDecimal.ZERO : paymentAmount;
    }

    public Instant getDueAt() {
        return dueAt;
    }

    public Instant getReturnedAt() {
        return returnedAt;
    }

    public BigDecimal getLateFeeCharged() {
        return lateFeeCharged == null ? BigDecimal.ZERO : lateFeeCharged;
    }

    public UUID getQrToken() {
        return qrToken;
    }

    public boolean isQrInvalidated() {
        return qrInvalidated;
    }

    public Instant getCompletedAt() {
        return completedAt;
    }

    public RentalPeriod getPeriod() { return period; }
    public Instant getStartAt() { return startAt; }
    public BigDecimal getUnitPrice() { return unitPrice; }
    public String getRenterName() { return renterName; }
    public String getOwnerName() { return ownerName; }
    public String getRejectionReason() { return rejectionReason; }
    public String getPaymentReference() { return paymentReference; }
    public String getPaymentIntentId() { return paymentIntentId; }

    /** HU-14: PaymentIntent de Stripe vigente para cobrar esta renta. */
    public void attachPaymentIntent(String id) {
        this.paymentIntentId = id;
    }
    public Instant getPaidAt() { return paidAt; }
    public String getQrSignature() { return qrSignature; }
    public Instant getQrExpiresAt() { return qrExpiresAt; }
    public Instant getQrUsedAt() { return qrUsedAt; }
    public UUID getReturnQrToken() { return returnQrToken; }
    public String getReturnQrSignature() { return returnQrSignature; }
    public Instant getReturnQrExpiresAt() { return returnQrExpiresAt; }
    public Instant getReturnQrUsedAt() { return returnQrUsedAt; }
    public UUID getReceivedBy() { return receivedBy; }
    public Instant getReceivedAt() { return receivedAt; }
    public String getReceivedCondition() { return receivedCondition; }
    public Instant getDeliveredAt() { return deliveredAt; }
    public String getReturnCondition() { return returnCondition; }
    public Instant getCancelledAt() { return cancelledAt; }
    public String getCancellationReason() { return cancellationReason; }

    public void markPaid(UUID token) {
        this.status = Status.PAID;
        this.qrToken = token;
        this.qrInvalidated = false;
    }


    public void cancel(UUID actorId, String reason, Instant at) {
        this.status = Status.CANCELLED;
        this.cancelledAt = at;
        this.cancelledBy = actorId;
        this.cancellationReason = reason;
        this.qrInvalidated = true;
    }
}
