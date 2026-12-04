package mx.edu.utez.sruu.reception;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

import mx.edu.utez.sruu.rental.QrSigner;
import mx.edu.utez.sruu.rental.Rental;

/** HU-18: datos del artículo, el Rentador y el Vendedor de un QR válido. */
public record QrValidationResponse(
        UUID rentalId,
        QrSigner.Phase phase,
        Rental.Status status,
        String listingTitle,
        UUID renterId,
        String renterName,
        UUID ownerId,
        String ownerName,
        Instant startAt,
        Instant dueAt,
        BigDecimal amount,
        long latencyMillis) {

    static QrValidationResponse of(Rental r, QrSigner.Phase phase, long latencyMillis) {
        return new QrValidationResponse(r.getId(), phase, r.getStatus(), r.getListingTitle(),
                r.getRenterId(), r.getRenterName(), r.getOwnerId(), r.getOwnerName(),
                r.getStartAt(), r.getDueAt(), r.getPaymentAmount(), latencyMillis);
    }
}
