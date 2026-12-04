package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * Pasarela de pagos (HU-14). El servicio de rentas solo conoce este contrato;
 * la implementación por defecto simula el cobro y una real (Stripe, Conekta,
 * Mercado Pago) se conecta sin tocar el flujo de la renta.
 */
public interface PaymentGateway {

    /** Cobro aceptado con su referencia de la pasarela. */
    record Charge(String reference) {}

    /** La pasarela rechazó el cobro; la renta sigue sin confirmar. */
    final class Declined extends RuntimeException {
        public Declined(String message) {
            super(message);
        }
    }

    /**
     * Cobra {@code amount} MXN de la renta. {@code amount} puede ser cero si el
     * saldo a favor cubrió todo (HU-40). Lanza {@link Declined} si se rechaza.
     */
    Charge charge(UUID rentalId, BigDecimal amount, String description, boolean simulateFailure);
}
