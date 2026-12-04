package mx.edu.utez.sruu.account;

/** Aviso por correo tras cambiar la contraseña (HU-29). */
public record PasswordChanged(String email, String fullName) {}
