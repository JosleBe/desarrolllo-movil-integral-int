package mx.edu.utez.sruu.rental;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.format.DateTimeParseException;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.common.ApiException;

@RestController
class RentalController {

    record ReturnRequest(@NotBlank String returnedAt) {}

    record CancelRequest(@NotBlank @Size(max = 500) String reason) {}

    record PayRequest(@NotNull Boolean useBalance) {}

    private final RentalService service;

    RentalController(RentalService service) {
        this.service = service;
    }

    @PostMapping("/rentals/{id}/return")
    ReturnResponse returnRental(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReturnRequest body) {
        return service.returnRental(subject(jwt), id, parseInstant(body.returnedAt()));
    }

    @PostMapping("/rentals/{id}/cancel-by-seller")
    CancelResponse cancelBySeller(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CancelRequest body) {
        return service.cancelBySeller(subject(jwt), id, body.reason());
    }

    @PostMapping("/rentals/{id}/pay")
    PayResponse pay(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody PayRequest body) {
        return service.pay(subject(jwt), id, Boolean.TRUE.equals(body.useBalance()));
    }

    @GetMapping("/rentals/{id}")
    DetailResponse detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.detail(id);
    }

    private static Instant parseInstant(String value) {
        try {
            return Instant.parse(value.trim());
        } catch (DateTimeParseException | NullPointerException e) {
            try {
                return OffsetDateTime.parse(value.trim()).toInstant();
            } catch (DateTimeParseException nested) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE",
                        "La fecha debe estar en formato ISO-8601.");
            }
        }
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
