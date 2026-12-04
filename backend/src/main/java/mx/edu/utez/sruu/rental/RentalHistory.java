package mx.edu.utez.sruu.rental;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.UserService;

/** Registra cada transición de la renta para su historial (HU-23). */
@Component
public class RentalHistory {

    private final RentalEventRepository events;
    private final UserService users;
    private final Clock clock;

    public RentalHistory(RentalEventRepository events, UserService users, Clock clock) {
        this.events = events;
        this.users = users;
        this.clock = clock;
    }

    @Transactional
    public void record(Rental rental, UUID actorId, String note) {
        final String name = actorId == null ? "Sistema" : users.displayName(actorId);
        events.save(RentalEvent.of(
                rental.getId(), rental.getStatus(), actorId, name, note, clock.instant()));
    }

    @Transactional(readOnly = true)
    public List<RentalEvent> of(UUID rentalId) {
        return events.history(rentalId);
    }
}
