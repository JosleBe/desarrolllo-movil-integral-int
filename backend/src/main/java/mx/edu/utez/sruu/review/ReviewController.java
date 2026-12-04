package mx.edu.utez.sruu.review;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ReviewController {

    record CreateReview(
            @NotNull UUID rentalId,
            @Min(1) @Max(5) int rating,
            @Size(max = 2000) String comment) {}

    record CreateReply(@NotBlank @Size(max = 2000) String body) {}

    private final ReviewService service;

    ReviewController(ReviewService service) {
        this.service = service;
    }

    @PostMapping("/reviews")
    ReviewResponse create(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateReview body) {
        return service.create(subject(jwt), body.rentalId(), body.rating(), body.comment());
    }

    @GetMapping("/users/{id}/reviews")
    List<ReviewResponse> list(@PathVariable UUID id) {
        return service.listByUser(id);
    }

    @GetMapping("/listings/{id}/reviews")
    List<ReviewResponse> byListing(@PathVariable UUID id) {
        return service.listByListing(id);
    }

    @GetMapping("/rentals/{id}/review")
    ReviewResponse byRental(@PathVariable UUID id) {
        return service.byRental(id);
    }

    @PostMapping("/reviews/{id}/reply")
    ReviewResponse reply(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CreateReply body) {
        return service.reply(subject(jwt), id, body.body());
    }

    @GetMapping("/users/{id}/reputation")
    ReviewService.ReputationResponse reputation(@PathVariable UUID id) {
        return service.reputation(id);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
