package mx.edu.utez.sruu.report;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Entity
@Table(name = "reports")
public class Report {

    @Id
    private UUID id;

    @Column(name = "reporter_id", nullable = false)
    private UUID reporterId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ReportType type;

    @Column(name = "target_id", nullable = false)
    private UUID targetId;

    @Column(nullable = false, columnDefinition = "text")
    private String reason;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private ReportStatus status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "resolved_at")
    private Instant resolvedAt;

    @Column(name = "target_label", length = 200)
    private String targetLabel;

    protected Report() {}

    public static Report issue(
            UUID reporterId, ReportType type, UUID targetId, String reason, Instant now) {
        return issue(reporterId, type, targetId, null, reason, now);
    }

    /** HU-46: {@code targetLabel} describe el objeto para la cola de moderación. */
    public static Report issue(
            UUID reporterId, ReportType type, UUID targetId, String targetLabel, String reason,
            Instant now) {
        final Report report = new Report();
        report.id = UUID.randomUUID();
        report.reporterId = reporterId;
        report.type = type;
        report.targetId = targetId;
        report.reason = reason;
        report.targetLabel = targetLabel;
        report.status = ReportStatus.PENDING;
        report.createdAt = now;
        return report;
    }

    public String getTargetLabel() {
        return targetLabel;
    }

    public UUID getReporterId() {
        return reporterId;
    }

    public UUID getId() {
        return id;
    }

    public ReportType getType() {
        return type;
    }

    public UUID getTargetId() {
        return targetId;
    }

    public String getReason() {
        return reason;
    }

    public ReportStatus getStatus() {
        return status;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getResolvedAt() {
        return resolvedAt;
    }

    public void resolve(ReportStatus status, Instant now) {
        this.status = status;
        this.resolvedAt = now;
    }
}
