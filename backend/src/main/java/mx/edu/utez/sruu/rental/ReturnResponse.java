package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

public record ReturnResponse(
        UUID id,
        Rental.Status status,
        BigDecimal lateFee,
        Instant dueAt,
        Instant returnedAt) {

    public static ReturnResponse of(Rental rental) {
        return new ReturnResponse(
                rental.getId(),
                rental.getStatus(),
                rental.getLateFeeCharged(),
                rental.getDueAt(),
                rental.getReturnedAt());
    }
}
