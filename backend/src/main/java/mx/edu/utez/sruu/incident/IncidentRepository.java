package mx.edu.utez.sruu.incident;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface IncidentRepository extends JpaRepository<Incident, UUID> {

    @Query("select i from Incident i order by i.createdAt desc")
    List<Incident> newestFirst();

    @Query("select i from Incident i where i.status = :status order by i.createdAt desc")
    List<Incident> byStatus(Incident.Status status);

    List<Incident> findByRentalIdOrderByCreatedAtDesc(UUID rentalId);
}
