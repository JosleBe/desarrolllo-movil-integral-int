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
        Instant resolvedAt) {

    static ReportResponse of(Report report) {
        return new ReportResponse(
                report.getId(),
                report.getType(),
                report.getTargetId(),
                report.getReason(),
                report.getStatus(),
                report.getCreatedAt(),
                report.getResolvedAt());
    }
}
