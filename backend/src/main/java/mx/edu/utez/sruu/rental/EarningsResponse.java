package mx.edu.utez.sruu.rental;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** HU-37: ingresos del Vendedor por periodo y por artículo. */
public record EarningsResponse(
        BigDecimal total,
        long rentals,
        List<ByListing> byListing,
        List<Point> points) {

    public enum Period { WEEK, MONTH, YEAR, ALL }

    public record ByListing(UUID listingId, String listingTitle, BigDecimal total, long rentals) {}

    public record Point(String date, BigDecimal amount) {}
}
