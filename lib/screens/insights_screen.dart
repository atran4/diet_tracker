import 'package:flutter/material.dart';

import '../database/food_log_helper.dart';
import '../models/risk_result.dart';
import '../models/user_profile.dart';
import '../services/nhanes_risk_service.dart';
import '../services/profile_service.dart';
import '../services/risk_service.dart';
import 'profile_screen.dart';

const Color _brandGreen = Color(0xFF388E75);

/// Minimum number of logged days before showing results.
/// Raise this (e.g. to 7 or 14) before the final demo.
const int _minDaysForInsights = 3;

const List<int> _windowOptions = [7, 14, 30];

/// Dev-only: shows chips that preview the screen with sample data.
/// Set to false before the final demo.
const bool _showDemoPicker = true;

Map<String, double> _sampleAverages(String scenario) {
  switch (scenario) {
    case 'higher':
      return {
        'calories': 2600,
        'protein_g': 85,
        'carbs_g': 320,
        'fat_g': 95,
        'sugar_g': 85,
        'fiber_g': 12,
        'saturated_fat_g': 32,
        'sodium_mg': 3400,
      };
    case 'mixed':
      return {
        'calories': 2200,
        'protein_g': 70,
        'carbs_g': 270,
        'fat_g': 75,
        'sugar_g': 65,
        'fiber_g': 20,
        'saturated_fat_g': 14,
        'sodium_mg': 2700,
      };
    default: // 'lower'
      return {
        'calories': 2000,
        'protein_g': 90,
        'carbs_g': 240,
        'fat_g': 65,
        'sugar_g': 30,
        'fiber_g': 30,
        'saturated_fat_g': 12,
        'sodium_mg': 1800,
      };
  }
}

const List<String> _nutrientKeys = [
  'calories',
  'protein_g',
  'carbs_g',
  'fat_g',
  'sugar_g',
  'fiber_g',
  'saturated_fat_g',
  'sodium_mg',
];

class InsightsScreen extends StatefulWidget {
  /// Defaults to the NHANES model. Pass MockRiskService() to fall back to
  /// the threshold rules.
  final RiskService? service;

  const InsightsScreen({super.key, this.service});

  @override
  InsightsScreenState createState() => InsightsScreenState();
}

class InsightsScreenState extends State<InsightsScreen> {
  late final RiskService _service = widget.service ?? NhanesRiskService();

  int _windowDays = 14;
  int _loadId = 0;

  /// null = real data, otherwise 'higher', 'mixed' or 'lower'.
  String? _demoScenario;

  UserProfile? _profile;

  bool _isLoading = true;
  String? _errorMessage;

  int _daysLogged = 0;
  Map<String, double> _averages = {};
  List<RiskResult> _results = [];

  @override
  void initState() {
    super.initState();
    _loadInsights();
  }

  /// Called from main.dart when the Insights tab is selected.
  Future<void> refreshInsights() async {
    await _loadInsights();
  }

  Future<void> _loadInsights() async {
    final currentId = ++_loadId;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      _profile = await ProfileService.load();

      // Sample-data preview: skip the database entirely.
      if (_demoScenario != null) {
        final sample = _sampleAverages(_demoScenario!);
        const sampleDays = 10;

        final results = await _service.assess(
          RiskInput(
            age: _profile?.age,
            sex: _profile?.sex,
            heightCm: _profile?.heightCm,
            weightKg: _profile?.weightKg,
            activityLevel: _profile?.activityLevel,
            averages: sample,
            daysLogged: sampleDays,
            windowDays: _windowDays,
          ),
        );

        if (!mounted || currentId != _loadId) return;

        setState(() {
          _daysLogged = sampleDays;
          _averages = sample;
          _results = results;
          _isLoading = false;
        });
        return;
      }

      final today = DateTime.now();
      final start = DateTime(
        today.year,
        today.month,
        today.day - (_windowDays - 1),
      );
      final end = DateTime(today.year, today.month, today.day + 1);

      final logs = await FoodLogHelper.instance.getFoodLogsForRange(
        start,
        end,
      );

      final sums = <String, double>{for (final k in _nutrientKeys) k: 0.0};
      final loggedDays = <String>{};

      for (final log in logs) {
        final time = DateTime.tryParse(log['logged_at'].toString());
        if (time == null) continue;

        loggedDays.add('${time.year}-${time.month}-${time.day}');

        for (final key in _nutrientKeys) {
          sums[key] = sums[key]! + ((log[key] as num?)?.toDouble() ?? 0);
        }
      }

      final daysLogged = loggedDays.length;
      final averages = <String, double>{
        for (final k in _nutrientKeys)
          k: daysLogged == 0 ? 0.0 : sums[k]! / daysLogged,
      };

      var results = <RiskResult>[];

      if (daysLogged >= _minDaysForInsights) {
        results = await _service.assess(
          RiskInput(
            age: _profile?.age,
            sex: _profile?.sex,
            heightCm: _profile?.heightCm,
            weightKg: _profile?.weightKg,
            activityLevel: _profile?.activityLevel,
            averages: averages,
            daysLogged: daysLogged,
            windowDays: _windowDays,
          ),
        );
      }

      if (!mounted || currentId != _loadId) return;

      setState(() {
        _daysLogged = daysLogged;
        _averages = averages;
        _results = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || currentId != _loadId) return;

      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  // ---------- helpers ----------

  Color _levelColor(RiskLevel level) {
    switch (level) {
      case RiskLevel.lower:
        return _brandGreen;
      case RiskLevel.moderate:
        return Colors.orange.shade700;
      case RiskLevel.higher:
        return Colors.deepOrange.shade600;
    }
  }

  String _levelLabel(RiskLevel level) {
    switch (level) {
      case RiskLevel.lower:
        return 'Lower';
      case RiskLevel.moderate:
        return 'Moderate';
      case RiskLevel.higher:
        return 'Higher';
    }
  }

  String _nutrientLabel(String key) {
    const labels = {
      'calories': 'Calories',
      'protein_g': 'Protein',
      'carbs_g': 'Carbohydrates',
      'fat_g': 'Total fat',
      'sugar_g': 'Sugar',
      'fiber_g': 'Fiber',
      'saturated_fat_g': 'Saturated fat',
      'sodium_mg': 'Sodium',
    };
    return labels[key] ?? key;
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.shade200),
    );
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Health Insights',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Your profile',
            onPressed: _openProfile,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Unable to load insights:\n$_errorMessage',
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadInsights,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      const Text(
                        'How your eating pattern compares with national '
                        'health data over time.',
                        style: TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                      const SizedBox(height: 16),

                      _buildWindowChips(),

                      if (_showDemoPicker) ...[
                        const SizedBox(height: 12),
                        _buildDemoPicker(),
                      ],

                      const SizedBox(height: 20),

                      if (_profile == null) ...[
                        _buildProfilePrompt(),
                        const SizedBox(height: 16),
                      ],

                      _buildPatternSummary(),

                      const SizedBox(height: 24),

                      if (_daysLogged < _minDaysForInsights)
                        _buildNotEnoughData()
                      else ...[
                        const Text(
                          'Associated Risk Patterns',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 12),
                        for (final result in _results) ...[
                          _buildResultCard(result),
                          const SizedBox(height: 14),
                        ],
                      ],

                      const SizedBox(height: 10),
                      _buildDisclaimer(),
                    ],
                  ),
                ),
    );
  }

  // ---------- sections ----------

  Widget _buildWindowChips() {
    return Wrap(
      spacing: 8,
      children: [
        for (final days in _windowOptions)
          ChoiceChip(
            label: Text('Last $days days'),
            selected: _windowDays == days,
            selectedColor: const Color(0xFFD5EBE3),
            onSelected: (_) {
              if (_windowDays == days) return;
              setState(() {
                _windowDays = days;
              });
              _loadInsights();
            },
          ),
      ],
    );
  }

  Future<void> _openProfile() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (context) => const ProfileScreen()),
    );

    if (saved == true) {
      _loadInsights();
    }
  }

  Widget _buildProfilePrompt() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF5F0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.person_outline, color: _brandGreen, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Set up your profile',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  'Age, height and weight help personalize your insights.',
                  style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: _openProfile,
            child: const Text('Set up'),
          ),
        ],
      ),
    );
  }

  Widget _buildDemoPicker() {
    const options = <(String?, String)>[
      (null, 'My data'),
      ('higher', 'Sample: higher'),
      ('mixed', 'Sample: mixed'),
      ('lower', 'Sample: lower'),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.amber.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _demoScenario == null
                ? 'Preview (dev only): try sample data'
                : 'Showing sample data, not your food log',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(option.$2),
                  selected: _demoScenario == option.$1,
                  onSelected: (_) {
                    setState(() {
                      _demoScenario = option.$1;
                    });
                    _loadInsights();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPatternSummary() {
    const rows = [
      ('calories', 'kcal', 0),
      ('sodium_mg', 'mg', 0),
      ('sugar_g', 'g', 1),
      ('saturated_fat_g', 'g', 1),
      ('fiber_g', 'g', 1),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Pattern',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            '$_daysLogged of $_windowDays days logged. '
            'Averages use only days with entries.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          const SizedBox(height: 12),
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_nutrientLabel(row.$1)),
                  Text(
                    _daysLogged == 0
                        ? '–'
                        : '${(_averages[row.$1] ?? 0).toStringAsFixed(row.$3)} '
                            '${row.$2} / day',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNotEnoughData() {
    final remaining = _minDaysForInsights - _daysLogged;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          const Icon(Icons.hourglass_empty, size: 40, color: _brandGreen),
          const SizedBox(height: 12),
          const Text(
            'Not enough data yet',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Log food on $remaining more '
            '${remaining == 1 ? 'day' : 'days'} to see insights. '
            'Patterns over several days are more meaningful than a single '
            'meal.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }

  Widget _buildResultCard(RiskResult result) {
    final color = _levelColor(result.level);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  result.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _levelLabel(result.level),
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(result.message, style: const TextStyle(fontSize: 14)),
          if (result.drivers.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Main drivers',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            for (final driver in result.drivers)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      driver.direction == DriverDirection.up
                          ? Icons.arrow_upward
                          : Icons.arrow_downward,
                      size: 16,
                      color: driver.direction == DriverDirection.up
                          ? Colors.deepOrange.shade600
                          : _brandGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_nutrientLabel(driver.nutrient)}: ${driver.detail}',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (result.suggestion != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF5F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline,
                    size: 18,
                    color: _brandGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      result.suggestion!,
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDisclaimer() {
    return Text(
      'These insights describe patterns associated with health outcomes in '
      'population data. They are not a diagnosis and do not predict your '
      'personal chance of disease. Talk with a healthcare professional '
      'about your health.',
      textAlign: TextAlign.center,
      style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
    );
  }
}