package mx.edu.utez.sruu.user;

/** Permisos que el Administrador puede suspender o reactivar (HU-24/25). */
public enum ManagedPermission {
    RENTER(RoleCode.RENTADOR, "Rentador"),
    SELLER(RoleCode.VENDEDOR, "Vendedor");

    private final RoleCode role;
    private final String label;

    ManagedPermission(RoleCode role, String label) {
        this.role = role;
        this.label = label;
    }

    /** Rol que se otorga o se quita en {@code user_roles}. */
    public RoleCode role() {
        return role;
    }

    public String label() {
        return label;
    }
}
