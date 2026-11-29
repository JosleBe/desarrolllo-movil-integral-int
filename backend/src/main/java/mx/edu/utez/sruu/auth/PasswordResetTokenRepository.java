package mx.edu.utez.sruu.auth;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

interface PasswordResetTokenRepository extends JpaRepository<PasswordResetToken, UUID> {

    @Query("select t from PasswordResetToken t where t.user.id = :userId order by t.createdAt desc")
    List<PasswordResetToken> findByUserNewestFirst(UUID userId);
}
