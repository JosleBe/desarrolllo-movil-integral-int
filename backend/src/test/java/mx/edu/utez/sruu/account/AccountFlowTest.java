package mx.edu.utez.sruu.account;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.sql.Timestamp;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import mx.edu.utez.sruu.TestcontainersConfiguration;
import mx.edu.utez.sruu.support.CapturingAccountMailer;
import mx.edu.utez.sruu.support.CapturingMailer;
import mx.edu.utez.sruu.support.MutableClock;
import mx.edu.utez.sruu.support.TestBeans;

/** HU-28 (recuperación), HU-29 (cambio), HU-30 (sesiones) y HU-31 (baja). */
@SpringBootTest
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, TestBeans.class})
class AccountFlowTest {

    private static final String PASSWORD = "password1";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired CapturingMailer mailer;
    @Autowired CapturingAccountMailer accountMailer;
    @Autowired MutableClock clock;
    @Autowired JwtDecoder jwtDecoder;

    @BeforeEach
    void clean() {
        jdbc.execute("truncate users, verification_tokens, password_reset_tokens, active_sessions, "
                + "notifications, listings, favorites, rentals, incidents, revoked_tokens cascade");
        mailer.sent.clear();
        accountMailer.resetCodes.clear();
        accountMailer.passwordChanges.clear();
        clock.set(java.time.Instant.parse("2026-11-03T16:00:00Z"));
    }

    // ---------- helpers ----------

    ResultActions postJson(String path, String json) throws Exception {
        return mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions authPost(String path, String token, String json) throws Exception {
        return mvc.perform(post(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions patchJson(String path, String token, String json) throws Exception {
        return mvc.perform(patch(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions deleteJson(String path, String token, String json) throws Exception {
        return mvc.perform(delete(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions loginRequest(String email, String password) throws Exception {
        return postJson("/auth/login",
                "{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, password));
    }

    String login(String email) throws Exception {
        return login(email, PASSWORD);
    }

    String login(String email, String password) throws Exception {
        final String body = loginRequest(email, password).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(body, "$.accessToken");
    }

    String registerAndVerify(String email) throws Exception {
        postJson("/auth/register", """
                {"fullName":"Leo Martínez","email":"%s","password":"%s"}"""
                .formatted(email, PASSWORD)).andExpect(status().isCreated());
        postJson("/auth/verify", "{\"email\":\"%s\",\"code\":\"%s\"}"
                .formatted(email, mailer.lastTo(email).code())).andExpect(status().isOk());
        return email;
    }

    String userId(String email) {
        return jdbc.queryForObject("select id::text from users where email = ?", String.class, email);
    }

    static String otherThan(String code) {
        return "%06d".formatted((Integer.parseInt(code) + 1) % 1_000_000);
    }

    // ---------- HU-28 ----------

    @Nested
    class Recuperacion {

        @Test
        void correoDesconocidoRespondeIgualYNoEnviaNada() throws Exception {
            postJson("/auth/password-reset/request", "{\"email\":\"nadie@utez.edu.mx\"}")
                    .andExpect(status().isAccepted());
            assertThat(accountMailer.resetCodes).isEmpty();
        }

        @Test
        void enviaCodigoDeSeisDigitosYSoloGuardaElHash() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            postJson("/auth/password-reset/request", "{\"email\":\"%s\"}".formatted(email))
                    .andExpect(status().isAccepted());
            final String code = accountMailer.lastCode(email);
            assertThat(code).matches("\\d{6}");
            final String hash = jdbc.queryForObject(
                    "select token_hash from password_reset_tokens", String.class);
            assertThat(hash).isNotEqualTo(code).hasSize(64);
        }

        @Test
        void codigoIncorrectoNoCambiaLaClave() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            postJson("/auth/password-reset/request", "{\"email\":\"%s\"}".formatted(email));
            final String code = accountMailer.lastCode(email);
            postJson("/auth/password-reset/confirm", """
                    {"email":"%s","code":"%s","newPassword":"Nueva123"}"""
                    .formatted(email, otherThan(code)))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("RESET_TOKEN_INVALID"));
            loginRequest(email, PASSWORD).andExpect(status().isOk());
        }

        @Test
        void codigoValidoCambiaLaClaveCierraSesionesYSirveUnaSolaVez() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String token = login(email);
            postJson("/auth/password-reset/request", "{\"email\":\"%s\"}".formatted(email));
            final String code = accountMailer.lastCode(email);

            postJson("/auth/password-reset/confirm", """
                    {"email":"%s","code":"%s","newPassword":"Nueva123"}"""
                    .formatted(email, code)).andExpect(status().isOk());

            final String confirm = """
                    {"email":"%s","code":"%s","newPassword":"Otra1234"}"""
                    .formatted(email, code);
            postJson("/auth/password-reset/confirm", confirm)
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("RESET_TOKEN_INVALID"));
            loginRequest(email, PASSWORD).andExpect(status().isUnauthorized());
            loginRequest(email, "Nueva123").andExpect(status().isOk());
            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + token))
                    .andExpect(status().isUnauthorized());
            assertThat(accountMailer.passwordChanges).hasSize(1);
        }
    }

    // ---------- HU-29 ----------

    @Nested
    class CambioDeClave {

        @Test
        void exigeLaClaveActual() throws Exception {
            final String token = login(registerAndVerify("leo@utez.edu.mx"));
            patchJson("/account/password", token, """
                    {"currentPassword":"Otra1234","newPassword":"Nueva123"}""")
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.code").value("INCORRECT_PASSWORD"));
        }

        @Test
        void rechazaUnaClaveDebil() throws Exception {
            final String token = login(registerAndVerify("leo@utez.edu.mx"));
            patchJson("/account/password", token, """
                    {"currentPassword":"%s","newPassword":"debil"}""".formatted(PASSWORD))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("WEAK_PASSWORD"));
        }

        @Test
        void cambiaAvisaYCierraOtrasSesionesPeroConservaLaActual() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String current = login(email);
            final String other = login(email);

            patchJson("/account/password", current, """
                    {"currentPassword":"%s","newPassword":"Nueva123"}""".formatted(PASSWORD))
                    .andExpect(status().isNoContent());

            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + current))
                    .andExpect(status().isOk());
            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + other))
                    .andExpect(status().isUnauthorized());
            loginRequest(email, "Nueva123").andExpect(status().isOk());
            assertThat(accountMailer.passwordChanges).hasSize(1);
            assertThat(jdbc.queryForObject(
                    "select count(*) from notifications where title = 'Contraseña actualizada'",
                    Integer.class)).isEqualTo(1);
        }
    }

    // ---------- HU-30 ----------

    @Nested
    class Sesiones {

        @Test
        void listaSesionesActivasYMarcaLaActual() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String current = login(email);
            login(email);
            final String body = mvc.perform(get("/account/sessions")
                            .header("Authorization", "Bearer " + current))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            @SuppressWarnings("unchecked")
            final List<Map<String, Object>> sessions = JsonPath.read(body, "$");
            assertThat(sessions).hasSize(2);
            assertThat(sessions).filteredOn(s -> Boolean.TRUE.equals(s.get("current"))).hasSize(1);
        }

        @Test
        void revocarUnaSesionInvalidaSoloEseToken() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String current = login(email);
            final String other = login(email);
            final String otherJti = jwtDecoder.decode(other).getId();
            final String id = jdbc.queryForObject(
                    "select id::text from active_sessions where jti = ?", String.class, otherJti);

            mvc.perform(delete("/account/sessions/" + id)
                            .header("Authorization", "Bearer " + current))
                    .andExpect(status().isNoContent());
            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + other))
                    .andExpect(status().isUnauthorized());
            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + current))
                    .andExpect(status().isOk());
        }

        @Test
        void unaSesionAjenaNoExiste() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String token = login(email);
            mvc.perform(delete("/account/sessions/" + UUID.randomUUID())
                            .header("Authorization", "Bearer " + token))
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.code").value("SESSION_NOT_FOUND"));
        }
    }

    // ---------- HU-31 ----------

    @Nested
    class BajaDeCuenta {

        @Test
        void exigeLaClave() throws Exception {
            final String token = login(registerAndVerify("leo@utez.edu.mx"));
            deleteJson("/account", token, "{\"password\":\"Otra1234\"}")
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.code").value("INCORRECT_PASSWORD"));
        }

        @Test
        void bloqueaSiHayRentaActivaOIncidenciaAbierta() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String token = login(email);
            final String id = userId(email);
            jdbc.update("insert into rentals (id, renter_id, status, created_at) values (?, ?, ?, ?)",
                    UUID.randomUUID(), UUID.fromString(id), "ON_RENT", Timestamp.from(clock.instant()));

            deleteJson("/account", token, "{\"password\":\"%s\"}".formatted(PASSWORD))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("ACCOUNT_DELETION_BLOCKED"));

            jdbc.update("update rentals set status = 'COMPLETED' where renter_id = ?", UUID.fromString(id));
            final String rentalId = jdbc.queryForObject(
                    "select id::text from rentals where renter_id = ?", String.class, UUID.fromString(id));
            jdbc.update("insert into incidents (id, rental_id, status, created_at) values (?, ?, ?, ?)",
                    UUID.randomUUID(), UUID.fromString(rentalId), "OPEN", Timestamp.from(clock.instant()));

            deleteJson("/account", token, "{\"password\":\"%s\"}".formatted(PASSWORD))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("ACCOUNT_DELETION_BLOCKED"));
        }

        @Test
        void anonimizaCierraSesionesYLaCuentaDejaDeEntrar() throws Exception {
            final String email = registerAndVerify("leo@utez.edu.mx");
            final String token = login(email);
            final UUID id = UUID.fromString(userId(email));

            deleteJson("/account", token, "{\"password\":\"%s\"}".formatted(PASSWORD))
                    .andExpect(status().isNoContent());

            final String anonymousEmail = jdbc.queryForObject(
                    "select email from users where id = ?", String.class, id);
            final String name = jdbc.queryForObject(
                    "select full_name from users where id = ?", String.class, id);
            final Integer deleted = jdbc.queryForObject(
                    "select count(*) from users where id = ? and deleted_at is not null",
                    Integer.class, id);
            assertThat(anonymousEmail).startsWith("deleted-").endsWith("@deleted.invalid");
            assertThat(name).isEqualTo("Usuario eliminado");
            assertThat(deleted).isEqualTo(1);
            mvc.perform(get("/auth/me").header("Authorization", "Bearer " + token))
                    .andExpect(status().isUnauthorized());
        }
    }
}
