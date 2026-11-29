package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Vista mínima de rentas usada solo para saber si el chat puede existir. */
@Entity
@Table(name = "rentals")
public class ChatRental {

    @Id
    private UUID id;

    @Column(name = "listing_id")
    private UUID listingId;

    @Column(name = "renter_id")
    private UUID renterId;

    @Column(name = "owner_id")
    private UUID ownerId;

    @Column(length = 30)
    private String status;

    @Column(name = "created_at")
    private Instant createdAt;

    protected ChatRental() {}

    public UUID getId() { return id; }
    public UUID getListingId() { return listingId; }
    public UUID getRenterId() { return renterId; }
    public UUID getOwnerId() { return ownerId; }
    public String getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
}
