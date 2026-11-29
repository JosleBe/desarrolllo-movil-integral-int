package mx.edu.utez.sruu.account;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import mx.edu.utez.sruu.user.User;

/** Sesión iniciada con un JWT concreto (HU-30). */
@Entity
@Table(name = "active_sessions")
public class ActiveSession {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id")
    private User user;

    /** Identificador del JWT; permite revocar la sesión en revoked_tokens. */
    @Column(nullable = false, length = 64)
    private String jti;

    @Column(nullable = false, length = 120)
    private String device;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "last_access_at", nullable = false)
    private Instant lastAccessAt;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "revoked_at")
    private Instant revokedAt;

    protected ActiveSession() {}

    public static ActiveSession issue(
            User user, String jti, String device, Instant now, Instant expiresAt) {
        final ActiveSession session = new ActiveSession();
        session.id = UUID.randomUUID();
        session.user = user;
        session.jti = jti;
        session.device = device;
        session.createdAt = now;
        session.lastAccessAt = now;
        session.expiresAt = expiresAt;
        return session;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return user.getId();
    }

    public String getDevice() {
        return device;
    }

    public String getJti() {
        return jti;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getLastAccessAt() {
        return lastAccessAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public boolean isRevoked() {
        return revokedAt != null;
    }

    public void revoke(Instant now) {
        if (!isRevoked()) {
            this.revokedAt = now;
        }
    }
}
