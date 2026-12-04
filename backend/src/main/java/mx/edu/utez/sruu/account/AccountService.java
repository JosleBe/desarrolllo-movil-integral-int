package mx.edu.utez.sruu.account;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.auth.AuthService;
import mx.edu.utez.sruu.auth.PasswordPolicy;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;

/** Cambio de clave (HU-29), sesiones (HU-30) y baja de cuenta (HU-31). */
@Service
public class AccountService {

    public record SessionResponse(
            UUID id,
            String device,
            Instant createdAt,
            Instant lastAccessAt,
            boolean current) {}

    private final UserRepository users;
    private final ActiveSessionRepository sessions;
    private final AuthService auth;
    private final NotificationService notifications;
    private final PasswordEncoder passwordEncoder;
    private final ApplicationEventPublisher events;
    private final JdbcTemplate jdbc;
    private final Clock clock;

    public AccountService(
            UserRepository users,
            ActiveSessionRepository sessions,
            AuthService auth,
            NotificationService notifications,
            PasswordEncoder passwordEncoder,
            ApplicationEventPublisher events,
            JdbcTemplate jdbc,
            Clock clock) {
        this.users = users;
        this.sessions = sessions;
        this.auth = auth;
        this.notifications = notifications;
        this.passwordEncoder = passwordEncoder;
        this.events = events;
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<SessionResponse> listSessions(UUID userId, String currentJti) {
        return sessions.findActiveByUser(userId).stream()
                .map(s -> new SessionResponse(
                        s.getId(),
                        s.getDevice(),
                        s.getCreatedAt(),
                        s.getLastAccessAt(),
                        s.getJti().equals(currentJti)))
                .toList();
    }

    @Transactional
    public void revokeSession(UUID userId, UUID sessionId) {
        auth.revokeSession(userId, sessionId, clock.instant());
    }

    /** Valida la clave actual, conserva la sesión actual y avisa por correo y en la app. */
    @Transactional
    public void changePassword(UUID userId, String current, String next, String currentJti) {
        final User user = load(userId);
        if (current == null || !passwordEncoder.matches(current, user.getPasswordHash())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INCORRECT_PASSWORD",
                    "La contraseña actual no es correcta.");
        }
        if (!PasswordPolicy.isAcceptable(next)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "WEAK_PASSWORD",
                    "La contraseña debe tener entre 8 y 72 caracteres.");
        }
        final Instant now = clock.instant();
        user.replacePasswordHash(passwordEncoder.encode(next));
        auth.revokeOtherSessions(userId, currentJti, now);
        notifications.notifyUser(userId, "Contraseña actualizada",
                "Tu contraseña fue cambiada. Si no fuiste tú, cierra tus sesiones de inmediato.");
        events.publishEvent(new PasswordChanged(user.getEmail(), user.getFullName()));
    }

    /** Baja lógica: anonimiza y bloquea si hay rentas activas o incidencias abiertas. */
    @Transactional
    public void deleteAccount(UUID userId, String password) {
        final User user = load(userId);
        if (password == null || !passwordEncoder.matches(password, user.getPasswordHash())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INCORRECT_PASSWORD",
                    "La contraseña no es correcta.");
        }
        final Integer activeRentals = jdbc.queryForObject(
                "select count(*) from rentals where (renter_id = ? or owner_id = ?) "
                        + "and status not in ('COMPLETED', 'CANCELLED', 'RETURNED', 'REJECTED')",
                Integer.class, userId, userId);
        final Integer openIncidents = jdbc.queryForObject(
                "select count(*) from incidents i join rentals r on r.id = i.rental_id "
                        + "where (r.renter_id = ? or r.owner_id = ?) "
                        + "and i.status not in ('RESOLVED', 'CLOSED', 'CANCELLED')",
                Integer.class, userId, userId);
        if ((activeRentals != null && activeRentals > 0)
                || (openIncidents != null && openIncidents > 0)) {
            throw new ApiException(HttpStatus.CONFLICT, "ACCOUNT_DELETION_BLOCKED",
                    "Cierra tus rentas e incidencias antes de dar de baja la cuenta.");
        }
        final Instant now = clock.instant();
        auth.revokeAllSessions(userId, now);
        jdbc.update("delete from favorites where user_id = ?", userId);
        user.anonymize(
                "deleted-" + UUID.randomUUID() + "@deleted.invalid",
                "Usuario eliminado",
                passwordEncoder.encode(UUID.randomUUID().toString()),
                now);
    }

    private User load(UUID userId) {
        return users.findById(userId)
                .filter(u -> u.getDeletedAt() == null)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_INVALID",
                        "La sesión ya no es válida."));
    }
}
