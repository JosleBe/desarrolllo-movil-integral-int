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
}
