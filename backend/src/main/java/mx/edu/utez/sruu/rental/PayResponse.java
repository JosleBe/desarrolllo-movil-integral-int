package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;

public record PayResponse(
        BigDecimal amountCharged,
        BigDecimal balanceUsed,
        BigDecimal remainingBalance,
        String paymentReference,
        Rental.Status status) {

    static PayResponse of(
            BigDecimal amountCharged,
            BigDecimal balanceUsed,
            BigDecimal remainingBalance,
            String paymentReference,
            Rental.Status status) {
        return new PayResponse(amountCharged, balanceUsed, remainingBalance, paymentReference,
                status);
    }
}
