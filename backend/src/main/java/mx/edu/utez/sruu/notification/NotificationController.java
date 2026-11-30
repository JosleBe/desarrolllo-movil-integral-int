package mx.edu.utez.sruu.notification;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Avisos de la cuenta y notificación administrativa al Vendedor (HU-27). */
@RestController
class NotificationController {

    record CreateNotification(
            @NotBlank @Size(max = 120) String title,
            @NotBlank @Size(max = 500) String message) {}

    private final NotificationService service;

    NotificationController(NotificationService service) {
        this.service = service;
    }

    @GetMapping("/notifications")
    List<NotificationResponse> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(subject(jwt)).stream().map(NotificationResponse::of).toList();
    }

    @GetMapping("/notifications/unread-count")
    java.util.Map<String, Long> unreadCount(@AuthenticationPrincipal Jwt jwt) {
        return java.util.Map.of("count", service.unreadCount(subject(jwt)));
    }

    @PostMapping("/notifications/read-all")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void markAllRead(@AuthenticationPrincipal Jwt jwt) {
        service.markAllRead(subject(jwt));
    }

    @PostMapping("/notifications/{id}/read")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void markRead(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.markRead(subject(jwt), id);
    }

    @PostMapping("/users/{id}/notifications")
    @ResponseStatus(HttpStatus.CREATED)
    NotificationResponse notifyUser(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody CreateNotification body) {
        return NotificationResponse.of(
                service.notifyAsAdmin(subject(jwt), id, body.title(), body.message()));
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
