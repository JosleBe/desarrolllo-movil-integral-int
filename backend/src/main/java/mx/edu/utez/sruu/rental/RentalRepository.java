package mx.edu.utez.sruu.rental;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface RentalRepository extends JpaRepository<Rental, UUID> {

    @Query("select r from Rental r where r.renterId = :renterId and r.status in :statuses")
    List<Rental> findCompletedByRenter(UUID renterId, List<Rental.Status> statuses);

    @Query("select r from Rental r where r.ownerId = :ownerId and r.status in :statuses")
    List<Rental> findCompletedByOwner(UUID ownerId, List<Rental.Status> statuses);
}
