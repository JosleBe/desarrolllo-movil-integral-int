package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Reporte de mensaje enviado a moderación (HU-42, HU-46). */
@Entity
@Table(name = "chat_reports")
public class ChatReport {

    public enum Status { PENDING, RESOLVED, DISMISSED }

    @Id
    private UUID id;

    @Column(name = "conversation_id", nullable = false)
    private UUID conversationId;

    @Column(name = "message_id", nullable = false)
    private UUID messageId;

    @Column(name = "reporter_id", nullable = false)
    private UUID reporterId;

    @Column(nullable = false, length = 500)
    private String reason;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private Status status;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected ChatReport() {}

    public static ChatReport issue(
            UUID conversationId, UUID messageId, UUID reporterId, String reason, Instant now) {
        final ChatReport report = new ChatReport();
        report.id = UUID.randomUUID();
        report.conversationId = conversationId;
        report.messageId = messageId;
        report.reporterId = reporterId;
        report.reason = reason;
        report.status = Status.PENDING;
        report.createdAt = now;
        return report;
    }

    public UUID getId() { return id; }
    public UUID getConversationId() { return conversationId; }
    public UUID getMessageId() { return messageId; }
    public UUID getReporterId() { return reporterId; }
    public String getReason() { return reason; }
    public Status getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
}
