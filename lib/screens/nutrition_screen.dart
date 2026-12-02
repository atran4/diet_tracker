import 'package:flutter/material.dart';
import '../database/food_log_helper.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  NutritionScreenState createState() => NutritionScreenState();
}

class NutritionScreenState extends State<NutritionScreen> {
  DateTime _selectedDate = DateTime.now();

  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _foodLogs = [];

  Map<String, double> _totals = {};

  List<double> _weeklyCalories = [];

  final Map<String, String> _nutrientLabels = {
    'protein_g': 'Protein',
    'carbs_g': 'Carbohydrates',
    'fat_g': 'Total Fat',
    'sugar_g': 'Sugar',
    'fiber_g': 'Fiber',
    'saturated_fat_g': 'Saturated Fat',
    'sodium_mg': 'Sodium',
  };

  @override
  void initState() {
    super.initState();
    _loadNutrition();
  }

  Future<void> refreshNutrition() async {
    await _loadNutrition();
  }

  // Load nutrition data from SQLite.
  Future<void> _loadNutrition() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Load foods for selected date.
      final foods = await FoodLogHelper.instance
          .getFoodLogsForDate(_selectedDate);

      // Calculate daily nutrient totals.
      final totals = <String, double>{
        'calories': 0,
        'protein_g': 0,
        'carbs_g': 0,
        'fat_g': 0,
        'sugar_g': 0,
        'fiber_g': 0,
        'saturated_fat_g': 0,
        'sodium_mg': 0,
      };

      for (final food in foods) {
        for (final nutrient in totals.keys) {
          totals[nutrient] = totals[nutrient]! +
              ((food[nutrient] as num?)?.toDouble() ?? 0);
        }
      }

      // Calculate calories for the seven-day period.
      final weeklyCalories = <double>[];

      for (int i = 6; i >= 0; i--) {
        final date = _selectedDate.subtract(Duration(days: i));

        final dailyFoods = await FoodLogHelper.instance
            .getFoodLogsForDate(date);

        double dailyCalories = 0;

        for (final food in dailyFoods) {
          dailyCalories +=
              (food['calories'] as num?)?.toDouble() ?? 0;
        }

        weeklyCalories.add(dailyCalories);
      }

      if (!mounted) return;

      setState(() {
        _foodLogs = foods;
        _totals = totals;
        _weeklyCalories = weeklyCalories;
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

  // Select a date.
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

  String _formatNumber(double value) {
    return value.toStringAsFixed(1);
  }

  String _getUnit(String nutrient) {
    if (nutrient == 'sodium_mg') return 'mg';
    return 'g';
  }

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
          ? const Center(
              child: CircularProgressIndicator(),
            )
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
                      // Daily overview
                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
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
                            icon: const Icon(
                              Icons.calendar_today,
                              size: 16,
                            ),
                            label: Text(
                              _formatDate(_selectedDate),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Calories
                      _buildCaloriesCard(),

                      const SizedBox(height: 24),

                      // Nutrient breakdown
                      const Text(
                        'Daily Nutrient Intake',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      _buildNutrientGrid(),

                      const SizedBox(height: 28),

                      // Weekly calories
                      const Text(
                        'Weekly Calorie Trends',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 12),

                      _buildWeeklyChart(),

                      const SizedBox(height: 24),

                      // Food count
                      Text(
                        '${_foodLogs.length} food '
                        '${_foodLogs.length == 1 ? 'item' : 'items'} '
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

  // Calories summary card.
  Widget _buildCaloriesCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: const Color(0xFF388E75),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Total Calories',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            _formatNumber(_totals['calories'] ?? 0),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 36,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            'kcal logged',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }

  // Nutrient breakdown grid.
  // Compact daily nutrient intake list.
  Widget _buildNutrientGrid() {
    if (_foodLogs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Text(
          'Log some foods to see your daily nutrient intake.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: _nutrientLabels.entries.map((entry) {
          final nutrient = entry.key;
          final label = entry.value;
          final value = _totals[nutrient] ?? 0;

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Text(
                  '${_formatNumber(value)} ${_getUnit(nutrient)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // Weekly calorie chart.
  Widget _buildWeeklyChart() {
    final maxCalories = _weeklyCalories.isEmpty
        ? 0.0
        : _weeklyCalories.reduce(
            (a, b) => a > b ? a : b,
          );

    const weekdays = [
      'M', 'T', 'W', 'T', 'F', 'S', 'S'
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
      ),
      child: Column(
        children: [
          const Text(
            'Daily calories over the past 7 days',
            style: TextStyle(fontSize: 14),
          ),

          const SizedBox(height: 20),

          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(7, (index) {
                final calories = _weeklyCalories[index];

                final height = maxCalories == 0
                    ? 4.0
                    : (calories / maxCalories) * 85;

                final date = _selectedDate.subtract(
                  Duration(days: 6 - index),
                );

                return Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      calories.toStringAsFixed(0),
                      style: const TextStyle(fontSize: 10),
                    ),

                    const SizedBox(height: 5),

                    Container(
                      width: 24,
                      height: height,
                      decoration: BoxDecoration(
                        color: const Color(0xFF388E75),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      weekdays[date.weekday - 1],
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                );
              }),
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Calories (kcal)',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}