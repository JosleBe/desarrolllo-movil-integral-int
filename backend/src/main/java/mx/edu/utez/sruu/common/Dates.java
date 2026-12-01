package mx.edu.utez.sruu.common;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.format.DateTimeParseException;

import org.springframework.http.HttpStatus;

/** Fechas ISO-8601 de las peticiones ({@code 2026-11-03T16:00:00Z}). */
public final class Dates {

    private Dates() {}

    public static Instant parse(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return Instant.parse(value.trim());
        } catch (DateTimeParseException e) {
            try {
                return OffsetDateTime.parse(value.trim()).toInstant();
            } catch (DateTimeParseException nested) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_DATE",
                        "La fecha debe estar en formato ISO-8601.");
            }
        }
    }
}
