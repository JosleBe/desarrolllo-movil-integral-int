package mx.edu.utez.sruu.notification;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;
import mx.edu.utez.sruu.user.UserService;

@Service
public class NotificationService {

    private final AppNotificationRepository notifications;
    private final UserRepository users;
    private final UserService userService;
    private final Clock clock;

    public NotificationService(
            AppNotificationRepository notifications,
            UserRepository users,
            UserService userService,
            Clock clock) {
        this.notifications = notifications;
        this.users = users;
        this.userService = userService;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<AppNotification> list(UUID userId) {
        return notifications.findByUserNewestFirst(userId);
    }

    @Transactional
    public AppNotification markRead(UUID userId, UUID notificationId) {
        final AppNotification notification = notifications.findById(notificationId)
                .filter(n -> userId.equals(n.getUserId()))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "NOTIFICATION_NOT_FOUND",
                        "No existe ese aviso."));
        notification.markRead(clock.instant());
        return notification;
    }

    /** Aviso interno generado por una acción del propio usuario. */
    @Transactional
    public AppNotification notifyUser(UUID userId, String title, String message) {
        return notifyUser(userId, title, message, NotificationType.GENERAL, null, null);
    }

    @Transactional
    public AppNotification notifyUser(
            UUID userId,
            String title,
            String message,
            NotificationType type,
            String targetType,
            UUID targetId) {
        final User user = users.findById(userId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "No existe esa cuenta."));
        return notifications.save(AppNotification.issue(
                user, title, message, type, targetType, targetId, clock.instant()));
    }

    /** HU-42/46: los reportes de chat llegan a todos los Administradores. */
    @Transactional
    public int notifyAdmins(String title, String message) {
        return notifyAdmins(title, message, NotificationType.GENERAL, null, null);
    }

    @Transactional
    public int notifyAdmins(
            String title,
            String message,
            NotificationType type,
            String targetType,
            UUID targetId) {
        final List<User> admins = users.findAll().stream().filter(User::isAdmin).toList();
        admins.forEach(admin -> notifications.save(AppNotification.issue(
                admin, title, message, type, targetType, targetId, clock.instant())));
        return admins.size();
    }

    @Transactional(readOnly = true)
    public long unreadCount(UUID userId) {
        return notifications.countUnread(userId);
    }

    @Transactional
    public int markAllRead(UUID userId) {
        return notifications.markAllRead(userId, clock.instant());
    }

    /** HU-27: el Administrador notifica al Vendedor afectado. */
    @Transactional
    public AppNotification notifyAsAdmin(UUID adminId, UUID targetId, String title, String message) {
        userService.requirePermission(adminId, PermissionCodes.NOTIFICATION_SEND);
        return notifyUser(targetId, title, message);
    }
}
