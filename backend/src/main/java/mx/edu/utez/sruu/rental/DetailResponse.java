package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record DetailResponse(
        UUID id,
        Rental.Status status,
        BigDecimal lateFee,
        Instant dueAt,
        Instant returnedAt,
        boolean qrInvalidated,
        boolean creditApplied) {

    static DetailResponse of(Rental rental, boolean creditApplied) {
        return new DetailResponse(
                rental.getId(),
                rental.getStatus(),
                rental.getLateFeeCharged(),
                rental.getDueAt(),
                rental.getReturnedAt(),
                rental.isQrInvalidated(),
                creditApplied);
    }
}
