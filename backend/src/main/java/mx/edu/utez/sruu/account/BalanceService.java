package mx.edu.utez.sruu.account;

import java.math.BigDecimal;
import java.time.Clock;
import java.util.List;
import java.util.UUID;

import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import mx.edu.utez.sruu.common.ApiException;
import mx.edu.utez.sruu.user.User;
import mx.edu.utez.sruu.user.UserRepository;

@Service
public class BalanceService {

    private final UserRepository users;
    private final BalanceMovementRepository movements;
    private final Clock clock;

    public BalanceService(UserRepository users, BalanceMovementRepository movements, Clock clock) {
        this.users = users;
        this.movements = movements;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public BigDecimal currentBalance(UUID userId) {
        return load(userId).getCreditBalance();
    }

    @Transactional(readOnly = true)
    public BalanceResponse balance(UUID userId) {
        final User user = load(userId);
        return BalanceResponse.of(user, movements.findByUserNewestFirst(userId));
    }

    @Transactional
    public BalanceMovement credit(
            UUID userId, UUID rentalId, BigDecimal amount, String description) {
        return apply(userId, rentalId, amount, description, BalanceMovement.Type.CREDIT);
    }

    @Transactional
    public BalanceMovement debit(
            UUID userId, UUID rentalId, BigDecimal amount, String description) {
        return apply(userId, rentalId, amount, description, BalanceMovement.Type.DEBIT);
    }

    private BalanceMovement apply(
            UUID userId,
            UUID rentalId,
            BigDecimal amount,
            String description,
            BalanceMovement.Type type) {
        if (amount == null || amount.signum() <= 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INVALID_AMOUNT",
                    "El monto debe ser mayor a cero.");
        }
        final User user = load(userId);
        try {
            user.adjustCredit(type == BalanceMovement.Type.CREDIT ? amount : amount.negate());
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "INSUFFICIENT_BALANCE",
                    "Saldo insuficiente para realizar el pago.");
        }
        return movements.save(BalanceMovement.issue(
                user, rentalId, type, amount, description, clock.instant()));
    }

    private User load(UUID userId) {
        return users.findById(userId).orElseThrow(() ->
                new ApiException(HttpStatus.UNAUTHORIZED, "SESSION_INVALID",
                        "La sesión ya no es válida."));
    }
}
