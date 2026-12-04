package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.time.Clock;
import java.util.Locale;
import java.util.UUID;

import org.springframework.stereotype.Component;

/**
 * Pasarela simulada para desarrollo, demostraciones y pruebas: acepta todo
 * cobro salvo que se pida simular un rechazo, y emite una referencia única.
 * Una pasarela real se registra como bean {@code @Primary}.
 */
@Component
class SimulatedPaymentGateway implements PaymentGateway {

    private final Clock clock;

    SimulatedPaymentGateway(Clock clock) {
        this.clock = clock;
    }

    @Override
    public Charge charge(
            UUID rentalId, BigDecimal amount, String description, boolean simulateFailure) {
        if (simulateFailure) {
            throw new Declined("La pasarela rechazó el cargo.");
        }
        return new Charge("PAY-" + clock.instant().toEpochMilli() + "-"
                + rentalId.toString().substring(0, 8).toUpperCase(Locale.ROOT));
    }
}
