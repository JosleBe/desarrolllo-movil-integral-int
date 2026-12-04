package mx.edu.utez.sruu.account;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import mx.edu.utez.sruu.user.User;

@Entity
@Table(name = "balance_movements")
public class BalanceMovement {

    public enum Type { CREDIT, DEBIT }

    @Id
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id")
    private User user;

    @Column(name = "rental_id")
    private UUID rentalId;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 30)
    private Type type;

    @Column(nullable = false)
    private BigDecimal amount;

    @Column(nullable = false)
    private String description;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected BalanceMovement() {}

    public static BalanceMovement issue(
            User user,
            UUID rentalId,
            Type type,
            BigDecimal amount,
            String description,
            Instant now) {
        final BalanceMovement movement = new BalanceMovement();
        movement.id = UUID.randomUUID();
        movement.user = user;
        movement.rentalId = rentalId;
        movement.type = type;
        movement.amount = amount;
        movement.description = description;
        movement.createdAt = now;
        return movement;
    }

    public UUID getId() {
        return id;
    }

    public Type getType() {
        return type;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public String getDescription() {
        return description;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
