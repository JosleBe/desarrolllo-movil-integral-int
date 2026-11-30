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
        String reply) {

    static ReviewResponse of(Review review, String reviewerName, String reply) {
        return new ReviewResponse(
                review.getId(),
                review.getRentalId(),
                reviewerName,
                review.getRating(),
                review.getComment(),
                review.getCreatedAt(),
                reply);
    }
}
