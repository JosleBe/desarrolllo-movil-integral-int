package mx.edu.utez.sruu.modulo03pagosqr;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.support.TestRoles;
import mx.edu.utez.sruu.support.ApiFlowTestBase;

/** Épica 3 · HU-12 a HU-17 y Épica 8 · HU-36 a HU-38 contra la API real. */
class RentasPagosQrApiTest extends ApiFlowTestBase {

    @Nested
    class HU13Solicitar {

        @Test
        void laSolicitudNacePendienteConMontoDelPeriodoYAvisaAlVendedor() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");

            requestRental(renter, listing, 1, 3)
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.status").value("PENDING_APPROVAL"))
                    .andExpect(jsonPath("$.period").value("DAY"))
                    .andExpect(jsonPath("$.amount").value(90))
                    .andExpect(jsonPath("$.ownerName").value("Cuenta vendedora"));
            assertThat(notificationTypes(seller)).contains("RENTAL_REQUEST");
        }

        @Test
        void noPermiteTraslapesConUnaReservaExistente() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            requestedRental(listing, 1, 3);
            final String other = account("otro@utez.edu.mx", true, false, false, false);

            requestRental(other, listing, 2, 1)
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("DATE_OVERLAP"));
            requestRental(other, listing, 4, 1).andExpect(status().isCreated());
        }

        @Test
        void validaFechasPeriodoYPropiedad() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            authPost("/rentals", renter, """
                    {"listingId":"%s","period":"DAY",
                     "startAt":"2026-11-05T10:00:00Z","endAt":"2026-11-04T10:00:00Z"}"""
                    .formatted(listing))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("INVALID_DATE_RANGE"));
            authPost("/rentals", renter, """
                    {"listingId":"%s","period":"HOUR",
                     "startAt":"2026-11-05T10:00:00Z","endAt":"2026-11-05T12:00:00Z"}"""
                    .formatted(listing))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("PERIOD_NOT_OFFERED"));
            TestRoles.grant(jdbc, "vendedora@utez.edu.mx", "RENTADOR");
            requestRental(seller, listing, 1, 1)
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("OWN_LISTING"));
        }
    }

    @Nested
    class HU38AprobarORechazar {

        @Test
        void soloElVendedorDelArticuloResponde() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 1);
            final String intruder = account("intruso@utez.edu.mx", false, true, false, false);

            authPost("/rentals/" + rental + "/approve", intruder, "")
                    .andExpect(status().isForbidden());
            authPost("/rentals/" + rental + "/approve", seller, "")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("APPROVED"));
            authPost("/rentals/" + rental + "/reject", seller, "{}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("RENTAL_NOT_PENDING"));
            assertThat(notificationTypes(renter)).contains("APPROVED");
        }

        @Test
        void rechazarGuardaElMotivoYLoNotifica() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 1);

            authPost("/rentals/" + rental + "/reject", seller,
                    "{\"reason\":\"En mantenimiento\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("REJECTED"))
                    .andExpect(jsonPath("$.rejectionReason").value("En mantenimiento"));
            final List<String> messages = JsonPath.read(
                    body(authGet("/notifications", renter)), "$[*].message");
            assertThat(messages).anyMatch(m -> m.contains("En mantenimiento"));
        }
    }

    @Nested
    class HU14PagarYHU15Boleto {

        @Test
        void elPagoSoloSeHabilitaTrasLaAprobacion() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 1);

            authPost("/rentals/" + rental + "/pay", renter, "{\"useBalance\":false}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("APPROVAL_REQUIRED"));
            authGet("/rentals/" + rental + "/ticket", renter)
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.code").value("TICKET_NOT_AVAILABLE"));
        }

        @Test
        void unPagoFallidoSeReintentaYElExitosoConfirmaConReferencia() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 2);
            authPost("/rentals/" + rental + "/approve", seller, "").andExpect(status().isOk());

            authPost("/rentals/" + rental + "/pay", renter,
                    "{\"useBalance\":false,\"simulateFailure\":true}")
                    .andExpect(status().isPaymentRequired())
                    .andExpect(jsonPath("$.code").value("PAYMENT_FAILED"));
            authGet("/rentals/" + rental, renter).andExpect(jsonPath("$.status").value("APPROVED"));

            authPost("/rentals/" + rental + "/pay", renter, "{\"useBalance\":false}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("CONFIRMED"))
                    .andExpect(jsonPath("$.amountCharged").value(60))
                    .andExpect(jsonPath("$.paymentReference").isNotEmpty());

            final String detail = body(authGet("/rentals/" + rental, renter));
            assertThat(JsonPath.<String>read(detail, "$.paidAt")).isEqualTo(NOW.toString());
            assertThat(JsonPath.<List<String>>read(detail, "$.history[*].status"))
                    .containsSubsequence("PENDING_APPROVAL", "APPROVED", "PAID", "CONFIRMED");
            assertThat(auditActions()).contains("RENTAL_PAID");
        }

        @Test
        void elBoletoEsUnicoFirmadoYConsultable() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String first = confirmedRental(listing, 1, 1);
            final String second = confirmedRental(listing, 5, 1);

            final String ticket = body(authGet("/rentals/" + first + "/ticket", renter)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.phase").value("PICKUP"))
                    .andExpect(jsonPath("$.state").value("VALID")));
            final String payload = JsonPath.read(ticket, "$.payload");
            assertThat(payload).matches("SRUU\\|[0-9a-f-]{36}\\|PICKUP\\|[0-9a-f]{64}");
            assertThat(payload).isNotEqualTo(ticketPayload(second));
            authGet("/rentals/" + first + "/ticket", seller).andExpect(status().isForbidden());
        }
    }

    @Nested
    class HU16Cancelar {

        @Test
        void seCancelaAntesDelPagoYLiberaElLapso() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 2);

            authPost("/rentals/" + rental + "/cancel", renter, "")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("CANCELLED"));
            final String other = account("otro@utez.edu.mx", true, false, false, false);
            requestRental(other, listing, 1, 2).andExpect(status().isCreated());
        }

        @Test
        void despuesDelPagoYaNoSePuedeCancelar() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            authPost("/rentals/" + rental + "/cancel", renter, "")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("RENTAL_NOT_CANCELLABLE"));
        }
    }

    @Nested
    class HU12YHU36Consultas {

        @Test
        void elVendedorFiltraSusRentasYElRentadorVeSusPagos() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String paid = confirmedRental(listing, 1, 1);
            requestedRental(listing, 5, 1);

            authGet("/rentals/received", seller).andExpect(jsonPath("$.length()").value(2));
            authGet("/rentals/received?status=CONFIRMED", seller)
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].id").value(paid))
                    .andExpect(jsonPath("$[0].renterName").value("Cuenta rentador"));
            authGet("/rentals/mine", renter).andExpect(jsonPath("$.length()").value(2));
            authGet("/rentals/payments", renter)
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].paymentReference").isNotEmpty());
        }
    }

    @Nested
    class HU37Ganancias {

        @Test
        void sumaPorArticuloYExcluyeLasCanceladas() throws Exception {
            final String calc = publish(seller, "Calculadora", "30", "0");
            final String kit = publish(seller, "Kit", "50", "0");
            confirmedRental(calc, 1, 1);
            confirmedRental(calc, 5, 2);
            final String cancelled = confirmedRental(kit, 1, 1);
            authPost("/rentals/" + cancelled + "/cancel-by-seller", seller,
                    "{\"reason\":\"Se rompió\"}").andExpect(status().isOk());

            authGet("/rentals/earnings", seller)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.total").value(90))
                    .andExpect(jsonPath("$.rentals").value(2))
                    .andExpect(jsonPath("$.byListing.length()").value(1));
            authGet("/rentals/earnings?listingId=" + kit, seller)
                    .andExpect(jsonPath("$.total").value(0));
            clock.advance(java.time.Duration.ofDays(40));
            authGet("/rentals/earnings?period=MONTH", login("vendedora@utez.edu.mx"))
                    .andExpect(jsonPath("$.rentals").value(0));
        }
    }
}
