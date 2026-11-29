package mx.edu.utez.sruu.support;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

import mx.edu.utez.sruu.account.AccountMailer;

/** Sustituye al SMTP de cuenta en pruebas. */
public class CapturingAccountMailer implements AccountMailer {

    public record ResetCode(String to, String fullName, String code) {}

    public record ChangeNotice(String to, String fullName) {}

    public final List<ResetCode> resetCodes = new CopyOnWriteArrayList<>();
    public final List<ChangeNotice> passwordChanges = new CopyOnWriteArrayList<>();

    @Override
    public void sendResetCode(String toEmail, String fullName, String code) {
        resetCodes.add(new ResetCode(toEmail, fullName, code));
    }

    @Override
    public void sendPasswordChanged(String toEmail, String fullName) {
        passwordChanges.add(new ChangeNotice(toEmail, fullName));
    }

    public String lastCode(String email) {
        for (int i = resetCodes.size() - 1; i >= 0; i--) {
            if (resetCodes.get(i).to().equals(email)) {
                return resetCodes.get(i).code();
            }
        }
        return null;
    }
}
