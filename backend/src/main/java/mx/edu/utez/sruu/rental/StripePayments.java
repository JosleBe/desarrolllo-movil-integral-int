package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Map;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

import com.stripe.StripeClient;
import com.stripe.exception.SignatureVerificationException;
import com.stripe.exception.StripeException;
import com.stripe.model.Event;
import com.stripe.model.PaymentIntent;
import com.stripe.net.RequestOptions;
import com.stripe.net.Webhook;
import com.stripe.param.PaymentIntentCreateParams;

import mx.edu.utez.sruu.common.ApiException;

/**
 * Cliente de Stripe (HU-14). La tarjeta la captura la app con el SDK de
 * Stripe; el backend solo crea el PaymentIntent y confía únicamente en el
 * webhook firmado para dar la renta por pagada.
 */
@Component
class StripePayments {

    /** Monto mínimo que Stripe acepta en MXN. */
    static final BigDecimal MIN_AMOUNT = new BigDecimal("10.00");

    private static final Logger log = LoggerFactory.getLogger(StripePayments.class);

    private final PaymentsProperties props;
    private final StripeClient client;

    StripePayments(PaymentsProperties props) {
        this.props = props;
        final String key = props.stripe() == null ? null : props.stripe().secretKey();
        if (props.stripeEnabled()) {
            if (key == null || key.isBlank()
                    || props.stripe().publishableKey() == null
                    || props.stripe().publishableKey().isBlank()
                    || props.stripe().webhookSecret() == null
                    || props.stripe().webhookSecret().isBlank()) {
                throw new IllegalStateException(
                        "sruu.payments.provider=stripe requiere SRUU_STRIPE_SECRET_KEY, "
                                + "SRUU_STRIPE_PUBLISHABLE_KEY y SRUU_STRIPE_WEBHOOK_SECRET");
            }
            this.client = new StripeClient(key);
        } else {
            this.client = null;
        }
    }

    boolean enabled() {
        return client != null;
    }

    String publishableKey() {
        return props.stripe().publishableKey();
    }

    /**
     * Reutiliza el PaymentIntent de la renta si sigue abierto y con el mismo
     * monto; si no, crea uno nuevo (idempotente por renta, monto e intento).
     */
    PaymentIntent intentFor(
            UUID rentalId, UUID renterId, String existingId, BigDecimal amount,
            BigDecimal balanceUsed, String description) {
        final long cents = amount.setScale(2, RoundingMode.HALF_UP)
                .movePointRight(2).longValueExact();
        try {
            if (existingId != null) {
                final PaymentIntent current = client.v1().paymentIntents().retrieve(existingId);
                final boolean reusable = cents == current.getAmount()
                        && balanceUsed.toPlainString().equals(
                                current.getMetadata().get("balanceUsed"))
                        && switch (current.getStatus()) {
                            case "requires_payment_method", "requires_confirmation",
                                    "requires_action" -> true;
                            default -> false;
                        };
                if (reusable) {
                    return current;
                }
                if (!"succeeded".equals(current.getStatus())
                        && !"canceled".equals(current.getStatus())
                        && !"processing".equals(current.getStatus())) {
                    client.v1().paymentIntents().cancel(existingId);
                }
            }
            final PaymentIntentCreateParams params = PaymentIntentCreateParams.builder()
                    .setAmount(cents)
                    .setCurrency("mxn")
                    .setDescription(description)
                    .setAutomaticPaymentMethods(PaymentIntentCreateParams.AutomaticPaymentMethods
                            .builder().setEnabled(true).build())
                    .putAllMetadata(Map.of(
                            "rentalId", rentalId.toString(),
                            "renterId", renterId.toString(),
                            "balanceUsed", balanceUsed.toPlainString()))
                    .build();
            final RequestOptions options = RequestOptions.builder()
                    .setIdempotencyKey("rental-" + rentalId + "-" + cents + "-"
                            + balanceUsed.toPlainString() + "-" + (existingId == null ? "0" : existingId))
                    .build();
            return client.v1().paymentIntents().create(params, options);
        } catch (StripeException e) {
            log.warn("Stripe rechazó crear el PaymentIntent de la renta {}: {}", rentalId,
                    e.getMessage());
            throw new ApiException(HttpStatus.BAD_GATEWAY, "PAYMENT_PROVIDER_ERROR",
                    "No pudimos iniciar el pago. Intenta de nuevo.");
        }
    }

    /**
     * Verifica la firma del webhook; lanza 400 si no viene de Stripe. Sin la
     * cabecera {@code Stripe-Signature} el SDK lanzaba NullPointerException
     * (500); un cuerpo que no es JSON lanzaba JsonSyntaxException.
     */
    Event verify(String payload, String signature) {
        if (signature == null || signature.isBlank() || payload == null || payload.isBlank()) {
            throw invalidSignature();
        }
        try {
            return Webhook.constructEvent(payload, signature, props.stripe().webhookSecret());
        } catch (SignatureVerificationException | RuntimeException e) {
            log.warn("Webhook de Stripe rechazado: {}", e.getMessage());
            throw invalidSignature();
        }
    }

    private static ApiException invalidSignature() {
        return new ApiException(HttpStatus.BAD_REQUEST, "INVALID_SIGNATURE",
                "Firma de webhook inválida.");
    }
}
