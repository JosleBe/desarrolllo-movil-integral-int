package mx.edu.utez.sruu.account;

import java.nio.charset.StandardCharsets;

import jakarta.mail.MessagingException;
import jakarta.mail.internet.MimeMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mail.javamail.MimeMessageHelper;
import org.springframework.stereotype.Component;

import mx.edu.utez.sruu.config.SruuProperties;

/** Correos de recuperación y cambio de clave por SMTP (Mailpit en desarrollo). */
@Component
class SmtpAccountMailer implements AccountMailer {

    private final JavaMailSender sender;
    private final SruuProperties props;

    SmtpAccountMailer(JavaMailSender sender, SruuProperties props) {
        this.sender = sender;
        this.props = props;
    }

    @Override
    public void sendResetCode(String toEmail, String fullName, String code) {
        final String firstName = firstName(fullName);
        final String text = """
                Hola, %s.

                Recibimos una solicitud para recuperar tu contraseña de SRUU.

                    %s

                Escríbelo en la app. Vence en 15 minutos y sirve una sola vez.
                Si no fuiste tú, ignora este correo.
                """.formatted(firstName, code);
        send(toEmail, "Código para recuperar tu contraseña de SRUU", text);
    }

    @Override
    public void sendPasswordChanged(String toEmail, String fullName) {
        final String text = """
                Hola, %s.

                Tu contraseña de SRUU fue cambiada correctamente.
                Si no fuiste tú, cambia tu clave de inmediato y cierra tus sesiones.
                """.formatted(firstName(fullName));
        send(toEmail, "Tu contraseña de SRUU fue cambiada", text);
    }

    private static String firstName(String fullName) {
        return fullName.trim().split("\\s+")[0];
    }

    private void send(String to, String subject, String text) {
        try {
            final MimeMessage message = sender.createMimeMessage();
            final MimeMessageHelper helper =
                    new MimeMessageHelper(message, true, StandardCharsets.UTF_8.name());
            helper.setFrom(props.mailFrom());
            helper.setTo(to);
            helper.setSubject(subject);
            helper.setText(text);
            sender.send(message);
        } catch (MessagingException e) {
            throw new IllegalStateException("No se pudo enviar el correo de la cuenta", e);
        }
    }
}
