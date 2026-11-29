package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ListingController {

    record ModerateRequest(
            @NotNull ModerationAction action,
            @NotBlank @Size(max = 500) String reason) {}

    private final ListingService service;

    ListingController(ListingService service) {
        this.service = service;
    }

    /** HU-33: categoría, rango de precio y disponibilidad, combinables. */
    @GetMapping("/listings")
    List<ListingResponse> search(
            @RequestParam(required = false) String category,
            @RequestParam(required = false) BigDecimal minPrice,
            @RequestParam(required = false) BigDecimal maxPrice,
            @RequestParam(defaultValue = "false") boolean available,
            @RequestParam(required = false) String q) {
        return service.search(category, minPrice, maxPrice, available, q).stream()
                .map(ListingResponse::of)
                .toList();
    }

    @GetMapping("/listings/featured")
    List<ListingResponse> featured(@RequestParam(defaultValue = "4") int limit) {
        return service.featured(limit(limit)).stream().map(ListingResponse::of).toList();
    }

    @GetMapping("/listings/{id}/related")
    List<ListingResponse> related(
            @PathVariable UUID id,
            @RequestParam(defaultValue = "3") int limit) {
        return service.related(id, limit(limit)).stream().map(ListingResponse::of).toList();
    }

    @PatchMapping("/admin/listings/{id}/moderate")
    ListingResponse moderate(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ModerateRequest body) {
        return ListingResponse.of(
                service.moderate(subject(jwt), id, body.action(), body.reason()));
    }

    private static int limit(int value) {
        return Math.clamp(value, 1, 20);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
