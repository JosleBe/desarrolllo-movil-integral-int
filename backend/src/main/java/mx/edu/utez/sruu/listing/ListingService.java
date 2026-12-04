package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.text.Normalizer;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.category.Category;
import mx.edu.utez.sruu.category.CategoryRepository;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.rental.Rental;
import mx.edu.utez.sruu.rental.RentalRepository;
import mx.edu.utez.sruu.rental.RentalService;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserService;

@Service
public class ListingService {

    public record PriceInput(RentalPeriod period, BigDecimal amount) {}

    /** RN-04: solicitudes, rentas en curso, devoluciones sin cerrar e incidencias. */
    private static final List<Rental.Status> BLOCKING_RENTAL_STATUSES = List.of(
            Rental.Status.PENDING_APPROVAL,
            Rental.Status.APPROVED,
            Rental.Status.REQUESTED,
            Rental.Status.PAID,
            Rental.Status.CONFIRMED,
            Rental.Status.IN_RECEPTION,
            Rental.Status.DELIVERED,
            Rental.Status.ON_RENT,
            Rental.Status.RETURNED,
            Rental.Status.INCIDENT);

    private static final String UNAVAILABLE_REASON = "El artículo ya no está disponible";

    private final ListingRepository listings;
    private final CategoryRepository categories;
    private final RentalRepository rentals;
    private final NotificationService notifications;
    private final UserService userService;
    private final RentalService rentalService;
    private final AuditService audit;
    private final Clock clock;

    public ListingService(
            ListingRepository listings,
            CategoryRepository categories,
            RentalRepository rentals,
            NotificationService notifications,
            UserService userService,
            RentalService rentalService,
            AuditService audit,
            Clock clock) {
        this.listings = listings;
        this.categories = categories;
        this.rentals = rentals;
        this.notifications = notifications;
        this.userService = userService;
        this.rentalService = rentalService;
        this.audit = audit;
        this.clock = clock;
    }

    /**
     * HU-10/11: el catálogo indica la disponibilidad para el lapso consultado
     * (por omisión, el momento actual); con {@code available} solo devuelve
     * lo libre en ese lapso.
     */
    @Transactional(readOnly = true)
    public List<ListingResponse> searchWithAvailability(
            String category,
            BigDecimal minPrice,
            BigDecimal maxPrice,
            boolean available,
            String period,
            String q,
            Instant from,
            Instant to) {
        final Set<UUID> busy = busy(from, to);
        return search(category, minPrice, maxPrice, available, period, q).stream()
                .map(l -> ListingResponse.of(l, l.isAvailable() && !busy.contains(l.getId())))
                .filter(r -> !available || r.available())
                .toList();
    }

    /** HU-11: disponibilidad de la publicación en el lapso consultado. */
    @Transactional(readOnly = true)
    public boolean isAvailable(Listing listing, Instant from, Instant to) {
        return listing.getStatus() == ListingStatus.ACTIVE
                && listing.isAvailable()
                && !busy(from, to).contains(listing.getId());
    }

    private Set<UUID> busy(Instant from, Instant to) {
        final Instant start = from == null ? clock.instant() : from;
        final Instant end = to == null ? start.plus(Duration.ofMinutes(1)) : to;
        if (!end.isAfter(start)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE_RANGE",
                    "La fecha final debe ser posterior a la inicial.");
        }
        return rentalService.busyListingIds(start, end);
    }

    @Transactional(readOnly = true)
    public List<Listing> search(
            String category,
            BigDecimal minPrice,
            BigDecimal maxPrice,
            boolean available,
            String period,
            String q) {
        if (minPrice != null && maxPrice != null && minPrice.compareTo(maxPrice) > 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PRICE_RANGE",
                    "El precio mínimo no puede ser mayor que el máximo.");
        }
        final RentalPeriod rentalPeriod = parsePeriod(period);
        return listings.search(
                        ListingStatus.ACTIVE,
                        blankToNull(category),
                        minPrice,
                        maxPrice,
                        available,
                        blankToNull(q))
                .stream()
                .filter(listing -> rentalPeriod == null
                        || listing.getPrices().containsKey(rentalPeriod))
                .toList();
    }

    @Transactional(readOnly = true)
    public Listing findVisible(UUID userId, UUID listingId) {
        final Listing listing = load(listingId);
        if (listing.getStatus() == ListingStatus.REMOVED) {
            throw notFound();
        }
        if (listing.getStatus() == ListingStatus.PAUSED
                && !userId.equals(listing.getOwnerId())) {
            throw notFound();
        }
        return listing;
    }

    @Transactional(readOnly = true)
    public List<Listing> listMine(UUID ownerId) {
        userService.requireSeller(ownerId);
        return listings.findMine(
                ownerId, List.of(ListingStatus.ACTIVE, ListingStatus.PAUSED));
    }

    @Transactional(readOnly = true)
    public List<Listing> listAll(UUID adminId) {
        userService.requirePermission(adminId, PermissionCodes.LISTING_MODERATE);
        return listings.findAllByOrderByTitleAsc();
    }

    @Transactional
    public Listing publish(
            UUID sellerId,
            String title,
            String description,
            String category,
            String condition,
            List<PriceInput> prices,
            List<String> imageUrls,
            BigDecimal lateFee) {
        final User seller = userService.requireSeller(sellerId);
        final Category target = findCategory(category);
        final String categoryName = target == null ? requireCategory(category) : target.getName();
        final Listing listing = Listing.publish(
                seller,
                requireText(title, "title", 120),
                requireText(description, "description", 1000),
                categoryName,
                target == null ? null : target.getId(),
                normalizeCondition(condition),
                priceMap(prices),
                cleanImages(imageUrls),
                clock.instant());
        listing.setLateFee(requireLateFee(lateFee));
        listings.save(listing);
        audit.record(sellerId, AuditAction.LISTING_CREATED, "LISTING",
                listing.getId().toString(), null, listing.getStatus().name(), null);
        return listing;
    }

    @Transactional
    public Listing update(
            UUID ownerId,
            UUID listingId,
            String title,
            String description,
            String category,
            String condition,
            List<PriceInput> prices,
            List<String> imageUrls,
            BigDecimal lateFee) {
        final Listing listing = requireOwned(ownerId, listingId);
        userService.requireSeller(ownerId);
        final Category target = findCategory(category);
        listing.updateDetails(
                requireText(title, "title", 120),
                requireText(description, "description", 1000),
                target == null ? requireCategory(category) : target.getName(),
                target == null ? null : target.getId(),
                normalizeCondition(condition),
                priceMap(prices),
                cleanImages(imageUrls));
        if (lateFee != null) {
            listing.setLateFee(requireLateFee(lateFee));
        }
        audit.record(ownerId, AuditAction.LISTING_UPDATED, "LISTING", listingId.toString(),
                null, listing.getStatus().name(), null);
        return listing;
    }

    /** HU-07: pausar oculta la publicación y rechaza las solicitudes sin pagar (HU-13). */
    @Transactional
    public Listing changeStatus(UUID ownerId, UUID listingId, ListingStatus status) {
        if (status != ListingStatus.ACTIVE && status != ListingStatus.PAUSED) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS",
                    "Solo puedes activar o pausar una publicación.");
        }
        final Listing listing = requireOwned(ownerId, listingId);
        userService.requireSeller(ownerId);
        if (status == ListingStatus.ACTIVE && listing.getStatus() == ListingStatus.PAUSED
                && listing.getModerationReason() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "LISTING_MODERATED",
                    "Una publicación pausada por moderación solo la reactiva un Administrador.");
        }
        final ListingStatus previous = listing.getStatus();
        listing.changeStatus(status);
        if (status == ListingStatus.PAUSED) {
            rentalService.rejectUnpaidForListing(ownerId, listingId, UNAVAILABLE_REASON);
        }
        audit.record(ownerId, AuditAction.LISTING_STATUS_CHANGED, "LISTING",
                listingId.toString(), previous.name(), status.name(), null);
        return listing;
    }

    @Transactional
    public void delete(UUID ownerId, UUID listingId) {
        final Listing listing = requireOwned(ownerId, listingId);
        if (rentals.existsByListingIdAndStatusIn(listingId, BLOCKING_RENTAL_STATUSES)) {
            throw new ApiException(HttpStatus.CONFLICT, "LISTING_HAS_ACTIVE_RENTALS",
                    "No puedes eliminar una publicación con rentas activas.");
        }
        final ListingStatus previous = listing.getStatus();
        listing.remove("Eliminada por el vendedor");
        audit.record(ownerId, AuditAction.LISTING_DELETED, "LISTING", listingId.toString(),
                previous.name(), ListingStatus.REMOVED.name(), null);
    }

    @Transactional(readOnly = true)
    public List<Listing> featured(int limit) {
        return listings.findFeatured(ListingStatus.ACTIVE).stream().limit(limit).toList();
    }

    @Transactional(readOnly = true)
    public List<Listing> related(UUID listingId, int limit) {
        final Listing current = load(listingId);
        final List<Listing> sameCategory =
                listings.findRelated(ListingStatus.ACTIVE, current.getCategory(), listingId);
        final List<Listing> pool = sameCategory.isEmpty()
                ? listings.findOthers(ListingStatus.ACTIVE, listingId)
                : sameCategory;
        return pool.stream().limit(limit).toList();
    }

    @Transactional
    public Listing moderate(UUID adminId, UUID listingId, ModerationAction action, String reason) {
        userService.requirePermission(adminId, PermissionCodes.LISTING_MODERATE);
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED", "Indica el motivo.");
        }
        final Listing listing = load(listingId);
        final String trimmed = reason.trim();
        final String title;
        if (action == ModerationAction.PAUSE) {
            listing.pause(trimmed);
            title = "Tu publicación fue pausada";
        } else {
            listing.remove(trimmed);
            title = "Tu publicación fue retirada";
        }
        // HU-13: las solicitudes sin pagar de un artículo que deja de estar disponible.
        rentalService.rejectUnpaidForListing(adminId, listingId, UNAVAILABLE_REASON);
        if (listing.getOwnerId() != null) {
            notifications.notifyUser(
                    listing.getOwnerId(),
                    title,
                    listing.getTitle() + ". Motivo: " + trimmed);
        }
        return listing;
    }

    private Listing requireOwned(UUID ownerId, UUID listingId) {
        final Listing listing = load(listingId);
        if (listing.getStatus() == ListingStatus.REMOVED) {
            throw notFound();
        }
        if (!ownerId.equals(listing.getOwnerId())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "NOT_LISTING_OWNER",
                    "Solo puedes modificar tus propias publicaciones.");
        }
        return listing;
    }

    private Listing load(UUID listingId) {
        return listings.findById(listingId).orElseThrow(ListingService::notFound);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND",
                "No existe esa publicación.");
    }

    private Category findCategory(String value) {
        final String category = blankToNull(value);
        if (category == null) {
            return null;
        }
        return categories.findByNameIgnoreCase(category)
                .or(() -> categories.findBySlug(category.toLowerCase(Locale.ROOT)))
                .orElse(null);
    }

    private static RentalPeriod parsePeriod(String value) {
        try {
            return RentalPeriod.parse(value);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PERIOD", e.getMessage());
        }
    }

    private static Map<RentalPeriod, BigDecimal> priceMap(List<PriceInput> prices) {
        if (prices == null || prices.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "PRICE_REQUIRED",
                    "Agrega al menos un periodo con su precio.");
        }
        final Map<RentalPeriod, BigDecimal> result = new LinkedHashMap<>();
        for (final PriceInput price : prices) {
            if (price == null || price.period() == null
                    || price.amount() == null || price.amount().signum() <= 0) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PRICE",
                        "Cada periodo debe tener un precio mayor que cero.");
            }
            if (result.put(price.period(), price.amount()) != null) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PRICE",
                        "Cada periodo de renta solo puede tener un precio.");
            }
        }
        return result;
    }

    /** HU-39: cargo por día de retraso configurable por el Vendedor. */
    private static BigDecimal requireLateFee(BigDecimal value) {
        if (value == null) {
            return BigDecimal.ZERO;
        }
        if (value.signum() < 0 || value.compareTo(new BigDecimal("99999999")) > 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_LATE_FEE",
                    "El cargo por retraso no puede ser negativo.");
        }
        return value;
    }

    private static List<String> cleanImages(List<String> imageUrls) {
        if (imageUrls == null) {
            return List.of();
        }
        final List<String> result = imageUrls.stream()
                .filter(url -> url != null && !url.isBlank())
                .map(String::trim)
                .toList();
        if (result.size() > 10) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "TOO_MANY_IMAGES",
                    "Puedes agregar hasta 10 imágenes.");
        }
        if (result.stream().anyMatch(url -> url.length() > 1000)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_IMAGE_URL",
                    "Una de las imágenes excede el tamaño permitido.");
        }
        return result;
    }

    private static String requireText(String value, String field, int max) {
        if (value == null || value.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                    "El campo " + field + " es obligatorio.");
        }
        final String trimmed = value.trim();
        if (trimmed.length() > max) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "VALIDATION_ERROR",
                    "El campo " + field + " excede el tamaño permitido.");
        }
        return trimmed;
    }

    private static String requireCategory(String value) {
        final String category = requireText(value, "category", 30);
        return switch (normalize(category)) {
            case "calculator" -> "Calculadora";
            case "drawingkit" -> "Estuche de dibujo";
            case "laptop" -> "Laptop";
            case "multimeter" -> "Multímetro";
            case "book" -> "Libro";
            case "other" -> "Otro";
            default -> category;
        };
    }

    private static String normalizeCondition(String value) {
        final String condition = requireText(value, "condition", 20);
        return switch (normalize(condition)) {
            case "asnew", "comonuevo" -> "asNew";
            case "good", "buenestado" -> "good";
            case "used", "usado" -> "used";
            case "worn", "condesgaste" -> "worn";
            default -> condition;
        };
    }

    private static String normalize(String value) {
        final String withoutAccents = Normalizer.normalize(value, Normalizer.Form.NFD)
                .replaceAll("\\p{M}", "");
        return withoutAccents.toLowerCase(Locale.ROOT)
                .replaceAll("[^a-z0-9]", "");
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
