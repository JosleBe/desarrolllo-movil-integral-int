package mx.edu.utez.sruu.incident;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Reporte de daño, demora, faltante o no entrega sobre una renta (HU-22, HU-23). */
@Entity
@Table(name = "incidents")
public class Incident {

    public enum Type { DAMAGE, DELAY, MISSING, NOT_DELIVERED }

    public enum Status { OPEN, IN_REVIEW, RESOLVED }

    @Id
    private UUID id;

    @Column(name = "rental_id")
    private UUID rentalId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private Status status;

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    private Type type;

    @Column(length = 1000)
    private String description;

    @Column(name = "reported_by")
    private UUID reportedBy;

    @Column(name = "reporter_name", length = 120)
    private String reporterName;

    @Column(length = 1000)
    private String resolution;

    @Column(name = "resolved_by")
    private UUID resolvedBy;

    @Column(name = "resolved_at")
    private Instant resolvedAt;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "updated_at")
    private Instant updatedAt;

    protected Incident() {}

    static Incident report(
            UUID rentalId, Type type, String description, UUID reporterId, String reporterName,
            Instant now) {
        final Incident incident = new Incident();
        incident.id = UUID.randomUUID();
        incident.rentalId = rentalId;
        incident.type = type;
        incident.description = description;
        incident.reportedBy = reporterId;
        incident.reporterName = reporterName;
        incident.status = Status.OPEN;
        incident.createdAt = now;
        return incident;
    }

    void review(Instant now) {
        this.status = Status.IN_REVIEW;
        this.updatedAt = now;
    }

    void resolve(String resolution, UUID adminId, Instant now) {
        this.status = Status.RESOLVED;
        this.resolution = resolution;
        this.resolvedBy = adminId;
        this.resolvedAt = now;
        this.updatedAt = now;
    }

    public boolean isOpen() {
        return status != Status.RESOLVED;
    }

    public UUID getId() { return id; }
    public UUID getRentalId() { return rentalId; }
    public Status getStatus() { return status; }
    public Type getType() { return type; }
    public String getDescription() { return description; }
    public UUID getReportedBy() { return reportedBy; }
    public String getReporterName() { return reporterName; }
    public String getResolution() { return resolution; }
    public Instant getResolvedAt() { return resolvedAt; }
    public Instant getCreatedAt() { return createdAt; }
    public Instant getUpdatedAt() { return updatedAt; }
}
