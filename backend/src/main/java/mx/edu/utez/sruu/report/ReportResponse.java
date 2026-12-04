package mx.edu.utez.sruu.report;

import java.time.Instant;
import java.util.UUID;

public record ReportResponse(
        UUID id,
        ReportType type,
        UUID targetId,
        String reason,
        ReportStatus status,
        Instant createdAt,
        Instant resolvedAt,
        String targetLabel,
        UUID reporterId,
        String reporterName) {

    static ReportResponse of(Report report, String reporterName) {
        return new ReportResponse(
                report.getId(),
                report.getType(),
                report.getTargetId(),
                report.getReason(),
                report.getStatus(),
                report.getCreatedAt(),
                report.getResolvedAt(),
                report.getTargetLabel(),
                report.getReporterId(),
                reporterName);
    }
}
