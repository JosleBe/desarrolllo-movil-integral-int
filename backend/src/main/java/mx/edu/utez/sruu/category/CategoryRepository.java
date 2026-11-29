package mx.edu.utez.sruu.category;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface CategoryRepository extends JpaRepository<Category, UUID> {

    @Query("select c from Category c where c.active = true order by c.name")
    List<Category> findActive();

    @Query("select c from Category c order by c.name")
    List<Category> findAllSorted();

    Optional<Category> findByNameIgnoreCase(String name);

    Optional<Category> findBySlug(String slug);
}
