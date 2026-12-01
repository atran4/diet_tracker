import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._privateConstructor();

  static final DatabaseHelper instance =
      DatabaseHelper._privateConstructor();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'food_database.db');

    final exists = await databaseFactory.databaseExists(path);

    if (!exists) {
      final data = await rootBundle.load(
        'assets/database/food_database.db',
      );

      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );

      await databaseFactory.writeDatabaseBytes(path, bytes);
    }

    return await openDatabase(path, readOnly: true);
  }

  // Search foods
  Future<List<Map<String, dynamic>>> searchFoods(String query) async {
    final db = await database;

    return await db.query(
      'food_servings',
      columns: ['food_code', 'food_name'],
      distinct: true,
      where: 'food_name LIKE ?',
      whereArgs: ['%$query%'],
      orderBy: 'food_name ASC',
      limit: 50,
    );
  }

  // Retrieve serving options
  Future<List<Map<String, dynamic>>> getServings(int foodCode) async {
    final db = await database;

    return await db.query(
      'food_servings',
      where: 'food_code = ?',
      whereArgs: [foodCode],
      orderBy: 'serving_weight_g ASC',
    );
  }
}