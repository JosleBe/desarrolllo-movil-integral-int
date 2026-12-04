package mx.edu.utez.sruu.modulo05administracion;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.dao.DataAccessException;
import org.springframework.http.MediaType;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/** Roles y permisos en tablas (RBAC), bitácoras de auditoría y requestId (V10). */
class BaseDatosGestionadaTest extends ApiFlowTestBase {

    @Nested
    class RolesYPermisos {

        @Test
        void losPermisosDeLaCuentaSalenDeSusRoles() throws Exception {
            authGet("/admin/users", admin)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[?(@.email=='vendedora@utez.edu.mx')].permissions.seller")
                            .value(true))
                    .andExpect(jsonPath("$[?(@.email=='vendedora@utez.edu.mx')].permissions.renter")
                            .value(false));
            assertThat(jdbc.queryForList(
                    "select permission_code from v_user_permissions v join users u on u.id = v.user_id "
                            + "where u.email = 'admin@utez.edu.mx'", String.class))
                    .contains("audit.read", "role.assign", "user.manage");
        }

        @Test
        void sinElPermisoAuditReadLaBitacoraEstaProhibida() throws Exception {
            authGet("/admin/audit", reception).andExpect(status().isForbidden());
            authGet("/admin/audit", admin).andExpect(status().isOk());
        }

        @Test
        void otorgarUnRolGuardaQuienLoOtorgo() throws Exception {
            authPatch("/admin/users/" + userId("rentador@utez.edu.mx") + "/permissions", admin,
                    "{\"permission\":\"SELLER\",\"active\":true,\"reason\":\"Solicitud aprobada\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.permissions.seller").value(true))
                    .andExpect(jsonPath("$.permissions.renter").value(true));

            final Map<String, Object> row = jdbc.queryForMap(
                    "select ur.granted_by::text as granted_by from user_roles ur "
                            + "join roles r on r.id = ur.role_id "
                            + "where ur.user_id = ? and r.code = 'VENDEDOR'",
                    userId("rentador@utez.edu.mx"));
            assertThat(row.get("granted_by")).isEqualTo(userId("admin@utez.edu.mx").toString());
        }
    }

    @Nested
    class Auditoria {

        @Test
        void laBitacoraNoSePuedeEditarNiBorrar() throws Exception {
            authPatch("/admin/users/" + userId("rentador@utez.edu.mx") + "/permissions", admin,
                    "{\"permission\":\"RENTER\",\"active\":false,\"reason\":\"Prueba\"}")
                    .andExpect(status().isOk());

            assertThatThrownBy(() -> jdbc.update("update audit_log set reason = 'otro'"))
                    .isInstanceOf(DataAccessException.class)
                    .rootCause().hasMessageContaining("solo inserción");
            assertThatThrownBy(() -> jdbc.update("delete from audit_log"))
                    .isInstanceOf(DataAccessException.class)
                    .rootCause().hasMessageContaining("solo inserción");
        }

        @Test
        void cadaCambioQuedaConLaCuentaYLaPeticionQueLoHizo() throws Exception {
            final String target = userId("rentador@utez.edu.mx").toString();
            mvc.perform(patch("/admin/users/" + target + "/permissions")
                            .header("Authorization", "Bearer " + admin)
                            .header("X-Request-Id", "prueba-auditoria-01")
                            .contentType(MediaType.APPLICATION_JSON)
                            .content("{\"permission\":\"RENTER\",\"active\":false,\"reason\":\"Prueba\"}"))
                    .andExpect(status().isOk())
                    .andExpect(header().string("X-Request-Id", "prueba-auditoria-01"));

            final Map<String, Object> change = jdbc.queryForMap(
                    "select operation, app_actor_id::text as actor from audit_data_change "
                            + "where table_name = 'user_roles' and request_id = 'prueba-auditoria-01'");
            assertThat(change.get("operation")).isEqualTo("DELETE");
            assertThat(change.get("actor")).isEqualTo(userId("admin@utez.edu.mx").toString());

            final Map<String, Object> entry = jdbc.queryForMap(
                    "select request_id, ip_address from audit_log where action = 'PERMISSION_SUSPENDED'");
            assertThat(entry.get("request_id")).isEqualTo("prueba-auditoria-01");
            assertThat(entry.get("ip_address")).isNotNull();
        }

        @Test
        void elHashDeLaContrasenaNuncaLlegaALaBitacora() {
            final List<String> docs = jdbc.queryForList(
                    "select coalesce(old_data::text, '') || coalesce(new_data::text, '') "
                            + "from audit_data_change where table_name = 'users'", String.class);
            assertThat(docs).isNotEmpty().noneMatch(d -> d.contains("password_hash"));
        }

        @Test
        void unEstadoInvalidoLoRechazaLaBaseDeDatos() {
            assertThatThrownBy(() -> jdbc.update(
                    "update users set status = 'INVENTADO' where email = 'admin@utez.edu.mx'"))
                    .isInstanceOf(DataAccessException.class)
                    .rootCause().hasMessageContaining("ck_users_status");
        }
    }

    @Nested
    class Logs {

        @Test
        void sinXRequestIdElServidorGeneraUno() throws Exception {
            mvc.perform(get("/admin/audit").header("Authorization", "Bearer " + admin))
                    .andExpect(status().isOk())
                    .andExpect(header().exists("X-Request-Id"));
        }

        @Test
        void unXRequestIdInvalidoSeReemplaza() throws Exception {
            final String id = mvc.perform(get("/admin/audit")
                            .header("Authorization", "Bearer " + admin)
                            .header("X-Request-Id", "<script>"))
                    .andReturn().getResponse().getHeader("X-Request-Id");
            assertThat(id).isNotEqualTo("<script>").hasSize(36);
        }
    }
}
