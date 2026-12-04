package mx.edu.utez.sruu.modulo02publicaciones;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/** Épica 2 · HU-05 a HU-11 contra la API real. */
class PublicacionesApiTest extends ApiFlowTestBase {

    @Nested
    class HU05PermisosIndependientes {

        @Test
        void soloElVendedorPublicaYSoloElRentadorRenta() throws Exception {
            authPost("/listings", renter, """
                    {"title":"X","description":"Y","category":"calculator","condition":"good",
                     "prices":[{"period":"DAY","amount":10}]}""")
                    .andExpect(status().isForbidden());

            final String listing = publish(seller, "Calculadora", "30", "0");
            final String otherSeller = account("pedro@utez.edu.mx", false, true, false, false);

            requestRental(otherSeller, listing, 1, 1)
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("RENTER_PERMISSION_REQUIRED"));
            requestRental(renter, listing, 1, 1).andExpect(status().isCreated());
        }

        @Test
        void sinPermisosSoloNavega() throws Exception {
            final String reader = account("lector@utez.edu.mx", false, false, false, false);
            publish(seller, "Calculadora", "30", "0");

            authGet("/listings", reader)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(1));
            final String listing = JsonPath.read(body(authGet("/listings", reader)), "$[0].id");
            requestRental(reader, listing, 1, 1).andExpect(status().isForbidden());
        }
    }

    @Nested
    class HU06aHU09Publicaciones {

        @Test
        void publicaConPreciosGaleriaYCargoPorRetraso() throws Exception {
            final String listing = publish(seller, "Calculadora graficadora", "45", "15");

            authGet("/listings/" + listing, renter)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("ACTIVE"))
                    .andExpect(jsonPath("$.minPrice").value(45))
                    .andExpect(jsonPath("$.prices.length()").value(2))
                    .andExpect(jsonPath("$.imageUrls.length()").value(1))
                    .andExpect(jsonPath("$.lateFee").value(15))
                    .andExpect(jsonPath("$.available").value(true));
            assertThat(auditActions()).contains("LISTING_CREATED");
        }

        @Test
        void rechazaPreciosRepetidosOCargoNegativo() throws Exception {
            authPost("/listings", seller, """
                    {"title":"X","description":"Y","category":"calculator","condition":"good",
                     "prices":[{"period":"DAY","amount":10},{"period":"DAY","amount":20}]}""")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("INVALID_PRICE"));
            authPost("/listings", seller, """
                    {"title":"X","description":"Y","category":"calculator","condition":"good",
                     "prices":[{"period":"DAY","amount":10}],"lateFee":-1}""")
                    .andExpect(status().isBadRequest());
        }

        @Test
        void quitarImagenesSeHaceAlEditar() throws Exception {
            final String listing = publish(seller, "Kit", "30", "0");
            authPatch("/listings/" + listing, seller, """
                    {"title":"Kit","description":"Sin fotos","category":"calculator",
                     "condition":"good","prices":[{"period":"DAY","amount":30}],
                     "imageUrls":[]}""")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.imageUrls.length()").value(0));
        }
    }

    @Nested
    class HU07EditarPausarEliminar {

        @Test
        void pausarRechazaSolicitudesSinPagarYAvisaAlRentador() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = requestedRental(listing, 1, 1);

            authPatch("/listings/" + listing + "/status", seller, "{\"status\":\"PAUSED\"}")
                    .andExpect(status().isOk());

            authGet("/rentals/" + rental, renter)
                    .andExpect(jsonPath("$.status").value("REJECTED"))
                    .andExpect(jsonPath("$.rejectionReason")
                            .value("El artículo ya no está disponible"));
            assertThat(notificationTypes(renter)).contains("REJECTED");
            authGet("/listings", renter).andExpect(jsonPath("$.length()").value(0));
        }

        @Test
        void noSeEliminaConUnaSolicitudPendiente() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            requestedRental(listing, 1, 1);

            authDelete("/listings/" + listing, seller)
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("LISTING_HAS_ACTIVE_RENTALS"));
        }

        @Test
        void unaPausaPorModeracionNoLaLevantaElVendedor() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            authPatch("/admin/listings/" + listing + "/moderate", admin,
                    "{\"action\":\"PAUSE\",\"reason\":\"Fotos engañosas\"}")
                    .andExpect(status().isOk());

            authPatch("/listings/" + listing + "/status", seller, "{\"status\":\"ACTIVE\"}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("LISTING_MODERATED"));
        }
    }

    @Nested
    class HU11DisponibilidadPorFechas {

        @Test
        void unaRentaPagadaOcupaElArticuloSoloEnSuLapso() throws Exception {
            final String listing = publish(seller, "Multímetro", "40", "0");
            confirmedRental(listing, 2, 2);
            final String during = "from=2026-11-05T18:00:00Z&to=2026-11-05T19:00:00Z";
            final String later = "from=2026-11-20T10:00:00Z&to=2026-11-21T10:00:00Z";

            authGet("/listings?" + during, renter)
                    .andExpect(jsonPath("$[0].available").value(false));
            authGet("/listings?available=true&" + during, renter)
                    .andExpect(jsonPath("$.length()").value(0));
            authGet("/listings?" + later, renter)
                    .andExpect(jsonPath("$[0].available").value(true));
            authGet("/listings/" + listing + "/availability?" + during, renter)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.available").value(false));
        }

        @Test
        void unaSolicitudSinPagarNoOcupaElArticulo() throws Exception {
            final String listing = publish(seller, "Multímetro", "40", "0");
            requestedRental(listing, 2, 2);

            final List<Boolean> available = JsonPath.read(body(authGet(
                    "/listings?from=2026-11-05T18:00:00Z&to=2026-11-05T19:00:00Z", renter)),
                    "$[*].available");
            assertThat(available).containsExactly(true);
        }
    }
}
