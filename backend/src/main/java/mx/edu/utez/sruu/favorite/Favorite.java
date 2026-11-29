package mx.edu.utez.sruu.favorite;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import jakarta.persistence.UniqueConstraint;

import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.user.User;

/** Favorito sincronizado por usuario (HU-32). */
@Entity
@Table(name = "favorites", uniqueConstraints =
        @UniqueConstraint(name = "ux_favorites_user_listing", columnNames = {"user_id", "listing_id"}))
public class Favorite {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id")
    private User user;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "listing_id")
    private Listing listing;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Favorite() {}

    public static Favorite of(User user, Listing listing, Instant now) {
        final Favorite favorite = new Favorite();
        favorite.id = UUID.randomUUID();
        favorite.user = user;
        favorite.listing = listing;
        favorite.createdAt = now;
        return favorite;
    }

    public UUID getUserId() {
        return user.getId();
    }

    public UUID getListingId() {
        return listing.getId();
    }
}
