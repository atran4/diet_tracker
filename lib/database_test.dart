import 'package:flutter/material.dart';
import 'database/database_helper.dart';
import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (kIsWeb) {
    databaseFactory = databaseFactoryFfiWeb;
  }

  runApp(const DatabaseTestApp());
}
class DatabaseTestApp extends StatefulWidget {
  const DatabaseTestApp({super.key});

  @override
  State<DatabaseTestApp> createState() => _DatabaseTestAppState();
}

class _DatabaseTestAppState extends State<DatabaseTestApp> {
  String result = 'Testing database...';

  @override
  void initState() {
    super.initState();
    testDatabase();
  }

  Future<void> testDatabase() async {
    try {
      // Search for milk
      final foods = await DatabaseHelper.instance.searchFoods('Milk');

      if (foods.isEmpty) {
        setState(() {
          result = 'Database opened, but no milk results were found.';
        });
        return;
      }

      final firstFood = foods.first;

      // Retrieve all serving options for that food
      final servings = await DatabaseHelper.instance.getServings(
        firstFood['food_code'] as int,
      );

      setState(() {
        result = '''
Database connected successfully!

Food found: ${firstFood['food_name']}

Matching records: ${foods.length}

Serving options:
${servings.map((s) => '${s['serving']} - ${s['calories']} kcal').join('\n')}
''';
      });
    } catch (e) {
      setState(() {
        result = 'Database error:\n$e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('Database Test')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(result),
          ),
        ),
      ),
    );
  }
}