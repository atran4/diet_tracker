import 'package:flutter/material.dart';
import '../database/database_helper.dart';
import 'food_detail_screen.dart';

class AddFoodScreen extends StatefulWidget {
  final DateTime selectedDate;

  const AddFoodScreen({
    super.key,
    required this.selectedDate,
  });

  @override
  State<AddFoodScreen> createState() => _AddFoodScreenState();
}

class _AddFoodScreenState extends State<AddFoodScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<Map<String, dynamic>> _foods = [];
  bool _isLoading = false;

  // Used to ignore results from older searches that finish late.
  int _searchId = 0;

  Future<void> _searchFoods(String query) async {
    final currentId = ++_searchId;

    if (query.trim().isEmpty) {
      setState(() {
        _foods = [];
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final results = await DatabaseHelper.instance.searchFoods(query);

      if (!mounted || currentId != _searchId) return;

      setState(() {
        _foods = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || currentId != _searchId) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Search failed: $e')),
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Food'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: _searchFoods,
              decoration: InputDecoration(
                hintText: 'Search foods...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),

            const SizedBox(height: 16),

            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _foods.length,
                      itemBuilder: (context, index) {
                        final food = _foods[index];
                        final name = food['display_name'].toString();

                        return ListTile(
                          title: Text(name),
                          subtitle: const Text('Choose a serving size'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => FoodDetailScreen(
                                  foodCode: food['food_code'] as int,
                                  foodName: name,
                                  selectedDate: widget.selectedDate,
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}