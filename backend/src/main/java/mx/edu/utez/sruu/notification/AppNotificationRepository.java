package mx.edu.utez.sruu.notification;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface AppNotificationRepository extends JpaRepository<AppNotification, UUID> {

    @Query("select n from AppNotification n where n.user.id = :userId order by n.createdAt desc")
    List<AppNotification> findByUserNewestFirst(UUID userId);
}
