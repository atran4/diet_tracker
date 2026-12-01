import 'package:flutter/material.dart';

import '../database/database_helper.dart';
import '../database/food_log_helper.dart';

class FoodDetailScreen extends StatefulWidget {
  final int foodCode;
  final String foodName;
  final DateTime selectedDate;

  const FoodDetailScreen({
    super.key,
    required this.foodCode,
    required this.foodName,
    required this.selectedDate,
  });

  @override
  State<FoodDetailScreen> createState() => _FoodDetailScreenState();
}

class _FoodDetailScreenState extends State<FoodDetailScreen> {
  List<Map<String, dynamic>> _servings = [];

  int? _selectedIndex;
  bool _isLoading = true;
  bool _isSaving = false;

  final TextEditingController _amountController =
      TextEditingController(text: '1');

  @override
  void initState() {
    super.initState();
    _loadServings();
  }

  Future<void> _loadServings() async {
    try {
      final results = await DatabaseHelper.instance
          .getServings(widget.foodCode);

      if (!mounted) return;

      int? defaultIndex;

      // Prefer 1 cup when available.
      for (int i = 0; i < results.length; i++) {
        final serving =
            results[i]['serving'].toString().toLowerCase();

        if (serving == '1 cup') {
          defaultIndex = i;
          break;
        }
      }

      // Otherwise, use the largest available serving.
      if (defaultIndex == null && results.isNotEmpty) {
        defaultIndex = results.length - 1;
      }

      setState(() {
        _servings = results;
        _selectedIndex = defaultIndex;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load servings: $e'),
        ),
      );
    }
  }

  double get _amount {
    return double.tryParse(_amountController.text) ?? 0;
  }

  double _calculate(dynamic value) {
    if (value == null) return 0;

    return (value as num).toDouble() * _amount;
  }

  String _formatValue(double value) {
    return value.toStringAsFixed(1);
  }

  Widget _nutritionRow(
    String label,
    dynamic value,
    String unit,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 15),
          ),
          Text(
            '${_formatValue(_calculate(value))} $unit',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _addToFoodLog(
    Map<String, dynamic> serving,
  ) async {
    if (!_amount.isFinite || _amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter an amount greater than zero.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await FoodLogHelper.instance.addFoodLog({
        'food_code': widget.foodCode,
        'food_name': widget.foodName,

        // Generic value for compatibility with the current
        // food_log.db schema. There is no meal selection.
        'meal_type': 'Meal',

        'serving': serving['serving'],
        'serving_weight_g':
            (serving['serving_weight_g'] as num).toDouble(),
        'amount': _amount,

        'calories': _calculate(serving['calories']),
        'protein_g': _calculate(serving['protein_g']),
        'carbs_g': _calculate(serving['carbs_g']),
        'sugar_g': _calculate(serving['sugar_g']),
        'fiber_g': _calculate(serving['fiber_g']),
        'fat_g': _calculate(serving['fat_g']),
        'saturated_fat_g':
            _calculate(serving['saturated_fat_g']),
        'sodium_mg': _calculate(serving['sodium_mg']),
        'logged_at': DateTime(
          widget.selectedDate.year,
          widget.selectedDate.month,
          widget.selectedDate.day,
          DateTime.now().hour,
          DateTime.now().minute,
          DateTime.now().second,
        ).toIso8601String(),
      });

      if (!mounted) return;

      // Return directly to the root screen (Food Log tab).
      Navigator.popUntil(context, (route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not save food: $e'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selectedServing = _selectedIndex != null
        ? _servings[_selectedIndex!]
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Food Details'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _servings.isEmpty
              ? const Center(
                  child: Text('No serving options found.'),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.foodName,
                        style: const TextStyle(
                          fontSize: 23,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 24),

                      // SERVING SIZE
                      const Text(
                        'Serving size',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      DropdownButtonFormField<int>(
                        initialValue: _selectedIndex,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        items: List.generate(
                          _servings.length,
                          (index) {
                            return DropdownMenuItem<int>(
                              value: index,
                              child: Text(
                                _servings[index]['serving'].toString(),
                                overflow: TextOverflow.ellipsis,
                              ),
                            );
                          },
                        ),
                        onChanged: (index) {
                          if (index == null) return;

                          setState(() {
                            _selectedIndex = index;
                          });
                        },
                      ),

                      const SizedBox(height: 20),

                      // AMOUNT
                      const Text(
                        'Amount',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextField(
                        controller: _amountController,
                        keyboardType:
                            const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Enter amount',
                          suffixText: 'servings',
                        ),
                        onChanged: (value) {
                          setState(() {});
                        },
                      ),

                      const SizedBox(height: 28),

                      // NUTRITION INFORMATION
                      const Text(
                        'Nutrition Information',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      if (selectedServing != null) ...[
                        _nutritionRow(
                          'Calories',
                          selectedServing['calories'],
                          'kcal',
                        ),
                        _nutritionRow(
                          'Protein',
                          selectedServing['protein_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Carbohydrates',
                          selectedServing['carbs_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Sugar',
                          selectedServing['sugar_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Fiber',
                          selectedServing['fiber_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Total Fat',
                          selectedServing['fat_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Saturated Fat',
                          selectedServing['saturated_fat_g'],
                          'g',
                        ),
                        _nutritionRow(
                          'Sodium',
                          selectedServing['sodium_mg'],
                          'mg',
                        ),
                      ],

                      const SizedBox(height: 28),

                      // ADD TO FOOD LOG
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: selectedServing == null ||
                                  _isSaving
                              ? null
                              : () => _addToFoodLog(
                                    selectedServing,
                                  ),
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add),
                          label: Text(
                            _isSaving
                                ? 'Adding...'
                                : 'Add to Food Log',
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
    );
  }
}