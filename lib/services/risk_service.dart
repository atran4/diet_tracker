import '../models/risk_result.dart';

/// The Insights screen talks only to this interface.
///
/// To plug in the real model, write a class that implements [RiskService]
/// (for example by applying exported coefficients, or by calling an API)
/// and pass it to InsightsScreen(service: YourModelService()).
abstract class RiskService {
  Future<List<RiskResult>> assess(RiskInput input);
}

/// PLACEHOLDER ONLY. These are simple threshold rules so the UI has
/// realistic-looking states to display. This is not a statistical model.
class MockRiskService implements RiskService {
  // Reference values (FDA Daily Values, 2,000 kcal diet).
  static const double _sodiumLimit = 2300;
  static const double _satFatLimit = 20;
  static const double _sugarLimit = 50;
  static const double _fiberGoal = 28;

  @override
  Future<List<RiskResult>> assess(RiskInput input) async {
    await Future.delayed(const Duration(milliseconds: 300));

    final sodium = input.averages['sodium_mg'] ?? 0;
    final satFat = input.averages['saturated_fat_g'] ?? 0;
    final sugar = input.averages['sugar_g'] ?? 0;
    final fiber = input.averages['fiber_g'] ?? 0;

    return [
      _diabetes(sugar: sugar, fiber: fiber),
      _heart(sodium: sodium, satFat: satFat, fiber: fiber),
    ];
  }

  RiskResult _diabetes({required double sugar, required double fiber}) {
    final drivers = <RiskDriver>[];

    if (sugar > _sugarLimit) {
      drivers.add(RiskDriver(
        nutrient: 'sugar_g',
        direction: DriverDirection.up,
        detail: 'Average ${sugar.toStringAsFixed(0)} g/day '
            '(reference limit ${_sugarLimit.toStringAsFixed(0)} g)',
      ));
    }
    if (fiber < _fiberGoal * 0.6) {
      drivers.add(RiskDriver(
        nutrient: 'fiber_g',
        direction: DriverDirection.up,
        detail: 'Average ${fiber.toStringAsFixed(0)} g/day '
            '(reference goal ${_fiberGoal.toStringAsFixed(0)} g)',
      ));
    } else if (fiber >= _fiberGoal) {
      drivers.add(RiskDriver(
        nutrient: 'fiber_g',
        direction: DriverDirection.down,
        detail: 'Average ${fiber.toStringAsFixed(0)} g/day meets the goal',
      ));
    }

    final upCount =
        drivers.where((d) => d.direction == DriverDirection.up).length;
    final level = _levelFor(upCount);

    return RiskResult(
      condition: 'type2_diabetes',
      title: 'Type 2 Diabetes',
      level: level,
      drivers: drivers,
      message: switch (level) {
        RiskLevel.lower =>
          'Your recent sugar and fiber intake is in a range associated '
              'with lower type 2 diabetes risk.',
        RiskLevel.moderate =>
          'Part of your recent eating pattern is associated with higher '
              'type 2 diabetes risk in national health data.',
        RiskLevel.higher =>
          'Your recent sugar and fiber intake is in a range associated '
              'with higher type 2 diabetes risk in national health data.',
      },
      suggestion: level == RiskLevel.lower
          ? null
          : 'Swapping one sugary drink a day for water or an unsweetened '
              'option could lower your average sugar.',
    );
  }

  RiskResult _heart({
    required double sodium,
    required double satFat,
    required double fiber,
  }) {
    final drivers = <RiskDriver>[];

    if (sodium > _sodiumLimit) {
      drivers.add(RiskDriver(
        nutrient: 'sodium_mg',
        direction: DriverDirection.up,
        detail: 'Average ${sodium.toStringAsFixed(0)} mg/day '
            '(reference limit ${_sodiumLimit.toStringAsFixed(0)} mg)',
      ));
    }
    if (satFat > _satFatLimit) {
      drivers.add(RiskDriver(
        nutrient: 'saturated_fat_g',
        direction: DriverDirection.up,
        detail: 'Average ${satFat.toStringAsFixed(0)} g/day '
            '(reference limit ${_satFatLimit.toStringAsFixed(0)} g)',
      ));
    }
    if (fiber >= _fiberGoal) {
      drivers.add(RiskDriver(
        nutrient: 'fiber_g',
        direction: DriverDirection.down,
        detail: 'Average ${fiber.toStringAsFixed(0)} g/day meets the goal',
      ));
    }

    final upCount =
        drivers.where((d) => d.direction == DriverDirection.up).length;
    final level = _levelFor(upCount);

    return RiskResult(
      condition: 'heart_disease',
      title: 'Heart Disease',
      level: level,
      drivers: drivers,
      message: switch (level) {
        RiskLevel.lower =>
          'Your recent sodium and saturated fat intake is in a range '
              'associated with lower heart disease risk.',
        RiskLevel.moderate =>
          'Part of your recent eating pattern is associated with higher '
              'heart disease risk in national health data.',
        RiskLevel.higher =>
          'Your recent sodium and saturated fat intake is in a range '
              'associated with higher heart disease risk in national '
              'health data.',
      },
      suggestion: level == RiskLevel.lower
          ? null
          : 'Choosing lower-sodium versions of packaged foods, or cooking '
              'one more meal at home, could bring your average down.',
    );
  }

  RiskLevel _levelFor(int upCount) {
    if (upCount == 0) return RiskLevel.lower;
    if (upCount == 1) return RiskLevel.moderate;
    return RiskLevel.higher;
  }
}