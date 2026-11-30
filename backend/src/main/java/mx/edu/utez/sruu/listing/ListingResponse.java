package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.UUID;

public record ListingResponse(
        UUID id,
        UUID ownerId,
        String ownerName,
        String title,
        String description,
        String category,
        String condition,
        BigDecimal minPrice,
        boolean available,
        ListingStatus status,
        boolean featured,
        BigDecimal lateFee) {

    static ListingResponse of(Listing listing) {
        return new ListingResponse(
                listing.getId(),
                listing.getOwnerId(),
                listing.getOwnerName(),
                listing.getTitle(),
                listing.getDescription(),
                listing.getCategory(),
                listing.getItemCondition(),
                listing.getMinPrice(),
                listing.isAvailable(),
                listing.getStatus(),
                listing.isFeatured(),
                listing.getLateFee());
    }
}
