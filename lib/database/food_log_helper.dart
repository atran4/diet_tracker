import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class FoodLogHelper {
  FoodLogHelper._privateConstructor();

  static final FoodLogHelper instance =
      FoodLogHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'food_log.db');

    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE food_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            food_code INTEGER NOT NULL,
            food_name TEXT NOT NULL,
            meal_type TEXT NOT NULL,
            serving TEXT NOT NULL,
            serving_weight_g REAL NOT NULL,
            amount REAL NOT NULL,
            calories REAL,
            protein_g REAL,
            carbs_g REAL,
            sugar_g REAL,
            fiber_g REAL,
            fat_g REAL,
            saturated_fat_g REAL,
            sodium_mg REAL,
            logged_at TEXT NOT NULL
          )
        ''');
      },
    );
  }

  Future<int> addFoodLog(Map<String, dynamic> food) async {
    final db = await database;

    return await db.insert('food_logs', food);
  }

  Future<List<Map<String, dynamic>>> getFoodLogsForDate(
    DateTime date,
  ) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = DateTime(date.year, date.month, date.day + 1);

    return getFoodLogsForRange(start, end);
  }

  /// Returns all logs with start <= logged_at < end.
  Future<List<Map<String, dynamic>>> getFoodLogsForRange(
    DateTime start,
    DateTime end,
  ) async {
    final db = await database;

    return await db.query(
      'food_logs',
      where: 'logged_at >= ? AND logged_at < ?',
      whereArgs: [
        start.toIso8601String(),
        end.toIso8601String(),
      ],
      orderBy: 'logged_at DESC',
    );
  }

  Future<int> deleteFoodLog(int id) async {
    final db = await database;

    return await db.delete(
      'food_logs',
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}