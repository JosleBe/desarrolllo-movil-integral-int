package mx.edu.utez.sruu.audit;

/** Acciones críticas registradas en la bitácora inmutable (RNF-08, HU-48). */
public enum AuditAction {
    CATEGORY_CREATED,
    CATEGORY_UPDATED,
    CATEGORY_DEACTIVATED,
    CATEGORY_REACTIVATED,
    MESSAGE_REPORTED,
    LISTING_MODERATED,
    LATE_FEE_CHARGED,
    RENTAL_RETURNED,
    RENTAL_CANCELLED,
    CREDIT_GRANTED,
    CREDIT_USED,
    REVIEW_CREATED,
    REVIEW_REPLIED,
    REPORT_CREATED,
    REPORT_RESOLVED
}
