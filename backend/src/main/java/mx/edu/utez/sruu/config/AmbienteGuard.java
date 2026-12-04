package mx.edu.utez.sruu.config;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.TreeSet;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

import mx.edu.utez.sruu.rental.PaymentsProperties;

/**
 * Valida al arrancar que la configuración corresponde al ambiente (perfil) activo.
 * Cada rama permanente tiene su perfil: {@code develop} → {@code dev},
 * {@code test} → {@code qa} y {@code main} → {@code prod} (ver docs/ambientes.md).
 *
 * <p>Los perfiles fijan los valores, pero una variable de entorno puede pisarlos
 * (por ejemplo {@code SRUU_SEED_DEMO=true}). Este guardián impide que producción
 * arranque con cuentas demo, cobros simulados o la clave JWT de desarrollo, y que
 * QA use la clave de desarrollo. Sin perfil (pruebas automáticas) no valida nada.
 */
@Component
class AmbienteGuard {

    static final Set<String> AMBIENTES = Set.of("dev", "qa", "prod");

    /** Marca de la clave por defecto de application.yml; solo vale en dev. */
    static final String MARCA_SECRETO_DEV = "dev-only";

    private static final Logger log = LoggerFactory.getLogger(AmbienteGuard.class);

    AmbienteGuard(Environment env, SruuProperties sruu, PaymentsProperties payments) {
        final Set<String> activos = Set.of(env.getActiveProfiles());
        final List<String> problemas = validar(activos, sruu, payments);
        if (!problemas.isEmpty()) {
            throw new IllegalStateException("Configuración inválida para el perfil "
                    + activos + ":\n - " + String.join("\n - ", problemas));
        }
        final Set<String> ambiente = new TreeSet<>(activos);
        ambiente.retainAll(AMBIENTES);
        log.info("Ambiente: {}", ambiente.isEmpty() ? "sin perfil (pruebas)" : ambiente);
    }

    static List<String> validar(Set<String> activos, SruuProperties sruu, PaymentsProperties payments) {
        final List<String> problemas = new ArrayList<>();
        final List<String> ambientes = activos.stream().filter(AMBIENTES::contains).sorted().toList();

        if (ambientes.size() > 1) {
            problemas.add("solo puede haber un ambiente activo y hay " + ambientes
                    + " (SPRING_PROFILES_ACTIVE)");
            return problemas;
        }
        if (ambientes.isEmpty() || ambientes.contains("dev")) {
            return problemas;
        }

        final String secreto = sruu.jwt() == null ? null : sruu.jwt().secret();
        if (secreto == null || secreto.contains(MARCA_SECRETO_DEV)) {
            problemas.add("SRUU_JWT_SECRET no está definido (se está usando la clave de desarrollo)");
        } else if (secreto.getBytes(StandardCharsets.UTF_8).length < 32) {
            problemas.add("SRUU_JWT_SECRET debe tener al menos 32 bytes");
        }

        if (ambientes.contains("prod")) {
            if (sruu.seedDemo()) {
                problemas.add("las cuentas demo (sruu.seed-demo / SRUU_SEED_DEMO) no se permiten en producción");
            }
            if (!payments.stripeEnabled()) {
                problemas.add("producción cobra con Stripe; sruu.payments.provider es '"
                        + payments.provider() + "'");
            }
            if (payments.allowSimulatedFailure()) {
                problemas.add("el rechazo simulado de pagos (SRUU_ALLOW_SIMULATED_FAILURE) no se permite en producción");
            }
        }
        return problemas;
    }
}
