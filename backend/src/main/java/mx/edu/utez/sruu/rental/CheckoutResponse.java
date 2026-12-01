package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;

/**
 * Inicio del pago (HU-14). Con {@code PAID} la renta ya quedó pagada (saldo a
 * favor o pasarela simulada) y {@code payment} trae el detalle; con
 * {@code REQUIRES_CARD} la app abre la hoja de pago de Stripe con
 * {@code clientSecret} y espera a que el webhook confirme.
 */
public record CheckoutResponse(
        Next next,
        PayResponse payment,
        String clientSecret,
        String publishableKey,
        BigDecimal amount,
        BigDecimal balanceUsed) {

    public enum Next { PAID, REQUIRES_CARD }

    static CheckoutResponse paid(PayResponse payment) {
        return new CheckoutResponse(Next.PAID, payment, null, null,
                payment.amountCharged(), payment.balanceUsed());
    }

    static CheckoutResponse card(
            String clientSecret, String publishableKey, BigDecimal amount, BigDecimal balanceUsed) {
        return new CheckoutResponse(Next.REQUIRES_CARD, null, clientSecret, publishableKey,
                amount, balanceUsed);
    }
}
