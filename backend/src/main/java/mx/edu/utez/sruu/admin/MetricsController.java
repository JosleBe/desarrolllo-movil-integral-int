package mx.edu.utez.sruu.admin;

import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
class MetricsController {

    private final MetricsService service;

    MetricsController(MetricsService service) {
        this.service = service;
    }

    @GetMapping("/admin/metrics")
    MetricsService.MetricsResponse metrics(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to) {
        return service.metrics(UUID.fromString(jwt.getSubject()), from, to);
    }
}
