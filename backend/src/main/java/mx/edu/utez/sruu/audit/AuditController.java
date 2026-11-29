package mx.edu.utez.sruu.audit;

import java.util.List;
import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.user.UserService;

@RestController
class AuditController {

    public record AuditResponse(
            UUID id,
            String actorName,
            AuditAction action,
            String targetType,
            String targetId,
            String previousState,
            String newState,
            String reason,
            java.time.Instant createdAt) {

        static AuditResponse of(AuditEntry entry) {
            return new AuditResponse(
                    entry.getId(), entry.getActorName(), entry.getAction(),
                    entry.getTargetType(), entry.getTargetId(),
                    entry.getPreviousState(), entry.getNewState(),
                    entry.getReason(), entry.getCreatedAt());
        }
    }

    private final AuditService service;
    private final UserService userService;

    AuditController(AuditService service, UserService userService) {
        this.service = service;
        this.userService = userService;
    }

    @GetMapping("/admin/audit")
    List<AuditResponse> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) AuditAction action) {
        userService.requireAdmin(UUID.fromString(jwt.getSubject()));
        final List<AuditEntry> entries = action == null
                ? service.list()
                : service.list(action);
        return entries.stream().map(AuditResponse::of).toList();
    }
}
