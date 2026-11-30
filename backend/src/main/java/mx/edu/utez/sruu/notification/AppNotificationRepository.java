package mx.edu.utez.sruu.notification;

import java.util.List;
import java.util.UUID;

import java.time.Instant;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface AppNotificationRepository extends JpaRepository<AppNotification, UUID> {

    @Query("select n from AppNotification n where n.user.id = :userId order by n.createdAt desc")
    List<AppNotification> findByUserNewestFirst(UUID userId);

    @Query("select count(n) from AppNotification n "
            + "where n.user.id = :userId and n.readAt is null")
    long countUnread(UUID userId);

    @Modifying
    @Query("update AppNotification n set n.readAt = :now "
            + "where n.user.id = :userId and n.readAt is null")
    int markAllRead(UUID userId, Instant now);
}
