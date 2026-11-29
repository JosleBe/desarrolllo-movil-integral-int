package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

public record ChatReportResponse(
        UUID id,
        UUID conversationId,
        UUID messageId,
        UUID reporterId,
        String reason,
        ChatReport.Status status,
        Instant createdAt) {

    static ChatReportResponse of(ChatReport report) {
        return new ChatReportResponse(
                report.getId(),
                report.getConversationId(),
                report.getMessageId(),
                report.getReporterId(),
                report.getReason(),
                report.getStatus(),
                report.getCreatedAt());
    }
}
