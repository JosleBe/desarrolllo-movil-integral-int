package mx.edu.utez.sruu.audit;

import java.util.List;
import java.util.UUID;

import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.user.PermissionCodes;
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
            java.time.Instant createdAt,
            String ipAddress,
            String requestId) {

        static AuditResponse of(AuditEntry entry) {
            return new AuditResponse(
                    entry.getId(), entry.getActorName(), entry.getAction(),
                    entry.getTargetType(), entry.getTargetId(),
                    entry.getPreviousState(), entry.getNewState(),
                    entry.getReason(), entry.getCreatedAt(),
                    entry.getIpAddress(), entry.getRequestId());
        }
    }

    private final AuditService service;
    private final UserService userService;

    AuditController(AuditService service, UserService userService) {
        this.service = service;
        this.userService = userService;
    }

    /** HU-26: usuario, tipo de acción y rango de fechas (yyyy-MM-dd), combinables. */
    @GetMapping("/admin/audit")
    List<AuditResponse> list(
            @AuthenticationPrincipal Jwt jwt,
            @RequestParam(required = false) AuditAction action,
            @RequestParam(required = false) String actor,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to) {
        userService.requirePermission(UUID.fromString(jwt.getSubject()), PermissionCodes.AUDIT_READ);
        return service.search(actor, action, day(from, false), day(to, true)).stream()
                .map(AuditResponse::of)
                .toList();
    }

    private static java.time.Instant day(String value, boolean endOfDay) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            final java.time.LocalDate date = java.time.LocalDate.parse(value.trim());
            return (endOfDay ? date.plusDays(1) : date)
                    .atStartOfDay(java.time.ZoneOffset.UTC).toInstant();
        } catch (java.time.format.DateTimeParseException e) {
            throw new mx.edu.utez.sruu.common.ApiException(
                    org.springframework.http.HttpStatus.BAD_REQUEST, "INVALID_DATE",
                    "Las fechas deben tener el formato yyyy-MM-dd.");
        }
    }
}
