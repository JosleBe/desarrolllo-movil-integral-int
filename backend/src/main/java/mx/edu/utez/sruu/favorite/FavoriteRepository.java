package mx.edu.utez.sruu.favorite;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface FavoriteRepository extends JpaRepository<Favorite, UUID> {

    @Query("select f from Favorite f where f.user.id = :userId")
    List<Favorite> findByUser(UUID userId);

    @Query("select f from Favorite f where f.user.id = :userId and f.listing.id = :listingId")
    Optional<Favorite> findOne(UUID userId, UUID listingId);
}
