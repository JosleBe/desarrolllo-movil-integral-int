package mx.edu.utez.sruu.integracione2e;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/**
 * Recorrido completo por HTTP con los cuatro roles: publicar, buscar por
 * fechas, solicitar, chatear, aprobar, pagar, recibir, entregar con QR,
 * devolver tarde, retornar, reseñar y auditar.
 */
class FlujoCompletoApiTest extends ApiFlowTestBase {

    @Test
    void cicloDeVidaCompletoDeUnaRenta() throws Exception {
        // Épica 2: la Vendedora publica con precio diario y cargo por retraso.
        final String listing = publish(seller, "Osciloscopio portátil", "60", "20");
        authGet("/listings?q=osciloscopio&available=true", renter)
                .andExpect(jsonPath("$[0].id").value(listing));

        // HU-13 y HU-42: el Rentador solicita y coordina por chat.
        final String rental = JsonPath.read(body(requestRental(renter, listing, 1, 2)
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.amount").value(120))), "$.id");
        final String chat = JsonPath.read(body(authPost(
                "/chat/listings/" + listing + "/open", renter, "")
                .andExpect(status().isOk())), "$.id");
        authPost("/chat/conversations/" + chat + "/messages", renter,
                "{\"body\":\"¿Lo dejas mañana en Recepción?\"}")
                .andExpect(status().isOk());

        // HU-38 y HU-14/15: aprobación, pago y boleto firmado.
        authPost("/rentals/" + rental + "/approve", seller, "").andExpect(status().isOk());
        authPost("/rentals/" + rental + "/pay", renter, "{\"useBalance\":false}")
                .andExpect(jsonPath("$.status").value("CONFIRMED"));
        final String pickupQr = ticketPayload(rental);

        // HU-11: el artículo queda ocupado en las fechas rentadas.
        authGet("/listings/" + listing
                + "/availability?from=2026-11-04T18:00:00Z&to=2026-11-04T19:00:00Z", renter)
                .andExpect(jsonPath("$.available").value(false));

        // Épica 4: Recepción recibe, valida y entrega.
        authPost("/reception/rentals/" + rental + "/receive", reception,
                "{\"condition\":\"Completo con puntas\"}").andExpect(status().isOk());
        authPost("/reception/qr/validate", reception, "{\"payload\":\"%s\"}".formatted(pickupQr))
                .andExpect(jsonPath("$.renterName").value("Cuenta rentador"));
        authPost("/reception/rentals/" + rental + "/deliver", reception,
                "{\"payload\":\"%s\"}".formatted(pickupQr))
                .andExpect(jsonPath("$.status").value("ON_RENT"));

        // HU-21 y HU-39: devolución con un día de retraso y retorno.
        authPost("/reception/rentals/" + rental + "/return", reception, """
                {"payload":"%s","condition":"Sin daños","returnedAt":"2026-11-07T09:00:00Z"}"""
                .formatted(ticketPayload(rental)))
                .andExpect(jsonPath("$.status").value("RETURNED"))
                .andExpect(jsonPath("$.lateFee").value(20.00));
        authPost("/reception/rentals/" + rental + "/return-to-seller", reception, "")
                .andExpect(jsonPath("$.status").value("COMPLETED"));

        // HU-43/45: reseña y respuesta única.
        final String review = JsonPath.read(body(authPost("/reviews", renter,
                "{\"rentalId\":\"%s\",\"rating\":5,\"comment\":\"Impecable\"}".formatted(rental))
                .andExpect(status().isOk())), "$.id");
        authPost("/reviews/" + review + "/reply", seller, "{\"body\":\"¡Gracias!\"}")
                .andExpect(status().isOk());

        // HU-41/52: cada cambio de estado generó su aviso.
        assertThat(notificationTypes(renter)).contains(
                "APPROVED", "PAYMENT", "RENTAL_UPDATE", "LATE_FEE");
        assertThat(notificationTypes(seller)).contains(
                "RENTAL_REQUEST", "LATE_FEE", "RETURN", "REVIEW");

        // HU-12/36/37: consultas del Vendedor y del Rentador.
        authGet("/rentals/received?status=COMPLETED", seller)
                .andExpect(jsonPath("$.length()").value(1));
        authGet("/rentals/payments", renter).andExpect(jsonPath("$[0].id").value(rental));
        authGet("/rentals/earnings", seller).andExpect(jsonPath("$.total").value(120));

        // HU-26/47: auditoría y métricas del Administrador.
        final List<String> history = JsonPath.read(
                body(authGet("/rentals/" + rental, admin)), "$.history[*].status");
        assertThat(history).containsSubsequence(
                "PENDING_APPROVAL", "APPROVED", "PAID", "CONFIRMED", "IN_RECEPTION",
                "DELIVERED", "ON_RENT", "RETURNED", "COMPLETED");
        assertThat(auditActions()).contains(
                "LISTING_CREATED", "RENTAL_REQUESTED", "RENTAL_APPROVED", "RENTAL_PAID",
                "RENTAL_RECEIVED", "RENTAL_DELIVERED", "RENTAL_RETURNED", "LATE_FEE_CHARGED",
                "RENTAL_FINISHED", "REVIEW_CREATED");
        authGet("/admin/metrics", admin)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.rentals").value(1))
                .andExpect(jsonPath("$.income").value(120));
    }
}
