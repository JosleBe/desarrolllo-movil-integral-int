package mx.edu.utez.sruu.category;

import java.time.Clock;
import java.util.List;
import java.util.Locale;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.listing.ListingRepository;
import mx.edu.utez.sruu.listing.ListingStatus;
import mx.edu.utez.sruu.user.UserService;

/** CRUD de categorías con baja lógica y bitácora (HU-48), conteo (HU-34). */
@Service
public class CategoryService {

    public record CategoryCount(
            UUID id,
            String name,
            String slug,
            String description,
            boolean active,
            long count) {}

    private final CategoryRepository categories;
    private final ListingRepository listings;
    private final AuditService audit;
    private final UserService userService;
    private final Clock clock;

    public CategoryService(
            CategoryRepository categories,
            ListingRepository listings,
            AuditService audit,
            UserService userService,
            Clock clock) {
        this.categories = categories;
        this.listings = listings;
        this.audit = audit;
        this.userService = userService;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<CategoryCount> forCatalog() {
        return counts(categories.findActive());
    }

    @Transactional(readOnly = true)
    public List<CategoryCount> forAdmin() {
        return counts(categories.findAllSorted());
    }

    @Transactional
    public Category create(UUID adminId, String name, String slug, String description) {
        userService.requirePermission(adminId, PermissionCodes.CATEGORY_MANAGE);
        final String trimmedName = requireText(name, "name");
        final String trimmedSlug = normalizeSlug(slug, trimmedName);
        if (categories.findByNameIgnoreCase(trimmedName).isPresent()
                || categories.findBySlug(trimmedSlug).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "CATEGORY_EXISTS", "Ya existe esa categoría.");
        }
        final Category category = Category.create(
                trimmedName, trimmedSlug, trimToNull(description), clock.instant());
        categories.save(category);
        audit.record(adminId, AuditAction.CATEGORY_CREATED, "CATEGORY",
                category.getId().toString(), null, "Activa", null);
        return category;
    }

    @Transactional
    public Category update(UUID adminId, UUID id, String name, String slug, String description) {
        userService.requirePermission(adminId, PermissionCodes.CATEGORY_MANAGE);
        final Category category = find(id);
        final String trimmedName = requireText(name, "name");
        final String trimmedSlug = normalizeSlug(slug, trimmedName);
        categories.findByNameIgnoreCase(trimmedName)
                .filter(other -> !other.getId().equals(id))
                .ifPresent(other -> {
                    throw new ApiException(HttpStatus.CONFLICT, "CATEGORY_EXISTS", "Ya existe esa categoría.");
                });
        categories.findBySlug(trimmedSlug)
                .filter(other -> !other.getId().equals(id))
                .ifPresent(other -> {
                    throw new ApiException(HttpStatus.CONFLICT, "CATEGORY_EXISTS", "Ya existe ese identificador.");
                });
        final String previous = category.getName() + " / " + category.getSlug();
        category.update(trimmedName, trimmedSlug, trimToNull(description));
        audit.record(adminId, AuditAction.CATEGORY_UPDATED, "CATEGORY",
                id.toString(), previous, trimmedName + " / " + trimmedSlug, null);
        return category;
    }

    /** Desactiva o reactiva sin borrar publicaciones ni la categoría (HU-48). */
    @Transactional
    public Category setActive(UUID adminId, UUID id, boolean active, String reason) {
        userService.requirePermission(adminId, PermissionCodes.CATEGORY_MANAGE);
        if (!active && (reason == null || reason.isBlank())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED", "Indica el motivo.");
        }
        final Category category = find(id);
        final boolean previous = category.isActive();
        category.setActive(active);
        audit.record(adminId,
                active ? AuditAction.CATEGORY_REACTIVATED : AuditAction.CATEGORY_DEACTIVATED,
                "CATEGORY", id.toString(),
                previous ? "Activa" : "Inactiva",
                active ? "Activa" : "Inactiva",
                trimToNull(reason));
        return category;
    }

    @Transactional(readOnly = true)
    public Category find(UUID id) {
        return categories.findById(id).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "CATEGORY_NOT_FOUND", "No existe esa categoría."));
    }

    private List<CategoryCount> counts(List<Category> source) {
        return source.stream().map(category -> new CategoryCount(
                category.getId(),
                category.getName(),
                category.getSlug(),
                category.getDescription(),
                category.isActive(),
                listings.countByCategoryAndStatus(category.getName(), ListingStatus.ACTIVE))).toList();
    }

    private String requireText(String value, String field) {
        if (value == null || value.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR", "El campo " + field + " es obligatorio.");
        }
        return value.trim();
    }

    private String normalizeSlug(String slug, String name) {
        if (slug == null || slug.isBlank()) {
            return name.toLowerCase(Locale.ROOT).replaceAll("[^a-z0-9]+", "_").replaceAll("^_|_$", "");
        }
        return slug.trim().toLowerCase(Locale.ROOT);
    }

    private String trimToNull(String value) {
        if (value == null || value.isBlank()) return null;
        return value.trim();
    }
}
