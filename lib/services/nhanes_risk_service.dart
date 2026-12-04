import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../models/risk_result.dart';
import 'risk_service.dart';

/// Scores the user against the logistic regressions fitted on NHANES
/// 2017-2018 in scripts/build_risk_model.py.
///
/// The model works in per-calorie units, so the daily averages coming from
/// the food log are converted before scoring. What the screen shows is not
/// a probability but how far this eating pattern moves the odds compared
/// with an average US adult diet, reported as lower / moderate / higher.
///
/// The shipped fit adjusts for age, calories and sex but not BMI, because
/// weight gain is one of the ways diet leads to these conditions and
/// adjusting for it would hide that. So the score answers "how does this
/// eating pattern compare" rather than "what is this person's risk".
class NhanesRiskService implements RiskService {
  static const String _assetPath = 'assets/model/risk_model.json';

  /// Used when no profile has been saved. The NHANES sample mean age.
  static const double _defaultAge = 48;

  /// A nutrient is only named as a driver below this p-value.
  static const double _significanceLevel = 0.05;

  /// How each model variable is shown. Both cards offer all four; the
  /// p-value filter decides which ones the data supports naming.
  static const Map<String, _NutrientDisplay> _displays = {
    'added_sugar_pct_kcal': _NutrientDisplay(
      key: 'sugar_g',
      unit: '% of calories from sugar',
    ),
    'sat_fat_pct_kcal': _NutrientDisplay(
      key: 'saturated_fat_g',
      unit: '% of calories from saturated fat',
    ),
    'sodium_mg_per_1000kcal': _NutrientDisplay(
      key: 'sodium_mg',
      unit: 'mg per 1,000 kcal',
    ),
    'fiber_g_per_1000kcal': _NutrientDisplay(
      key: 'fiber_g',
      unit: 'g per 1,000 kcal',
    ),
  };

  Map<String, dynamic>? _model;

  Future<Map<String, dynamic>> _loadModel() async {
    final cached = _model;
    if (cached != null) return cached;

    final raw = await rootBundle.loadString(_assetPath);
    final model = jsonDecode(raw) as Map<String, dynamic>;
    _model = model;
    return model;
  }

  @override
  Future<List<RiskResult>> assess(RiskInput input) async {
    final model = await _loadModel();
    final outcomes = model['outcomes'] as Map<String, dynamic>;

    final features = _features(input);

    return [
      _diabetes(outcomes['dysglycemia'] as Map<String, dynamic>, features),
      _heart(outcomes['elevated_bp'] as Map<String, dynamic>, features),
    ];
  }

  /// Turns daily averages and the profile into the model's own variables.
  ///
  /// Age, calories and sex are built even though the diet score cancels
  /// them out, because they are part of the fit and would be needed to
  /// score a full probability.
  Map<String, double> _features(RiskInput input) {
    final kcal = input.averages['calories'] ?? 0;

    // Without calories the per-calorie ratios are undefined, so fall back to
    // a 2,000 kcal day rather than dividing by zero.
    final basis = kcal > 0 ? kcal : 2000.0;

    return {
      'added_sugar_pct_kcal':
          (input.averages['sugar_g'] ?? 0) * 4 / basis * 100,
      'sat_fat_pct_kcal':
          (input.averages['saturated_fat_g'] ?? 0) * 9 / basis * 100,
      'sodium_mg_per_1000kcal':
          (input.averages['sodium_mg'] ?? 0) / basis * 1000,
      'fiber_g_per_1000kcal': (input.averages['fiber_g'] ?? 0) / basis * 1000,
      'age': (input.age ?? _defaultAge).toDouble(),
      'kcal': basis,
      'female': input.sex == 'female' ? 1.0 : 0.0,
    };
  }

  /// How much this eating pattern moves the log-odds, compared with an
  /// average US diet. Age, calories and sex cancel out, so what is left is
  /// the part of the prediction the user can actually change.
  ///
  /// Reported this way rather than as a probability on purpose: age alone
  /// swamps every nutrient in this model, so a raw probability would mostly
  /// tell the user how old they are.
  double _dietContribution(
    Map<String, dynamic> outcome,
    Map<String, double> features,
  ) {
    final coefficients = outcome['coefficients'] as Map<String, dynamic>;
    final means = outcome['means'] as Map<String, dynamic>;
    final stds = outcome['stds'] as Map<String, dynamic>;

    var logOdds = 0.0;

    for (final name in _displays.keys) {
      final mean = (means[name] as num).toDouble();
      final std = (stds[name] as num).toDouble();
      if (std == 0) continue;

      final scaled = ((features[name] ?? mean) - mean) / std;
      logOdds += (coefficients[name] as num).toDouble() * scaled;
    }

    return logOdds;
  }

  /// Bands the diet contribution. The cut points are odds ratios against an
  /// average US diet: below 1.0 is better than average, and 1.15 is about
  /// where a pattern is consistently worse across the nutrients that matter
  /// rather than slightly off on one.
  RiskLevel _levelFor(double contribution) {
    final oddsRatio = exp(contribution);

    if (oddsRatio < 1.0) return RiskLevel.lower;
    if (oddsRatio < 1.15) return RiskLevel.moderate;
    return RiskLevel.higher;
  }

  /// One driver per nutrient that the model links to this outcome and that
  /// sits in the population's top or bottom quarter.
  List<RiskDriver> _drivers(
    Map<String, dynamic> outcome,
    Map<String, double> features,
    Map<String, _NutrientDisplay> shown,
  ) {
    final quartiles = outcome['quartiles'] as Map<String, dynamic>;
    final coefficients = outcome['coefficients'] as Map<String, dynamic>;
    final pValues = outcome['p_values'] as Map<String, dynamic>;
    final drivers = <RiskDriver>[];

    shown.forEach((name, display) {
      // Only name a nutrient the data actually links to this outcome.
      // Several coefficients are not significant, and one of them (fiber
      // and dysglycemia) points the opposite way to the known biology,
      // which is what an underpowered estimate looks like. Reading those
      // signs out to a user would be inventing a finding.
      if ((pValues[name] as num).toDouble() >= _significanceLevel) return;

      final cuts = (quartiles[name] as List)
          .map((v) => (v as num).toDouble())
          .toList();
      final value = features[name] ?? 0;
      final coefficient = (coefficients[name] as num).toDouble();

      // Above the 75th percentile, this nutrient pushes the prediction in
      // whichever direction its coefficient points; below the 25th, the
      // opposite. In between it is not worth calling out.
      final DriverDirection direction;
      if (value >= cuts[2]) {
        direction = coefficient > 0 ? DriverDirection.up : DriverDirection.down;
      } else if (value <= cuts[0]) {
        direction = coefficient > 0 ? DriverDirection.down : DriverDirection.up;
      } else {
        return;
      }

      final position = value >= cuts[1] ? 'above' : 'below';

      drivers.add(RiskDriver(
        nutrient: display.key,
        direction: direction,
        detail: '${display.format(value)} '
            '($position the US adult median of ${display.format(cuts[1])})',
      ));
    });

    return drivers;
  }

  /// True when this nutrient was flagged as pushing the result up, which is
  /// the only case where suggesting a change to it makes sense.
  bool _raisedBy(List<RiskDriver> drivers, String key) {
    return drivers.any(
      (d) => d.nutrient == key && d.direction == DriverDirection.up,
    );
  }

  RiskResult _diabetes(
    Map<String, dynamic> outcome,
    Map<String, double> features,
  ) {
    final level = _levelFor(_dietContribution(outcome, features));

    final drivers = _drivers(outcome, features, _displays);

    return RiskResult(
      condition: 'type2_diabetes',
      title: 'Type 2 Diabetes',
      level: level,
      drivers: drivers,
      message: switch (level) {
        RiskLevel.lower =>
          'Compared with an average US adult diet, your eating pattern '
              'sits on the lower side for blood sugar in the prediabetic '
              'range.',
        RiskLevel.moderate =>
          'Your eating pattern sits near the US adult average for blood '
              'sugar in the prediabetic range.',
        RiskLevel.higher =>
          'Your eating pattern sits on the higher side for blood sugar in '
              'the prediabetic range, compared with an average US adult '
              'diet.',
      },
      suggestion: _raisedBy(drivers, 'sugar_g')
          ? 'Swapping one sugary drink a day for water or an unsweetened '
              'option could lower your average sugar.'
          : _raisedBy(drivers, 'sodium_mg')
              ? 'Sodium tracked with blood sugar here as well as with blood '
                  'pressure. Packaged foods are usually where most of it '
                  'comes from.'
              : null,
    );
  }

  RiskResult _heart(
    Map<String, dynamic> outcome,
    Map<String, double> features,
  ) {
    final level = _levelFor(_dietContribution(outcome, features));

    final drivers = _drivers(outcome, features, _displays);

    return RiskResult(
      condition: 'heart_disease',
      title: 'Elevated Blood Pressure',
      level: level,
      drivers: drivers,
      message: switch (level) {
        RiskLevel.lower =>
          'Compared with an average US adult diet, your eating pattern '
              'sits on the lower side for elevated blood pressure.',
        RiskLevel.moderate =>
          'Your eating pattern sits near the US adult average for elevated '
              'blood pressure.',
        RiskLevel.higher =>
          'Your eating pattern sits on the higher side for elevated blood '
              'pressure, compared with an average US adult diet.',
      },
      suggestion: _raisedBy(drivers, 'sodium_mg')
          ? 'Sodium was the one dietary measure clearly linked to blood '
              'pressure in the data. Lower-sodium versions of packaged '
              'foods, or one more meal cooked at home, would bring your '
              'average down.'
          : null,
    );
  }
}

/// How one model variable is shown on the Insights screen.
class _NutrientDisplay {
  /// The food_logs column the screen labels the driver with.
  final String key;
  final String unit;

  const _NutrientDisplay({required this.key, required this.unit});

  String format(double value) => '${value.toStringAsFixed(1)} $unit';
}
