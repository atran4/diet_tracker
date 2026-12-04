/// Data classes shared between the Insights screen and the risk model.
/// This file is the contract: if these shapes stay the same, the model
/// can be swapped in without touching the UI.
library;

enum RiskLevel { lower, moderate, higher }

enum DriverDirection {
  /// This nutrient is pushing the result toward higher risk.
  up,

  /// This nutrient is pushing the result toward lower risk.
  down,
}

/// What the model receives.
class RiskInput {
  // Profile (not collected yet, so these are nullable for now).
  final int? age;
  final String? sex;
  final double? heightCm;
  final double? weightKg;
  final String? activityLevel;

  /// Daily averages over days that have entries.
  /// Keys match the food_logs columns:
  /// calories, protein_g, carbs_g, fat_g, sugar_g, fiber_g,
  /// saturated_fat_g, sodium_mg
  final Map<String, double> averages;

  /// Number of days in the window with at least one logged food.
  final int daysLogged;

  /// Size of the window (7, 14 or 30 days).
  final int windowDays;

  const RiskInput({
    this.age,
    this.sex,
    this.heightCm,
    this.weightKg,
    this.activityLevel,
    required this.averages,
    required this.daysLogged,
    required this.windowDays,
  });

  /// Computed from height and weight when both are available.
  double? get bmi {
    if (heightCm == null || weightKg == null || heightCm! <= 0) return null;
    final meters = heightCm! / 100;
    return weightKg! / (meters * meters);
  }

  Map<String, dynamic> toJson() => {
        'bmi': bmi,
        'age': age,
        'sex': sex,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'activity_level': activityLevel,
        'averages': averages,
        'days_logged': daysLogged,
        'window_days': windowDays,
      };
}

class RiskDriver {
  /// Database-style key, e.g. 'sodium_mg'.
  final String nutrient;
  final DriverDirection direction;

  /// Plain-language detail, e.g. "Average 2,800 mg/day".
  final String detail;

  const RiskDriver({
    required this.nutrient,
    required this.direction,
    required this.detail,
  });

  factory RiskDriver.fromJson(Map<String, dynamic> json) => RiskDriver(
        nutrient: json['nutrient'] as String,
        direction: json['direction'] == 'up'
            ? DriverDirection.up
            : DriverDirection.down,
        detail: json['detail'] as String? ?? '',
      );
}

/// What the model returns, one per condition.
class RiskResult {
  /// Machine id, e.g. 'type2_diabetes' or 'heart_disease'.
  final String condition;

  /// Display title, e.g. "Type 2 Diabetes".
  final String title;

  final RiskLevel level;

  /// The one or two nutrients pushing the result up or down.
  final List<RiskDriver> drivers;

  /// Plain-language explanation. Use "associated with" wording,
  /// not diagnosis or probability.
  final String message;

  /// Optional small, specific action.
  final String? suggestion;

  const RiskResult({
    required this.condition,
    required this.title,
    required this.level,
    required this.drivers,
    required this.message,
    this.suggestion,
  });

  factory RiskResult.fromJson(Map<String, dynamic> json) => RiskResult(
        condition: json['condition'] as String,
        title: json['title'] as String,
        level: RiskLevel.values.firstWhere(
          (l) => l.name == json['level'],
          orElse: () => RiskLevel.moderate,
        ),
        drivers: ((json['drivers'] as List?) ?? [])
            .map((d) => RiskDriver.fromJson(d as Map<String, dynamic>))
            .toList(),
        message: json['message'] as String? ?? '',
        suggestion: json['suggestion'] as String?,
      );
}