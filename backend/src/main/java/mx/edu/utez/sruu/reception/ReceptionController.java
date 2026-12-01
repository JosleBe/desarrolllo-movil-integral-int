package mx.edu.utez.sruu.reception;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.common.Dates;
import mx.edu.utez.sruu.rental.RentalResponse;
import mx.edu.utez.sruu.rental.ReturnResponse;

/** Operación del punto de control (Épica 4). Exige el rol de Recepción. */
@RestController
class ReceptionController {

    record ValidateRequest(@NotBlank @Size(max = 300) String payload) {}

    record ReceiveRequest(@NotBlank @Size(max = 500) String condition) {}

    record DeliverRequest(@NotBlank @Size(max = 300) String payload) {}

    record ReturnRequest(
            @Size(max = 300) String payload,
            @Size(max = 500) String condition,
            String returnedAt) {}

    private final ReceptionService service;

    ReceptionController(ReceptionService service) {
        this.service = service;
    }

    @GetMapping("/reception/queue")
    List<RentalResponse> queue(@AuthenticationPrincipal Jwt jwt) {
        return service.queue(subject(jwt));
    }

    @PostMapping("/reception/qr/validate")
    QrValidationResponse validate(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ValidateRequest body) {
        return service.validate(subject(jwt), body.payload());
    }

    @PostMapping("/reception/rentals/{id}/receive")
    RentalResponse receive(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReceiveRequest body) {
        return service.receive(subject(jwt), id, body.condition());
    }

    @PostMapping("/reception/rentals/{id}/deliver")
    RentalResponse deliver(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody DeliverRequest body) {
        return service.deliver(subject(jwt), id, body.payload());
    }

    @PostMapping("/reception/rentals/{id}/return")
    ReturnResponse registerReturn(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReturnRequest body) {
        return service.registerReturn(subject(jwt), id, body.payload(), body.condition(),
                Dates.parse(body.returnedAt()));
    }

    @PostMapping("/reception/rentals/{id}/return-to-seller")
    RentalResponse returnToSeller(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.returnToSeller(subject(jwt), id);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
