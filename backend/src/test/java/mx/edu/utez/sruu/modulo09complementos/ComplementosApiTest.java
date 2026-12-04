package mx.edu.utez.sruu.modulo09complementos;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.UUID;

import javax.imageio.ImageIO;

import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockMultipartFile;

import mx.edu.utez.sruu.support.ApiFlowTestBase;

/**
 * Lo que la app necesita para operar contra el servidor: subida de imágenes
 * (HU-09), reseñas por publicación y renta (HU-43), reportes con etiqueta
 * (HU-46), listado de rentas para Administración y Recepción (HU-47) e
 * incidencias con el título de la renta (HU-23).
 */
class ComplementosApiTest extends ApiFlowTestBase {

    private static byte[] png(int width, int height) throws Exception {
        final BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_ARGB);
        final ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "png", out);
        return out.toByteArray();
    }

    @Nested
    class HU09SubidaDeImagenes {

        @Test
        void laFotoSeOptimizaSeGuardaYSeSirvePublicamente() throws Exception {
            final MockMultipartFile file = new MockMultipartFile(
                    "file", "foto.png", "image/png", png(3200, 1600));

            final String response = body(mvc.perform(multipart("/uploads/images").file(file)
                            .header("Authorization", "Bearer " + seller))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.width").value(1600))
                    .andExpect(jsonPath("$.height").value(800)));
            final String key = JsonPath.read(response, "$.key");
            final String url = JsonPath.read(response, "$.url");
            assertThat(url).endsWith("/media/" + key);

            final byte[] stored = mvc.perform(get("/media/" + key))
                    .andExpect(status().isOk())
                    .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers
                            .content().contentType("image/jpeg"))
                    .andReturn().getResponse().getContentAsByteArray();
            final BufferedImage decoded = ImageIO.read(new ByteArrayInputStream(stored));
            assertThat(decoded.getWidth()).isEqualTo(1600);
        }

        @Test
        void soloElVendedorSubeYSoloImagenesValidas() throws Exception {
            final MockMultipartFile image = new MockMultipartFile(
                    "file", "foto.png", "image/png", png(10, 10));
            mvc.perform(multipart("/uploads/images").file(image)
                            .header("Authorization", "Bearer " + renter))
                    .andExpect(status().isForbidden());

            final MockMultipartFile text = new MockMultipartFile(
                    "file", "nota.png", "image/png", "no soy imagen".getBytes());
            mvc.perform(multipart("/uploads/images").file(text)
                            .header("Authorization", "Bearer " + seller))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("INVALID_IMAGE"));
            mvc.perform(get("/media/../../etc/passwd")).andExpect(status().is4xxClientError());
            mvc.perform(get("/media/" + UUID.randomUUID() + ".jpg"))
                    .andExpect(status().isNotFound());
        }
    }

    @Nested
    class ResenasReportesYConsultas {

        @Test
        void reseñasPorPublicacionYPorRentaConDatosCompletos() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = onRentRental(listing, 1, 1);
            authPost("/reception/rentals/" + rental + "/return", reception,
                    "{\"condition\":\"ok\",\"returnedAt\":\"2026-11-05T10:00:00Z\"}")
                    .andExpect(status().isOk());
            authGet("/rentals/" + rental + "/review", renter).andExpect(status().isNotFound());
            authPost("/reviews", renter,
                    "{\"rentalId\":\"%s\",\"rating\":4,\"comment\":\"Bien\"}".formatted(rental))
                    .andExpect(status().isOk());

            authGet("/listings/" + listing + "/reviews", renter)
                    .andExpect(jsonPath("$.length()").value(1))
                    .andExpect(jsonPath("$[0].listingTitle").value("Calculadora"))
                    .andExpect(jsonPath("$[0].sellerName").value("Cuenta vendedora"))
                    .andExpect(jsonPath("$[0].reviewerId").value(
                            userId("rentador@utez.edu.mx").toString()));
            authGet("/rentals/" + rental + "/review", seller)
                    .andExpect(jsonPath("$.rating").value(4));
        }

        @Test
        void elReporteGuardaUnaEtiquetaLegible() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            authPost("/reports", renter, """
                    {"type":"PUBLICATION","targetId":"%s","targetLabel":"Calculadora",
                     "reason":"Fotos falsas"}""".formatted(listing))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.targetLabel").value("Calculadora"));
            authGet("/admin/reports", admin)
                    .andExpect(jsonPath("$[0].reporterName").value("Cuenta rentador"))
                    .andExpect(jsonPath("$[0].targetLabel").value("Calculadora"));
        }

        @Test
        void administracionYRecepcionVenTodasLasRentas() throws Exception {
            final String listing = publish(seller, "Calculadora", "30", "0");
            final String rental = confirmedRental(listing, 1, 1);
            requestedRental(listing, 5, 1);

            authGet("/admin/rentals", admin).andExpect(jsonPath("$.length()").value(2));
            authGet("/admin/rentals", reception).andExpect(jsonPath("$.length()").value(2));
            authGet("/admin/rentals", renter).andExpect(status().isForbidden());

            authPost("/rentals/" + rental + "/incidents", renter,
                    "{\"type\":\"DELAY\",\"description\":\"No llegó\"}")
                    .andExpect(jsonPath("$.rentalTitle").value("Calculadora"));
            authGet("/admin/incidents", admin)
                    .andExpect(jsonPath("$[0].rentalTitle").value("Calculadora"));
        }
    }
}
