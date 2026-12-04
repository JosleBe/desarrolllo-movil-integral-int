package mx.edu.utez.sruu.report;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;
import mx.edu.utez.sruu.user.UserService;

@Service
public class ReportService {

    private final ReportRepository reports;
    private final AuditService audit;
    private final NotificationService notifications;
    private final UserService userService;
    private final Clock clock;

    public ReportService(
            ReportRepository reports,
            AuditService audit,
            NotificationService notifications,
            UserService userService,
            Clock clock) {
        this.reports = reports;
        this.audit = audit;
        this.notifications = notifications;
        this.userService = userService;
        this.clock = clock;
    }

    @Transactional
    public ReportResponse create(
            UUID actorId, ReportType type, UUID targetId, String reason) {
        return create(actorId, type, targetId, null, reason);
    }

    @Transactional
    public ReportResponse create(
            UUID actorId, ReportType type, UUID targetId, String targetLabel, String reason) {
        if (targetId == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "TARGET_REQUIRED",
                    "Indica el objetivo del reporte.");
        }
        final String trimmed = reason == null ? "" : reason.trim();
        if (trimmed.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED",
                    "Indica el motivo del reporte.");
        }
        final String label = targetLabel == null || targetLabel.isBlank()
                ? null : targetLabel.trim();
        final Report report = reports.save(Report.issue(
                actorId, type, targetId, label, trimmed, clock.instant()));
        audit.record(actorId, AuditAction.REPORT_CREATED, "REPORT", report.getId().toString(),
                null, ReportStatus.PENDING.name(), trimmed);
        notifications.notifyAdmins(
                "Nuevo reporte de " + type.name().toLowerCase(),
                "Revisa el reporte contra " + targetId + ". Motivo: " + trimmed,
                NotificationType.REPORT_CREATED,
                "REPORT",
                report.getId());
        return response(report);
    }

    @Transactional(readOnly = true)
    public List<ReportResponse> list(UUID adminId) {
        userService.requirePermission(adminId, PermissionCodes.REPORT_MODERATE);
        return reports.findAllByOrderByCreatedAtDesc().stream().map(this::response).toList();
    }

    private ReportResponse response(Report report) {
        return ReportResponse.of(report, userService.displayName(report.getReporterId()));
    }

    @Transactional
    public ReportResponse resolve(UUID adminId, UUID reportId, ReportStatus status) {
        userService.requirePermission(adminId, PermissionCodes.REPORT_MODERATE);
        if (status == null || status == ReportStatus.PENDING) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS",
                    "El estado debe ser RESOLVED o DISMISSED.");
        }
        final Report report = reports.findById(reportId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "REPORT_NOT_FOUND", "No existe ese reporte."));
        final ReportStatus previous = report.getStatus();
        report.resolve(status, clock.instant());
        audit.record(adminId, AuditAction.REPORT_RESOLVED, "REPORT", reportId.toString(),
                previous.name(), status.name(), null);
        return response(report);
    }
}
