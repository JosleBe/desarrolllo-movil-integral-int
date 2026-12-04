package mx.edu.utez.sruu.user;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.Collection;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;

import jakarta.persistence.CascadeType;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.OneToMany;
import jakarta.persistence.Table;

@Entity
@Table(name = "users")
public class User {

    @Id
    private UUID id;

    @Column(nullable = false, length = 254)
    private String email;

    @Column(name = "full_name", nullable = false, length = 120)
    private String fullName;

    /** Hash BCrypt; la contraseña en claro nunca se persiste. */
    @Column(name = "password_hash", nullable = false, length = 100)
    private String passwordHash;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private AccountStatus status;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private UserRole role;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "verified_at")
    private Instant verifiedAt;

    /** HU-31: fecha de baja lógica de la cuenta. */
    @Column(name = "deleted_at")
    private Instant deletedAt;

    /** Dato de contacto editable (HU-04). */
    @Column(length = 20)
    private String phone;

    /**
     * Roles de la cuenta (tabla {@code user_roles}). Rentador y Vendedor son
     * independientes (RN-02); Recepción y Administrador son roles operativos.
     */
    @OneToMany(mappedBy = "user", cascade = CascadeType.ALL, orphanRemoval = true,
            fetch = FetchType.EAGER)
    private Set<RoleAssignment> roleAssignments = new HashSet<>();

    @Column(name = "credit_balance", nullable = false)
    private BigDecimal creditBalance;

    @Enumerated(EnumType.STRING)
    @Column(name = "guarantor_status", nullable = false, length = 20)
    private GuarantorStatus guarantorStatus;

    protected User() {}

    public static User pending(String email, String fullName, String passwordHash, Instant now) {
        final User user = new User();
        user.id = UUID.randomUUID();
        user.email = email;
        user.fullName = fullName;
        user.passwordHash = passwordHash;
        user.status = AccountStatus.PENDIENTE_VERIFICACION;
        user.role = UserRole.NINGUNO;
        user.createdAt = now;
        user.creditBalance = BigDecimal.ZERO;
        user.guarantorStatus = GuarantorStatus.NONE;
        return user;
    }

    /** HU-02: al verificar el correo la cuenta recibe el rol Usuario Base. */
    public void markVerified(Instant now) {
        this.status = AccountStatus.VERIFICADA;
        this.role = UserRole.USUARIO_BASE;
        this.verifiedAt = now;
    }

    public boolean isVerified() {
        return status == AccountStatus.VERIFICADA;
    }

    /** Sin Rentador ni Vendedor: perfil restringido de solo lectura (HU-04). */
    public boolean isRestricted() {
        return !isRenter() && !isSeller();
    }

    /** HU-04: el correo institucional nunca cambia; solo nombre y teléfono. */
    public void updateContact(String fullName, String phone) {
        if (fullName != null) {
            this.fullName = fullName;
        }
        if (phone != null) {
            this.phone = phone.isBlank() ? null : phone;
        }
    }

    public boolean hasRole(RoleCode code) {
        return roleAssignments.stream().anyMatch(a -> a.getRole().getCode() == code);
    }

    /** El permiso viene de cualquiera de los roles de la cuenta. */
    public boolean hasPermission(String permissionCode) {
        return roleAssignments.stream().anyMatch(a -> a.getRole().grants(permissionCode));
    }

    public Set<RoleCode> roleCodes() {
        final Set<RoleCode> codes = new HashSet<>();
        roleAssignments.forEach(a -> codes.add(a.getRole().getCode()));
        return codes;
    }

    /** Otorga un rol sin tocar los demás (RN-02). No hace nada si ya lo tiene. */
    public void grantRole(Role role, UUID grantedBy, Instant now) {
        if (!hasRole(role.getCode())) {
            roleAssignments.add(new RoleAssignment(this, role, grantedBy, now));
        }
    }

    /** Quita un rol sin tocar los demás (RN-02). */
    public void revokeRole(RoleCode code) {
        roleAssignments.removeIf(a -> a.getRole().getCode() == code);
    }

    /** Deja exactamente estos roles. Solo para datos de demostración. */
    public void replaceRoles(Collection<Role> roles, Instant now) {
        roleAssignments.removeIf(a -> roles.stream().noneMatch(r -> r.getCode() == a.getRole().getCode()));
        roles.forEach(r -> grantRole(r, null, now));
    }

    public void adjustCredit(BigDecimal amount) {
        if (amount == null || amount.signum() == 0) {
            return;
        }
        final BigDecimal next = currentBalance().add(amount);
        if (next.signum() < 0) {
            throw new IllegalArgumentException("Saldo insuficiente.");
        }
        this.creditBalance = next;
    }

    public BigDecimal currentBalance() {
        return creditBalance == null ? BigDecimal.ZERO : creditBalance;
    }

    public GuarantorStatus getGuarantorStatus() {
        return guarantorStatus;
    }

    public void setGuarantorStatus(GuarantorStatus guarantorStatus) {
        this.guarantorStatus = guarantorStatus;
    }

    /** Solo para datos de demostración. */
    public void replacePasswordHash(String passwordHash) {
        this.passwordHash = passwordHash;
    }

    /** HU-31: anonimiza la cuenta en vez de borrarla (historial y auditoría). */
    public void anonymize(String email, String fullName, String passwordHash, Instant now) {
        this.email = email;
        this.fullName = fullName;
        this.passwordHash = passwordHash;
        this.deletedAt = now;
        this.phone = null;
        this.roleAssignments.clear();
    }

    public UUID getId() {
        return id;
    }

    public String getEmail() {
        return email;
    }

    public String getFullName() {
        return fullName;
    }

    public String getPasswordHash() {
        return passwordHash;
    }

    public AccountStatus getStatus() {
        return status;
    }

    public UserRole getRole() {
        return role;
    }

    public String getPhone() {
        return phone;
    }

    public boolean isRenter() {
        return hasRole(RoleCode.RENTADOR);
    }

    public boolean isSeller() {
        return hasRole(RoleCode.VENDEDOR);
    }

    public boolean isReception() {
        return hasRole(RoleCode.RECEPCION);
    }

    public boolean isAdmin() {
        return hasRole(RoleCode.ADMIN);
    }

    public Instant getDeletedAt() {
        return deletedAt;
    }

    public BigDecimal getCreditBalance() {
        return currentBalance();
    }
}
