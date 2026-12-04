package mx.edu.utez.sruu.rental;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

import java.math.BigDecimal;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;

import com.stripe.net.Webhook;

import mx.edu.utez.sruu.common.ApiException;

/** Webhook de Stripe: firmas faltantes o inválidas son 400, no 500. */
class StripeWebhookTest {

    private static final String SECRET = "whsec_test_secret";

    private final StripePayments stripe = new StripePayments(new PaymentsProperties(
            "stripe", false,
            new PaymentsProperties.Stripe("sk_test_x", "pk_test_x", SECRET)));
    private final RentalService rentals = mock(RentalService.class);
    private final StripeWebhookController controller =
            new StripeWebhookController(stripe, rentals);

    @Test
    void sinFirmaRespondeBadRequest() {
        assertBadRequest(() -> controller.webhook("{}", null));
        assertBadRequest(() -> controller.webhook("{}", " "));
    }

    @Test
    void firmaInvalidaOCuerpoQueNoEsJsonRespondeBadRequest() throws Exception {
        assertBadRequest(() -> controller.webhook("{}", "t=1,v1=abc"));
        final String garbage = "no es json";
        final String signature = sign(garbage);
        assertBadRequest(() -> controller.webhook(garbage, signature));
    }

    @Test
    void pagoExitosoConVersionDeApiDistintaSeConfirma() throws Exception {
        final UUID rentalId = UUID.randomUUID();
        final String payload = event("payment_intent.succeeded", "2020-08-27", rentalId);
        controller.webhook(payload, sign(payload));
        verify(rentals).completeCardPayment(
                rentalId, "pi_123", new BigDecimal("150.00"), new BigDecimal("0"));
    }

    @Test
    void eventoSinRentaSeIgnora() throws Exception {
        final String payload = event("payment_intent.succeeded", "2020-08-27", null);
        controller.webhook(payload, sign(payload));
        verify(rentals, never()).completeCardPayment(any(), any(), any(), any());
    }

    private static String event(String type, String apiVersion, UUID rentalId) {
        final String metadata = rentalId == null ? "{}"
                : "{\"rentalId\":\"" + rentalId + "\",\"balanceUsed\":\"0\"}";
        return """
                {"id":"evt_1","object":"event","type":"%s","api_version":"%s",
                 "data":{"object":{"id":"pi_123","object":"payment_intent",
                 "amount":15000,"amount_received":15000,"currency":"mxn",
                 "status":"succeeded","metadata":%s}}}
                """.formatted(type, apiVersion, metadata);
    }

    private static String sign(String payload) throws Exception {
        final long ts = Webhook.Util.getTimeNow();
        return "t=" + ts + ",v1="
                + Webhook.Util.computeHmacSha256(SECRET, ts + "." + payload);
    }

    private static void assertBadRequest(Runnable call) {
        assertThatThrownBy(call::run)
                .isInstanceOfSatisfying(ApiException.class,
                        e -> assertThat(e.status()).isEqualTo(HttpStatus.BAD_REQUEST));
    }
}
