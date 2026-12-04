package mx.edu.utez.sruu.category;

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

/** HU-33, HU-34, HU-42 y HU-48 (bloque de Alexis). */
@SpringBootTest
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, TestBeans.class})
class AlexisFlowTest {

    private static final String PASSWORD = "password1";
    private static final String CALCULATOR = "Calculadora";
    private static final String DRAWING = "Estuche de dibujo";
    private static final String LAB = "Material de laboratorio";
    private static final Instant NOW = Instant.parse("2026-11-03T16:00:00Z");

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired CapturingMailer mailer;
    @Autowired CapturingAccountMailer accountMailer;
    @Autowired MutableClock clock;

    @BeforeEach
    void clean() {
        jdbc.execute("truncate users, verification_tokens, password_reset_tokens, active_sessions, "
                + "notifications, listings, favorites, rentals, incidents, "
                + "categories, audit_log, chat_conversations, chat_messages, chat_reports, "
                + "revoked_tokens cascade");
        seedCategories();
        mailer.sent.clear();
        accountMailer.resetCodes.clear();
        accountMailer.passwordChanges.clear();
        clock.set(NOW);
    }

    // ---------- helpers ----------

    void seedCategories() {
        jdbc.update("insert into categories (id, name, slug, description, active, created_at) "
                        + "values (?, ?, ?, ?, true, ?)",
                UUID.nameUUIDFromBytes(CALCULATOR.getBytes()), CALCULATOR, "calculator", "Calculadoras", Timestamp.from(NOW));
        jdbc.update("insert into categories (id, name, slug, description, active, created_at) "
                        + "values (?, ?, ?, ?, true, ?)",
                UUID.nameUUIDFromBytes(DRAWING.getBytes()), DRAWING, "drawing_kit", "Dibujo", Timestamp.from(NOW));
    }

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

    ResultActions getJson(String path, String token) throws Exception {
        return mvc.perform(get(path).header("Authorization", "Bearer " + token));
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

    String accounts(String sellerEmail, String renterEmail) throws Exception {
        registerAndVerify(sellerEmail);
        registerAndVerify(renterEmail);
        registerAndVerify("admin@utez.edu.mx");
        jdbc.update("update users set perm_seller = true where email = ?", sellerEmail);
        jdbc.update("update users set perm_admin = true where email = ?", "admin@utez.edu.mx");
        return login(sellerEmail) + "|" + login(renterEmail) + "|" + login("admin@utez.edu.mx");
    }

    UUID seedListing(String category, String title, String price, boolean available) {
        return seedListing(category, title, price, available, null);
    }

    UUID seedListing(String category, String title, String price, boolean available, UUID ownerId) {
        final UUID id = UUID.randomUUID();
        jdbc.update("insert into listings (id, owner_id, owner_name, title, description, "
                        + "category, item_condition, min_price, available, status, featured, created_at) "
                        + "values (?, ?, 'Vendedor UTEZ', ?, ?, ?, 'BUEN_ESTADO', ?, ?, 'ACTIVE', false, ?)",
                id, ownerId, title, "Artículo en buen estado", category, new BigDecimal(price),
                available, Timestamp.from(NOW));
        return id;
    }

    void seedActiveRental(UUID listingId, UUID renterId, UUID sellerId) {
        jdbc.update("insert into rentals (id, listing_id, owner_id, renter_id, listing_title, "
                        + "renter_name, owner_name, status, created_at) "
                        + "values (?, ?, ?, ?, ?, 'Rentadora UTEZ', 'Vendedor UTEZ', 'REQUESTED', ?)",
                UUID.randomUUID(), listingId, sellerId, renterId, "Artículo", Timestamp.from(NOW));
    }

    // ---------- HU-33 ----------

    @Nested
    class Filtros {

        @Test
        void combinanCategoriaPrecioYDisponibilidadYLimpiezaDevuelveTodo() throws Exception {
            registerAndVerify("lector@utez.edu.mx");
            final String token = login("lector@utez.edu.mx");
            seedListing(CALCULATOR, "A Calculadora", "20.00", true);
            seedListing(CALCULATOR, "B Calculadora", "45.00", true);
            seedListing(CALCULATOR, "C Calculadora", "30.00", false);
            seedListing(DRAWING, "D Estuche", "25.00", true);

            final String body = getJson(
                    "/listings?category=Calculadora&minPrice=20&maxPrice=40&available=true", token)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            assertThat(JsonPath.<List<String>>read(body, "$[*].title"))
                    .containsExactly("A Calculadora");

            getJson("/listings", token)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(4));

            getJson("/listings?minPrice=50&maxPrice=10", token)
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("INVALID_PRICE_RANGE"));
        }
    }

    // ---------- HU-34 / HU-48 ----------

    @Nested
    class Categorias {

        @Test
        void conteoNavegacionCrudYBajaLogicaConBitacora() throws Exception {
            final String[] tokens = accounts("vendedor2@utez.edu.mx", "rentador2@utez.edu.mx")
                    .split("\\|");
            final String sellerToken = tokens[0];
            final String adminToken = tokens[2];
            seedListing(CALCULATOR, "Calculadora A", "10.00", true);
            seedListing(CALCULATOR, "Calculadora B", "12.00", true);
            seedListing(DRAWING, "Estuche A", "30.00", true);

            final String counts = getJson("/categories", sellerToken)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final List<Integer> calculatorCounts =
                    JsonPath.read(counts, "$[?(@.name == 'Calculadora')].count");
            assertThat(calculatorCounts).isEqualTo(List.of(2));

            authPost("/admin/categories", sellerToken,
                    "{\"name\":\"Material de laboratorio\",\"slug\":\"material_lab\"}")
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));

            final String created = authPost("/admin/categories", adminToken, """
                    {"name":"Material de laboratorio","slug":"material_lab","description":"Laboratorio"}""")
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.active").value(true))
                    .andReturn().getResponse().getContentAsString();
            final String id = JsonPath.read(created, "$.id");
            seedListing(LAB, "Multímetro A", "40.00", true);

            patchJson("/admin/categories/" + id, adminToken, """
                    {"name":"Materiales de laboratorio","slug":"material_lab"}""")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.name").value("Materiales de laboratorio"));

            patchJson("/admin/categories/" + id + "/active", adminToken,
                    "{\"active\":false,\"reason\":\"Category obsolete\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.active").value(false));

            getJson("/categories", sellerToken)
                    .andExpect(jsonPath("$[?(@.slug == 'material_lab')]").doesNotExist());
            getJson("/admin/categories", adminToken)
                    .andExpect(status().isOk());
            assertThat(jdbc.queryForObject(
                    "select count(*) from listings where category = ?", Integer.class, LAB))
                    .isEqualTo(1);

            final String audit = getJson("/admin/audit", adminToken)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final List<String> actions = JsonPath.read(audit, "$[*].action");
            assertThat(actions).contains(
                    "CATEGORY_CREATED", "CATEGORY_UPDATED", "CATEGORY_DEACTIVATED");
        }
    }

    // ---------- HU-42 ----------

    @Nested
    class Chat {

        @Test
        void chatRequiereRentaActivaSeCierraYElReporteLlegaAModeracion() throws Exception {
            final String[] tokens = accounts("seller3@utez.edu.mx", "renter3@utez.edu.mx")
                    .split("\\|");
            final String sellerToken = tokens[0];
            final String renterToken = tokens[1];
            final String adminToken = tokens[2];
            final UUID sellerId = userId("seller3@utez.edu.mx");
            final UUID renterId = userId("renter3@utez.edu.mx");
            final UUID listing = seedListing(CALCULATOR, "Calculadora de renta", "25.00", true, sellerId);

            authPost("/chat/listings/" + listing + "/open", renterToken, "")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("CHAT_NOT_AVAILABLE"));

            seedActiveRental(listing, renterId, sellerId);
            final String opened = authPost("/chat/listings/" + listing + "/open", renterToken, "")
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final String conversationId = JsonPath.read(opened, "$.id");

            final String sent = authPost("/chat/conversations/" + conversationId + "/messages",
                    renterToken, "{\"body\":\"¿A qué hora entregas?\"}")
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final String messageId = JsonPath.read(sent, "$.id");

            authPost("/chat/conversations/" + conversationId + "/reports", sellerToken,
                    "{\"messageId\":\"%s\",\"reason\":\"Mensaje sospechoso\"}".formatted(messageId))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("PENDING"));

            final String adminNotices = getJson("/notifications", adminToken)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            assertThat(JsonPath.<List<String>>read(adminNotices, "$[*].title"))
                    .contains("Reporte de mensaje");

            final String audit = getJson("/admin/audit?action=MESSAGE_REPORTED", adminToken)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            assertThat(JsonPath.<List<String>>read(audit, "$[*].action"))
                    .containsExactly("MESSAGE_REPORTED");

            patchJson("/admin/chat/" + conversationId + "/close", adminToken, "")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("CLOSED"));

            authPost("/chat/conversations/" + conversationId + "/messages",
                    renterToken, "{\"body\":\"Hola de nuevo\"}")
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("CHAT_CLOSED"));
        }
    }
}
