package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.common.Dates;

@RestController
class ListingController {

    record ModerateRequest(
            @NotNull ModerationAction action,
            @NotBlank @Size(max = 500) String reason) {}

    record PriceRequest(
            @NotNull RentalPeriod period,
            @NotNull @DecimalMin("0.01") BigDecimal amount) {}

    record ListingRequest(
            @NotBlank @Size(max = 120) String title,
            @NotBlank @Size(max = 1000) String description,
            @NotBlank @Size(max = 30) String category,
            @NotBlank @Size(max = 20) String condition,
            @NotEmpty List<@Valid PriceRequest> prices,
            @Size(max = 10) List<@Size(max = 1000) String> imageUrls,
            @DecimalMin("0") BigDecimal lateFee) {}

    record StatusRequest(@NotNull ListingStatus status) {}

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
            @RequestParam(required = false) String period,
            @RequestParam(required = false) String q,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to) {
        // HU-11: from/to (ISO-8601) fijan el lapso para la disponibilidad.
        return service.searchWithAvailability(category, minPrice, maxPrice, available, period, q,
                Dates.parse(from), Dates.parse(to));
    }

    @PostMapping("/listings")
    @ResponseStatus(HttpStatus.CREATED)
    ListingResponse publish(
            @AuthenticationPrincipal Jwt jwt,
            @Valid @RequestBody ListingRequest body) {
        return ListingResponse.of(service.publish(
                subject(jwt),
                body.title(),
                body.description(),
                body.category(),
                body.condition(),
                prices(body),
                body.imageUrls(),
                body.lateFee()));
    }

    @GetMapping("/listings/mine")
    List<ListingResponse> mine(@AuthenticationPrincipal Jwt jwt) {
        return service.listMine(subject(jwt)).stream().map(ListingResponse::of).toList();
    }

    @GetMapping("/listings/{id}")
    ListingResponse detail(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to) {
        final Listing listing = service.findVisible(subject(jwt), id);
        return ListingResponse.of(listing,
                service.isAvailable(listing, Dates.parse(from), Dates.parse(to)));
    }

    /** HU-11: disponibilidad del artículo en las fechas consultadas. */
    @GetMapping("/listings/{id}/availability")
    java.util.Map<String, Object> availability(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @RequestParam String from,
            @RequestParam String to) {
        final Listing listing = service.findVisible(subject(jwt), id);
        final java.util.Map<String, Object> body = new java.util.LinkedHashMap<>();
        body.put("listingId", id);
        body.put("from", Dates.parse(from));
        body.put("to", Dates.parse(to));
        body.put("available", service.isAvailable(listing, Dates.parse(from), Dates.parse(to)));
        return body;
    }

    @PatchMapping("/listings/{id}")
    ListingResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ListingRequest body) {
        return ListingResponse.of(service.update(
                subject(jwt),
                id,
                body.title(),
                body.description(),
                body.category(),
                body.condition(),
                prices(body),
                body.imageUrls(),
                body.lateFee()));
    }

    @PatchMapping("/listings/{id}/status")
    ListingResponse changeStatus(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody StatusRequest body) {
        return ListingResponse.of(service.changeStatus(subject(jwt), id, body.status()));
    }

    @DeleteMapping("/listings/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void delete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.delete(subject(jwt), id);
    }

    @GetMapping("/admin/listings")
    List<ListingResponse> all(@AuthenticationPrincipal Jwt jwt) {
        return service.listAll(subject(jwt)).stream().map(ListingResponse::of).toList();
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

    private static List<ListingService.PriceInput> prices(ListingRequest body) {
        return body.prices().stream()
                .map(price -> new ListingService.PriceInput(price.period(), price.amount()))
                .toList();
    }

    private static int limit(int value) {
        return Math.clamp(value, 1, 20);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
