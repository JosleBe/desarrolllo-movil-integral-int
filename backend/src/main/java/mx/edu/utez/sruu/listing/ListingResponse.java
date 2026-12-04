package mx.edu.utez.sruu.listing;

import java.math.BigDecimal;
import java.util.Arrays;
import java.util.List;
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
        BigDecimal lateFee,
        List<PriceResponse> prices,
        List<String> imageUrls) {

    public record PriceResponse(String period, BigDecimal amount) {}

    static ListingResponse of(Listing listing) {
        return of(listing, listing.isAvailable());
    }

    /** HU-11: {@code available} ya considera las rentas del lapso consultado. */
    static ListingResponse of(Listing listing, boolean available) {
        return new ListingResponse(
                listing.getId(),
                listing.getOwnerId(),
                listing.getOwnerName(),
                listing.getTitle(),
                listing.getDescription(),
                listing.getCategory(),
                listing.getItemCondition(),
                listing.getMinPrice(),
                available,
                listing.getStatus(),
                listing.isFeatured(),
                listing.getLateFee(),
                Arrays.stream(RentalPeriod.values())
                        .filter(listing.getPrices()::containsKey)
                        .map(period -> new PriceResponse(
                                period.name(),
                                listing.getPrices().get(period)))
                        .toList(),
                listing.getImageUrls());
    }
}
