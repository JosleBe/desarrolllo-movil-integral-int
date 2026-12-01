package mx.edu.utez.sruu.listing;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.sql.Timestamp;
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

/** HU-27 (aviso al moderar), HU-32 (favoritos) y HU-35 (destacados/relacionados). */
@SpringBootTest
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, TestBeans.class})
class CatalogFlowTest {

    private static final String PASSWORD = "password1";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired CapturingMailer mailer;
    @Autowired CapturingAccountMailer accountMailer;
    @Autowired MutableClock clock;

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

    String sellerAndAdmin() throws Exception {
        final String seller = registerAndVerify("vendedor@utez.edu.mx");
        final String admin = registerAndVerify("admin@utez.edu.mx");
        jdbc.update("update users set perm_seller = true where email = ?", seller);
        jdbc.update("update users set perm_admin = true where email = ?", admin);
        return seller + "|" + admin;
    }

    String seedListing(UUID ownerId, String title, String category, boolean featured, String status) {
        final UUID id = UUID.randomUUID();
        jdbc.update("insert into listings (id, owner_id, owner_name, title, description, "
                        + "category, item_condition, status, featured, created_at) "
                        + "values (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                id, ownerId, "Vendedor UTEZ", title, "Artículo en buen estado", category,
                "BUEN_ESTADO", status, featured, Timestamp.from(clock.instant()));
        return id.toString();
    }

    // ---------- HU-35 ----------

    @Nested
    class Catalogo {

        @Test
        void destacadosMuestraSoloPublicacionesActivasMarcadasComoDestacadas() throws Exception {
            sellerAndAdmin();
            final UUID seller = userId("vendedor@utez.edu.mx");
            seedListing(seller, "A Taladro", "Herramientas", true, "ACTIVE");
            seedListing(seller, "B Sierra", "Herramientas", true, "ACTIVE");
            seedListing(seller, "C Pausado", "Herramientas", true, "PAUSED");
            seedListing(seller, "D Normal", "Hogar", false, "ACTIVE");
            final String token = login("vendedor@utez.edu.mx");

            final String body = mvc.perform(get("/listings/featured?limit=2")
                            .header("Authorization", "Bearer " + token))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final List<String> titles = JsonPath.read(body, "$[*].title");
            assertThat(titles).containsExactly("A Taladro", "B Sierra");
        }

        @Test
        void relacionadosUsaLaCategoriaYExcluyeLaPublicacionActual() throws Exception {
            sellerAndAdmin();
            final UUID owner = userId("vendedor@utez.edu.mx");
            final String current = seedListing(owner, "Taladro", "Herramientas", false, "ACTIVE");
            seedListing(owner, "Sierra", "Herramientas", false, "ACTIVE");
            seedListing(owner, "Silla", "Hogar", false, "ACTIVE");
            final String token = login("vendedor@utez.edu.mx");

            final String body = mvc.perform(get("/listings/" + current + "/related?limit=2")
                            .header("Authorization", "Bearer " + token))
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final List<String> titles = JsonPath.read(body, "$[*].title");
            final List<String> ids = JsonPath.read(body, "$[*].id");
            assertThat(titles).containsExactly("Sierra");
            assertThat(ids).doesNotContain(current);
        }
    }

    // ---------- HU-27 ----------

    @Nested
    class Moderacion {

        @Test
        void soloElAdminPuedeModerarYElVendedorRecibeElAviso() throws Exception {
            final String[] accounts = sellerAndAdmin().split("\\|");
            final String seller = accounts[0];
            final String admin = accounts[1];
            final String listing = seedListing(userId(seller), "Taladro", "Herramientas", false, "ACTIVE");
            final String sellerToken = login(seller);
            final String adminToken = login(admin);
            final String body = """
                    {"action":"PAUSE","reason":"Foto del artículo no cumple las normas"}""";

            patchJson("/admin/listings/" + listing + "/moderate", sellerToken, body)
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
            patchJson("/admin/listings/" + listing + "/moderate", adminToken, body)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("PAUSED"));

            assertThat(jdbc.queryForObject(
                    "select moderation_reason from listings where id = ?", String.class,
                    UUID.fromString(listing))).contains("Foto del artículo");

            final String notices = getJson("/notifications", sellerToken)
                    .andExpect(status().isOk())
                    .andReturn().getResponse().getContentAsString();
            final List<String> titles = JsonPath.read(notices, "$[*].title");
            final List<String> messages = JsonPath.read(notices, "$[*].message");
            assertThat(titles).contains("Tu publicación fue pausada");
            assertThat(messages).anySatisfy(m -> assertThat(m).contains("Foto del artículo"));
        }

        @Test
        void elAdminNotificaAUnUsuarioYElAvisoSePuedeMarcarComoLeido() throws Exception {
            final String[] accounts = sellerAndAdmin().split("\\|");
            final String seller = accounts[0];
            final String admin = accounts[1];
            final String other = registerAndVerify("otro@utez.edu.mx");
            final String sellerToken = login(seller);
            final String adminToken = login(admin);
            final String otherToken = login(other);

            authPost("/users/" + userId(seller) + "/notifications", sellerToken,
                    "{\"title\":\"Aviso\",\"message\":\"Revisa tu perfil\"}")
                    .andExpect(status().isForbidden());
            final String created = authPost("/users/" + userId(seller) + "/notifications", adminToken,
                    "{\"title\":\"Aviso\",\"message\":\"Revisa tu perfil\"}")
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.read").value(false))
                    .andReturn().getResponse().getContentAsString();
            final String id = JsonPath.read(created, "$.id");

            authPost("/notifications/" + id + "/read", otherToken, "")
                    .andExpect(status().isNotFound());
            authPost("/notifications/" + id + "/read", sellerToken, "")
                    .andExpect(status().isNoContent());
            getJson("/notifications", sellerToken)
                    .andExpect(jsonPath("$[0].read").value(true));
        }
    }

    // ---------- HU-06 a HU-09 ----------

    @Nested
    class Publicaciones {

        @Test
        void publicarComparteElArticuloYRespetaPermisosYEstados() throws Exception {
            final String seller = registerAndVerify("vendedor3@utez.edu.mx");
            registerAndVerify("comprador@utez.edu.mx");
            jdbc.update("update users set perm_seller = true where email = ?", seller);
            final String sellerToken = login(seller);
            final String buyerToken = login("comprador@utez.edu.mx");
            final String body = """
                    {"title":"Calculadora nueva","description":"Para cálculo e ingeniería",
                     "category":"calculator","condition":"good",
                     "prices":[{"period":"DAY","amount":35},{"period":"WEEK","amount":100}],
                     "imageUrls":["https://example.com/calculadora.jpg"]}""";

            final String created = authPost("/listings", sellerToken, body)
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.title").value("Calculadora nueva"))
                    .andExpect(jsonPath("$.category").value("Calculadora"))
                    .andExpect(jsonPath("$.condition").value("good"))
                    .andExpect(jsonPath("$.ownerName").value("Cuenta vendedor3@utez.edu.mx"))
                    .andExpect(jsonPath("$.minPrice").value(35))
                    .andExpect(jsonPath("$.prices.length()").value(2))
                    .andExpect(jsonPath("$.imageUrls[0]").value("https://example.com/calculadora.jpg"))
                    .andReturn().getResponse().getContentAsString();
            final String listing = JsonPath.read(created, "$.id");

            getJson("/listings?period=DAY", buyerToken)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].title").value("Calculadora nueva"));
            getJson("/listings/mine", sellerToken)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0].id").value(listing));

            patchJson("/listings/" + listing, buyerToken, body)
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("NOT_LISTING_OWNER"));

            patchJson("/listings/" + listing, sellerToken, """
                    {"title":"Calculadora Casio","description":"Edición actualizada",
                     "category":"calculator","condition":"asNew",
                     "prices":[{"period":"HOUR","amount":10}],"imageUrls":[]}""")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.title").value("Calculadora Casio"))
                    .andExpect(jsonPath("$.minPrice").value(10));

            patchJson("/listings/" + listing + "/status", sellerToken, "{\"status\":\"PAUSED\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("PAUSED"));
            getJson("/listings", buyerToken)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(0));
            getJson("/listings/mine", sellerToken)
                    .andExpect(jsonPath("$[0].status").value("PAUSED"));

            patchJson("/listings/" + listing + "/status", sellerToken, "{\"status\":\"ACTIVE\"}")
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("ACTIVE"));
            getJson("/listings", buyerToken)
                    .andExpect(jsonPath("$[0].title").value("Calculadora Casio"));

            mvc.perform(delete("/listings/" + listing)
                            .header("Authorization", "Bearer " + sellerToken))
                    .andExpect(status().isNoContent());
            getJson("/listings/" + listing, sellerToken)
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.code").value("LISTING_NOT_FOUND"));
            getJson("/listings", buyerToken)
                    .andExpect(jsonPath("$.length()").value(0));
        }
    }

    // ---------- HU-32 ----------

    @Nested
    class Favoritos {

        @Test
        void altaEsIdempotenteYLaBajaActualizaLaLista() throws Exception {
            final String[] accounts = sellerAndAdmin().split("\\|");
            final String seller = accounts[0];
            final String token = login(seller);
            final String listing = seedListing(userId(seller), "Taladro", "Herramientas", false, "ACTIVE");

            authPost("/favorites/" + listing, token, "")
                    .andExpect(status().isNoContent());
            authPost("/favorites/" + listing, token, "")
                    .andExpect(status().isNoContent());
            getJson("/favorites", token)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$[0]").value(listing));

            mvc.perform(delete("/favorites/" + listing).header("Authorization", "Bearer " + token))
                    .andExpect(status().isNoContent());
            getJson("/favorites", token)
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.length()").value(0));
        }
    }
}
