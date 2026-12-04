package mx.edu.utez.sruu.user;

import java.time.Clock;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.common.ApiException;

/** Perfil (HU-04) y administración de permisos por cuenta (HU-05, HU-24/25). */
@Service
public class UserService {

    /** Accesos denegados: van al log de seguridad (ver logback-spring.xml). */
    private static final Logger security = LoggerFactory.getLogger("sruu.security");

    private final UserRepository users;
    private final RoleRepository roles;
    private final Clock clock;

    public UserService(UserRepository users, RoleRepository roles, Clock clock) {
        this.users = users;
        this.roles = roles;
        this.clock = clock;
    }

    // ---------- HU-04 ----------

    /**
     * Edita solo datos de contacto; el correo institucional no cambia.
     * Un perfil restringido (sin Rentador ni Vendedor) es de solo lectura.
     */
    @Transactional
    public User updateProfile(UUID userId, String fullName, String phone) {
        final User user = load(userId);
        if (user.isRestricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "PROFILE_READ_ONLY",
                    "Tu perfil está en modo solo lectura: no tienes permisos de Rentador ni Vendedor activos.");
        }
        final String name = fullName == null ? null : fullName.trim();
        if (name != null && name.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "Ingresa tu nombre.");
        }
        user.updateContact(name, phone == null ? null : phone.trim());
        return user;
    }

    // ---------- Administración (HU-24/25) ----------

    @Transactional(readOnly = true)
    public List<User> listUsers(UUID adminId) {
        requirePermission(adminId, PermissionCodes.USER_MANAGE);
        return users.findAll().stream()
                .sorted(Comparator.comparing(User::getFullName, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    /** Suspende o reactiva un permiso sin afectar al otro (RN-02). */
    @Transactional
    public User setPermission(UUID adminId, UUID targetId, ManagedPermission permission, boolean active) {
        requirePermission(adminId, PermissionCodes.ROLE_ASSIGN);
        final User target = users.findById(targetId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "USER_NOT_FOUND", "No existe esa cuenta."));
        if (active) {
            target.grantRole(role(permission.role()), adminId, clock.instant());
        } else {
            target.revokeRole(permission.role());
        }
        security.info("Rol {} {} a la cuenta {} por {}", permission.role(),
                active ? "otorgado" : "suspendido", targetId, adminId);
        return target;
    }

    public Role role(RoleCode code) {
        return roles.findByCode(code).orElseThrow(() ->
                new IllegalStateException("Falta el rol " + code + " en la tabla roles"));
    }

    // ---------- helpers ----------

    private User load(UUID userId) {
        return users.findById(userId).orElseThrow(() ->
                new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_INVALID", "La sesión ya no es válida."));
    }

    @Transactional(readOnly = true)
    public String displayName(UUID userId) {
        return users.findById(userId).map(User::getFullName).orElse("Sistema");
    }

    /**
     * Los permisos se validan en el servidor, no solo en la interfaz (HU-05).
     * El permiso sale de los roles de la cuenta (tablas roles/role_permissions).
     */
    @Transactional(readOnly = true)
    public User requirePermission(UUID userId, String permission) {
        return requirePermission(userId, permission, "FORBIDDEN", "No tienes permiso para esta acción.");
    }

    private User requirePermission(UUID userId, String permission, String code, String message) {
        final User user = load(userId);
        if (!user.hasPermission(permission)) {
            security.warn("Acceso denegado: la cuenta {} no tiene el permiso {}", userId, permission);
            throw new ApiException(HttpStatus.FORBIDDEN, code, message);
        }
        return user;
    }

    /** HU-05/13: rentar exige el permiso de Rentador activo. */
    @Transactional(readOnly = true)
    public User requireRenter(UUID userId) {
        return requirePermission(userId, PermissionCodes.RENTAL_REQUEST, "RENTER_PERMISSION_REQUIRED",
                "Necesitas el permiso de Rentador activo para rentar.");
    }

    /** Épica 4: las operaciones de Recepción exigen ese rol. */
    @Transactional(readOnly = true)
    public User requireReception(UUID userId) {
        return requirePermission(userId, PermissionCodes.RECEPTION_OPERATE,
                "RECEPTION_PERMISSION_REQUIRED", "Esta acción es exclusiva del personal de Recepción.");
    }

    @Transactional(readOnly = true)
    public User find(UUID userId) {
        return load(userId);
    }

    /** HU-05/06: publicar exige el permiso de Vendedor activo. */
    @Transactional(readOnly = true)
    public User requireSeller(UUID userId) {
        return requirePermission(userId, PermissionCodes.LISTING_PUBLISH, "FORBIDDEN",
                "Necesitas el permiso de Vendedor para publicar.");
    }
}
