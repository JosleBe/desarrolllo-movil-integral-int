package mx.edu.utez.sruu.support;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import mx.edu.utez.sruu.TestcontainersConfiguration;

/**
 * Base de las pruebas de integración por módulo: API real (MockMvc), base de
 * datos PostgreSQL en Testcontainers y reloj controlable. Crea las cuatro
 * cuentas del flujo: Vendedor, Rentador, Recepción y Administrador.
 */
@SpringBootTest(properties = "sruu.payments.allow-simulated-failure=true")
@AutoConfigureMockMvc
@Import({TestcontainersConfiguration.class, TestBeans.class})
public abstract class ApiFlowTestBase {

    protected static final String PASSWORD = "password1";
    protected static final Instant NOW = Instant.parse("2026-11-03T16:00:00Z");

    @Autowired protected MockMvc mvc;
    @Autowired protected JdbcTemplate jdbc;
    @Autowired protected CapturingMailer mailer;
    @Autowired protected CapturingAccountMailer accountMailer;
    @Autowired protected MutableClock clock;

    /** Tokens de las cuentas del flujo. */
    protected String seller;
    protected String renter;
    protected String reception;
    protected String admin;

    @BeforeEach
    void resetDatabase() throws Exception {
        jdbc.execute("truncate users, verification_tokens, password_reset_tokens, active_sessions, "
                + "notifications, listings, listing_prices, listing_images, favorites, rentals, "
                + "rental_events, incidents, audit_log, chat_conversations, chat_messages, "
                + "chat_reports, revoked_tokens, reviews, review_replies, reports, "
                + "balance_movements cascade");
        jdbc.update("insert into categories (id, name, slug, description, active, created_at) "
                + "values (gen_random_uuid(), 'Calculadora', 'calculator', 'Calculadoras', true, "
                + "now()) on conflict do nothing");
        mailer.sent.clear();
        accountMailer.resetCodes.clear();
        accountMailer.passwordChanges.clear();
        clock.set(NOW);
        seller = account("vendedora@utez.edu.mx", false, true, false, false);
        renter = account("rentador@utez.edu.mx", true, false, false, false);
        reception = account("recepcion@utez.edu.mx", false, false, true, false);
        admin = account("admin@utez.edu.mx", false, false, false, true);
    }

    // ---------- cuentas ----------

    /** Registra, verifica y entra con una cuenta con los permisos indicados. */
    protected String account(
            String email, boolean renter, boolean seller, boolean reception, boolean admin)
            throws Exception {
        postJson("/auth/register", """
                {"fullName":"Cuenta %s","email":"%s","password":"%s"}"""
                .formatted(email.substring(0, email.indexOf('@')), email, PASSWORD))
                .andExpect(status().isCreated());
        postJson("/auth/verify", "{\"email\":\"%s\",\"code\":\"%s\"}"
                .formatted(email, mailer.lastTo(email).code())).andExpect(status().isOk());
        jdbc.update("update users set perm_renter = ?, perm_seller = ?, perm_reception = ?, "
                + "perm_admin = ? where email = ?", renter, seller, reception, admin, email);
        return login(email);
    }

    protected String login(String email) throws Exception {
        return JsonPath.read(body(postJson("/auth/login",
                "{\"email\":\"%s\",\"password\":\"%s\"}".formatted(email, PASSWORD))
                .andExpect(status().isOk())), "$.accessToken");
    }

    protected UUID userId(String email) {
        return UUID.fromString(jdbc.queryForObject(
                "select id::text from users where email = ?", String.class, email));
    }

    // ---------- dominio ----------

    /** Publica un artículo con precio por día y semana; devuelve su id. */
    protected String publish(String token, String title, String dayPrice, String lateFee)
            throws Exception {
        return JsonPath.read(body(authPost("/listings", token, """
                {"title":"%s","description":"Artículo en buen estado",
                 "category":"calculator","condition":"good",
                 "prices":[{"period":"DAY","amount":%s},{"period":"WEEK","amount":200}],
                 "imageUrls":["https://cdn.utez.edu.mx/sruu/%s.jpg"],
                 "lateFee":%s}""".formatted(title, dayPrice, UUID.randomUUID(), lateFee))
                .andExpect(status().isCreated())), "$.id");
    }

    /** Solicita la renta de {@code days} días empezando en {@code startInDays}. */
    protected ResultActions requestRental(
            String token, String listingId, int startInDays, int days) throws Exception {
        final Instant start = NOW.plusSeconds(startInDays * 86_400L);
        final Instant end = start.plusSeconds(days * 86_400L);
        return authPost("/rentals", token, """
                {"listingId":"%s","period":"DAY","startAt":"%s","endAt":"%s"}"""
                .formatted(listingId, start, end));
    }

    protected String requestedRental(String listingId, int startInDays, int days)
            throws Exception {
        return JsonPath.read(body(requestRental(renter, listingId, startInDays, days)
                .andExpect(status().isCreated())), "$.id");
    }

    /** Solicitud aprobada y pagada: CONFIRMADA con boleto. Devuelve el id. */
    protected String confirmedRental(String listingId, int startInDays, int days)
            throws Exception {
        final String rental = requestedRental(listingId, startInDays, days);
        authPost("/rentals/" + rental + "/approve", seller, "").andExpect(status().isOk());
        authPost("/rentals/" + rental + "/pay", renter, "{\"useBalance\":false}")
                .andExpect(status().isOk());
        return rental;
    }

    protected String ticketPayload(String rentalId) throws Exception {
        return JsonPath.read(body(authGet("/rentals/" + rentalId + "/ticket", renter)
                .andExpect(status().isOk())), "$.payload");
    }

    /** Lleva la renta hasta EN RENTA pasando por Recepción. */
    protected String onRentRental(String listingId, int startInDays, int days) throws Exception {
        final String rental = confirmedRental(listingId, startInDays, days);
        authPost("/reception/rentals/" + rental + "/receive", reception,
                "{\"condition\":\"Completo\"}").andExpect(status().isOk());
        authPost("/reception/rentals/" + rental + "/deliver", reception,
                "{\"payload\":\"%s\"}".formatted(ticketPayload(rental)))
                .andExpect(status().isOk());
        return rental;
    }

    protected List<String> notificationTypes(String token) throws Exception {
        return JsonPath.read(body(authGet("/notifications", token)), "$[*].type");
    }

    protected List<String> auditActions() throws Exception {
        return JsonPath.read(body(authGet("/admin/audit", admin)), "$[*].action");
    }

    // ---------- HTTP ----------

    protected ResultActions postJson(String path, String json) throws Exception {
        return mvc.perform(post(path).contentType(MediaType.APPLICATION_JSON).content(json));
    }

    protected ResultActions authPost(String path, String token, String json) throws Exception {
        return mvc.perform(post(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    protected ResultActions authPatch(String path, String token, String json) throws Exception {
        return mvc.perform(patch(path).header("Authorization", "Bearer " + token)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    protected ResultActions authGet(String path, String token) throws Exception {
        return mvc.perform(get(path).header("Authorization", "Bearer " + token));
    }

    protected ResultActions authDelete(String path, String token) throws Exception {
        return mvc.perform(delete(path).header("Authorization", "Bearer " + token));
    }

    protected static String body(ResultActions result) throws Exception {
        return result.andReturn().getResponse().getContentAsString();
    }
}
