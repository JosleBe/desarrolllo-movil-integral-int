package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

/** Mensaje de una conversación (HU-42). */
@Entity
@Table(name = "chat_messages")
public class ChatMessage {

    @Id
    private UUID id;

    @Column(name = "conversation_id", nullable = false)
    private UUID conversationId;

    @Column(name = "sender_id", nullable = false)
    private UUID senderId;

    @Column(name = "sender_name", nullable = false, length = 120)
    private String senderName;

    @Column(nullable = false, length = 1000)
    private String body;

    @Column(name = "sent_at", nullable = false)
    private Instant sentAt;

    @Column(name = "read_at")
    private Instant readAt;

    protected ChatMessage() {}

    public static ChatMessage issue(
            UUID conversationId, UUID senderId, String senderName, String body, Instant now) {
        final ChatMessage message = new ChatMessage();
        message.id = UUID.randomUUID();
        message.conversationId = conversationId;
        message.senderId = senderId;
        message.senderName = senderName;
        message.body = body;
        message.sentAt = now;
        return message;
    }

    public UUID getId() { return id; }
    public UUID getConversationId() { return conversationId; }
    public UUID getSenderId() { return senderId; }
    public String getSenderName() { return senderName; }
    public String getBody() { return body; }
    public Instant getSentAt() { return sentAt; }
    public Instant getReadAt() { return readAt; }
}
