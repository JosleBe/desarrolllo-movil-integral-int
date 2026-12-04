package mx.edu.utez.sruu.unitarias;

import static org.assertj.core.api.Assertions.assertThat;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

import org.junit.jupiter.api.Test;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.containers.wait.strategy.Wait;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import mx.edu.utez.sruu.config.SruuProperties;
import mx.edu.utez.sruu.media.S3ImageStorage;

/**
 * HU-09 / RNF-06: el almacenamiento compatible con S3 guarda y publica la
 * imagen. Se prueba contra RustFS, el mismo servicio del docker-compose
 * (las imágenes oficiales de MinIO dejaron de publicarse).
 */
@Testcontainers
class S3ImageStorageTest {

    @Container
    static final GenericContainer<?> MINIO =
            new GenericContainer<>("rustfs/rustfs@sha256:69bd3c4d8d79b74723bfd68c9fbd9085155d4d4b44a5a136d87502f3075cc68c")
                    .withEnv("RUSTFS_ACCESS_KEY", "sruu")
                    .withEnv("RUSTFS_SECRET_KEY", "sruu-secret")
                    .withExposedPorts(9000)
                    .waitingFor(Wait.forListeningPort()
                            .withStartupTimeout(Duration.ofMinutes(2)));

    @Test
    void guardaLaImagenYLaSirvePublicamente() throws Exception {
        final String endpoint = "http://" + MINIO.getHost() + ":" + MINIO.getMappedPort(9000);
        final S3ImageStorage storage = new S3ImageStorage(new SruuProperties.Storage.S3(
                endpoint, "us-east-1", "sruu-images", "sruu", "sruu-secret", endpoint));
        final byte[] bytes = "jpeg-de-prueba".getBytes(StandardCharsets.UTF_8);

        final String url = storage.store("foto.jpg", bytes, "image/jpeg");

        assertThat(url).isEqualTo(endpoint + "/sruu-images/foto.jpg");
        final HttpResponse<byte[]> response = HttpClient.newHttpClient().send(
                HttpRequest.newBuilder(URI.create(url)).build(),
                HttpResponse.BodyHandlers.ofByteArray());
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).isEqualTo(bytes);
    }
}
