package mx.edu.utez.sruu.rental;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface RentalRepository extends JpaRepository<Rental, UUID> {

    @Query("select r from Rental r where r.renterId = :renterId and r.status in :statuses")
    List<Rental> findCompletedByRenter(UUID renterId, List<Rental.Status> statuses);

    @Query("select r from Rental r where r.ownerId = :ownerId and r.status in :statuses")
    List<Rental> findCompletedByOwner(UUID ownerId, List<Rental.Status> statuses);

    /** RN-04: otra renta del artículo ocupa parte del lapso [start, end). */
    @Query("""
            select count(r) > 0 from Rental r
            where r.listingId = :listingId and r.status in :statuses
              and coalesce(r.startAt, r.createdAt) < :end and r.dueAt > :start
            """)
    boolean overlaps(UUID listingId, Collection<Rental.Status> statuses, Instant start, Instant end);

    /** HU-11: publicaciones ocupadas en el lapso consultado. */
    @Query("""
            select distinct r.listingId from Rental r
            where r.status in :statuses
              and coalesce(r.startAt, r.createdAt) < :end and r.dueAt > :start
            """)
    List<UUID> busyListingIds(Collection<Rental.Status> statuses, Instant start, Instant end);

    boolean existsByListingIdAndStatusIn(UUID listingId, Collection<Rental.Status> statuses);

    List<Rental> findByListingIdAndStatusIn(UUID listingId, Collection<Rental.Status> statuses);

    List<Rental> findByRenterIdOrderByCreatedAtDesc(UUID renterId);

    List<Rental> findByOwnerIdOrderByCreatedAtDesc(UUID ownerId);

    List<Rental> findByOwnerIdAndStatusOrderByCreatedAtDesc(UUID ownerId, Rental.Status status);

    List<Rental> findByRenterIdAndPaidAtIsNotNullOrderByPaidAtDesc(UUID renterId);

    List<Rental> findByStatusInOrderByCreatedAtAsc(Collection<Rental.Status> statuses);

    Optional<Rental> findByQrToken(UUID token);

    Optional<Rental> findByReturnQrToken(UUID token);
}
