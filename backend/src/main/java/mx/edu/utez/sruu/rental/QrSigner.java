package mx.edu.utez.sruu.rental;

import java.nio.charset.StandardCharsets;
import java.security.InvalidKeyException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import java.util.UUID;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

import org.springframework.stereotype.Component;

import mx.edu.utez.sruu.config.SruuProperties;

/**
 * Firma digital del boleto (HU-15, RNF-05): HMAC-SHA256 del token y la fase
 * con la clave del servidor. El payload del QR es
 * {@code SRUU|<token>|<PICKUP|RETURN>|<firma>}; sin la clave no se puede
 * fabricar ni alterar un boleto válido.
 */
@Component
public class QrSigner {

    public enum Phase { PICKUP, RETURN }

    /** Payload descompuesto; {@code null} si el formato no es válido. */
    public record Parsed(UUID token, Phase phase, String signature) {}

    private static final String PREFIX = "SRUU";

    private final byte[] key;

    public QrSigner(SruuProperties props) {
        this.key = ("qr:" + props.jwt().secret()).getBytes(StandardCharsets.UTF_8);
    }

    public String sign(UUID token, Phase phase) {
        try {
            final Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key, "HmacSHA256"));
            final byte[] digest = mac.doFinal(
                    (token + "|" + phase.name()).getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException | InvalidKeyException e) {
            throw new IllegalStateException("No se pudo firmar el QR", e);
        }
    }

    public String payload(UUID token, Phase phase, String signature) {
        return String.join("|", PREFIX, token.toString(), phase.name(), signature);
    }

    /** Comparación en tiempo constante para no filtrar la firma. */
    public boolean verify(Parsed parsed) {
        final byte[] expected = sign(parsed.token(), parsed.phase())
                .getBytes(StandardCharsets.UTF_8);
        return MessageDigest.isEqual(expected,
                parsed.signature().getBytes(StandardCharsets.UTF_8));
    }

    public Parsed parse(String raw) {
        if (raw == null) {
            return null;
        }
        final String[] parts = raw.trim().split("\\|");
        if (parts.length != 4 || !PREFIX.equals(parts[0])) {
            return null;
        }
        try {
            return new Parsed(UUID.fromString(parts[1]), Phase.valueOf(parts[2]), parts[3]);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }
}
