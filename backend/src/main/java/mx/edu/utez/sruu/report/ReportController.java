package mx.edu.utez.sruu.report;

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
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ReportController {

    record CreateReport(
            @NotNull ReportType type,
            @NotNull UUID targetId,
            @NotBlank @Size(max = 2000) String reason,
            @Size(max = 200) String targetLabel) {}

    record ResolveReport(@NotNull ReportStatus status) {}

    private final ReportService service;

    ReportController(ReportService service) {
        this.service = service;
    }

    @PostMapping("/reports")
    ReportResponse create(
            @AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateReport body) {
        return service.create(
                subject(jwt), body.type(), body.targetId(), body.targetLabel(), body.reason());
    }

    @GetMapping("/admin/reports")
    List<ReportResponse> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(subject(jwt));
    }

    @PatchMapping("/admin/reports/{id}")
    ReportResponse resolve(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ResolveReport body) {
        return service.resolve(subject(jwt), id, body.status());
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
