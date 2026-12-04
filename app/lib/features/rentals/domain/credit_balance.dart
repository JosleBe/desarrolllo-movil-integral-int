import 'dart:math';

enum BalanceMovementType { credit, debit }

class InsufficientCredit implements Exception {
  const InsufficientCredit(this.message);
  final String message;
  @override
  String toString() => 'InsufficientCredit: $message';
}

class BalanceMovement {
  const BalanceMovement({
    required this.id,
    required this.type,
    required this.amount,
    required this.reason,
    required this.createdAt,
    this.rentalId,
  });

  final String id;
  final BalanceMovementType type;
  final double amount;
  final String reason;
  final DateTime createdAt;
  final String? rentalId;

  bool get isCredit => type == BalanceMovementType.credit;
  bool get isDebit => type == BalanceMovementType.debit;

  BalanceMovement copyWith({String? reason}) => BalanceMovement(
        id: id,
        type: type,
        amount: amount,
        reason: reason ?? this.reason,
        createdAt: createdAt,
        rentalId: rentalId,
      );
}

class CreditBalance {
  const CreditBalance({
    this.balance = 0,
    this.movements = const <BalanceMovement>[],
  });

  final double balance;
  final List<BalanceMovement> movements;

  double availableFor(double amount) =>
      amount <= 0 ? 0 : min<double>(balance, amount);

  CreditBalance credit({
    required String id,
    required double amount,
    required String reason,
    required DateTime createdAt,
    String? rentalId,
  }) {
    if (amount <= 0) return this;
    return CreditBalance(
      balance: balance + amount,
      movements: [
        ...movements,
        BalanceMovement(
          id: id,
          type: BalanceMovementType.credit,
          amount: amount,
          reason: reason,
          createdAt: createdAt,
          rentalId: rentalId,
        ),
      ],
    );
  }

  CreditBalance debit({
    required String id,
    required double amount,
    required String reason,
    required DateTime createdAt,
    String? rentalId,
  }) {
    if (amount <= 0) return this;
    if (amount > balance + 0.005) {
      throw const InsufficientCredit('Saldo insuficiente');
    }
    return CreditBalance(
      balance: max<double>(0, balance - amount),
      movements: [
        ...movements,
        BalanceMovement(
          id: id,
          type: BalanceMovementType.debit,
          amount: amount,
          reason: reason,
          createdAt: createdAt,
          rentalId: rentalId,
        ),
      ],
    );
  }
}
