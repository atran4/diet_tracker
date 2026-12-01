import 'package:flutter/material.dart';

import '../database/food_log_helper.dart';
import 'add_food_screen.dart';

class FoodLogScreen extends StatefulWidget {
  const FoodLogScreen({super.key});

  @override
  State<FoodLogScreen> createState() => _FoodLogScreenState();
}

class _FoodLogScreenState extends State<FoodLogScreen> {
  List<Map<String, dynamic>> _foodLogs = [];
  bool _isLoading = true;

  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadFoodLogs();
  }

  Future<void> _loadFoodLogs() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final results = await FoodLogHelper.instance
          .getFoodLogsForDate(_selectedDate);

      if (!mounted) return;

      setState(() {
        _foodLogs = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load food log: $e'),
        ),
      );
    }
  }

  Future<void> _openAddFoodScreen() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddFoodScreen(
          selectedDate: _selectedDate,
        ),
      ),
    );

    if (!mounted) return;

    await _loadFoodLogs();
  }

  Future<void> _deleteFood(int id) async {
    try {
      await FoodLogHelper.instance.deleteFoodLog(id);
      await _loadFoodLogs();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Food removed from your log.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not delete food: $e'),
        ),
      );
    }
  }

  double _total(String nutrient) {
    double total = 0;

    for (final food in _foodLogs) {
      total += (food[nutrient] as num?)?.toDouble() ?? 0;
    }

    return total;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();

    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return "Today's Food";
    }

    return '${date.month}/${date.day}/${date.year}';
  }

  String _formatNumber(dynamic value) {
    if (value == null) return '0';

    return (value as num).toDouble().toStringAsFixed(1);
  }

  Future<void> _selectDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    if (selected == null) return;

    setState(() {
      _selectedDate = selected;
    });

    _loadFoodLogs();
  }

  Widget _buildSummaryCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Daily Nutrition Summary',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),

            _summaryRow(
              'Calories',
              _formatNumber(_total('calories')),
              'kcal',
            ),
            _summaryRow(
              'Protein',
              _formatNumber(_total('protein_g')),
              'g',
            ),
            _summaryRow(
              'Carbohydrates',
              _formatNumber(_total('carbs_g')),
              'g',
            ),
            _summaryRow(
              'Sugar',
              _formatNumber(_total('sugar_g')),
              'g',
            ),
            _summaryRow(
              'Fiber',
              _formatNumber(_total('fiber_g')),
              'g',
            ),
            _summaryRow(
              'Total Fat',
              _formatNumber(_total('fat_g')),
              'g',
            ),
            _summaryRow(
              'Saturated Fat',
              _formatNumber(_total('saturated_fat_g')),
              'g',
            ),
            _summaryRow(
              'Sodium',
              _formatNumber(_total('sodium_mg')),
              'mg',
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value,
    String unit,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(
            '$value $unit',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFoodCard(Map<String, dynamic> food) {
    final amount = (food['amount'] as num?)?.toDouble() ?? 1;

    final servingWeight =
        (food['serving_weight_g'] as num?)?.toDouble() ?? 0;

    final totalWeight = servingWeight * amount;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        title: Text(
          food['food_name'].toString(),
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_formatNumber(amount)} × ${food['serving']}',
              ),
              Text(
                '${_formatNumber(totalWeight)} g',
              ),
              const SizedBox(height: 4),
              Text(
                '${_formatNumber(food['calories'])} kcal',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        trailing: IconButton(
          icon: const Icon(
            Icons.delete_outline,
            color: Colors.red,
          ),
          tooltip: 'Remove food',
          onPressed: () {
            _deleteFood(food['id'] as int);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Food Log'),
        actions: [
          IconButton(
            onPressed: _selectDate,
            icon: const Icon(Icons.calendar_month),
            tooltip: 'Choose date',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _loadFoodLogs,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    _formatDate(_selectedDate),
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 16),

                  if (_foodLogs.isNotEmpty) ...[
                    _buildSummaryCard(),
                    const SizedBox(height: 20),
                    const Text(
                      'Foods Added',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),

                    ..._foodLogs.map(_buildFoodCard),
                  ] else ...[
                    const SizedBox(height: 70),
                    const Icon(
                      Icons.restaurant_menu,
                      size: 65,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    const Center(
                      child: Text(
                        'No foods logged yet.',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Center(
                      child: Text(
                        'Add a food to start tracking your nutrition.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  FilledButton.icon(
                    onPressed: _openAddFoodScreen,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Food'),
                  ),
                ],
              ),
            ),
    );
  }
}