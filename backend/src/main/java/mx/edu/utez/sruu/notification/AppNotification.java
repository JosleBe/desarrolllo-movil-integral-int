package mx.edu.utez.sruu.notification;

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

/** Aviso interno de la cuenta (motivo de moderación, cambio de clave, etc.). */
@Entity
@Table(name = "notifications")
public class AppNotification {

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id")
    private User user;

    @Column(nullable = false, length = 120)
    private String title;

    @Column(nullable = false, length = 500)
    private String message;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "read_at")
    private Instant readAt;

    @Column(nullable = false, length = 40)
    private String type;

    @Column(name = "target_type", length = 40)
    private String targetType;

    @Column(name = "target_id")
    private UUID targetId;

    protected AppNotification() {}

    public static AppNotification issue(User user, String title, String message, Instant now) {
        return issue(user, title, message, NotificationType.GENERAL, null, null, now);
    }

    public static AppNotification issue(
            User user,
            String title,
            String message,
            NotificationType type,
            String targetType,
            UUID targetId,
            Instant now) {
        final AppNotification notification = new AppNotification();
        notification.id = UUID.randomUUID();
        notification.user = user;
        notification.title = title;
        notification.message = message;
        notification.type = type == null ? NotificationType.GENERAL.name() : type.name();
        notification.targetType = targetType;
        notification.targetId = targetId;
        notification.createdAt = now;
        return notification;
    }

    public UUID getId() {
        return id;
    }

    public UUID getUserId() {
        return user.getId();
    }

    public String getTitle() {
        return title;
    }

    public String getMessage() {
        return message;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public String getType() {
        return type;
    }

    public String getTargetType() {
        return targetType;
    }

    public UUID getTargetId() {
        return targetId;
    }

    public boolean isRead() {
        return readAt != null;
    }

    public void markRead(Instant now) {
        if (!isRead()) {
            this.readAt = now;
        }
    }
}
