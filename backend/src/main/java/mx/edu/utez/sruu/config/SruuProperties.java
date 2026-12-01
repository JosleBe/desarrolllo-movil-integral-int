package mx.edu.utez.sruu.config;

import java.time.Duration;
import java.util.List;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "sruu")
public record SruuProperties(
        Jwt jwt,
        Verification verification,
        String mailFrom,
        Cors cors,
        boolean seedDemo,
        PasswordReset passwordReset,
        Storage storage) {

    public record Jwt(String secret, Duration ttl) {}

    public record Verification(Duration ttl, Duration resendCooldown, int maxAttempts) {}

    public record PasswordReset(Duration ttl) {}

    public record Cors(List<String> allowedOriginPatterns) {}

    /**
     * HU-09 / RNF-06: dónde se guardan las imágenes. {@code local} usa disco y las
     * sirve en {@code /media/**}; {@code s3} usa un almacenamiento compatible con
     * S3 (MinIO en desarrollo, un bucket en la nube en producción).
     */
    public record Storage(String type, String localDir, S3 s3) {

        public record S3(
                String endpoint, String region, String bucket, String accessKey,
                String secretKey, String publicUrl) {}
    }
}
