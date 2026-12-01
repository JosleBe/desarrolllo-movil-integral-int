package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface ListingRepository extends JpaRepository<Listing, UUID> {

    @Query("select l from Listing l where l.status = :status and l.featured = true order by l.title")
    List<Listing> findFeatured(ListingStatus status);

    @Query("select l from Listing l where l.status = :status and l.category = :category "
            + "and l.id <> :id order by l.title")
    List<Listing> findRelated(ListingStatus status, String category, UUID id);

    @Query("select l from Listing l where l.status = :status and l.id <> :id order by l.title")
    List<Listing> findOthers(ListingStatus status, UUID id);

    /** HU-33: todos los filtros son opcionales y se combinan con AND. */
    @Query("""
            select l from Listing l
            where l.status = :status
              and (:category is null or l.category = :category)
              and (:minPrice is null or l.minPrice >= :minPrice)
              and (:maxPrice is null or l.minPrice <= :maxPrice)
              and (:available = false or l.available = true)
              and (:q is null or lower(l.title) like lower(concat('%', cast(:q as string), '%'))
                   or lower(l.description) like lower(concat('%', cast(:q as string), '%')))
            order by l.title
            """)
    List<Listing> search(
            ListingStatus status,
            String category,
            BigDecimal minPrice,
            BigDecimal maxPrice,
            boolean available,
            String q);

    long countByCategoryAndStatus(String category, ListingStatus status);

    @Query("select l from Listing l where l.owner.id = :ownerId "
            + "and l.status in :statuses order by l.title")
    List<Listing> findMine(UUID ownerId, Collection<ListingStatus> statuses);

    List<Listing> findAllByOrderByTitleAsc();
}
