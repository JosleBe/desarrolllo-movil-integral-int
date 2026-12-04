package mx.edu.utez.sruu.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Set;

import org.junit.jupiter.api.Test;

import mx.edu.utez.sruu.rental.PaymentsProperties;

class AmbienteGuardTest {

    private static final String SECRETO_DEV = "dev-only-secret-change-me-dev-only-secret-change-me";
    private static final String SECRETO_REAL = "q8Yv1mZr3kT6wN0pLs5xB2cF9hJ4dG7aE1uR6tY3iO8=";

    private static SruuProperties sruu(String secreto, boolean seedDemo) {
        return new SruuProperties(new SruuProperties.Jwt(secreto, null), null, null, null,
                seedDemo, null, null);
    }

    private static PaymentsProperties pagos(String provider, boolean simularFallo) {
        return new PaymentsProperties(provider, simularFallo, null);
    }

    @Test
    void sinPerfilNoValidaNada() {
        assertThat(AmbienteGuard.validar(Set.of(), sruu(SECRETO_DEV, true), pagos("simulated", true)))
                .isEmpty();
    }

    @Test
    void devAceptaLosValoresDeDesarrollo() {
        assertThat(AmbienteGuard.validar(Set.of("dev"), sruu(SECRETO_DEV, true), pagos("simulated", true)))
                .isEmpty();
    }

    @Test
    void prodCorrectoArranca() {
        assertThat(AmbienteGuard.validar(Set.of("prod"), sruu(SECRETO_REAL, false), pagos("stripe", false)))
                .isEmpty();
    }

    @Test
    void prodRechazaCuentasDemoPagoSimuladoYClaveDeDesarrollo() {
        final List<String> problemas = AmbienteGuard.validar(
                Set.of("prod"), sruu(SECRETO_DEV, true), pagos("simulated", true));

        assertThat(problemas).hasSize(4);
        assertThat(String.join("\n", problemas))
                .contains("SRUU_JWT_SECRET", "cuentas demo", "Stripe", "rechazo simulado");
    }

    @Test
    void prodRechazaClaveCorta() {
        assertThat(AmbienteGuard.validar(Set.of("prod"), sruu("corta", false), pagos("stripe", false)))
                .singleElement().asString().contains("32 bytes");
    }

    @Test
    void qaPermiteCuentasDemoYPagoSimuladoPeroNoLaClaveDeDesarrollo() {
        assertThat(AmbienteGuard.validar(Set.of("qa"), sruu(SECRETO_REAL, true), pagos("simulated", true)))
                .isEmpty();
        assertThat(AmbienteGuard.validar(Set.of("qa"), sruu(SECRETO_DEV, true), pagos("stripe", false)))
                .singleElement().asString().contains("SRUU_JWT_SECRET");
    }

    @Test
    void rechazaDosAmbientesALaVez() {
        assertThat(AmbienteGuard.validar(Set.of("dev", "prod"), sruu(SECRETO_REAL, false), pagos("stripe", false)))
                .singleElement().asString().contains("solo puede haber un ambiente");
    }

    @Test
    void ignoraPerfilesQueNoSonAmbientes() {
        assertThat(AmbienteGuard.validar(Set.of("prod", "debug"), sruu(SECRETO_REAL, false), pagos("stripe", false)))
                .isEmpty();
    }
}
