package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "rentals")
public class Rental {

    public enum Status {
        REQUESTED, PAID, CONFIRMED, IN_RECEPTION, DELIVERED, ON_RENT, RETURNED, COMPLETED, CANCELLED
    }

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

    protected Rental() {}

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

    public void markPaid(UUID token) {
        this.status = Status.PAID;
        this.qrToken = token;
        this.qrInvalidated = false;
    }

    public void markReturned(Instant at, BigDecimal lateFee, boolean withLateFee) {
        this.returnedAt = at;
        this.lateFeeCharged = lateFee == null ? BigDecimal.ZERO : lateFee;
        this.status = withLateFee ? Status.RETURNED : Status.COMPLETED;
        this.completedAt = at;
    }

    public void cancel(UUID actorId, String reason, Instant at) {
        this.status = Status.CANCELLED;
        this.cancelledAt = at;
        this.cancelledBy = actorId;
        this.cancellationReason = reason;
        this.qrInvalidated = true;
    }
}
