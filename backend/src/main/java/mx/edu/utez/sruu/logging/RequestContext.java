package mx.edu.utez.sruu.logging;

import java.util.Optional;
import java.util.UUID;

import org.slf4j.MDC;

/**
 * Datos de la petición en curso guardados en el MDC de SLF4J: aparecen en
 * cada línea de log y se copian a la bitácora y a la conexión de la base.
 */
public final class RequestContext {

    public static final String REQUEST_ID = "requestId";
    public static final String USER_ID = "userId";
    public static final String CLIENT_IP = "clientIp";
    public static final String USER_AGENT = "userAgent";

    /** Cabecera con la que el cliente (o un proxy) puede enviar su propio id. */
    public static final String REQUEST_ID_HEADER = "X-Request-Id";

    private RequestContext() {}

    public static Optional<String> requestId() {
        return Optional.ofNullable(MDC.get(REQUEST_ID));
    }

    public static Optional<UUID> userId() {
        final String value = MDC.get(USER_ID);
        if (value == null) {
            return Optional.empty();
        }
        try {
            return Optional.of(UUID.fromString(value));
        } catch (IllegalArgumentException e) {
            return Optional.empty();
        }
    }

    public static Optional<String> clientIp() {
        return Optional.ofNullable(MDC.get(CLIENT_IP));
    }

    public static Optional<String> userAgent() {
        return Optional.ofNullable(MDC.get(USER_AGENT));
    }

    /** Correo enmascarado para logs: {@code l***@utez.edu.mx}. */
    public static String maskEmail(String email) {
        if (email == null) {
            return "-";
        }
        final int at = email.indexOf('@');
        if (at <= 0) {
            return "***";
        }
        return email.charAt(0) + "***" + email.substring(at);
    }
}
