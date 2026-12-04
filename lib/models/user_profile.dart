/// The user's saved profile. Stored only on the device.
///
/// Height and weight are ALWAYS stored in metric (cm and kg), whatever
/// units the user typed them in. [usesImperial] only remembers which
/// units to show on the Profile screen.
///
/// Allowed values (so the model side knows what to expect):
///   sex:            'female' | 'male' | 'other'
///   activityLevel:  'sedentary' | 'light' | 'moderate' | 'active'
///
/// BMI is never stored. It is computed from height and weight.
class UserProfile {
  final int age;
  final String sex;
  final double heightCm;
  final double weightKg;
  final String activityLevel;
  final bool usesImperial;

  const UserProfile({
    required this.age,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.activityLevel,
    this.usesImperial = false,
  });

  // ---------- unit conversion ----------

  static const double cmPerInch = 2.54;
  static const double kgPerPound = 0.45359237;

  static double feetInchesToCm(double feet, double inches) =>
      (feet * 12 + inches) * cmPerInch;

  static double poundsToKg(double pounds) => pounds * kgPerPound;

  static double kgToPounds(double kg) => kg / kgPerPound;

  /// Splits centimetres into whole feet and inches (to 1 decimal).
  static (int feet, double inches) cmToFeetInches(double cm) {
    final totalInches = (cm / cmPerInch * 10).round() / 10;
    var feet = (totalInches / 12).floor();
    var inches = ((totalInches - feet * 12) * 10).round() / 10;

    if (inches >= 12) {
      feet += 1;
      inches -= 12;
    }

    return (feet, inches);
  }

  // ---------- BMI ----------

  double get bmi => bmiFrom(heightCm, weightKg);

  static double bmiFrom(double heightCm, double weightKg) {
    final meters = heightCm / 100;
    return weightKg / (meters * meters);
  }

  /// Neutral wording on purpose. BMI is only a rough screening number.
  static String bmiCategory(double bmi) {
    if (bmi < 18.5) return 'Below the typical range';
    if (bmi < 25) return 'Within the typical range';
    if (bmi < 30) return 'Above the typical range';
    return 'Well above the typical range';
  }

  // ---------- storage ----------

  Map<String, dynamic> toJson() => {
        'age': age,
        'sex': sex,
        'height_cm': heightCm,
        'weight_kg': weightKg,
        'activity_level': activityLevel,
        'uses_imperial': usesImperial,
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        age: (json['age'] as num).toInt(),
        sex: json['sex'] as String,
        heightCm: (json['height_cm'] as num).toDouble(),
        weightKg: (json['weight_kg'] as num).toDouble(),
        activityLevel: json['activity_level'] as String,
        usesImperial: json['uses_imperial'] as bool? ?? false,
      );
}