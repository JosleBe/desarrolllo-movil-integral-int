package mx.edu.utez.sruu.chat;

import java.security.Principal;
import java.util.UUID;

import org.springframework.messaging.handler.annotation.DestinationVariable;
import org.springframework.messaging.handler.annotation.MessageMapping;
import org.springframework.messaging.handler.annotation.Payload;
import org.springframework.stereotype.Controller;

/** Entrada STOMP: /app/chat/{id}/send → /topic/chat/{id}. */
@Controller
class ChatSocketController {

    private final ChatService service;

    ChatSocketController(ChatService service) {
        this.service = service;
    }

    @MessageMapping("/chat/{conversationId}/send")
    void send(
            @DestinationVariable UUID conversationId,
            @Payload ChatController.SendRequest payload,
            Principal principal) {
        service.send(UUID.fromString(principal.getName()), conversationId, payload.body());
    }
}
