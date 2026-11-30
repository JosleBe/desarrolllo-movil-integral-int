package mx.edu.utez.sruu.review;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "reviews")
public class Review {

    @Id
    private UUID id;

    @Column(name = "rental_id", nullable = false, unique = true)
    private UUID rentalId;

    @Column(name = "reviewer_id", nullable = false)
    private UUID reviewerId;

    @Column(name = "seller_id", nullable = false)
    private UUID sellerId;

    @Column(name = "listing_id")
    private UUID listingId;

    @Column(nullable = false)
    private int rating;

    @Column(columnDefinition = "text")
    private String comment;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Review() {}

    public static Review issue(
            UUID rentalId,
            UUID reviewerId,
            UUID sellerId,
            UUID listingId,
            int rating,
            String comment,
            Instant now) {
        final Review review = new Review();
        review.id = UUID.randomUUID();
        review.rentalId = rentalId;
        review.reviewerId = reviewerId;
        review.sellerId = sellerId;
        review.listingId = listingId;
        review.rating = rating;
        review.comment = comment;
        review.createdAt = now;
        return review;
    }

    public UUID getId() {
        return id;
    }

    public UUID getRentalId() {
        return rentalId;
    }

    public UUID getReviewerId() {
        return reviewerId;
    }

    public UUID getSellerId() {
        return sellerId;
    }

    public UUID getListingId() {
        return listingId;
    }

    public int getRating() {
        return rating;
    }

    public String getComment() {
        return comment;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
