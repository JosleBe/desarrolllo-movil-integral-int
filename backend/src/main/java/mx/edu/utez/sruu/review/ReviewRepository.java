package mx.edu.utez.sruu.review;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;

public interface ReviewRepository extends JpaRepository<Review, UUID> {

    boolean existsByRentalId(UUID rentalId);

    List<Review> findBySellerIdOrderByCreatedAtDesc(UUID sellerId);

    List<Review> findByListingIdOrderByCreatedAtDesc(UUID listingId);

    java.util.Optional<Review> findByRentalId(UUID rentalId);
}
