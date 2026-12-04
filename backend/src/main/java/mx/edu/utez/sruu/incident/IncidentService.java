package mx.edu.utez.sruu.incident;

import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.user.PermissionCodes;
import mx.edu.utez.sruu.audit.AuditAction;
import mx.edu.utez.sruu.audit.AuditService;
import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.notification.NotificationService;
import mx.edu.utez.sruu.notification.NotificationType;
import mx.edu.utez.sruu.rental.Rental;
import mx.edu.utez.sruu.rental.RentalHistory;
import mx.edu.utez.sruu.rental.RentalRepository;
import mx.edu.utez.sruu.rental.RentalResponse;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserService;

/**
 * HU-22: Vendedor, Rentador o Recepción reportan una incidencia; la renta pasa
 * a INCIDENCIA y los involucrados reciben aviso. HU-23: el Administrador la
 * revisa con la evidencia y el historial de la renta y registra la
 * resolución; cada cambio queda en la bitácora.
 */
@Service
public class IncidentService {

    private final IncidentRepository incidents;
    private final RentalRepository rentals;
    private final RentalHistory history;
    private final UserService users;
    private final AuditService audit;
    private final NotificationService notifications;
    private final Clock clock;

    public IncidentService(
            IncidentRepository incidents,
            RentalRepository rentals,
            RentalHistory history,
            UserService users,
            AuditService audit,
            NotificationService notifications,
            Clock clock) {
        this.incidents = incidents;
        this.rentals = rentals;
        this.history = history;
        this.users = users;
        this.audit = audit;
        this.notifications = notifications;
        this.clock = clock;
    }

    @Transactional
    public IncidentResponse report(
            UUID reporterId, UUID rentalId, Incident.Type type, String description) {
        final User reporter = users.find(reporterId);
        final Rental rental = rentals.findById(rentalId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "RENTAL_NOT_FOUND", "No existe esa renta."));
        if (!rental.involves(reporterId) && !reporter.hasPermission(PermissionCodes.INCIDENT_REPORT_ANY)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Solo las partes de la renta o Recepción pueden reportar incidencias.");
        }
        if (type == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INCIDENT_TYPE_REQUIRED",
                    "Elige el tipo de incidencia.");
        }
        final String text = description == null ? "" : description.trim();
        if (text.isEmpty()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "DESCRIPTION_REQUIRED",
                    "Describe lo ocurrido.");
        }
        if (List.of(Rental.Status.CANCELLED, Rental.Status.REJECTED).contains(rental.getStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "RENTAL_NOT_ACTIVE",
                    "No se puede reportar una incidencia sobre una renta cancelada o rechazada.");
        }
        final Incident incident = incidents.save(Incident.report(
                rentalId, type, text, reporterId, reporter.getFullName(), clock.instant()));
        final String previous = rental.getStatus().name();
        rental.markIncident();
        history.record(rental, reporterId, type.name() + " · " + text);
        for (final UUID party : List.of(rental.getRenterId(), rental.getOwnerId())) {
            if (party != null) {
                notifications.notifyUser(party, "Incidencia reportada",
                        "Se reportó una incidencia en \"" + rental.getListingTitle() + "\": "
                                + text,
                        NotificationType.INCIDENT, "RENTAL", rentalId);
            }
        }
        notifications.notifyAdmins("Nueva incidencia",
                rental.getListingTitle() + ": " + text, NotificationType.INCIDENT,
                "INCIDENT", incident.getId());
        audit.record(reporterId, AuditAction.INCIDENT_REPORTED, "INCIDENT",
                incident.getId().toString(), previous, Rental.Status.INCIDENT.name(), text);
        return IncidentResponse.of(incident, rental.getListingTitle(), null);
    }

    @Transactional(readOnly = true)
    public List<IncidentResponse> list(UUID adminId, Incident.Status status) {
        users.requirePermission(adminId, PermissionCodes.INCIDENT_MANAGE);
        return (status == null ? incidents.newestFirst() : incidents.byStatus(status)).stream()
                .map(i -> IncidentResponse.of(i, title(i), null))
                .toList();
    }

    /** Detalle con evidencia e historial de la renta involucrada. */
    @Transactional(readOnly = true)
    public IncidentResponse detail(UUID adminId, UUID incidentId) {
        users.requirePermission(adminId, PermissionCodes.INCIDENT_MANAGE);
        final Incident incident = load(incidentId);
        final RentalResponse rental = rentals.findById(incident.getRentalId())
                .map(r -> RentalResponse.of(r, false, history.of(r.getId())))
                .orElse(null);
        return IncidentResponse.of(incident, title(incident), rental);
    }

    @Transactional
    public IncidentResponse update(
            UUID adminId, UUID incidentId, Incident.Status status, String resolution) {
        users.requirePermission(adminId, PermissionCodes.INCIDENT_MANAGE);
        final Incident incident = load(incidentId);
        if (!incident.isOpen()) {
            throw new ApiException(HttpStatus.CONFLICT, "INCIDENT_CLOSED",
                    "La incidencia ya fue resuelta.");
        }
        final String previous = incident.getStatus().name();
        if (status == Incident.Status.RESOLVED) {
            final String text = resolution == null ? "" : resolution.trim();
            if (text.isEmpty()) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "RESOLUTION_REQUIRED",
                        "Registra la resolución de la incidencia.");
            }
            incident.resolve(text, adminId, clock.instant());
            audit.record(adminId, AuditAction.INCIDENT_RESOLVED, "INCIDENT",
                    incidentId.toString(), previous, incident.getStatus().name(), text);
            rentals.findById(incident.getRentalId()).ifPresent(rental -> {
                for (final UUID party : List.of(rental.getRenterId(), rental.getOwnerId())) {
                    if (party != null) {
                        notifications.notifyUser(party, "Incidencia resuelta",
                                rental.getListingTitle() + ": " + text,
                                NotificationType.INCIDENT, "RENTAL", rental.getId());
                    }
                }
            });
        } else if (status == Incident.Status.IN_REVIEW) {
            incident.review(clock.instant());
            audit.record(adminId, AuditAction.INCIDENT_UPDATED, "INCIDENT",
                    incidentId.toString(), previous, incident.getStatus().name(),
                    resolution == null || resolution.isBlank() ? null : resolution.trim());
        } else {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_STATUS",
                    "Cambia la incidencia a IN_REVIEW o RESOLVED.");
        }
        return IncidentResponse.of(incident, title(incident), null);
    }

    private String title(Incident incident) {
        return incident.getRentalId() == null ? null
                : rentals.findById(incident.getRentalId())
                        .map(Rental::getListingTitle).orElse(null);
    }

    private Incident load(UUID incidentId) {
        return incidents.findById(incidentId).orElseThrow(() ->
                new ApiException(HttpStatus.NOT_FOUND, "INCIDENT_NOT_FOUND",
                        "No existe esa incidencia."));
    }
}
