import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:diet_tracker/database/food_log_helper.dart';
import 'package:diet_tracker/models/user_profile.dart';
import 'package:diet_tracker/screens/insights_screen.dart';
import 'package:diet_tracker/services/profile_service.dart';

/// End to end over the parts that actually talk to each other: food logs in
/// SQLite, the aggregation the screen does, the NHANES model, and the cards.
///
/// The database runs on real file I/O, which never completes inside the fake
/// clock testWidgets uses, so every call that touches it goes through
/// tester.runAsync.

/// One day's food, split over two entries so this also covers summing
/// several rows into a single day.
Future<void> logDay(
  DateTime day, {
  required double sodium,
  required double sugar,
}) async {
  for (final offset in [0, 10]) {
    await FoodLogHelper.instance.addFoodLog({
      'food_code': 1 + offset,
      'food_name': 'Test food',
      'meal_type': offset == 0 ? 'breakfast' : 'dinner',
      'serving': '1 cup',
      'serving_weight_g': 200.0,
      'amount': 1.0,
      'calories': 1000.0,
      'protein_g': 40.0,
      'carbs_g': 125.0,
      'sugar_g': sugar / 2,
      'fiber_g': 6.0,
      'fat_g': 35.0,
      'saturated_fat_g': 10.0,
      'sodium_mg': sodium / 2,
      'logged_at': day.add(Duration(hours: offset)).toIso8601String(),
    });
  }
}

Future<void> logDays(
  int days, {
  required double sodium,
  required double sugar,
}) async {
  final today = DateTime.now();
  for (var i = 0; i < days; i++) {
    await logDay(
      DateTime(today.year, today.month, today.day - i),
      sodium: sodium,
      sugar: sugar,
    );
  }
}

Future<void> clearLogs() async {
  final db = await FoodLogHelper.instance.database;
  await db.delete('food_logs');
}

/// Builds the screen and lets its database work finish.
Future<void> pumpInsights(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(const MaterialApp(home: InsightsScreen()));
    await Future.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump();
}

/// The screen is a ListView, so anything below the fold is not built until
/// it scrolls. Scrolls to the bottom in steps, because how far down the
/// cards sit depends on whether the profile prompt is showing.
Future<void> scrollToCards(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.drag(find.byType(ListView), const Offset(0, -250));
    await tester.pump();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    // Test files run in parallel, so each one needs its own food log or
    // they lock each other out of the same file.
    await databaseFactory.setDatabasesPath(
      Directory.systemTemp.createTempSync('diet_tracker_flow').path,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearLogs();
  });

  testWidgets('no logs shows the empty state, not risk cards', (tester) async {
    await pumpInsights(tester);

    expect(find.textContaining('0 of 14 days logged'), findsOneWidget);

    await scrollToCards(tester);
    expect(find.text('Not enough data yet'), findsOneWidget);
    expect(find.text('Associated Risk Patterns'), findsNothing);
  });

  testWidgets('logged days flow through to risk cards', (tester) async {
    await tester.runAsync(() => logDays(5, sodium: 5200, sugar: 140));
    await pumpInsights(tester);

    expect(find.textContaining('5 of 14 days logged'), findsOneWidget);
    expect(find.text('Not enough data yet'), findsNothing);

    await scrollToCards(tester);
    expect(find.text('Type 2 Diabetes'), findsOneWidget);
    expect(find.text('Elevated Blood Pressure'), findsOneWidget);
  });

  testWidgets('averages are per logged day, not per entry', (tester) async {
    await tester.runAsync(() => logDays(4, sodium: 3000, sugar: 60));
    await pumpInsights(tester);

    // Two entries a day at 1,500 mg each must average 3,000, not 1,500.
    expect(find.textContaining('3000 mg / day'), findsOneWidget);
    expect(find.textContaining('2000 kcal / day'), findsOneWidget);
    expect(find.textContaining('60.0 g / day'), findsOneWidget);
  });

  testWidgets('logs outside the window are left out', (tester) async {
    await tester.runAsync(() async {
      await logDays(4, sodium: 3000, sugar: 60);

      // Well outside the 14 days the screen opens on.
      final today = DateTime.now();
      await logDay(
        DateTime(today.year, today.month, today.day - 40),
        sodium: 9000,
        sugar: 400,
      );
    });

    await pumpInsights(tester);

    expect(find.textContaining('4 of 14 days logged'), findsOneWidget);
    expect(find.textContaining('3000 mg / day'), findsOneWidget);
  });

  testWidgets('a poor pattern reads higher', (tester) async {
    await tester.runAsync(() => logDays(4, sodium: 6000, sugar: 200));
    await pumpInsights(tester);
    await scrollToCards(tester);

    expect(find.text('Higher'), findsWidgets);
    expect(find.text('Lower'), findsNothing);
  });

  testWidgets('a good pattern reads lower', (tester) async {
    await tester.runAsync(() => logDays(4, sodium: 1600, sugar: 40));
    await pumpInsights(tester);
    await scrollToCards(tester);

    expect(find.text('Lower'), findsWidgets);
    expect(find.text('Higher'), findsNothing);
  });

  /// main.dart calls refreshInsights() when the tab is selected, which is
  /// how newly logged food reaches this screen.
  testWidgets('refreshInsights picks up food logged since the last build',
      (tester) async {
    final key = GlobalKey<InsightsScreenState>();

    await tester.runAsync(() => logDays(4, sodium: 6000, sugar: 200));
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(home: InsightsScreen(key: key)));
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();
    await scrollToCards(tester);

    expect(find.text('Higher'), findsWidgets);

    await tester.runAsync(() async {
      await clearLogs();
      await logDays(4, sodium: 1600, sugar: 40);
      await key.currentState!.refreshInsights();
    });
    await tester.pump();
    await scrollToCards(tester);

    expect(find.text('Higher'), findsNothing);
    expect(find.text('Lower'), findsWidgets);
  });

  testWidgets('a high-sodium pattern names sodium as a driver',
      (tester) async {
    await tester.runAsync(() => logDays(4, sodium: 6000, sugar: 200));
    await pumpInsights(tester);
    await scrollToCards(tester);

    expect(find.textContaining('Sodium:'), findsWidgets);
    expect(find.text('Main drivers'), findsWidgets);
  });

  testWidgets('a saved profile replaces the set-up prompt', (tester) async {
    await ProfileService.save(const UserProfile(
      age: 52,
      sex: 'female',
      heightCm: 165,
      weightKg: 72,
      activityLevel: 'light',
    ));

    await tester.runAsync(() => logDays(4, sodium: 4000, sugar: 100));
    await pumpInsights(tester);

    expect(find.text('Set up your profile'), findsNothing);

    await scrollToCards(tester);
    expect(find.text('Type 2 Diabetes'), findsOneWidget);
    expect(find.text('Elevated Blood Pressure'), findsOneWidget);
  });
}
