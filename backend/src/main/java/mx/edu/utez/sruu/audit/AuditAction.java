package mx.edu.utez.sruu.audit;

/** Acciones críticas registradas en la bitácora inmutable (RNF-08, HU-48). */
public enum AuditAction {
    CATEGORY_CREATED,
    CATEGORY_UPDATED,
    CATEGORY_DEACTIVATED,
    CATEGORY_REACTIVATED,
    MESSAGE_REPORTED,
    LISTING_MODERATED
}
