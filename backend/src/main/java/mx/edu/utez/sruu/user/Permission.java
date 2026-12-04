package mx.edu.utez.sruu.user;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

import org.hibernate.annotations.Immutable;

/** Acción protegida (tabla {@code permissions}); catálogo de solo lectura para la API. */
@Entity
@Immutable
@Table(name = "permissions")
public class Permission {

    @Id
    private Short id;

    @Column(nullable = false, length = 60)
    private String code;

    @Column(nullable = false, length = 30)
    private String module;

    @Column(nullable = false, length = 250)
    private String description;

    protected Permission() {}

    public Short getId() { return id; }
    public String getCode() { return code; }
    public String getModule() { return module; }
    public String getDescription() { return description; }
}
