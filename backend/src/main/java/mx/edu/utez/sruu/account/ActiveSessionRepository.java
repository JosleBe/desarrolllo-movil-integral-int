package mx.edu.utez.sruu.account;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface ActiveSessionRepository extends JpaRepository<ActiveSession, UUID> {

    @Query("select s from ActiveSession s where s.user.id = :userId and s.revokedAt is null "
            + "order by s.lastAccessAt desc")
    List<ActiveSession> findActiveByUser(UUID userId);

    @Query("select s from ActiveSession s where s.user.id = :userId")
    List<ActiveSession> findAllByUser(UUID userId);

    Optional<ActiveSession> findByJti(String jti);
}
