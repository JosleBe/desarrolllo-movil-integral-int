package mx.edu.utez.sruu.notification;

import java.time.Instant;
import java.util.UUID;

public record NotificationResponse(
        UUID id,
        String title,
        String message,
        Instant createdAt,
        boolean read,
        String type,
        String targetType,
        UUID targetId) {

    static NotificationResponse of(AppNotification notification) {
        return new NotificationResponse(
                notification.getId(),
                notification.getTitle(),
                notification.getMessage(),
                notification.getCreatedAt(),
                notification.isRead(),
                notification.getType(),
                notification.getTargetType(),
                notification.getTargetId());
    }
}
