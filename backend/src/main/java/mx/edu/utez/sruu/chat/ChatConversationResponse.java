package mx.edu.utez.sruu.chat;

import java.time.Instant;
import java.util.UUID;

public record ChatConversationResponse(
        UUID id,
        UUID listingId,
        String listingTitle,
        UUID sellerId,
        String sellerName,
        UUID renterId,
        String renterName,
        ChatConversation.Status status,
        Instant createdAt) {

    static ChatConversationResponse of(ChatConversation conversation) {
        return new ChatConversationResponse(
                conversation.getId(),
                conversation.getListingId(),
                conversation.getListingTitle(),
                conversation.getSellerId(),
                conversation.getSellerName(),
                conversation.getRenterId(),
                conversation.getRenterName(),
                conversation.getStatus(),
                conversation.getCreatedAt());
    }
}
