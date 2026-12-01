package mx.edu.utez.sruu.rental;

import java.time.Instant;
import java.util.UUID;

/** Boleto vigente del Rentador: el QR de entrega o, ya entregado, el de devolución. */
public record TicketResponse(
        UUID rentalId,
        QrSigner.Phase phase,
        String payload,
        Instant expiresAt,
        State state,
        String paymentReference) {

    public enum State { VALID, USED, EXPIRED }
}
