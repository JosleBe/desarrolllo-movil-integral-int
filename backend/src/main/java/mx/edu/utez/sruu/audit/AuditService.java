package mx.edu.utez.sruu.audit;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.UserService;

/** Bitácora inmutable: solo inserta y consulta (HU-26, HU-46, HU-48). */
@Service
public class AuditService {

    private final AuditRepository entries;
    private final UserService userService;
    private final Clock clock;

    public AuditService(AuditRepository entries, UserService userService, Clock clock) {
        this.entries = entries;
        this.userService = userService;
        this.clock = clock;
    }

    @Transactional
    public AuditEntry record(
            UUID actorId,
            AuditAction action,
            String targetType,
            String targetId,
            String previousState,
            String newState,
            String reason) {
        final String actorName = userService.displayName(actorId);
        return entries.save(AuditEntry.record(
                actorId, actorName, action, targetType, targetId,
                previousState, newState, reason, clock.instant()));
    }

    @Transactional(readOnly = true)
    public List<AuditEntry> list() {
        return entries.newestFirst();
    }

    @Transactional(readOnly = true)
    public List<AuditEntry> list(AuditAction action) {
        return entries.byAction(action);
    }

    /**
     * HU-26: filtros combinables por usuario (quien actuó o el objetivo),
     * tipo de acción y rango de fechas [from, to).
     */
    @Transactional(readOnly = true)
    public List<AuditEntry> search(
            String actor, AuditAction action, java.time.Instant from, java.time.Instant to) {
        final String needle = actor == null || actor.isBlank()
                ? null : actor.trim().toLowerCase(java.util.Locale.ROOT);
        return (action == null ? entries.newestFirst() : entries.byAction(action)).stream()
                .filter(e -> needle == null
                        || e.getActorName().toLowerCase(java.util.Locale.ROOT).contains(needle)
                        || (e.getTargetId() != null
                            && e.getTargetId().toLowerCase(java.util.Locale.ROOT).contains(needle)))
                .filter(e -> from == null || !e.getCreatedAt().isBefore(from))
                .filter(e -> to == null || e.getCreatedAt().isBefore(to))
                .toList();
    }
}
