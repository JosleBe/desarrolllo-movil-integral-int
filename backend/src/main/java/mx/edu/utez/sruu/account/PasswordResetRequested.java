package mx.edu.utez.sruu.account;

/** Código de recuperación generado dentro de una transacción confirmada. */
public record PasswordResetRequested(String email, String fullName, String code) {}
