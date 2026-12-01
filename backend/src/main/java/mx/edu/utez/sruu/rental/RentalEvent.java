package mx.edu.utez.sruu.rental;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Cambio de estado de una renta: quién, cuándo y con qué nota (HU-14, HU-20, HU-23). */
@Entity
@Table(name = "rental_events")
public class RentalEvent {

    @Id
    private UUID id;

    /** Orden de inserción: desempata eventos registrados en el mismo instante. */
    @Column(insertable = false, updatable = false)
    private Long seq;

    @Column(name = "rental_id", nullable = false)
    private UUID rentalId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private Rental.Status status;

    @Column(name = "actor_id")
    private UUID actorId;

    @Column(name = "actor_name", nullable = false, length = 120)
    private String actorName;

    @Column(length = 500)
    private String note;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected RentalEvent() {}

    static RentalEvent of(
            UUID rentalId, Rental.Status status, UUID actorId, String actorName, String note,
            Instant at) {
        final RentalEvent event = new RentalEvent();
        event.id = UUID.randomUUID();
        event.rentalId = rentalId;
        event.status = status;
        event.actorId = actorId;
        event.actorName = actorName;
        event.note = note;
        event.createdAt = at;
        return event;
    }

    public UUID getId() { return id; }
    public UUID getRentalId() { return rentalId; }
    public Rental.Status getStatus() { return status; }
    public UUID getActorId() { return actorId; }
    public String getActorName() { return actorName; }
    public String getNote() { return note; }
    public Instant getCreatedAt() { return createdAt; }
}
