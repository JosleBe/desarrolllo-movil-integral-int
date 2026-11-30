package mx.edu.utez.sruu.account;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface BalanceMovementRepository extends JpaRepository<BalanceMovement, UUID> {

    @Query("select m from BalanceMovement m where m.user.id = :userId order by m.createdAt desc")
    List<BalanceMovement> findByUserNewestFirst(UUID userId);

    @Query("select count(m) > 0 from BalanceMovement m "
            + "where m.rentalId = :rentalId and m.type = :type")
    boolean existsByRentalIdAndType(UUID rentalId, BalanceMovement.Type type);
}
