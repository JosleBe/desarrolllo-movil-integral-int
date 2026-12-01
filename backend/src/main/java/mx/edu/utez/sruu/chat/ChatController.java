package mx.edu.utez.sruu.chat;

import java.util.List;
import java.util.UUID;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

import mx.edu.utez.sruu.user.UserService;

/** API REST de chats; el tiempo real se entrega por STOMP (HU-42). */
@RestController
class ChatController {

    record SendRequest(@NotBlank @Size(max = 1000) String body) {}

    record ReportRequest(
            @NotNull UUID messageId,
            @NotBlank @Size(max = 500) String reason) {}

    private final ChatService service;
    private final UserService userService;

    ChatController(ChatService service, UserService userService) {
        this.service = service;
        this.userService = userService;
    }

    @PostMapping("/chat/listings/{listingId}/open")
    ChatConversationResponse open(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID listingId) {
        return service.open(subject(jwt), listingId);
    }

    @PostMapping("/chat/rentals/{rentalId}/open")
    ChatConversationResponse openForRental(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID rentalId) {
        return service.openForRental(subject(jwt), rentalId);
    }

    @GetMapping("/chat/conversations")
    List<ChatConversationResponse> list(@AuthenticationPrincipal Jwt jwt) {
        return service.list(subject(jwt));
    }

    @GetMapping("/chat/conversations/{id}/messages")
    List<ChatMessageResponse> history(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.history(subject(jwt), id);
    }

    @PostMapping("/chat/conversations/{id}/messages")
    ChatMessageResponse send(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody SendRequest body) {
        return service.send(subject(jwt), id, body.body());
    }

    /** HU-42/46: el reporte llega a moderación y a la bitácora. */
    @PostMapping("/chat/conversations/{id}/reports")
    ChatReportResponse report(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id,
            @Valid @RequestBody ReportRequest body) {
        return service.report(subject(jwt), id, body.messageId(), body.reason());
    }

    @PatchMapping("/admin/chat/{id}/close")
    ChatConversationResponse close(
            @AuthenticationPrincipal Jwt jwt,
            @PathVariable UUID id) {
        return service.close(subject(jwt), id);
    }

    private static UUID subject(Jwt jwt) {
        return UUID.fromString(jwt.getSubject());
    }
}
