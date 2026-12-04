package mx.edu.utez.sruu.review;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "review_replies")
public class ReviewReply {

    @Id
    private UUID id;

    @Column(name = "review_id", nullable = false, unique = true)
    private UUID reviewId;

    @Column(name = "seller_id", nullable = false)
    private UUID sellerId;

    @Column(nullable = false, columnDefinition = "text")
    private String body;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected ReviewReply() {}

    public static ReviewReply issue(UUID reviewId, UUID sellerId, String body, Instant now) {
        final ReviewReply reply = new ReviewReply();
        reply.id = UUID.randomUUID();
        reply.reviewId = reviewId;
        reply.sellerId = sellerId;
        reply.body = body;
        reply.createdAt = now;
        return reply;
    }

    public UUID getReviewId() {
        return reviewId;
    }

    public java.time.Instant getCreatedAt() {
        return createdAt;
    }

    public String getBody() {
        return body;
    }
}
