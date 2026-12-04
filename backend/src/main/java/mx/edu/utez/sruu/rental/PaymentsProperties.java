package mx.edu.utez.sruu.rental;

import org.springframework.boot.context.properties.ConfigurationProperties;

/** Configuración de cobros (HU-14). Las llaves de Stripe llegan por entorno. */
@ConfigurationProperties(prefix = "sruu.payments")
public record PaymentsProperties(
        String provider,
        boolean allowSimulatedFailure,
        Stripe stripe) {

    public record Stripe(String secretKey, String publishableKey, String webhookSecret) {}

    public boolean stripeEnabled() {
        return "stripe".equalsIgnoreCase(provider);
    }
}
