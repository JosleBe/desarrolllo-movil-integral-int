package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import mx.edu.utez.sruu.user.User;

/** Publicación mínima del catálogo para moderación, favoritos y sugerencias. */
@Entity
@Table(name = "listings")
public class Listing {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "owner_id")
    private User owner;

    @Column(name = "owner_name", nullable = false, length = 120)
    private String ownerName;

    @Column(nullable = false, length = 120)
    private String title;

    @Column(nullable = false, length = 1000)
    private String description;

    @Column(nullable = false, length = 30)
    private String category;

    @Column(name = "category_id")
    private UUID categoryId;

    @Column(name = "min_price", nullable = false)
    private BigDecimal minPrice;

    @Column(nullable = false)
    private boolean available;

    @Column(name = "item_condition", nullable = false, length = 20)
    private String itemCondition;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ListingStatus status;

    @Column(nullable = false)
    private boolean featured;

    @Column(name = "moderation_reason", length = 500)
    private String moderationReason;

    @Column(name = "late_fee", nullable = false)
    private BigDecimal lateFee;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Listing() {}

    public static Listing issue(
            User owner,
            String title,
            String description,
            String category,
            String itemCondition,
            boolean featured,
            Instant now) {
        final Listing listing = new Listing();
        listing.id = UUID.randomUUID();
        listing.owner = owner;
        listing.ownerName = owner == null ? "SRUU" : owner.getFullName();
        listing.title = title;
        listing.description = description;
        listing.category = category;
        listing.minPrice = BigDecimal.ZERO;
        listing.available = true;
        listing.itemCondition = itemCondition;
        listing.status = ListingStatus.ACTIVE;
        listing.featured = featured;
        listing.lateFee = BigDecimal.ZERO;
        listing.createdAt = now;
        return listing;
    }

    public UUID getId() {
        return id;
    }

    public UUID getOwnerId() {
        return owner == null ? null : owner.getId();
    }

    public String getOwnerName() {
        return ownerName;
    }

    public String getTitle() {
        return title;
    }

    public String getDescription() {
        return description;
    }

    public String getCategory() {
        return category;
    }

    public UUID getCategoryId() {
        return categoryId;
    }

    public BigDecimal getMinPrice() {
        return minPrice;
    }

    public boolean isAvailable() {
        return available;
    }

    public String getItemCondition() {
        return itemCondition;
    }

    public ListingStatus getStatus() {
        return status;
    }

    public boolean isFeatured() {
        return featured;
    }

    public String getModerationReason() {
        return moderationReason;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public BigDecimal getLateFee() {
        return lateFee == null ? BigDecimal.ZERO : lateFee;
    }

    public void setLateFee(BigDecimal lateFee) {
        this.lateFee = lateFee == null ? BigDecimal.ZERO : lateFee;
    }

    public void pause(String reason) {
        this.status = ListingStatus.PAUSED;
        this.moderationReason = reason;
    }

    public void remove(String reason) {
        this.status = ListingStatus.REMOVED;
        this.moderationReason = reason;
    }
}
