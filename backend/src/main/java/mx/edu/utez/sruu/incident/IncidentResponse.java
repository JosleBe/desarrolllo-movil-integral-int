package mx.edu.utez.sruu.incident;

import java.time.Instant;
import java.util.UUID;

import mx.edu.utez.sruu.rental.RentalResponse;

/** Incidencia con la renta involucrada y su historial (HU-23). */
public record IncidentResponse(
        UUID id,
        UUID rentalId,
        String rentalTitle,
        Incident.Type type,
        Incident.Status status,
        String description,
        String reporterName,
        String resolution,
        Instant resolvedAt,
        Instant createdAt,
        RentalResponse rental) {

    static IncidentResponse of(Incident i, String rentalTitle, RentalResponse rental) {
        return new IncidentResponse(i.getId(), i.getRentalId(), rentalTitle, i.getType(),
                i.getStatus(),
                i.getDescription(), i.getReporterName(), i.getResolution(), i.getResolvedAt(),
                i.getCreatedAt(), rental);
    }
}
