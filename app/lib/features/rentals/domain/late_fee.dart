class LateFeeCalculator {
  const LateFeeCalculator._();

  static double calculate({
    required DateTime dueAt,
    required DateTime returnedAt,
    required double dailyFee,
    DateTime? now,
  }) {
    final reference = now != null && returnedAt.isAfter(now) ? now : returnedAt;
    if (!reference.isAfter(dueAt)) return 0;

    final delay = reference.difference(dueAt);
    final days = (delay.inMicroseconds / Duration.microsecondsPerDay).ceil();
    final fee = days * dailyFee;
    if (fee <= 0) return 0;
    return fee;
  }
}
