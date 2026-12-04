import 'package:flutter/material.dart';
import 'screens/food_log_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';
import 'database/food_log_helper.dart';
import 'screens/nutrition_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/profile_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  runApp(const DietTrackerApp());
}

class DietTrackerApp extends StatelessWidget {
  const DietTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Diet Tracker',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF388E75),
          surface: const Color(0xFFF7F9F7),
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F9F7),
        fontFamily: 'Roboto',
      ),
      home: const MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _selectedIndex = 0;

  final GlobalKey<_DashboardScreenState> _dashboardKey =
      GlobalKey<_DashboardScreenState>();

  final GlobalKey<NutritionScreenState> _nutritionKey =
      GlobalKey<NutritionScreenState>();

  final GlobalKey<InsightsScreenState> _insightsKey =
    GlobalKey<InsightsScreenState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          DashboardScreen(
            key: _dashboardKey,
            onOpenFoodLog: () {
              setState(() {
                _selectedIndex = 1;
              });
            },
          ),
          const FoodLogScreen(),
          NutritionScreen(key: _nutritionKey),
          InsightsScreen(key: _insightsKey),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            _selectedIndex = index;
          });

          if (index == 0) {
            _dashboardKey.currentState?.loadNutrition();
          }

          if (index == 2) {
            _nutritionKey.currentState?.refreshNutrition();
          }

          if (index == 3) {
            _insightsKey.currentState?.refreshInsights();
          }
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_outlined),
            selectedIcon: Icon(Icons.restaurant_menu),
            label: 'Food Log',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'Nutrition',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Insights',
          ),
        ],
      ),
    );
  }
}

// DASHBOARD

class DashboardScreen extends StatefulWidget {
  final VoidCallback onOpenFoodLog;

  const DashboardScreen({
    super.key,
    required this.onOpenFoodLog,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, double> _nutrition = {
    'calories': 0,
    'protein_g': 0,
    'carbs_g': 0,
    'fat_g': 0,
    'fiber_g': 0,
    'sugar_g': 0,
    'sodium_mg': 0,
  };

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    loadNutrition();
  }

  Future<void> loadNutrition() async {
    try {
      final foods = await FoodLogHelper.instance.getFoodLogsForDate(
        DateTime.now(),
      );

      final totals = <String, double>{
        'calories': 0,
        'protein_g': 0,
        'carbs_g': 0,
        'fat_g': 0,
        'fiber_g': 0,
        'sugar_g': 0,
        'sodium_mg': 0,
      };

      for (final food in foods) {
        for (final nutrient in totals.keys) {
          totals[nutrient] =
              totals[nutrient]! +
              ((food[nutrient] as num?)?.toDouble() ?? 0);
        }
      }

      if (!mounted) return;

      setState(() {
        _nutrition = totals;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load nutrition data: $e'),
        ),
      );
    }
  }

  String _format(double value) {
    return value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: loadNutrition,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Welcome back!',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.person_outline),
                    tooltip: 'Your profile',
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ProfileScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),

              const SizedBox(height: 6),

              Text(
                'Here is your daily nutrition overview.',
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 28),

              // DAILY SUMMARY
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: const Color(0xFF388E75),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TODAY',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 1.2,
                      ),
                    ),

                    const SizedBox(height: 12),

                    Text(
                      _isLoading
                          ? 'Loading...'
                          : '${_format(_nutrition['calories']!)} kcal',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      'Calories logged today',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                      ),
                    ),

                    const SizedBox(height: 20),

                    Text(
                      _isLoading
                          ? 'Loading nutrition data...'
                          : _nutrition['calories'] == 0
                              ? 'Add food to start tracking your nutrition.'
                              : 'You have logged food today.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'Nutrition overview',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              Row(
                children: [
                  Expanded(
                    child: NutrientCard(
                      title: 'Protein',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['protein_g']!)} g',
                      icon: Icons.fitness_center,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NutrientCard(
                      title: 'Carbs',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['carbs_g']!)} g',
                      icon: Icons.grain,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: NutrientCard(
                      title: 'Fat',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['fat_g']!)} g',
                      icon: Icons.opacity,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NutrientCard(
                      title: 'Fiber',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['fiber_g']!)} g',
                      icon: Icons.eco,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: NutrientCard(
                      title: 'Sugar',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['sugar_g']!)} g',
                      icon: Icons.water_drop_outlined,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: NutrientCard(
                      title: 'Sodium',
                      amount: _isLoading
                          ? '...'
                          : '${_format(_nutrition['sodium_mg']!)} mg',
                      icon: Icons.grain,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 28),

              const Text(
                'Get started',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 14),

              Card(
                elevation: 0,
                color: Colors.white,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE0F0E9),
                    child: Icon(
                      Icons.add,
                      color: Color(0xFF388E75),
                    ),
                  ),
                  title: const Text(
                    'Log a meal',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Add food to your daily log',
                  ),
                  trailing: const Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                  ),
                  onTap: widget.onOpenFoodLog,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// REUSABLE NUTRIENT CARD

class NutrientCard extends StatelessWidget {
  final String title;
  final String amount;
  final IconData icon;

  const NutrientCard({
    super.key,
    required this.title,
    required this.amount,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: const Color(0xFF388E75),
            size: 24,
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: Colors.grey.shade600,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            amount,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

// TEMPORARY PLACEHOLDER FOR UNBUILT SCREENS

class PlaceholderScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;

  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 60,
                color: const Color(0xFF388E75),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 16,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}