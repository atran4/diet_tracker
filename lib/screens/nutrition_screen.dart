import 'package:flutter/material.dart';
import '../database/food_log_helper.dart';

const Color _brandGreen = Color(0xFF388E75);

// Reference values: FDA Daily Values for a 2,000 kcal diet.
// Replace with personalized targets once a profile screen exists.
const double _calorieTarget = 2000;

class _Metric {
  final String key;
  final String label;
  final String shortLabel;
  final String unit;
  final double target;

  /// true  = a limit (lower is better, e.g. sodium)
  /// false = a goal (higher is better, e.g. fiber)
  final bool isLimit;
  final int decimals;

  const _Metric({
    required this.key,
    required this.label,
    required this.shortLabel,
    required this.unit,
    required this.target,
    required this.isLimit,
    required this.decimals,
  });
}

const _calories = _Metric(
  key: 'calories',
  label: 'Calories',
  shortLabel: 'Calories',
  unit: 'kcal',
  target: _calorieTarget,
  isLimit: false,
  decimals: 0,
);

const _sodium = _Metric(
  key: 'sodium_mg',
  label: 'Sodium',
  shortLabel: 'Sodium',
  unit: 'mg',
  target: 2300,
  isLimit: true,
  decimals: 0,
);

const _satFat = _Metric(
  key: 'saturated_fat_g',
  label: 'Saturated Fat',
  shortLabel: 'Sat. fat',
  unit: 'g',
  target: 20,
  isLimit: true,
  decimals: 1,
);

const _sugar = _Metric(
  key: 'sugar_g',
  label: 'Sugar',
  shortLabel: 'Sugar',
  unit: 'g',
  target: 50,
  isLimit: true,
  decimals: 1,
);

const _fiber = _Metric(
  key: 'fiber_g',
  label: 'Fiber',
  shortLabel: 'Fiber',
  unit: 'g',
  target: 28,
  isLimit: false,
  decimals: 1,
);

const _protein = _Metric(
  key: 'protein_g',
  label: 'Protein',
  shortLabel: 'Protein',
  unit: 'g',
  target: 50,
  isLimit: false,
  decimals: 1,
);

const List<_Metric> _targetMetrics = [
  _sodium,
  _satFat,
  _sugar,
  _fiber,
  _protein,
];

const List<_Metric> _chartMetrics = [
  _calories,
  _sodium,
  _sugar,
  _satFat,
  _fiber,
];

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

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  NutritionScreenState createState() => NutritionScreenState();
}

class NutritionScreenState extends State<NutritionScreen> {
  DateTime _selectedDate = DateTime.now();

  bool _isLoading = true;
  String? _errorMessage;

  // Seven days ending on the selected date. Index 6 is the selected day.
  List<DateTime> _days = [];
  List<Map<String, double>> _daily = [];
  List<int> _entryCounts = [];

  _Metric _chartMetric = _calories;

  @override
  void initState() {
    super.initState();
    _loadNutrition();
  }

  Future<void> refreshNutrition() async {
    await _loadNutrition();
  }

  // Load seven days of data with a single query.
  Future<void> _loadNutrition() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final selected = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
      );

      final days = List.generate(
        7,
        (i) => DateTime(selected.year, selected.month, selected.day - (6 - i)),
      );

      final logs = await FoodLogHelper.instance.getFoodLogsForRange(
        days.first,
        DateTime(selected.year, selected.month, selected.day + 1),
      );

      final daily = List.generate(
        7,
        (_) => <String, double>{for (final k in _nutrientKeys) k: 0.0},
      );
      final counts = List<int>.filled(7, 0);

      for (final log in logs) {
        final time = DateTime.tryParse(log['logged_at'].toString());
        if (time == null) continue;

        final index = days.indexWhere(
          (d) =>
              d.year == time.year &&
              d.month == time.month &&
              d.day == time.day,
        );
        if (index == -1) continue;

        counts[index]++;
        for (final key in _nutrientKeys) {
          daily[index][key] =
              daily[index][key]! + ((log[key] as num?)?.toDouble() ?? 0);
        }
      }

      if (!mounted) return;

      setState(() {
        _days = days;
        _daily = daily;
        _entryCounts = counts;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _selectDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (pickedDate != null) {
      setState(() {
        _selectedDate = pickedDate;
      });

      _loadNutrition();
    }
  }

  // ---------- helpers ----------

  double _today(String key) => _daily.isEmpty ? 0 : _daily[6][key] ?? 0;

  int get _todayEntries => _entryCounts.isEmpty ? 0 : _entryCounts[6];

  int get _daysLogged => _entryCounts.where((c) => c > 0).length;

  /// Average over days that have at least one entry.
  double? _average(String key) {
    if (_daysLogged == 0) return null;

    double sum = 0;
    for (int i = 0; i < 7; i++) {
      if (_entryCounts[i] > 0) sum += _daily[i][key] ?? 0;
    }
    return sum / _daysLogged;
  }

  String _fmt(double value, int decimals) => value.toStringAsFixed(decimals);

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];

    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  Color _statusColor(_Metric metric, double fraction) {
    if (metric.isLimit) {
      if (fraction <= 0.8) return _brandGreen;
      if (fraction <= 1.0) return Colors.orange.shade600;
      return Colors.red.shade400;
    }

    if (fraction >= 0.8) return _brandGreen;
    return Colors.orange.shade600;
  }

  BoxDecoration _cardDecoration() {
    return BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: Colors.grey.shade200),
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  // ---------- build ----------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Nutrition',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Select date',
            onPressed: _selectDate,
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
                      'Unable to load nutrition data:\n$_errorMessage',
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadNutrition,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(20),
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Daily Overview',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _selectDate,
                            icon: const Icon(Icons.calendar_today, size: 16),
                            label: Text(_formatDate(_selectedDate)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      _buildCaloriesCard(),

                      const SizedBox(height: 24),
                      _sectionTitle('Calorie Breakdown'),
                      const SizedBox(height: 12),
                      _buildCalorieSplit(),

                      const SizedBox(height: 24),
                      _sectionTitle('Daily Targets'),
                      const SizedBox(height: 4),
                      Text(
                        'Today compared with a 2,000 kcal reference diet, '
                        'plus your average on days you logged.',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildTargets(),

                      const SizedBox(height: 28),
                      _sectionTitle('Weekly Trends'),
                      const SizedBox(height: 12),
                      _buildWeeklyChart(),

                      const SizedBox(height: 24),
                      Text(
                        '$_todayEntries food '
                        '${_todayEntries == 1 ? 'item' : 'items'} '
                        'logged on this day',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 14,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
    );
  }

  // ---------- calories ----------

  Widget _buildCaloriesCard() {
    final total = _today('calories');
    final fraction = (total / _calorieTarget).clamp(0.0, 1.0);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _brandGreen,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total Calories',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Text(
            _fmt(total, 0),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'kcal logged',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction,
              minHeight: 8,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${(total / _calorieTarget * 100).toStringAsFixed(0)}% of a '
            '${_fmt(_calorieTarget, 0)} kcal reference',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ---------- calorie split ----------

  Widget _buildCalorieSplit() {
    if (_todayEntries == 0) {
      return _emptyCard('Log some foods to see where your calories come from.');
    }

    final proteinKcal = _today('protein_g') * 4;
    final carbKcal = _today('carbs_g') * 4;
    final fatKcal = _today('fat_g') * 9;
    final total = proteinKcal + carbKcal + fatKcal;

    if (total <= 0) {
      return _emptyCard('No macronutrient data for this day.');
    }

    final segments = [
      ('Carbs', carbKcal, const Color(0xFF388E75)),
      ('Protein', proteinKcal, const Color(0xFF5DA9E9)),
      ('Fat', fatKcal, const Color(0xFFF2A541)),
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 14,
              child: Row(
                children: [
                  for (final s in segments)
                    if (s.$2 > 0)
                      Expanded(
                        flex: (s.$2 / total * 1000).round().clamp(1, 1000),
                        child: Container(color: s.$3),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final s in segments)
                _legendItem(
                  s.$1,
                  '${(s.$2 / total * 100).toStringAsFixed(0)}%',
                  s.$3,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, String percent, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13)),
        const SizedBox(width: 4),
        Text(
          percent,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }

  // ---------- targets ----------

  Widget _buildTargets() {
    if (_todayEntries == 0) {
      return _emptyCard('Log some foods to see your daily nutrient intake.');
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          for (int i = 0; i < _targetMetrics.length; i++) ...[
            _buildTargetRow(_targetMetrics[i]),
            if (i < _targetMetrics.length - 1)
              Divider(height: 1, color: Colors.grey.shade200),
          ],
        ],
      ),
    );
  }

  Widget _buildTargetRow(_Metric metric) {
    final value = _today(metric.key);
    final fraction = metric.target == 0 ? 0.0 : value / metric.target;
    final color = _statusColor(metric, fraction);
    final average = _average(metric.key);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  metric.label,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Text(
                '${_fmt(value, metric.decimals)} '
                '/ ${_fmt(metric.target, 0)} ${metric.unit}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: fraction.clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            average == null
                ? 'No logged days in the past week'
                : '$_daysLogged-day average: '
                    '${_fmt(average, metric.decimals)} ${metric.unit}',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _emptyCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14),
      ),
    );
  }

  // ---------- weekly chart ----------

  Widget _buildWeeklyChart() {
    const weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final metric = _chartMetric;

    final values = List.generate(
      7,
      (i) => _daily.isEmpty ? 0.0 : _daily[i][metric.key] ?? 0,
    );
    final maxValue = values.reduce((a, b) => a > b ? a : b);
    final decimals = metric.decimals == 0 ? 0 : 0; // compact labels

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in _chartMetrics)
                ChoiceChip(
                  label: Text(m.shortLabel),
                  selected: m.key == metric.key,
                  selectedColor: const Color(0xFFD5EBE3),
                  onSelected: (_) {
                    setState(() {
                      _chartMetric = m;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (index) {
                final hasData = _entryCounts[index] > 0;
                final isSelectedDay = index == 6;

                final height = (!hasData || maxValue == 0)
                    ? 4.0
                    : (values[index] / maxValue) * 85;

                final barColor = !hasData
                    ? Colors.grey.shade300
                    : isSelectedDay
                        ? _brandGreen
                        : _brandGreen.withValues(alpha: 0.55);

                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      hasData ? values[index].toStringAsFixed(decimals) : '–',
                      style: const TextStyle(fontSize: 10),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      width: 24,
                      height: height,
                      decoration: BoxDecoration(
                        color: barColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      weekdays[_days[index].weekday - 1],
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                        fontWeight:
                            isSelectedDay ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${metric.label} (${metric.unit})',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            '$_daysLogged of 7 days logged',
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}