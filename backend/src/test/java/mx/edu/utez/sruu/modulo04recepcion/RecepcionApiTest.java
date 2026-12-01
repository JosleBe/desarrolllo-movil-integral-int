package mx.edu.utez.sruu.modulo04recepcion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Duration;
import java.util.List;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/** Épica 4 · HU-17 a HU-21 (y HU-39) contra la API real. */
class RecepcionApiTest extends ApiFlowTestBase {

    private String validate(String payload) {
        return "{\"payload\":\"%s\"}".formatted(payload);
    }

    @Nested
    class HU18EscanearYValidar {

        @Test
        void unQrValidoMuestraArticuloRentadorYVendedorEnMenosDeDosSegundos()
                throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);

            final String result = body(authPost("/reception/qr/validate", reception,
                    validate(ticketPayload(rental)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.rentalId").value(rental))
                    .andExpect(jsonPath("$.phase").value("PICKUP"))
                    .andExpect(jsonPath("$.listingTitle").value("Calculadora"))
                    .andExpect(jsonPath("$.renterName").value("Cuenta rentador"))
                    .andExpect(jsonPath("$.ownerName").value("Cuenta vendedora")));
            assertThat(JsonPath.<Integer>read(result, "$.latencyMillis")).isLessThan(2000);
        }

        @Test
        void soloRecepcionValida() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            authPost("/reception/qr/validate", renter, validate(ticketPayload(rental)))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("RECEPTION_PERMISSION_REQUIRED"));
        }

        @Test
        void rechazaFalsoAlteradoInexistenteYDeOtraFase() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            final String payload = ticketPayload(rental);
            final String[] parts = payload.split("\\|");

            authPost("/reception/qr/validate", reception, validate("hola"))
                    .andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("QR_MALFORMED"));
            authPost("/reception/qr/validate", reception,
                    validate(parts[0] + "|" + parts[1] + "|" + parts[2] + "|" + "0".repeat(64)))
                    .andExpect(jsonPath("$.code").value("QR_BAD_SIGNATURE"));
            authPost("/reception/qr/validate", reception,
                    validate(parts[0] + "|" + parts[1] + "|RETURN|" + parts[3]))
                    .andExpect(jsonPath("$.code").value("QR_BAD_SIGNATURE"));

            // El QR de entrega no sirve para registrar la devolución (otra fase).
            authPost("/reception/rentals/" + rental + "/receive", reception,
                    "{\"condition\":\"ok\"}").andExpect(status().isOk());
            authPost("/reception/rentals/" + rental + "/deliver", reception, validate(payload))
                    .andExpect(status().isOk());
            jdbc.update("update rentals set status = 'ON_RENT' where id = ?::uuid", rental);
            authPost("/reception/rentals/" + rental + "/return", reception,
                    validate(payload).replace("}", ",\"condition\":\"ok\"}"))
                    .andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("QR_WRONG_PHASE"));
        }

        @Test
        void unQrVencidoSeRechaza() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            final String payload = ticketPayload(rental);
            clock.advance(Duration.ofDays(3));

            authPost("/reception/qr/validate", login("recepcion@utez.edu.mx"), validate(payload))
                    .andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("QR_EXPIRED"));
        }
    }

    @Nested
    class HU19aHU21Transacciones {

        @Test
        void recibirExigeConfirmadaYRegistraQuienCuandoYEstado() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String pending = requestedRental(listing, 5, 1);
            authPost("/reception/rentals/" + pending + "/receive", reception,
                    "{\"condition\":\"ok\"}")
                    .andExpect(status().isConflict());

            final String rental = confirmedRental(listing, 1, 1);
            authPost("/reception/rentals/" + rental + "/receive", reception,
                    "{\"condition\":\"Rayón en la tapa\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("IN_RECEPTION"))
                    .andExpect(jsonPath("$.receivedCondition").value("Rayón en la tapa"))
                    .andExpect(jsonPath("$.receivedAt").value(NOW.toString()));
            final String detail = body(authGet("/rentals/" + rental, reception));
            assertThat(JsonPath.<List<String>>read(detail, "$.history[*].actorName"))
                    .contains("Cuenta recepcion");
        }

        @Test
        void sinQrValidoNoHayEntregaYConQrPasaAEnRenta() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            final String other = confirmedRental(listing, 5, 1);
            authPost("/reception/rentals/" + rental + "/receive", reception,
                    "{\"condition\":\"ok\"}").andExpect(status().isOk());

            authPost("/reception/rentals/" + rental + "/deliver", reception,
                    validate(ticketPayload(other)))
                    .andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("QR_OTHER_RENTAL"));
            authPost("/reception/rentals/" + rental + "/deliver", reception,
                    validate(ticketPayload(rental)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("ON_RENT"));

            final String detail = body(authGet("/rentals/" + rental, renter));
            assertThat(JsonPath.<List<String>>read(detail, "$.history[*].status"))
                    .containsSubsequence("IN_RECEPTION", "DELIVERED", "ON_RENT");
            authGet("/rentals/" + rental + "/ticket", renter)
                    .andExpect(jsonPath("$.phase").value("RETURN"))
                    .andExpect(jsonPath("$.state").value("VALID"));
        }

        @Test
        void elQrDeEntregaEsDeUnSoloUso() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            final String payload = ticketPayload(rental);
            authPost("/reception/rentals/" + rental + "/receive", reception,
                    "{\"condition\":\"ok\"}").andExpect(status().isOk());
            authPost("/reception/rentals/" + rental + "/deliver", reception, validate(payload))
                    .andExpect(status().isOk());

            authPost("/reception/qr/validate", reception, validate(payload))
                    .andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("QR_ALREADY_USED"))
                    .andExpect(jsonPath("$.message").value("El código ya fue utilizado."));
        }

        @Test
        void devolucionTardiaConQrYRetornoAlVendedor() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "12.50");
            final String rental = onRentRental(listing, 1, 1);
            final String returnQr = ticketPayload(rental);

            authPost("/reception/rentals/" + rental + "/return", reception, """
                    {"payload":"%s","condition":"Sin daños",
                     "returnedAt":"2026-11-07T10:00:00Z"}""".formatted(returnQr))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("RETURNED"))
                    .andExpect(jsonPath("$.lateFee").value(25.00));
            authPost("/reception/qr/validate", reception, validate(returnQr))
                    .andExpect(jsonPath("$.code").value("QR_ALREADY_USED"));
            assertThat(notificationTypes(renter)).contains("LATE_FEE");

            authPost("/reception/rentals/" + rental + "/return-to-seller", reception, "")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("COMPLETED"));
            assertThat(notificationTypes(seller)).contains("RETURN");
            assertThat(auditActions()).contains(
                    "RENTAL_RECEIVED", "RENTAL_DELIVERED", "RENTAL_RETURNED",
                    "LATE_FEE_CHARGED", "RENTAL_FINISHED");
        }

        @Test
        void laColaMuestraLoPendienteDeRecepcion() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            confirmedRental(listing, 1, 1);
            requestedRental(listing, 5, 1);

            authGet("/reception/queue", reception)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].status").value("CONFIRMED"));
            authGet("/reception/queue", seller).andExpect(status().isForbidden());
        }
    }
}
