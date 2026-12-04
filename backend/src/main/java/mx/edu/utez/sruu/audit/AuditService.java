package mx.edu.utez.sruu.audit;

import java.time.Clock;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

import jakarta.persistence.criteria.Predicate;

import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.logging.RequestContext;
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
        final String actorName = actorId == null ? "Sistema" : userService.displayName(actorId);
        return entries.save(AuditEntry.record(
                        actorId, actorName, action, targetType, targetId,
                        previousState, newState, reason, clock.instant())
                .withRequest(
                        RequestContext.clientIp().orElse(null),
                        RequestContext.userAgent().orElse(null),
                        RequestContext.requestId().orElse(null)));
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
     * tipo de acción y rango de fechas [from, to). Se filtra en la base de
     * datos (índices ix_audit_log_*), no en memoria.
     */
    @Transactional(readOnly = true)
    public List<AuditEntry> search(String actor, AuditAction action, Instant from, Instant to) {
        final String needle = actor == null || actor.isBlank()
                ? null : "%" + escapeLike(actor.trim().toLowerCase(Locale.ROOT)) + "%";
        final Specification<AuditEntry> spec = (root, query, cb) -> {
            final List<Predicate> where = new ArrayList<>();
            if (action != null) {
                where.add(cb.equal(root.get("action"), action));
            }
            if (needle != null) {
                where.add(cb.or(
                        cb.like(cb.lower(root.<String>get("actorName")), needle, '\\'),
                        cb.like(cb.lower(root.<String>get("targetId")), needle, '\\')));
            }
            if (from != null) {
                where.add(cb.greaterThanOrEqualTo(root.<Instant>get("createdAt"), from));
            }
            if (to != null) {
                where.add(cb.lessThan(root.<Instant>get("createdAt"), to));
            }
            return cb.and(where.toArray(Predicate[]::new));
        };
        return entries.findAll(spec, Sort.by(Sort.Direction.DESC, "createdAt"));
    }

    private static String escapeLike(String value) {
        return value.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_");
    }
}
