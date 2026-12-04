package mx.edu.utez.sruu.audit;

import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.data.jpa.repository.Query;

public interface AuditRepository
        extends JpaRepository<AuditEntry, UUID>, JpaSpecificationExecutor<AuditEntry> {

    @Query("select a from AuditEntry a order by a.createdAt desc")
    List<AuditEntry> newestFirst();

    @Query("select a from AuditEntry a where a.action = :action order by a.createdAt desc")
    List<AuditEntry> byAction(AuditAction action);
}
