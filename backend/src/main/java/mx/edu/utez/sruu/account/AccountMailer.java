package mx.edu.utez.sruu.account;

/** Correos de seguridad de la cuenta (HU-28 y HU-29), separados del código de verificación. */
public interface AccountMailer {

    void sendResetCode(String toEmail, String fullName, String code);

    void sendPasswordChanged(String toEmail, String fullName);
}
