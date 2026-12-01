import 'package:flutter_test/flutter_test.dart';
import 'package:sruu/features/rentals/domain/late_fee.dart';

void main() {
  final dueAt = DateTime.utc(2026, 1, 10, 12);

  test('sin retraso no genera cargo', () {
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt,
        dailyFee: 40,
      ),
      0,
    );
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.subtract(const Duration(hours: 1)),
        dailyFee: 40,
      ),
      0,
    );
  });

  test('cualquier fracción de día cuenta como un día', () {
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(minutes: 1)),
        dailyFee: 40,
      ),
      40,
    );
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(hours: 23)),
        dailyFee: 40,
      ),
      40,
    );
  });

  test('días completos y parciales se redondean al alza', () {
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(days: 2, hours: 1)),
        dailyFee: 25,
      ),
      75,
    );
  });

  test('tarifa negativa o cero no genera cargo', () {
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(days: 3)),
        dailyFee: 0,
      ),
      0,
    );
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(days: 3)),
        dailyFee: -10,
      ),
      0,
    );
  });

  test('now limita el cargo calculado a la fecha actual', () {
    expect(
      LateFeeCalculator.calculate(
        dueAt: dueAt,
        returnedAt: dueAt.add(const Duration(days: 5)),
        dailyFee: 10,
        now: dueAt.add(const Duration(hours: 1)),
      ),
      10,
    );
  });
}
