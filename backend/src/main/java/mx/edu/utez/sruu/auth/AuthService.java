package mx.edu.utez.sruu.auth;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.logging.RequestContext;
import mx.edu.utez.sruu.account.ActiveSession;
import mx.edu.utez.sruu.account.ActiveSessionRepository;
import mx.edu.utez.sruu.account.PasswordChanged;
import mx.edu.utez.sruu.account.PasswordResetRequested;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.config.SruuProperties;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;

@Service
public class AuthService {

    record Session(String accessToken, Instant expiresAt, User user) {}

    private static final SecureRandom RANDOM = new SecureRandom();
    /** Inicios y cierres de sesión: log de seguridad (correo enmascarado, nunca la clave). */
    private static final Logger security = LoggerFactory.getLogger("sruu.security");

    private final UserRepository users;
    private final VerificationTokenRepository verificationTokens;
    private final PasswordResetTokenRepository passwordResetTokens;
    private final ActiveSessionRepository activeSessions;
    private final RevokedTokenRepository revokedTokens;
    private final PasswordEncoder passwordEncoder;
    private final TokenService tokenService;
    private final ApplicationEventPublisher events;
    private final SruuProperties props;
    private final Clock clock;

    /** Hash de referencia para igualar el tiempo de respuesta con correos inexistentes. */
    private final String dummyHash;

    AuthService(
            UserRepository users,
            VerificationTokenRepository verificationTokens,
            PasswordResetTokenRepository passwordResetTokens,
            ActiveSessionRepository activeSessions,
            RevokedTokenRepository revokedTokens,
            PasswordEncoder passwordEncoder,
            TokenService tokenService,
            ApplicationEventPublisher events,
            SruuProperties props,
            Clock clock) {
        this.users = users;
        this.verificationTokens = verificationTokens;
        this.passwordResetTokens = passwordResetTokens;
        this.activeSessions = activeSessions;
        this.revokedTokens = revokedTokens;
        this.passwordEncoder = passwordEncoder;
        this.tokenService = tokenService;
        this.events = events;
        this.props = props;
        this.clock = clock;
        this.dummyHash = passwordEncoder.encode("dummy-password-for-timing");
    }

    // ---------- HU-01 ----------

    @Transactional
    User register(String fullName, String rawEmail, String password) {
        final String email = InstitutionalEmail.normalize(rawEmail);
        if (!InstitutionalEmail.isValid(email)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_CONTENT, "INSTITUTIONAL_EMAIL_REQUIRED",
                    "Solo se aceptan correos @utez.edu.mx.");
        }
        if (!PasswordPolicy.isAcceptable(password)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "WEAK_PASSWORD",
                    "La contraseña debe tener entre 8 y 72 caracteres.");
        }
        if (users.existsByEmailIgnoreCase(email)) {
            throw emailTaken();
        }
        final User user = User.pending(email, fullName.trim(), passwordEncoder.encode(password), clock.instant());
        try {
            users.saveAndFlush(user);
        } catch (DataIntegrityViolationException e) {
            throw emailTaken(); // carrera entre dos registros simultáneos
        }
        issueVerification(user);
        return user;
    }

    // ---------- HU-02 ----------

    /**
     * Valida el código vigente de la cuenta. Solo sirve el último código
     * enviado, una vez, antes de vencer y con un máximo de intentos fallidos.
     * Correo desconocido, cuenta ya verificada y código incorrecto responden
     * igual para no revelar qué cuentas existen.
     */
    @Transactional(noRollbackFor = ApiException.class)
    User verify(String rawEmail, String code) {
        final User user = users.findByEmailIgnoreCase(InstitutionalEmail.normalize(rawEmail))
                .filter(u -> !u.isVerified())
                .orElseThrow(AuthService::invalidCode);
        final VerificationToken current = verificationTokens.findByUserNewestFirst(user.getId()).stream()
                .findFirst()
                .filter(t -> !t.isConsumed())
                .orElseThrow(AuthService::invalidCode);
        final Map<String, Object> email = Map.of("email", user.getEmail());
        final Instant now = clock.instant();
        if (current.isExpiredAt(now)) {
            throw new ApiException(HttpStatus.GONE, "TOKEN_EXPIRED", "Este código venció.", email);
        }
        final int maxAttempts = props.verification().maxAttempts();
        if (!current.matches(codeHash(user, code.trim()))) {
            current.registerFailedAttempt(maxAttempts, now);
            if (current.isLocked(maxAttempts)) {
                throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_ATTEMPTS",
                        "Demasiados intentos. Pide un código nuevo.", email);
            }
            throw invalidCode();
        }
        current.markUsed(now);
        user.markVerified(now);
        return user;
    }

    /**
     * Responde igual exista o no la cuenta (no revela correos registrados).
     * Invalida los códigos anteriores y respeta un tiempo de espera.
     */
    @Transactional
    void resend(String rawEmail) {
        final String email = InstitutionalEmail.normalize(rawEmail);
        final User user = users.findByEmailIgnoreCase(email).orElse(null);
        if (user == null || user.isVerified()) {
            return;
        }
        final var existing = verificationTokens.findByUserNewestFirst(user.getId());
        final Instant now = clock.instant();
        final Duration cooldown = props.verification().resendCooldown();
        if (!existing.isEmpty() && Duration.between(existing.getFirst().getCreatedAt(), now).compareTo(cooldown) < 0) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "RATE_LIMITED",
                    "Ya te mandamos un código hace poco. Espera un minuto.");
        }
        existing.forEach(t -> t.revoke(now));
        issueVerification(user);
    }

    // ---------- HU-28 ----------

    /** Siempre responde igual: no revela si el correo está registrado. */
    @Transactional
    void requestPasswordReset(String rawEmail) {
        final User user = users.findByEmailIgnoreCase(InstitutionalEmail.normalize(rawEmail)).orElse(null);
        if (user == null || user.getDeletedAt() != null) return;
        final Instant now = clock.instant();
        passwordResetTokens.findByUserNewestFirst(user.getId()).forEach(t -> t.revoke(now));
        final String code = "%06d".formatted(RANDOM.nextInt(1_000_000));
        passwordResetTokens.save(PasswordResetToken.issue(
                user, codeHash(user, code), now, now.plus(props.passwordReset().ttl())));
        events.publishEvent(new PasswordResetRequested(user.getEmail(), user.getFullName(), code));
    }

    /** Código de un solo uso: al confirmar se cierran todas las sesiones. */
    @Transactional
    void confirmPasswordReset(String rawEmail, String code, String newPassword) {
        final User user = users.findByEmailIgnoreCase(InstitutionalEmail.normalize(rawEmail))
                .filter(u -> u.getDeletedAt() == null)
                .orElseThrow(AuthService::invalidResetCode);
        final PasswordResetToken current = passwordResetTokens.findByUserNewestFirst(user.getId()).stream()
                .findFirst()
                .filter(t -> !t.isConsumed())
                .orElseThrow(AuthService::invalidResetCode);
        final Instant now = clock.instant();
        final Map<String, Object> email = Map.of("email", user.getEmail());
        if (current.isExpiredAt(now)) {
            throw new ApiException(HttpStatus.GONE, "RESET_TOKEN_EXPIRED",
                    "Este código venció. Pide uno nuevo.", email);
        }
        if (!current.matches(codeHash(user, code.trim()))) {
            throw invalidResetCode();
        }
        if (!PasswordPolicy.isAcceptable(newPassword)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "WEAK_PASSWORD",
                    "La contraseña debe tener entre 8 y 72 caracteres.");
        }
        current.markUsed(now);
        user.replacePasswordHash(passwordEncoder.encode(newPassword));
        revokeAllSessions(user.getId(), now);
        events.publishEvent(new PasswordChanged(user.getEmail(), user.getFullName()));
    }

    // ---------- HU-03 ----------

    @Transactional
    Session login(String rawEmail, String password, String device) {
        final User user = users.findByEmailIgnoreCase(InstitutionalEmail.normalize(rawEmail)).orElse(null);
        final boolean matches = passwordEncoder.matches(password, user == null ? dummyHash : user.getPasswordHash());
        if (user == null || !matches) {
            security.warn("Inicio de sesión fallido para {} ({})",
                    RequestContext.maskEmail(InstitutionalEmail.normalize(rawEmail)),
                    user == null ? "cuenta inexistente" : "contraseña incorrecta");
            // Mismo código y mensaje para correo inexistente y contraseña incorrecta.
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "Correo o contraseña incorrectos.");
        }
        if (!user.isVerified()) {
            security.info("Inicio de sesión rechazado: la cuenta {} no está verificada", user.getId());
            throw new ApiException(HttpStatus.FORBIDDEN, "EMAIL_NOT_VERIFIED",
                    "Tu cuenta aún no está verificada.", Map.of("email", user.getEmail()));
        }
        final TokenService.IssuedToken token = tokenService.issue(user);
        security.info("Inicio de sesión de la cuenta {} (sesión {})", user.getId(), token.jti());
        final String safeDevice = device == null || device.isBlank()
                ? "Dispositivo"
                : device.trim();
        activeSessions.save(ActiveSession.issue(
                user, token.jti(), safeDevice.length() > 120 ? safeDevice.substring(0, 120) : safeDevice,
                clock.instant(), token.expiresAt()));
        return new Session(token.value(), token.expiresAt(), user);
    }

    @Transactional
    void logout(String jti, Instant expiresAt) {
        if (jti == null) return;
        security.info("Cierre de sesión {}", jti);
        if (!revokedTokens.existsById(jti)) {
            revokedTokens.save(new RevokedToken(jti, expiresAt));
        }
        activeSessions.findByJti(jti).ifPresent(s -> s.revoke(clock.instant()));
    }

    @Transactional(readOnly = true)
    User currentUser(UUID userId) {
        return users.findById(userId).orElseThrow(() ->
                new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_INVALID", "La sesión ya no es válida."));
    }

    /** Las entradas vencidas ya no hacen falta: el JWT expiró por sí solo. */
    @Scheduled(cron = "0 15 3 * * *")
    void purgeExpiredRevocations() {
        revokedTokens.deleteExpired(clock.instant());
    }

    // ---------- helpers ----------

    private void issueVerification(User user) {
        final String code = "%06d".formatted(RANDOM.nextInt(1_000_000));
        final Instant now = clock.instant();
        verificationTokens.save(VerificationToken.issue(
                user, codeHash(user, code), now, now.plus(props.verification().ttl())));
        events.publishEvent(new VerificationRequested(user.getEmail(), user.getFullName(), code));
    }

    /** El hash incluye la cuenta: el mismo código en otra cuenta no coincide. */
    private static String codeHash(User user, String code) {
        return sha256(user.getId() + ":" + code);
    }

    private static ApiException invalidCode() {
        return new ApiException(HttpStatus.BAD_REQUEST, "TOKEN_INVALID",
                "El código de verificación no es válido o ya expiró.");
    }

    private static ApiException emailTaken() {
        return new ApiException(HttpStatus.CONFLICT, "EMAIL_ALREADY_REGISTERED",
                "Ya existe una cuenta con este correo.");
    }

    static ApiException invalidResetCode() {
        return new ApiException(HttpStatus.BAD_REQUEST, "RESET_TOKEN_INVALID",
                "El código de recuperación no es válido o ya expiró.");
    }

    /** Cierra una sesión concreta sin afectar a las demás. */
    @Transactional
    public void revokeSession(UUID userId, UUID sessionId, Instant now) {
        final ActiveSession session = activeSessions.findById(sessionId)
                .filter(s -> s.getUserId().equals(userId))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "SESSION_NOT_FOUND",
                        "No existe esa sesión."));
        revokeOne(session, now);
    }

    /** Cierra sesiones activas y mete su jti en la lista de revocados. */
    public void revokeAllSessions(UUID userId, Instant now) {
        for (ActiveSession session : activeSessions.findAllByUser(userId)) {
            revokeOne(session, now);
        }
        passwordResetTokens.findByUserNewestFirst(userId).forEach(t -> t.revoke(now));
    }

    /** El cambio de clave conserva la sesión actual y cierra las demás (HU-29). */
    public void revokeOtherSessions(UUID userId, String currentJti, Instant now) {
        for (ActiveSession session : activeSessions.findAllByUser(userId)) {
            if (currentJti == null || !currentJti.equals(session.getJti())) {
                revokeOne(session, now);
            }
        }
    }

    private void revokeOne(ActiveSession session, Instant now) {
        if (!session.isRevoked()) {
            session.revoke(now);
            if (!revokedTokens.existsById(session.getJti())) {
                revokedTokens.save(new RevokedToken(session.getJti(), session.getExpiresAt()));
            }
        }
    }

    static String sha256(String value) {
        try {
            final byte[] digest = MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
