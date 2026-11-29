package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.user.UserService;

/** Catálogo destacado/relacionado (HU-35) y moderación con aviso (HU-27). */
@Service
public class ListingService {

    private final ListingRepository listings;
    private final NotificationService notifications;
    private final UserService userService;

    public ListingService(
            ListingRepository listings,
            NotificationService notifications,
            UserService userService) {
        this.listings = listings;
        this.notifications = notifications;
        this.userService = userService;
    }

    /** HU-33: búsqueda con filtros combinables; sin parámetros devuelve el catálogo activo. */
    @Transactional(readOnly = true)
    public List<Listing> search(
            String category,
            BigDecimal minPrice,
            BigDecimal maxPrice,
            boolean available,
            String q) {
        if (minPrice != null && maxPrice != null && minPrice.compareTo(maxPrice) > 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_PRICE_RANGE",
                    "El precio mínimo no puede ser mayor que el máximo.");
        }
        return listings.search(
                ListingStatus.ACTIVE,
                blankToNull(category),
                minPrice,
                maxPrice,
                available,
                blankToNull(q));
    }

    @Transactional(readOnly = true)
    public List<Listing> featured(int limit) {
        return listings.findFeatured(ListingStatus.ACTIVE).stream().limit(limit).toList();
    }

    @Transactional(readOnly = true)
    public List<Listing> related(UUID listingId, int limit) {
        final Listing current = listings.findById(listingId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND", "No existe esa publicación."));
        final List<Listing> sameCategory =
                listings.findRelated(ListingStatus.ACTIVE, current.getCategory(), listingId);
        final List<Listing> pool = sameCategory.isEmpty()
                ? listings.findOthers(ListingStatus.ACTIVE, listingId)
                : sameCategory;
        return pool.stream().limit(limit).toList();
    }

    /** Pausa o retira una publicación y notifica al Vendedor con el motivo. */
    @Transactional
    public Listing moderate(UUID adminId, UUID listingId, ModerationAction action, String reason) {
        userService.requireAdmin(adminId);
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "REASON_REQUIRED", "Indica el motivo.");
        }
        final Listing listing = listings.findById(listingId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "LISTING_NOT_FOUND", "No existe esa publicación."));
        final String trimmed = reason.trim();
        final String title;
        if (action == ModerationAction.PAUSE) {
            listing.pause(trimmed);
            title = "Tu publicación fue pausada";
        } else {
            listing.remove(trimmed);
            title = "Tu publicación fue retirada";
        }
        if (listing.getOwnerId() != null) {
            notifications.notifyUser(
                    listing.getOwnerId(),
                    title,
                    listing.getTitle() + ". Motivo: " + trimmed);
        }
        return listing;
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.trim();
    }
}
