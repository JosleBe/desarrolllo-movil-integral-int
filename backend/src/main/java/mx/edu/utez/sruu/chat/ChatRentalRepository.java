package mx.edu.utez.sruu.chat;

import java.util.Collection;
import java.util.UUID;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

public interface ChatRentalRepository extends JpaRepository<ChatRental, UUID> {

    boolean existsByListingIdAndRenterIdAndStatusIn(
            UUID listingId, UUID renterId, Collection<String> statuses);

    boolean existsByListingIdAndStatusIn(UUID listingId, Collection<String> statuses);

    Optional<ChatRental> findFirstByListingIdAndStatusInOrderByCreatedAtDesc(
            UUID listingId, Collection<String> statuses);
}
