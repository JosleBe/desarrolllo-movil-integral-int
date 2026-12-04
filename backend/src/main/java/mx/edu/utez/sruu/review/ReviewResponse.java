package mx.edu.utez.sruu.review;

import java.time.Instant;
import java.util.UUID;

public record ReviewResponse(
        UUID id,
        UUID rentalId,
        String reviewerName,
        int rating,
        String comment,
        Instant createdAt,
        String reply,
        UUID reviewerId,
        UUID sellerId,
        String sellerName,
        UUID listingId,
        String listingTitle,
        Instant repliedAt) {

    static ReviewResponse of(
            Review review,
            String reviewerName,
            String reply,
            String sellerName,
            String listingTitle,
            Instant repliedAt) {
        return new ReviewResponse(
                review.getId(),
                review.getRentalId(),
                reviewerName,
                review.getRating(),
                review.getComment(),
                review.getCreatedAt(),
                reply,
                review.getReviewerId(),
                review.getSellerId(),
                sellerName,
                review.getListingId(),
                listingTitle,
                repliedAt);
    }
}
