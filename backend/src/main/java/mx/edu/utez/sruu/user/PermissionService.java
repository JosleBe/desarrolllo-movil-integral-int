package mx.edu.utez.sruu.user;

import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;

/**
 * Suspensión y reactivación de permisos por el Administrador (HU-24/25).
 * El motivo es obligatorio (RN-03), cada cambio queda en la bitácora con
 * fecha, administrador y motivo, y el usuario recibe el aviso.
 */
@Service
public class PermissionService {

    private final UserService users;
    private final UserRepository accounts;
    private final AuditService audit;
    private final NotificationService notifications;

    public PermissionService(
            UserService users,
            UserRepository accounts,
            AuditService audit,
            NotificationService notifications) {
        this.users = users;
        this.accounts = accounts;
        this.audit = audit;
        this.notifications = notifications;
    }

    @Transactional
    public User change(
            UUID adminId, UUID targetId, ManagedPermission permission, boolean active,
            String reason) {
        users.requireAdmin(adminId);
        if (!accounts.existsById(targetId)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "No existe esa cuenta.");
        }
        final String trimmed = reason == null ? "" : reason.trim();
        if (trimmed.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
                    "Registra el motivo del cambio de permiso.");
        }
        final User target = users.setPermission(adminId, targetId, permission, active);
        final String label = permission == ManagedPermission.RENTER ? "Rentador" : "Vendedor";
        audit.record(adminId,
                active ? AuditAction.PERMISSION_REACTIVATED : AuditAction.PERMISSION_SUSPENDED,
                "USER", targetId.toString(),
                label + (active ? ": Suspendido" : ": Activo"),
                label + (active ? ": Activo" : ": Suspendido"),
                trimmed);
        notifications.notifyUser(targetId,
                "Permiso de " + label + (active ? " reactivado" : " suspendido"),
                "Motivo: " + trimmed);
        return target;
    }
}
