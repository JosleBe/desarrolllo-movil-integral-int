package mx.edu.utez.sruu.user;

/**
 * Códigos de la tabla {@code permissions}. Qué rol tiene cada permiso vive en
 * {@code role_permissions} (migración V10), no en el código: el servidor
 * valida el permiso, no el rol.
 */
public final class PermissionCodes {

    public static final String RENTAL_REQUEST = "rental.request";
    public static final String RENTAL_VIEW_ANY = "rental.view_any";
    public static final String LISTING_PUBLISH = "listing.publish";
    public static final String LISTING_MODERATE = "listing.moderate";
    public static final String RECEPTION_OPERATE = "reception.operate";
    public static final String INCIDENT_REPORT_ANY = "incident.report_any";
    public static final String INCIDENT_MANAGE = "incident.manage";
    public static final String USER_MANAGE = "user.manage";
    public static final String ROLE_ASSIGN = "role.assign";
    public static final String CATEGORY_MANAGE = "category.manage";
    public static final String REPORT_MODERATE = "report.moderate";
    public static final String CHAT_MODERATE = "chat.moderate";
    public static final String NOTIFICATION_SEND = "notification.send";
    public static final String METRICS_READ = "metrics.read";
    public static final String AUDIT_READ = "audit.read";

    private PermissionCodes() {}
}
