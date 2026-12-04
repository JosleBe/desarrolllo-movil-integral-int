package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import mx.edu.utez.sruu.listing.RentalPeriod;

/** Renta completa para Rentador, Vendedor, Recepción y Administrador. */
public record RentalResponse(
        UUID id,
        UUID listingId,
        String listingTitle,
        UUID renterId,
        String renterName,
        UUID ownerId,
        String ownerName,
        RentalPeriod period,
        Instant startAt,
        Instant dueAt,
        BigDecimal amount,
        Rental.Status status,
        String rejectionReason,
        String paymentReference,
        Instant paidAt,
        BigDecimal lateFee,
        Instant returnedAt,
        boolean qrInvalidated,
        boolean creditApplied,
        Instant receivedAt,
        String receivedCondition,
        Instant deliveredAt,
        String returnCondition,
        String cancellationReason,
        List<Event> history) {

    public record Event(Rental.Status status, String actorName, String note, Instant at) {

        static Event of(RentalEvent event) {
            return new Event(event.getStatus(), event.getActorName(), event.getNote(),
                    event.getCreatedAt());
        }
    }

    public static RentalResponse of(Rental r, boolean creditApplied, List<RentalEvent> history) {
        return new RentalResponse(
                r.getId(), r.getListingId(), r.getListingTitle(),
                r.getRenterId(), r.getRenterName(), r.getOwnerId(), r.getOwnerName(),
                r.getPeriod(), r.getStartAt(), r.getDueAt(), r.getPaymentAmount(),
                r.getStatus(), r.getRejectionReason(), r.getPaymentReference(), r.getPaidAt(),
                r.getLateFeeCharged(), r.getReturnedAt(), r.isQrInvalidated(), creditApplied,
                r.getReceivedAt(), r.getReceivedCondition(), r.getDeliveredAt(),
                r.getReturnCondition(), r.getCancellationReason(),
                history == null ? null : history.stream().map(Event::of).toList());
    }

    public static RentalResponse summary(Rental r) {
        return of(r, false, null);
    }
}
