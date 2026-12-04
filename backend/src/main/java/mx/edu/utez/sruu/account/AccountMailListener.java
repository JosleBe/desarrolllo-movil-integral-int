package mx.edu.utez.sruu.account;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

@Component
class AccountMailListener {

    private static final Logger log = LoggerFactory.getLogger(AccountMailListener.class);

    private final AccountMailer mailer;

    AccountMailListener(AccountMailer mailer) {
        this.mailer = mailer;
    }

    @TransactionalEventListener
    void onResetRequested(PasswordResetRequested event) {
        try {
            mailer.sendResetCode(event.email(), event.fullName(), event.code());
        } catch (RuntimeException e) {
            log.error("No se pudo enviar el código de recuperación a {}", event.email(), e);
        }
    }

    @TransactionalEventListener
    void onPasswordChanged(PasswordChanged event) {
        try {
            mailer.sendPasswordChanged(event.email(), event.fullName());
        } catch (RuntimeException e) {
            log.error("No se pudo avisar del cambio de clave a {}", event.email(), e);
        }
    }
}
