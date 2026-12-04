package mx.edu.utez.sruu.rental;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface RentalEventRepository extends JpaRepository<RentalEvent, UUID> {

    @Query("select e from RentalEvent e where e.rentalId = :rentalId order by e.seq")
    List<RentalEvent> history(UUID rentalId);
}
