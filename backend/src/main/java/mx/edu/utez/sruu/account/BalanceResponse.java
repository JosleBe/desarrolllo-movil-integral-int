package mx.edu.utez.sruu.account;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;

import mx.edu.utez.sruu.user.User;

public record BalanceResponse(BigDecimal balance, List<Movement> movements) {

    public record Movement(
            UUID id,
            BalanceMovement.Type type,
            BigDecimal amount,
            String description,
            Instant createdAt) {

        static Movement of(BalanceMovement movement) {
            return new Movement(
                    movement.getId(),
                    movement.getType(),
                    movement.getAmount(),
                    movement.getDescription(),
                    movement.getCreatedAt());
        }
    }

    static BalanceResponse of(User user, List<BalanceMovement> movements) {
        return new BalanceResponse(
                user.getCreditBalance(),
                movements.stream().map(Movement::of).toList());
    }
}
