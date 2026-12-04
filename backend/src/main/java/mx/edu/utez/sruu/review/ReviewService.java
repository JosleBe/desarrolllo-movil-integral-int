package mx.edu.utez.sruu.review;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;
import mx.edu.utez.sruu.rental.Rental;
import mx.edu.utez.sruu.rental.RentalRepository;
import mx.edu.utez.sruu.user.UserService;

@Service
public class ReviewService {

    private final ReviewRepository reviews;
    private final ReviewReplyRepository replies;
    private final RentalRepository rentals;
    private final AuditService audit;
    private final NotificationService notifications;
    private final UserService userService;
    private final Clock clock;

    public ReviewService(
            ReviewRepository reviews,
            ReviewReplyRepository replies,
            RentalRepository rentals,
            AuditService audit,
            NotificationService notifications,
            UserService userService,
            Clock clock) {
        this.reviews = reviews;
        this.replies = replies;
        this.rentals = rentals;
        this.audit = audit;
        this.notifications = notifications;
        this.userService = userService;
        this.clock = clock;
    }

    @Transactional
    public ReviewResponse create(
            UUID actorId, UUID rentalId, int rating, String comment) {
        if (rating < 1 || rating > 5) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_RATING",
                    "La calificación debe estar entre 1 y 5.");
        }
        final Rental rental = rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
        if (rental.getRenterId() == null || !rental.getRenterId().equals(actorId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el rentador de la renta puede reseñarla.");
        }
        if (!Rental.COMPLETED_STATUSES.contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_COMPLETED",
                    "Solo puedes reseñar una renta completada.");
        }
        if (reviews.existsByRentalId(rentalId)) {
            throw new ApiException(HttpStatus.CONFLICT, "REVIEW_ALREADY_EXISTS",
                    "Esta renta ya tiene una reseña.");
        }
        final String text = comment == null ? null : comment.trim();
        final Review review = reviews.save(Review.issue(
                rentalId, actorId, rental.getOwnerId(), rental.getListingId(),
                rating, text, clock.instant()));
        if (review.getSellerId() != null) {
            notifications.notifyUser(
                    review.getSellerId(),
                    "Nueva reseña recibida",
                    "Tu publicación '" + rental.getListingTitle() + "' fue calificada con " + rating + ".",
                    NotificationType.REVIEW,
                    "REVIEW",
                    review.getId());
        }
        audit.record(actorId, AuditAction.REVIEW_CREATED, "REVIEW", review.getId().toString(),
                null, String.valueOf(rating), text);
        return toResponse(review);
    }

    @Transactional(readOnly = true)
    public List<ReviewResponse> listByUser(UUID userId) {
        return reviews.findBySellerIdOrderByCreatedAtDesc(userId).stream()
                .map(this::toResponse)
                .toList();
    }

    /** HU-43: reseñas visibles en el detalle de la publicación. */
    @Transactional(readOnly = true)
    public List<ReviewResponse> listByListing(UUID listingId) {
        return reviews.findByListingIdOrderByCreatedAtDesc(listingId).stream()
                .map(this::toResponse)
                .toList();
    }

    /** HU-43: la reseña de una renta, si existe (una por renta). */
    @Transactional(readOnly = true)
    public ReviewResponse byRental(UUID rentalId) {
        return reviews.findByRentalId(rentalId).map(this::toResponse).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "REVIEW_NOT_FOUND",
                        "La renta aún no tiene reseña."));
    }

    private ReviewResponse toResponse(Review review) {
        final java.util.Optional<ReviewReply> reply = replies.findByReviewId(review.getId());
        final java.util.Optional<Rental> rental = rentals.findById(review.getRentalId());
        return ReviewResponse.of(
                review,
                userService.displayName(review.getReviewerId()),
                reply.map(ReviewReply::getBody).orElse(null),
                rental.map(Rental::getOwnerName).orElse(null),
                rental.map(Rental::getListingTitle).orElse(null),
                reply.map(ReviewReply::getCreatedAt).orElse(null));
    }

    @Transactional
    public ReviewResponse reply(UUID actorId, UUID reviewId, String body) {
        final Review review = reviews.findById(reviewId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "REVIEW_NOT_FOUND", "No existe esa reseña."));
        if (review.getSellerId() == null || !review.getSellerId().equals(actorId)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo el vendedor de la reseña puede responder.");
        }
        if (replies.existsByReviewId(reviewId)) {
            throw new ApiException(HttpStatus.CONFLICT, "REPLY_ALREADY_EXISTS",
                    "Esta reseña ya tiene una respuesta.");
        }
        final String text = body == null ? "" : body.trim();
        if (text.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REPLY_REQUIRED",
                    "Escribe la respuesta.");
        }
        replies.save(ReviewReply.issue(reviewId, actorId, text, clock.instant()));
        notifications.notifyUser(
                review.getReviewerId(),
                "El vendedor respondió tu reseña",
                text,
                NotificationType.REVIEW_REPLY,
                "REVIEW",
                reviewId);
        audit.record(actorId, AuditAction.REVIEW_REPLIED, "REVIEW", reviewId.toString(),
                null, text, null);
        return toResponse(review);
    }

    @Transactional(readOnly = true)
    public ReputationResponse reputation(UUID userId) {
        final List<Review> userReviews = reviews.findBySellerIdOrderByCreatedAtDesc(userId);
        final BigDecimal average;
        if (userReviews.isEmpty()) {
            average = BigDecimal.ZERO.setScale(2);
        } else {
            final double mean = userReviews.stream()
                    .mapToInt(Review::getRating)
                    .average()
                    .orElse(0);
            average = BigDecimal.valueOf(mean).setScale(2, RoundingMode.HALF_UP);
        }
        final long completedRentals =
                rentals.findCompletedByOwner(userId, Rental.COMPLETED_STATUSES).size();
        return ReputationResponse.of(average, completedRentals, userReviews.size());
    }

    public record ReputationResponse(BigDecimal average, long completedRentals, long ratingCount) {

        static ReputationResponse of(BigDecimal average, long completedRentals, long ratingCount) {
            return new ReputationResponse(average, completedRentals, ratingCount);
        }
    }
}
