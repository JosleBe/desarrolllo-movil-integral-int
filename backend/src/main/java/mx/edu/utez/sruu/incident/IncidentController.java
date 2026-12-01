package mx.edu.utez.sruu.incident;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
class IncidentController {

    record ReportRequest(@NotNull Incident.Type type, @Size(max = 1000) String description) {}

    record UpdateRequest(@NotNull Incident.Status status, @Size(max = 1000) String resolution) {}

    private final IncidentService service;

    IncidentController(IncidentService service) {
        this.service = service;
    }

    @PostMapping("/rentals/{id}/incidents")
    @ResponseStatus(HttpStatus.CREATED)
    IncidentResponse report(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReportRequest body) {
        return service.report(subject(jwt), id, body.type(), body.description());
    }

    @GetMapping("/admin/incidents")
    List<IncidentResponse> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) Incident.Status status) {
        return service.list(subject(jwt), status);
    }

    @GetMapping("/admin/incidents/{id}")
    IncidentResponse detail(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.detail(subject(jwt), id);
    }

    @PatchMapping("/admin/incidents/{id}")
    IncidentResponse update(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody UpdateRequest body) {
        return service.update(subject(jwt), id, body.status(), body.resolution());
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
