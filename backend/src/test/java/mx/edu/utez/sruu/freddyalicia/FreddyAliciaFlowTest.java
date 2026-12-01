package mx.edu.utez.sruu.freddyalicia;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.math.BigDecimal;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.List;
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
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import mx.edu.utez.sruu.TestcontainersConfiguration;
import mx.edu.utez.sruu.support.CapturingAccountMailer;
import mx.edu.utez.sruu.support.CapturingMailer;
import mx.edu.utez.sruu.support.MutableClock;
import mx.edu.utez.sruu.support.TestBeans;

/** HU-39 a HU-52 (bloque de Freddy y Alicia). */
@SpringBootTest
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, TestBeans.class})
class FreddyAliciaFlowTest {

    private static final String PASSWORD = "password1";
    private static final Instant NOW = Instant.parse("2026-11-03T16:00:00Z");

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired CapturingMailer mailer;
    @Autowired CapturingAccountMailer accountMailer;
    @Autowired MutableClock clock;

    @BeforeEach
    void clean() {
        jdbc.execute("truncate users, verification_tokens, password_reset_tokens, active_sessions, "
                + "notifications, listings, favorites, rentals, incidents, categories, audit_log, "
                + "chat_conversations, chat_messages, chat_reports, revoked_tokens, reviews, "
                + "review_replies, reports, balance_movements cascade");
        mailer.sent.clear();
        accountMailer.resetCodes.clear();
        accountMailer.passwordChanges.clear();
        clock.set(NOW);
    }

    // ---------- helpers ----------

    ResultActions postJson(String path, String json) throws Exception {
        return mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions authPost(String path, String token, String json) throws Exception {
        return mvc.perform(post(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    ResultActions authGet(String path, String token) throws Exception {
        return mvc.perform(get(path).header("Authorization", "Bearer " + token));
    }

    ResultActions authPatch(String path, String token, String json) throws Exception {
        return mvc.perform(patch(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    String registerAndVerify(String email) throws Exception {
        postJson("/auth/register", """
                {"fullName":"Cuenta %s","email":"%s","password":"%s"}"""
                .formatted(email, email, PASSWORD)).andExpect(status().isCreated());
        postJson("/auth/verify", "{\"email\":\"%s\",\"code\":\"%s\"}"
                .formatted(email, mailer.lastTo(email).code())).andExpect(status().isOk());
        return email;
    }

    String login(String email) throws Exception {
        final String body = postJson("/auth/login",
                "{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, PASSWORD))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return JsonPath.read(body, "$.accessToken");
    }

    UUID userId(String email) {
        return UUID.fromString(jdbc.queryForObject(
                "select id::text from users where email = ?", String.class, email));
    }

    String[] accounts() throws Exception {
        final String seller = registerAndVerify("vendedorfreddy@utez.edu.mx");
        final String renter = registerAndVerify("rentadoralicia@utez.edu.mx");
        final String admin = registerAndVerify("adminfreddy@utez.edu.mx");
        jdbc.update("update users set perm_seller = true where email = ?", seller);
        // El administrador también opera Recepción para registrar devoluciones (HU-21).
        jdbc.update("update users set perm_admin = true, perm_reception = true where email = ?",
                admin);
        return new String[] {login(seller), login(renter), login(admin)};
    }

    UUID seedListing(UUID ownerId, String title, String lateFee) {
        final UUID id = UUID.randomUUID();
        jdbc.update("insert into listings (id, owner_id, owner_name, title, description, "
                        + "category, item_condition, min_price, available, status, featured, "
                        + "late_fee, created_at) "
                        + "values (?, ?, 'Vendedor UTEZ', ?, 'Artículo en buen estado', "
                        + "'Calculadora', 'BUEN_ESTADO', 10.00, true, 'ACTIVE', false, ?, ?)",
                id, ownerId, title, new BigDecimal(lateFee), Timestamp.from(NOW));
        return id;
    }

    UUID seedRental(
            UUID listingId,
            UUID ownerId,
            UUID renterId,
            String status,
            String paymentAmount,
            String dueAt) {
        final UUID id = UUID.randomUUID();
        jdbc.update("insert into rentals (id, listing_id, owner_id, renter_id, listing_title, "
                        + "renter_name, owner_name, status, payment_amount, due_at, created_at) "
                        + "values (?, ?, ?, ?, 'Calculadora UTEZ', 'Rentadora UTEZ', "
                        + "'Vendedor UTEZ', ?, ?, ?, ?)",
                id, listingId, ownerId, renterId, status, new BigDecimal(paymentAmount),
                dueAt == null ? null : Timestamp.from(Instant.parse(dueAt)), Timestamp.from(NOW));
        return id;
    }

    String body(ResultActions result) throws Exception {
        return result.andReturn().getResponse().getContentAsString();
    }

    // ---------- HU-39 / HU-40 / HU-52 ----------

    @Nested
    class Devoluciones {

        @Test
        void cobraDiasNaturalesDeAtrasoYNotificaAmbasPartes() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora con multa", "12.50");
            final UUID rental = seedRental(
                    listing, sellerId, renterId, "ON_RENT", "40.00", "2026-10-31T16:00:00Z");

            final String response = body(authPost("/rentals/" + rental + "/return", tokens[2],
                    "{\"returnedAt\":\"2026-11-03T16:00:00Z\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("RETURNED"))
                    .andExpect(jsonPath("$.lateFee").value(37.50)));
            assertThat(JsonPath.<String>read(response, "$.id")).isEqualTo(rental.toString());
            assertThat(JsonPath.<String>read(response, "$.dueAt"))
                    .isEqualTo("2026-10-31T16:00:00Z");

            assertThat(jdbc.queryForObject(
                    "select late_fee_charged from rentals where id = ?", BigDecimal.class, rental))
                    .isEqualByComparingTo("37.50");
            final String sellerNotices = body(authGet("/notifications", tokens[0])
                    .andExpect(status().isOk()));
            final String renterNotices = body(authGet("/notifications", tokens[1])
                    .andExpect(status().isOk()));
            assertThat(JsonPath.<List<String>>read(sellerNotices, "$[*].type"))
                    .contains("LATE_FEE");
            assertThat(JsonPath.<List<String>>read(renterNotices, "$[*].type"))
                    .contains("LATE_FEE");

            final String audit = body(authGet("/admin/audit?action=LATE_FEE_CHARGED", tokens[2])
                    .andExpect(status().isOk()));
            assertThat(JsonPath.<List<String>>read(audit, "$[*].action"))
                    .contains("LATE_FEE_CHARGED");
        }

        @Test
        void devolucionSinAtrasoNoGeneraCargo() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora puntual", "10.00");
            final UUID rental = seedRental(
                    listing, sellerId, renterId, "ON_RENT", "40.00", "2026-11-05T16:00:00Z");

            // HU-21: la devolución queda DEVUELTA; FINALIZADA llega al retornar al Vendedor.
            authPost("/rentals/" + rental + "/return", tokens[2],
                    "{\"returnedAt\":\"2026-11-03T16:00:00Z\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("RETURNED"))
                    .andExpect(jsonPath("$.lateFee").value(0));

            final String notices = body(authGet("/notifications", tokens[1]));
            assertThat(JsonPath.<List<String>>read(notices, "$[*].type")).contains("RETURN");
        }
    }

    // ---------- HU-43 / HU-44 / HU-51 ----------

    @Nested
    class CreditoYQr {

        @Test
        void cancelacionAcreditaSaldoInvalidaQrYElCreditoSeUsaAlPagar() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora cancelada", "0");
            final UUID cancelled = seedRental(
                    listing, sellerId, renterId, "PAID", "80.00", "2026-11-10T16:00:00Z");
            // HU-38: solo una solicitud aprobada se puede pagar.
            final UUID payable = seedRental(
                    listing, sellerId, renterId, "APPROVED", "30.00", "2026-11-10T16:00:00Z");

            authPost("/rentals/" + cancelled + "/cancel-by-seller", tokens[0],
                    "{\"reason\":\"El artículo no está disponible\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.creditAmount").value(80.00))
                    .andExpect(jsonPath("$.qrInvalidated").value(true));

            assertThat(jdbc.queryForObject(
                    "select qr_invalidated from rentals where id = ?", Boolean.class, cancelled))
                    .isTrue();
            final String balance = body(authGet("/account/balance", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.balance").value(80.00)));
            assertThat(JsonPath.<List<String>>read(balance, "$.movements[*].type"))
                    .contains("CREDIT");
            final String renterNotices = body(authGet("/notifications", tokens[1]));
            assertThat(JsonPath.<List<String>>read(renterNotices, "$[*].type")).contains("CREDIT");

            authPost("/rentals/" + payable + "/pay", tokens[1], "{\"useBalance\":true}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.balanceUsed").value(30.00))
                    .andExpect(jsonPath("$.amountCharged").value(0))
                    .andExpect(jsonPath("$.remainingBalance").value(50.00));

            final String afterPay = body(authGet("/account/balance", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.balance").value(50.00)));
            assertThat(JsonPath.<List<String>>read(afterPay, "$.movements[*].type"))
                    .contains("CREDIT", "DEBIT");
            authGet("/rentals/" + payable, tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.creditApplied").value(true))
                    .andExpect(jsonPath("$.status").value("CONFIRMED"));

            final String audit = body(authGet("/admin/audit?action=CREDIT_USED", tokens[2]));
            assertThat(JsonPath.<List<String>>read(audit, "$[*].action"))
                    .contains("CREDIT_USED");
        }

        @Test
        void soloElVendedorPuedeCancelarAntesDeLaEntrega() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora entregada", "0");
            final UUID rental = seedRental(
                    listing, sellerId, renterId, "DELIVERED", "50.00", null);

            authPost("/rentals/" + rental + "/cancel-by-seller", tokens[1],
                    "{\"reason\":\"Ya no quiero\"}")
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
            authPost("/rentals/" + rental + "/cancel-by-seller", tokens[0],
                    "{\"reason\":\"Ya fue entregado\"}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("RENTAL_NOT_CANCELLABLE"));
        }
    }

    // ---------- HU-52 ----------

    @Nested
    class Notificaciones {

        @Test
        void contadorYMarcadoMasivoDeLeidas() throws Exception {
            final String[] tokens = accounts();
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");

            authGet("/notifications/unread-count", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.count").value(0));
            authPost("/users/" + renterId + "/notifications", tokens[2],
                    "{\"title\":\"Aviso uno\",\"message\":\"Revisa tu cuenta\"}")
                    .andExpect(status().isCreated());
            authPost("/users/" + renterId + "/notifications", tokens[2],
                    "{\"title\":\"Aviso dos\",\"message\":\"Revisa tu saldo\"}")
                    .andExpect(status().isCreated());

            authGet("/notifications/unread-count", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.count").value(2));
            authPost("/notifications/read-all", tokens[1], "").andExpect(status().isNoContent());
            authGet("/notifications/unread-count", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.count").value(0));

            final String notices = body(authGet("/notifications", tokens[1])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].read").value(true))
                    .andExpect(jsonPath("$[0].type").value("GENERAL")));
            assertThat(JsonPath.<List<Boolean>>read(notices, "$[*].read"))
                    .containsExactly(true, true);
        }
    }

    // ---------- HU-45 / HU-46 ----------

    @Nested
    class Resenas {

        @Test
        void unaResenaPorRentaReputacionYUnaSolaRespuesta() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora reseñada", "0");
            final UUID rental = seedRental(
                    listing, sellerId, renterId, "COMPLETED", "40.00", null);

            final String created = body(authPost("/reviews", tokens[1], """
                    {"rentalId":"%s","rating":5,"comment":"Excelente estado"}"""
                    .formatted(rental))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.rating").value(5)));
            final String reviewId = JsonPath.read(created, "$.id");

            authPost("/reviews", tokens[1], """
                    {"rentalId":"%s","rating":4,"comment":"Otra reseña"}"""
                    .formatted(rental))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("REVIEW_ALREADY_EXISTS"));

            authGet("/users/" + sellerId + "/reviews", tokens[0])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].reviewerName").value("Cuenta rentadoralicia@utez.edu.mx"))
                    .andExpect(jsonPath("$[0].comment").value("Excelente estado"));
            authGet("/users/" + sellerId + "/reputation", tokens[0])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.average").value(5.00))
                    .andExpect(jsonPath("$.completedRentals").value(1))
                    .andExpect(jsonPath("$.ratingCount").value(1));

            authPost("/reviews/" + reviewId + "/reply", tokens[0],
                    "{\"body\":\"¡Gracias por tu comentario!\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.reply").value("¡Gracias por tu comentario!"));
            authPost("/reviews/" + reviewId + "/reply", tokens[0],
                    "{\"body\":\"Respuesta repetida\"}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("REPLY_ALREADY_EXISTS"));

            final String sellerNotices = body(authGet("/notifications", tokens[0]));
            assertThat(JsonPath.<List<String>>read(sellerNotices, "$[*].type"))
                    .contains("REVIEW");
            final String renterNotices = body(authGet("/notifications", tokens[1]));
            assertThat(JsonPath.<List<String>>read(renterNotices, "$[*].type"))
                    .contains("REVIEW_REPLY");

            final String audit = body(authGet("/admin/audit?action=REVIEW_CREATED", tokens[2]));
            assertThat(JsonPath.<List<String>>read(audit, "$[*].action"))
                    .contains("REVIEW_CREATED");
        }
    }

    // ---------- HU-46 / HU-47 ----------

    @Nested
    class Reportes {

        @Test
        void reporteDePublicacionLlegaALaColaDelAdministradorYPuedeResolverse() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Publicación reportada", "0");

            final String created = body(authPost("/reports", tokens[1], """
                    {"type":"PUBLICATION","targetId":"%s","reason":"Contenido engañoso"}"""
                    .formatted(listing))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.type").value("PUBLICATION"))
                    .andExpect(jsonPath("$.status").value("PENDING"))
                    .andExpect(jsonPath("$.reason").value("Contenido engañoso")));
            final String reportId = JsonPath.read(created, "$.id");

            authGet("/admin/reports", tokens[1])
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
            authGet("/admin/reports", tokens[2])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].id").value(reportId));

            final String adminNotices = body(authGet("/notifications", tokens[2]));
            assertThat(JsonPath.<List<String>>read(adminNotices, "$[*].type"))
                    .contains("REPORT_CREATED");

            authPatch("/admin/reports/" + reportId, tokens[2], "{\"status\":\"RESOLVED\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("RESOLVED"))
                    .andExpect(jsonPath("$.resolvedAt").isNotEmpty());
            final String audit = body(authGet("/admin/audit?action=REPORT_RESOLVED", tokens[2]));
            assertThat(JsonPath.<List<String>>read(audit, "$[*].action"))
                    .contains("REPORT_RESOLVED");
        }
    }

    // ---------- HU-49 ----------

    @Nested
    class Metricas {

        @Test
        void elAdminConsultaConteoIngresosYTendenciaPorDia() throws Exception {
            final String[] tokens = accounts();
            final UUID sellerId = userId("vendedorfreddy@utez.edu.mx");
            final UUID renterId = userId("rentadoralicia@utez.edu.mx");
            final UUID listing = seedListing(sellerId, "Calculadora para métricas", "0");
            seedRental(listing, sellerId, renterId, "COMPLETED", "100.00", null);
            seedRental(listing, sellerId, renterId, "PAID", "50.00", null);
            seedRental(listing, sellerId, renterId, "REQUESTED", "0.00", null);
            seedRental(listing, sellerId, renterId, "CANCELLED", "75.00", null);
            jdbc.update("insert into incidents (id, rental_id, status, created_at) "
                            + "values (?, ?, 'OPEN', ?)",
                    UUID.randomUUID(),
                    UUID.fromString(jdbc.queryForObject(
                            "select id::text from rentals where status = 'COMPLETED' limit 1",
                            String.class)),
                    Timestamp.from(NOW));

            authGet("/admin/metrics", tokens[1])
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
            final String metrics = body(authGet("/admin/metrics?from=2026-11-01&to=2026-11-30",
                    tokens[2])
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.users").value(3))
                    .andExpect(jsonPath("$.rentals").value(4))
                    .andExpect(jsonPath("$.incidents").value(1))
                    .andExpect(jsonPath("$.trend[0].date").value("2026-11-03")));
            assertThat(new BigDecimal(JsonPath.read(metrics, "$.income").toString()))
                    .isEqualByComparingTo("150.00");
            assertThat(JsonPath.<List<Integer>>read(metrics, "$.trend[*].rentals"))
                    .containsExactly(4);
        }
    }
}
