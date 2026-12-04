package mx.edu.utez.sruu.chat;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.Listing;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.user.UserService;

/** Mensajería Vendedor-Rentador: solo con solicitud/renta activa (HU-42). */
@Service
public class ChatService {

    private static final List<String> ACTIVE_STATUSES = List.of(
            "PENDING_APPROVAL", "APPROVED", "REQUESTED", "PAID", "CONFIRMED", "IN_RECEPTION",
            "DELIVERED", "ON_RENT", "RETURNED");

    private final ChatConversationRepository conversations;
    private final ChatMessageRepository messages;
    private final ChatReportRepository reports;
    private final ChatRentalRepository rentals;
    private final ListingRepository listings;
    private final AuditService audit;
    private final NotificationService notifications;
    private final UserService userService;
    private final SimpMessagingTemplate broker;
    private final Clock clock;

    public ChatService(
            ChatConversationRepository conversations,
            ChatMessageRepository messages,
            ChatReportRepository reports,
            ChatRentalRepository rentals,
            ListingRepository listings,
            AuditService audit,
            NotificationService notifications,
            UserService userService,
            SimpMessagingTemplate broker,
            Clock clock) {
        this.conversations = conversations;
        this.messages = messages;
        this.reports = reports;
        this.rentals = rentals;
        this.listings = listings;
        this.audit = audit;
        this.notifications = notifications;
        this.userService = userService;
        this.broker = broker;
        this.clock = clock;
    }

    @Transactional
    public ChatConversationResponse open(UUID userId, UUID listingId) {
        final Listing listing = listings.findById(listingId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND", "No existe esa publicación."));
        if (listing.getOwnerId() == null) {
            throw new ApiException(HttpStatus.CONFLICT, "CHAT_NOT_AVAILABLE",
                    "La publicación no tiene vendedor asociado.");
        }
        final boolean seller = listing.getOwnerId().equals(userId);
        final UUID renterId;
        if (seller) {
            renterId = rentals
                    .findFirstByListingIdAndStatusInOrderByCreatedAtDesc(listingId, ACTIVE_STATUSES)
                    .map(ChatRental::getRenterId)
                    .orElseThrow(ChatService::notAvailable);
        } else {
            if (!rentals.existsByListingIdAndRenterIdAndStatusIn(listingId, userId, ACTIVE_STATUSES)) {
                throw notAvailable();
            }
            renterId = userId;
        }
        return openConversation(listing, renterId);
    }

    /** Abre (o recupera) el chat de una renta concreta, para Vendedor o Rentador. */
    @Transactional
    public ChatConversationResponse openForRental(UUID userId, UUID rentalId) {
        final ChatRental rental = rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
        if (!userId.equals(rental.getRenterId()) && !userId.equals(rental.getOwnerId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "CHAT_FORBIDDEN",
                    "Solo el Vendedor o el Rentador pueden abrir este chat.");
        }
        if (rental.getRenterId() == null || rental.getRenterId().equals(rental.getOwnerId())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "CHAT_WITH_SELF",
                    "No puedes chatear contigo mismo.");
        }
        if (!ACTIVE_STATUSES.contains(rental.getStatus())) {
            throw notAvailable();
        }
        final Listing listing = listings.findById(rental.getListingId()).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND", "No existe esa publicación."));
        return openConversation(listing, rental.getRenterId());
    }

    private ChatConversationResponse openConversation(Listing listing, UUID renterId) {
        final ChatConversation conversation = conversations
                .findByListingIdAndRenterId(listing.getId(), renterId)
                .orElseGet(() -> conversations.save(ChatConversation.open(
                        listing, renterId, userService.displayName(renterId), clock.instant())));
        if (conversation.getStatus() == ChatConversation.Status.CLOSED) {
            throw new ApiException(HttpStatus.CONFLICT, "CHAT_CLOSED", "Esta conversación ya fue cerrada.");
        }
        return ChatConversationResponse.of(conversation);
    }

    private static ApiException notAvailable() {
        return new ApiException(HttpStatus.CONFLICT, "CHAT_NOT_AVAILABLE",
                "El chat solo existe mientras haya una solicitud o renta activa.");
    }

    @Transactional(readOnly = true)
    public List<ChatConversationResponse> list(UUID userId) {
        return conversations.forUser(userId).stream()
                .map(ChatConversationResponse::of)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<ChatMessageResponse> history(UUID userId, UUID conversationId) {
        participant(conversationId, userId);
        return messages.findByConversationIdOrderBySentAtAsc(conversationId).stream()
                .map(ChatMessageResponse::of)
                .toList();
    }

    @Transactional
    public ChatMessageResponse send(UUID userId, UUID conversationId, String body) {
        final ChatConversation conversation = participant(conversationId, userId);
        if (conversation.getStatus() == ChatConversation.Status.CLOSED) {
            throw new ApiException(HttpStatus.CONFLICT, "CHAT_CLOSED", "Esta conversación ya fue cerrada.");
        }
        final String text = body == null ? "" : body.trim();
        if (text.isEmpty() || text.length() > 1000) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_MESSAGE",
                    "El mensaje debe tener entre 1 y 1000 caracteres.");
        }
        final ChatMessage message = messages.save(ChatMessage.issue(
                conversationId, userId, userService.displayName(userId), text, clock.instant()));
        final ChatMessageResponse response = ChatMessageResponse.of(message);
        broker.convertAndSend("/topic/chat/" + conversationId, response);
        return response;
    }

    @Transactional
    public ChatReportResponse report(
            UUID userId, UUID conversationId, UUID messageId, String reason) {
        final ChatConversation conversation = participant(conversationId, userId);
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED", "Indica el motivo del reporte.");
        }
        final ChatMessage message = messages.findById(messageId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "MESSAGE_NOT_FOUND", "No existe ese mensaje."));
        if (!conversationId.equals(message.getConversationId())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "MESSAGE_OUT_OF_CONVERSATION",
                    "El mensaje no pertenece a esta conversación.");
        }
        final String trimmed = reason.trim();
        final ChatReport report = reports.save(ChatReport.issue(
                conversationId, messageId, userId, trimmed, clock.instant()));
        audit.record(userId, AuditAction.MESSAGE_REPORTED, "CHAT_MESSAGE",
                messageId.toString(), null, "PENDING", trimmed);
        notifications.notifyAdmins("Reporte de mensaje",
                "Mensaje de " + message.getSenderName() + " reportado: " + trimmed);
        return ChatReportResponse.of(report);
    }

    @Transactional
    public ChatConversationResponse close(UUID adminId, UUID conversationId) {
        userService.requirePermission(adminId, PermissionCodes.CHAT_MODERATE);
        final ChatConversation conversation = conversations.findById(conversationId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "CHAT_NOT_FOUND", "No existe esa conversación."));
        conversation.close(clock.instant());
        return ChatConversationResponse.of(conversation);
    }

    private ChatConversation participant(UUID conversationId, UUID userId) {
        return conversations.findForParticipant(conversationId, userId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "CHAT_NOT_FOUND",
                        "No existe esa conversación o no eres participante."));
    }
}
