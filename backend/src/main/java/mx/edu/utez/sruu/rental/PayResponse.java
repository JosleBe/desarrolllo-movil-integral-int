package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;

public record PayResponse(
        BigDecimal amountCharged,
        BigDecimal balanceUsed,
        BigDecimal remainingBalance) {

    static PayResponse of(
            BigDecimal amountCharged, BigDecimal balanceUsed, BigDecimal remainingBalance) {
        return new PayResponse(amountCharged, balanceUsed, remainingBalance);
    }
}
