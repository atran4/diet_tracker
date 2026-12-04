import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../services/profile_service.dart';

const Color _brandGreen = Color(0xFF388E75);

const List<(String, String)> _sexOptions = [
  ('female', 'Female'),
  ('male', 'Male'),
  ('other', 'Other'),
];

const List<(String, String, String)> _activityOptions = [
  ('sedentary', 'Sedentary', 'Little or no exercise, mostly sitting.'),
  ('light', 'Light', 'Light exercise 1 to 3 days a week.'),
  ('moderate', 'Moderate', 'Moderate exercise 3 to 5 days a week.'),
  ('active', 'Active', 'Hard exercise most days of the week.'),
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  final _ageController = TextEditingController();

  // Metric height (cm) or imperial height (feet + inches), depending on
  // the selected units. Only the relevant ones are shown.
  final _heightController = TextEditingController();
  final _feetController = TextEditingController();
  final _inchesController = TextEditingController();

  // Kilograms or pounds, depending on the selected units.
  final _weightController = TextEditingController();

  String? _sex;
  String? _activity;
  bool _imperial = false;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hadProfile = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _feetController.dispose();
    _inchesController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  // ---------- unit handling ----------

  String _trim(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  /// Height in cm from whatever is currently typed, or null if incomplete.
  double? get _heightCm {
    if (!_imperial) {
      final cm = double.tryParse(_heightController.text);
      return (cm == null || cm <= 0) ? null : cm;
    }

    final feet = double.tryParse(_feetController.text);
    if (feet == null) return null;

    final inches = double.tryParse(_inchesController.text) ?? 0;
    final cm = UserProfile.feetInchesToCm(feet, inches);

    return cm <= 0 ? null : cm;
  }

  /// Weight in kg from whatever is currently typed, or null if incomplete.
  double? get _weightKg {
    final value = double.tryParse(_weightController.text);
    if (value == null || value <= 0) return null;

    return _imperial ? UserProfile.poundsToKg(value) : value;
  }

  double? get _bmi {
    final height = _heightCm;
    final weight = _weightKg;

    if (height == null || weight == null) return null;

    return UserProfile.bmiFrom(height, weight);
  }

  /// Fills the height fields for the current units from a value in cm.
  void _fillHeight(double? cm) {
    if (cm == null) {
      _heightController.clear();
      _feetController.clear();
      _inchesController.clear();
      return;
    }

    if (_imperial) {
      final (feet, inches) = UserProfile.cmToFeetInches(cm);
      _feetController.text = feet.toString();
      _inchesController.text = _trim(inches);
      _heightController.clear();
    } else {
      _heightController.text = _trim(double.parse(cm.toStringAsFixed(1)));
      _feetController.clear();
      _inchesController.clear();
    }
  }

  /// Fills the weight field for the current units from a value in kg.
  void _fillWeight(double? kg) {
    if (kg == null) {
      _weightController.clear();
      return;
    }

    final value = _imperial ? UserProfile.kgToPounds(kg) : kg;
    _weightController.text = _trim(double.parse(value.toStringAsFixed(1)));
  }

  /// Switches units and converts what the user already typed.
  void _setUnits(bool imperial) {
    if (imperial == _imperial) return;

    // Read in the OLD units before switching.
    final cm = _heightCm;
    final kg = _weightKg;

    setState(() {
      _imperial = imperial;
      _fillHeight(cm);
      _fillWeight(kg);
    });
  }

  // ---------- load / save ----------

  Future<void> _loadProfile() async {
    final profile = await ProfileService.load();

    if (!mounted) return;

    setState(() {
      if (profile != null) {
        _hadProfile = true;
        _imperial = profile.usesImperial;
        _ageController.text = profile.age.toString();
        _sex = profile.sex;
        _activity = profile.activityLevel;
        _fillHeight(profile.heightCm);
        _fillWeight(profile.weightKg);
      }
      _isLoading = false;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_sex == null) {
      _showMessage('Please choose an option for sex.');
      return;
    }

    if (_activity == null) {
      _showMessage('Please choose an activity level.');
      return;
    }

    final cm = _heightCm;
    final kg = _weightKg;

    if (cm == null || kg == null) {
      _showMessage('Please enter your height and weight.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await ProfileService.save(
        UserProfile(
          age: int.parse(_ageController.text),
          sex: _sex!,
          // Always stored in metric.
          heightCm: double.parse(cm.toStringAsFixed(1)),
          weightKg: double.parse(kg.toStringAsFixed(1)),
          activityLevel: _activity!,
          usesImperial: _imperial,
        ),
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage('Could not save profile: $e');
    }
  }

  Future<void> _clear() async {
    await ProfileService.clear();

    if (!mounted) return;

    Navigator.pop(context, true);
  }

  // ---------- validation ----------

  String? _validateNumber(
    String? value, {
    required String label,
    required double min,
    required double max,
    bool wholeNumber = false,
  }) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter your $label';
    }

    final number = wholeNumber
        ? int.tryParse(value)?.toDouble()
        : double.tryParse(value);

    if (number == null) return 'Enter a valid number';

    if (number < min || number > max) {
      return '$label must be between ${min.toInt()} and ${max.toInt()}';
    }

    return null;
  }

  // Inches may be left empty (treated as 0).
  String? _validateInches(String? value) {
    if (value == null || value.trim().isEmpty) return null;

    final number = double.tryParse(value);

    if (number == null) return 'Enter a valid number';
    if (number < 0 || number >= 12) return 'Use 0 to 11.9';

    return null;
  }

  // ---------- UI ----------

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildHeightField() {
    if (!_imperial) {
      return TextFormField(
        controller: _heightController,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
        ],
        decoration: const InputDecoration(
          border: OutlineInputBorder(),
          suffixText: 'cm',
        ),
        onChanged: (_) => setState(() {}),
        validator: (v) => _validateNumber(
          v,
          label: 'height',
          min: 100,
          max: 250,
        ),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            controller: _feetController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              suffixText: 'ft',
            ),
            onChanged: (_) => setState(() {}),
            validator: (v) => _validateNumber(
              v,
              label: 'feet',
              min: 3,
              max: 8,
              wholeNumber: true,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            controller: _inchesController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
            ],
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              suffixText: 'in',
            ),
            onChanged: (_) => setState(() {}),
            validator: _validateInches,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bmi = _bmi;
    final activityDescription = _activityOptions
        .where((o) => o.$1 == _activity)
        .map((o) => o.$3)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your Profile'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(
                    'Used to personalize your insights. This information '
                    'stays on this device.',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('Metric'),
                          icon: Icon(Icons.straighten),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('Imperial'),
                          icon: Icon(Icons.height),
                        ),
                      ],
                      selected: {_imperial},
                      onSelectionChanged: (selection) {
                        _setUnits(selection.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 24),

                  _label('Age'),
                  TextFormField(
                    controller: _ageController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      suffixText: 'years',
                    ),
                    validator: (v) => _validateNumber(
                      v,
                      label: 'age',
                      min: 18,
                      max: 120,
                      wholeNumber: true,
                    ),
                  ),
                  const SizedBox(height: 20),

                  _label('Sex'),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in _sexOptions)
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: _sex == option.$1,
                          selectedColor: const Color(0xFFD5EBE3),
                          onSelected: (_) {
                            setState(() {
                              _sex = option.$1;
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  _label('Height'),
                  _buildHeightField(),
                  const SizedBox(height: 20),

                  _label('Weight'),
                  TextFormField(
                    controller: _weightController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      suffixText: _imperial ? 'lb' : 'kg',
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (v) => _imperial
                        ? _validateNumber(
                            v,
                            label: 'weight',
                            min: 66,
                            max: 660,
                          )
                        : _validateNumber(
                            v,
                            label: 'weight',
                            min: 30,
                            max: 300,
                          ),
                  ),
                  const SizedBox(height: 16),

                  // Live BMI (calculated, never stored).
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.monitor_weight_outlined,
                          color: _brandGreen,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bmi == null
                                    ? 'BMI'
                                    : 'BMI ${bmi.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                bmi == null
                                    ? 'Enter height and weight to calculate.'
                                    : '${UserProfile.bmiCategory(bmi)}. '
                                        'BMI is only a rough screening '
                                        'number.',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  _label('Activity level'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final option in _activityOptions)
                        ChoiceChip(
                          label: Text(option.$2),
                          selected: _activity == option.$1,
                          selectedColor: const Color(0xFFD5EBE3),
                          onSelected: (_) {
                            setState(() {
                              _activity = option.$1;
                            });
                          },
                        ),
                    ],
                  ),
                  if (activityDescription != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      activityDescription,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),

                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isSaving ? null : _save,
                      child: Text(_isSaving ? 'Saving...' : 'Save profile'),
                    ),
                  ),

                  if (_hadProfile) ...[
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: _clear,
                        child: const Text('Delete my profile data'),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                ],
              ),
            ),
    );
  }
}