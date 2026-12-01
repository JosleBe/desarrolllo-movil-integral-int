package mx.edu.utez.sruu.listing;

import java.time.Duration;
import java.time.Instant;
import java.util.Locale;

/** Periodo de renta con su precio (HU-08): por hora, día o semana. */
public enum RentalPeriod {
    HOUR(Duration.ofHours(1)),
    DAY(Duration.ofDays(1)),
    WEEK(Duration.ofDays(7));

    private final Duration length;

    RentalPeriod(Duration length) {
        this.length = length;
    }

    /** Unidades cobrables del lapso, redondeando hacia arriba con mínimo 1 (HU-13). */
    public long units(Instant start, Instant end) {
        final long seconds = Duration.between(start, end).getSeconds();
        if (seconds <= 0) {
            return 1;
        }
        final long per = length.getSeconds();
        return Math.max(1, (seconds + per - 1) / per);
    }

    public static RentalPeriod parse(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        final String normalized = value.trim().toUpperCase(Locale.ROOT)
                .replace("POR_", "")
                .replace("POR ", "");
        return switch (normalized) {
            case "HORA", "HOUR" -> HOUR;
            case "DIA", "DÍA", "DAY" -> DAY;
            case "SEMANA", "WEEK" -> WEEK;
            default -> throw new IllegalArgumentException("Periodo de renta inválido: " + value);
        };
    }
}
