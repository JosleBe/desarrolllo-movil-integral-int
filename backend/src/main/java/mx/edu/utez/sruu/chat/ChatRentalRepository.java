package mx.edu.utez.sruu.chat;

import java.util.Collection;
import java.util.UUID;

import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ChatRentalRepository extends JpaRepository<ChatRental, UUID> {

    boolean existsByListingIdAndRenterIdAndStatusIn(
            UUID listingId, UUID renterId, Collection<String> statuses);

    boolean existsByListingIdAndStatusIn(UUID listingId, Collection<String> statuses);

    @Query("select r.renterId from ChatRental r where r.listingId = :listingId "
            + "order by r.createdAt desc")
    Optional<UUID> findRenterId(@Param("listingId") UUID listingId);
}
