package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import mx.edu.utez.sruu.listing.Listing;

/** Conversación Vendedor-Rentador ligada a una renta (HU-42). */
@Entity
@Table(name = "chat_conversations")
public class ChatConversation {

    public enum Status { OPEN, CLOSED }

    @Id
    private UUID id;

    @Column(name = "listing_id", nullable = false)
    private UUID listingId;

    @Column(name = "listing_title", nullable = false, length = 120)
    private String listingTitle;

    @Column(name = "seller_id", nullable = false)
    private UUID sellerId;

    @Column(name = "seller_name", nullable = false, length = 120)
    private String sellerName;

    @Column(name = "renter_id", nullable = false)
    private UUID renterId;

    @Column(name = "renter_name", nullable = false, length = 120)
    private String renterName;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private Status status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "closed_at")
    private Instant closedAt;

    protected ChatConversation() {}

    public static ChatConversation open(
            Listing listing, UUID renterId, String renterName, Instant now) {
        final ChatConversation conversation = new ChatConversation();
        conversation.id = UUID.randomUUID();
        conversation.listingId = listing.getId();
        conversation.listingTitle = listing.getTitle();
        conversation.sellerId = listing.getOwnerId();
        conversation.sellerName = listing.getOwnerName();
        conversation.renterId = renterId;
        conversation.renterName = renterName;
        conversation.status = Status.OPEN;
        conversation.createdAt = now;
        return conversation;
    }

    public boolean hasParticipant(UUID userId) {
        return userId.equals(renterId) || userId.equals(sellerId);
    }

    public UUID otherParticipant(UUID userId) {
        return userId.equals(renterId) ? sellerId : renterId;
    }

    public String otherParticipantName(UUID userId) {
        return userId.equals(renterId) ? sellerName : renterName;
    }

    public void close(Instant now) {
        this.status = Status.CLOSED;
        this.closedAt = now;
    }

    public UUID getId() { return id; }
    public UUID getListingId() { return listingId; }
    public String getListingTitle() { return listingTitle; }
    public UUID getSellerId() { return sellerId; }
    public String getSellerName() { return sellerName; }
    public UUID getRenterId() { return renterId; }
    public String getRenterName() { return renterName; }
    public Status getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getClosedAt() { return closedAt; }
}
