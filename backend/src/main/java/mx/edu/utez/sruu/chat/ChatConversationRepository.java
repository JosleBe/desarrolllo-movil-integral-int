package mx.edu.utez.sruu.chat;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ChatConversationRepository extends JpaRepository<ChatConversation, UUID> {

    Optional<ChatConversation> findByListingIdAndRenterId(UUID listingId, UUID renterId);

    @Query("select c from ChatConversation c where c.id = :id "
            + "and (c.renterId = :userId or c.sellerId = :userId)")
    Optional<ChatConversation> findForParticipant(@Param("id") UUID id, @Param("userId") UUID userId);

    @Query("select c from ChatConversation c where c.renterId = :userId "
            + "or c.sellerId = :userId order by c.createdAt desc")
    List<ChatConversation> forUser(@Param("userId") UUID userId);
}
