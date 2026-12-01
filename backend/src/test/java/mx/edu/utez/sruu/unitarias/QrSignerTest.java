package mx.edu.utez.sruu.unitarias;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Duration;
import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import mx.edu.utez.sruu.config.SruuProperties;
import mx.edu.utez.sruu.rental.QrSigner;

/** HU-15 / HU-17 / RNF-05: firma digital y formato del QR del boleto. */
class QrSignerTest {

    private static QrSigner signer(String secret) {
        return new QrSigner(new SruuProperties(
                new SruuProperties.Jwt(secret, Duration.ofHours(8)),
                null, null, null, false, null, null));
    }

    private final QrSigner signer = signer("clave-de-pruebas-con-al-menos-32-bytes!!");

    @Test
    void elPayloadSeFirmaYSeVerifica() {
        final UUID token = UUID.randomUUID();
        final String payload = signer.payload(token, QrSigner.Phase.PICKUP,
                signer.sign(token, QrSigner.Phase.PICKUP));

        final QrSigner.Parsed parsed = signer.parse(payload);

        assertThat(payload).startsWith("SRUU|" + token + "|PICKUP|");
        assertThat(parsed.token()).isEqualTo(token);
        assertThat(parsed.phase()).isEqualTo(QrSigner.Phase.PICKUP);
        assertThat(signer.verify(parsed)).isTrue();
    }

    @Test
    void laFirmaDependeDeLaFaseYDelToken() {
        final UUID token = UUID.randomUUID();
        assertThat(signer.sign(token, QrSigner.Phase.PICKUP))
                .isNotEqualTo(signer.sign(token, QrSigner.Phase.RETURN))
                .isNotEqualTo(signer.sign(UUID.randomUUID(), QrSigner.Phase.PICKUP))
                .hasSize(64);
    }

    @Test
    void cambiarLaFaseInvalidaLaFirma() {
        final UUID token = UUID.randomUUID();
        final String pickupSignature = signer.sign(token, QrSigner.Phase.PICKUP);
        final QrSigner.Parsed forged = new QrSigner.Parsed(
                token, QrSigner.Phase.RETURN, pickupSignature);
        assertThat(signer.verify(forged)).isFalse();
    }

    @Test
    void sinLaClaveDelServidorNoSePuedeFabricar() {
        final UUID token = UUID.randomUUID();
        final QrSigner other = signer("otra-clave-diferente-con-32-bytes-o-mas!!");
        final QrSigner.Parsed forged = new QrSigner.Parsed(
                token, QrSigner.Phase.PICKUP, other.sign(token, QrSigner.Phase.PICKUP));
        assertThat(signer.verify(forged)).isFalse();
    }

    @ParameterizedTest
    @ValueSource(strings = {
        "", "hola", "SRUU|x|PICKUP|abc", "OTRO|3f1c1a52-1d7e-4b5f-9a50-6b1e1f0c2b3a|PICKUP|a",
        "SRUU|3f1c1a52-1d7e-4b5f-9a50-6b1e1f0c2b3a|ENTREGA|a",
        "SRUU|3f1c1a52-1d7e-4b5f-9a50-6b1e1f0c2b3a|PICKUP"})
    void rechazaFormatosInvalidos(String raw) {
        assertThat(signer.parse(raw)).isNull();
    }
}
