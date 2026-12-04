package mx.edu.utez.sruu.modulo05administracion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/** Épica 5 · HU-22 a HU-26 contra la API real. */
class IncidenciasPermisosAuditoriaApiTest extends ApiFlowTestBase {

    @Nested
    class HU22ReportarIncidencia {

        @Test
        void laRentaPasaAIncidenciaYLosInvolucradosRecibenAviso() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = onRentRental(listing, 1, 1);

            authPost("/rentals/" + rental + "/incidents", reception,
                    "{\"type\":\"DAMAGE\",\"description\":\"Pantalla estrellada\"}")
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.status").value("OPEN"))
                    .andExpect(jsonPath("$.type").value("DAMAGE"))
                    .andExpect(jsonPath("$.reporterName").value("Cuenta recepcion"));

            authGet("/rentals/" + rental, renter).andExpect(jsonPath("$.status").value("INCIDENT"));
            assertThat(notificationTypes(renter)).contains("INCIDENT");
            assertThat(notificationTypes(seller)).contains("INCIDENT");
            assertThat(notificationTypes(admin)).contains("INCIDENT");
        }

        @Test
        void soloLasPartesORecepcionReportanYConDescripcion() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            final String outsider = account("ajeno@utez.edu.mx", true, false, false, false);

            authPost("/rentals/" + rental + "/incidents", outsider,
                    "{\"type\":\"DELAY\",\"description\":\"x\"}")
                    .andExpect(status().isForbidden());
            authPost("/rentals/" + rental + "/incidents", renter,
                    "{\"type\":\"NOT_DELIVERED\",\"description\":\" \"}")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("DESCRIPTION_REQUIRED"));
            authPost("/rentals/" + rental + "/incidents", renter,
                    "{\"type\":\"NOT_DELIVERED\",\"description\":\"Nunca llegó\"}")
                    .andExpect(status().isCreated());
        }
    }

    @Nested
    class HU23ResolverIncidencias {

        @Test
        void elAdministradorRevisaConHistorialYResuelveConBitacora() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = onRentRental(listing, 1, 1);
            final String incident = JsonPath.read(body(authPost(
                    "/rentals/" + rental + "/incidents", seller,
                    "{\"type\":\"DELAY\",\"description\":\"No ha devuelto\"}")), "$.id");

            authGet("/admin/incidents", seller).andExpect(status().isForbidden());
            authGet("/admin/incidents?status=OPEN", admin)
                    .andExpect(jsonPath("$.length()").value(1));
            final String detail = body(authGet("/admin/incidents/" + incident, admin)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.description").value("No ha devuelto"))
                    .andExpect(jsonPath("$.rental.id").value(rental)));
            assertThat(JsonPath.<List<String>>read(detail, "$.rental.history[*].status"))
                    .contains("CONFIRMED", "ON_RENT", "INCIDENT");

            authPatch("/admin/incidents/" + incident, admin, "{\"status\":\"IN_REVIEW\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("IN_REVIEW"));
            authPatch("/admin/incidents/" + incident, admin, "{\"status\":\"RESOLVED\"}")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("RESOLUTION_REQUIRED"));
            authPatch("/admin/incidents/" + incident, admin,
                    "{\"status\":\"RESOLVED\",\"resolution\":\"Se aplicó cargo\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("RESOLVED"))
                    .andExpect(jsonPath("$.resolution").value("Se aplicó cargo"));
            authPatch("/admin/incidents/" + incident, admin, "{\"status\":\"IN_REVIEW\"}")
                    .andExpect(status().isConflict());

            assertThat(auditActions()).contains(
                    "INCIDENT_REPORTED", "INCIDENT_UPDATED", "INCIDENT_RESOLVED");
        }
    }

    @Nested
    class HU24YHU25Permisos {

        @Test
        void suspenderExigeMotivoNoAfectaElOtroPermisoYAvisaAlUsuario() throws Exception {
            final String both = account("ambos@utez.edu.mx", true, true, false, false);
            final UUID id = userId("ambos@utez.edu.mx");

            authPatch("/admin/users/" + id + "/permissions", admin,
                    "{\"permission\":\"RENTER\",\"active\":false}")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("REASON_REQUIRED"));
            authPatch("/admin/users/" + id + "/permissions", admin,
                    "{\"permission\":\"RENTER\",\"active\":false,\"reason\":\"Retrasos\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.permissions.renter").value(false))
                    .andExpect(jsonPath("$.permissions.seller").value(true));

            final List<String> messages = JsonPath.read(
                    body(authGet("/notifications", both)), "$[*].message");
            assertThat(messages).contains("Motivo: Retrasos");
            final String listing = publish(seller, "Calculadora", "30", "0");
            requestRental(both, listing, 1, 1).andExpect(status().isForbidden());
        }

        @Test
        void laReactivacionQuedaConFechaAdministradorYMotivo() throws Exception {
            account("leo@utez.edu.mx", false, true, false, false);
            final UUID id = userId("leo@utez.edu.mx");

            authPatch("/admin/users/" + id + "/permissions", admin,
                    "{\"permission\":\"RENTER\",\"active\":true,\"reason\":\"Alta\"}")
                    .andExpect(status().isOk());

            authGet("/admin/audit?action=PERMISSION_REACTIVATED", admin)
                    .andExpect(jsonPath("$[0].actorName").value("Cuenta admin"))
                    .andExpect(jsonPath("$[0].reason").value("Alta"))
                    .andExpect(jsonPath("$[0].targetId").value(id.toString()))
                    .andExpect(jsonPath("$[0].createdAt").value(NOW.toString()));
        }
    }

    @Nested
    class HU26Bitacora {

        @Test
        void filtraPorUsuarioAccionYFechas() throws Exception {
            publish(seller, "Calculadora", "30", "0");
            clock.advance(java.time.Duration.ofDays(2));
            final String fresh = login("vendedora@utez.edu.mx");
            publish(fresh, "Kit", "30", "0");
            final String adminToken = login("admin@utez.edu.mx");

            authGet("/admin/audit?action=LISTING_CREATED", adminToken)
                    .andExpect(jsonPath("$.length()").value(2));
            authGet("/admin/audit?action=LISTING_CREATED&from=2026-11-05&to=2026-11-05",
                    adminToken)
                    .andExpect(jsonPath("$.length()").value(1));
            authGet("/admin/audit?actor=vendedora", adminToken)
                    .andExpect(jsonPath("$.length()").value(2));
            authGet("/admin/audit?actor=nadie", adminToken)
                    .andExpect(jsonPath("$.length()").value(0));
            authGet("/admin/audit?from=03-11-2026", adminToken)
                    .andExpect(status().isBadRequest());
            authGet("/admin/audit", fresh).andExpect(status().isForbidden());
        }

        @Test
        void losRegistrosNoSePuedenEditarNiBorrar() throws Exception {
            publish(seller, "Calculadora", "30", "0");
            final String entry = JsonPath.read(body(authGet("/admin/audit", admin)), "$[0].id");

            authPatch("/admin/audit/" + entry, admin, "{\"reason\":\"x\"}")
                    .andExpect(status().is4xxClientError());
            authDelete("/admin/audit/" + entry, admin).andExpect(status().is4xxClientError());
            authGet("/admin/audit", admin).andExpect(jsonPath("$[0].id").value(entry));
        }
    }
}
