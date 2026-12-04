package mx.edu.utez.sruu.audit;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Entrada de solo inserción en la bitácora de auditoría. */
@Entity
@Table(name = "audit_log")
public class AuditEntry {

    @Id
    private UUID id;

    @Column(name = "actor_id")
    private UUID actorId;

    @Column(name = "actor_name", nullable = false, length = 120)
    private String actorName;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 40)
    private AuditAction action;

    @Column(name = "target_type", nullable = false, length = 40)
    private String targetType;

    @Column(name = "target_id", length = 80)
    private String targetId;

    @Column(name = "previous_state", length = 120)
    private String previousState;

    @Column(name = "new_state", length = 120)
    private String newState;

    @Column(length = 500)
    private String reason;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    /** Contexto de la petición que originó la acción (null en tareas programadas). */
    @Column(name = "ip_address", length = 45)
    private String ipAddress;

    @Column(name = "user_agent", length = 300)
    private String userAgent;

    @Column(name = "request_id", length = 64)
    private String requestId;

    protected AuditEntry() {}

    public static AuditEntry record(
            UUID actorId,
            String actorName,
            AuditAction action,
            String targetType,
            String targetId,
            String previousState,
            String newState,
            String reason,
            Instant now) {
        final AuditEntry entry = new AuditEntry();
        entry.id = UUID.randomUUID();
        entry.actorId = actorId;
        entry.actorName = actorName;
        entry.action = action;
        entry.targetType = targetType;
        entry.targetId = targetId;
        entry.previousState = previousState;
        entry.newState = newState;
        entry.reason = reason;
        entry.createdAt = now;
        return entry;
    }

    public AuditEntry withRequest(String ipAddress, String userAgent, String requestId) {
        this.ipAddress = truncate(ipAddress, 45);
        this.userAgent = truncate(userAgent, 300);
        this.requestId = truncate(requestId, 64);
        return this;
    }

    private static String truncate(String value, int max) {
        return value == null || value.length() <= max ? value : value.substring(0, max);
    }

    public UUID getId() { return id; }
    public UUID getActorId() { return actorId; }
    public String getActorName() { return actorName; }
    public AuditAction getAction() { return action; }
    public String getTargetType() { return targetType; }
    public String getTargetId() { return targetId; }
    public String getPreviousState() { return previousState; }
    public String getNewState() { return newState; }
    public String getReason() { return reason; }
    public Instant getCreatedAt() { return createdAt; }
    public String getIpAddress() { return ipAddress; }
    public String getUserAgent() { return userAgent; }
    public String getRequestId() { return requestId; }
}
