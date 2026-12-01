package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import com.stripe.model.Event;
import com.stripe.model.PaymentIntent;
import com.stripe.model.StripeObject;

import mx.edu.utez.sruu.common.ApiException;

/**
 * Webhook de Stripe: única fuente de verdad para confirmar un cobro con
 * tarjeta. Es público (sin JWT) pero exige la firma {@code Stripe-Signature}.
 */
@RestController
class StripeWebhookController {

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
        final StripeObject object = event.getDataObjectDeserializer().getObject().orElse(null);
        if (!(object instanceof PaymentIntent intent)) {
            return;
        }
        final String rentalId = intent.getMetadata().get("rentalId");
        if (rentalId == null) {
            return;
        }
        switch (event.getType()) {
            case "payment_intent.succeeded" -> rentals.completeCardPayment(
                    UUID.fromString(rentalId), intent.getId(),
                    BigDecimal.valueOf(intent.getAmountReceived()).movePointLeft(2),
                    new BigDecimal(intent.getMetadata().getOrDefault("balanceUsed", "0")));
            case "payment_intent.payment_failed" -> rentals.cardPaymentFailed(
                    UUID.fromString(rentalId), intent.getId());
            default -> { }
        }
    }
}
