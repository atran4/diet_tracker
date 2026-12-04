import 'package:flutter_test/flutter_test.dart';

import 'package:diet_tracker/models/risk_result.dart';
import 'package:diet_tracker/services/nhanes_risk_service.dart';

/// Daily averages in the units the food log stores.
RiskInput inputWith({
  required double calories,
  required double sugar,
  required double satFat,
  required double fiber,
  required double sodium,
  int age = 45,
  String sex = 'male',
}) {
  return RiskInput(
    age: age,
    sex: sex,
    heightCm: 178,
    weightKg: 80,
    activityLevel: 'moderate',
    averages: {
      'calories': calories,
      'protein_g': 80,
      'carbs_g': 250,
      'fat_g': 70,
      'sugar_g': sugar,
      'fiber_g': fiber,
      'saturated_fat_g': satFat,
      'sodium_mg': sodium,
    },
    daysLogged: 10,
    windowDays: 14,
  );
}

/// Close to the NHANES averages: ~13.6% of calories from sugar,
/// 1,650 mg sodium and 8.2 g fiber per 1,000 kcal.
final averageDiet = inputWith(
  calories: 2000,
  sugar: 68,
  satFat: 25,
  fiber: 16,
  sodium: 3300,
);

final poorDiet = inputWith(
  calories: 2600,
  sugar: 140,
  satFat: 45,
  fiber: 10,
  sodium: 5200,
);

final goodDiet = inputWith(
  calories: 2000,
  sugar: 25,
  satFat: 12,
  fiber: 35,
  sodium: 1800,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('returns one result per condition', () async {
    final results = await NhanesRiskService().assess(averageDiet);

    expect(results.length, 2);
    expect(
      results.map((r) => r.condition),
      containsAll(['type2_diabetes', 'heart_disease']),
    );
    for (final result in results) {
      expect(result.message, isNotEmpty);
    }
  });

  test('a poor diet does not score below a good one', () async {
    final service = NhanesRiskService();

    final poor = await service.assess(poorDiet);
    final good = await service.assess(goodDiet);

    for (var i = 0; i < poor.length; i++) {
      expect(
        poor[i].level.index,
        greaterThanOrEqualTo(good[i].level.index),
        reason: '${poor[i].condition} should not look better on a poor diet',
      );
    }
  });

  test('a poor diet names drivers and suggests something', () async {
    final results = await NhanesRiskService().assess(poorDiet);

    for (final result in results) {
      expect(result.drivers, isNotEmpty);
      expect(result.suggestion, isNotNull);
    }
  });

  test('a good diet has no drivers pushing risk up', () async {
    final results = await NhanesRiskService().assess(goodDiet);

    for (final result in results) {
      expect(
        result.drivers.where((d) => d.direction == DriverDirection.up),
        isEmpty,
        reason: '${result.condition} flagged a nutrient on a good diet',
      );
    }
  });

  test('zero calories does not divide by zero', () async {
    final empty = inputWith(
      calories: 0,
      sugar: 0,
      satFat: 0,
      fiber: 0,
      sodium: 0,
    );

    final results = await NhanesRiskService().assess(empty);

    expect(results.length, 2);
  });

  test('drivers are labelled with food_logs column names', () async {
    final results = await NhanesRiskService().assess(poorDiet);

    const columns = {
      'sugar_g',
      'fiber_g',
      'saturated_fat_g',
      'sodium_mg',
    };

    for (final result in results) {
      for (final driver in result.drivers) {
        expect(columns, contains(driver.nutrient));
      }
    }
  });
}
