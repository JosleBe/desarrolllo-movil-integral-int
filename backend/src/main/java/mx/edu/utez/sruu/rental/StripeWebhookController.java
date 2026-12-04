package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.stripe.exception.EventDataObjectDeserializationException;
import com.stripe.model.Event;
import com.stripe.model.EventDataObjectDeserializer;
import com.stripe.model.PaymentIntent;
import com.stripe.model.StripeObject;

import mx.edu.utez.sruu.common.ApiException;

/**
 * Webhook de Stripe: única fuente de verdad para confirmar un cobro con
 * tarjeta. Es público (sin JWT) pero exige la firma {@code Stripe-Signature}.
 */
@RestController
class StripeWebhookController {

    private static final Logger log = LoggerFactory.getLogger(StripeWebhookController.class);

    private final StripePayments stripe;
    private final RentalService rentals;

    StripeWebhookController(StripePayments stripe, RentalService rentals) {
        this.stripe = stripe;
        this.rentals = rentals;
    }

    @PostMapping("/payments/stripe/webhook")
    @ResponseStatus(HttpStatus.OK)
    void webhook(
            @RequestBody String payload,
            @RequestHeader(name = "Stripe-Signature", required = false) String signature) {
        if (!stripe.enabled()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "NOT_FOUND", "Recurso no encontrado.");
        }
        final Event event = stripe.verify(payload, signature);
        if (!HANDLED.contains(event.getType())) {
            return;
        }
        final StripeObject object = paymentObject(event);
        if (!(object instanceof PaymentIntent intent) || intent.getMetadata() == null) {
            return;
        }
        final UUID rentalId = parseUuid(intent.getMetadata().get("rentalId"));
        if (rentalId == null) {
            return;
        }
        switch (event.getType()) {
            case "payment_intent.succeeded" -> rentals.completeCardPayment(
                    rentalId, intent.getId(),
                    BigDecimal.valueOf(intent.getAmountReceived() == null
                            ? 0L : intent.getAmountReceived()).movePointLeft(2),
                    parseAmount(intent.getMetadata().get("balanceUsed")));
            case "payment_intent.payment_failed" -> rentals.cardPaymentFailed(
                    rentalId, intent.getId());
            default -> { }
        }
    }

    private static final Set<String> HANDLED =
            Set.of("payment_intent.succeeded", "payment_intent.payment_failed");

    /**
     * Si la versión de API del endpoint en Stripe no coincide con la del SDK,
     * {@code getObject()} viene vacío y el pago nunca se confirmaba; en ese
     * caso se deserializa de todos modos (solo se leen campos estables).
     */
    private static StripeObject paymentObject(Event event) {
        final EventDataObjectDeserializer data = event.getDataObjectDeserializer();
        final Optional<StripeObject> typed = data.getObject();
        if (typed.isPresent()) {
            return typed.get();
        }
        try {
            log.info("Evento {} con versión de API {} distinta a la del SDK; se deserializa igual",
                    event.getId(), event.getApiVersion());
            return data.deserializeUnsafe();
        } catch (EventDataObjectDeserializationException e) {
            log.warn("No se pudo leer el evento de Stripe {}: {}", event.getId(), e.getMessage());
            return null;
        }
    }

    private static UUID parseUuid(String value) {
        try {
            return value == null ? null : UUID.fromString(value);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static BigDecimal parseAmount(String value) {
        try {
            return value == null ? BigDecimal.ZERO : new BigDecimal(value);
        } catch (NumberFormatException e) {
            return BigDecimal.ZERO;
        }
    }
}
