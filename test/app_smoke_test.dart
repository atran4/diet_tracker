import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:diet_tracker/database/food_log_helper.dart';
import 'package:diet_tracker/main.dart';

/// Boots the whole app and walks the bottom navigation, so a screen that
/// throws on build is caught here rather than in the browser.
///
/// Like the insights flow test, anything that touches the database has to
/// run through tester.runAsync.

Future<void> bootApp(WidgetTester tester) async {
  await tester.runAsync(() async {
    await tester.pumpWidget(const DietTrackerApp());
    await Future.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.runAsync(() async {
    await tester.tap(find.text(label));
    await Future.delayed(const Duration(milliseconds: 500));
  });
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    // Test files run in parallel, so each one needs its own food log or
    // they lock each other out of the same file.
    await databaseFactory.setDatabasesPath(
      Directory.systemTemp.createTempSync('diet_tracker_smoke').path,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await FoodLogHelper.instance.database;
    await db.delete('food_logs');
  });

  testWidgets('the app boots to the dashboard', (tester) async {
    await bootApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every tab opens without throwing', (tester) async {
    await bootApp(tester);

    for (final tab in ['Food Log', 'Nutrition', 'Insights', 'Home']) {
      await openTab(tester, tab);
      expect(
        tester.takeException(),
        isNull,
        reason: 'the $tab tab threw while building',
      );
    }
  });

  testWidgets('the Insights tab reaches the model', (tester) async {
    await bootApp(tester);
    await openTab(tester, 'Insights');

    // Comes from the screen itself, so the tab rendered.
    expect(find.text('Health Insights'), findsOneWidget);

    // Shown only when the risk service returned without an error.
    expect(find.textContaining('days logged'), findsOneWidget);
    expect(find.textContaining('Unable to load insights'), findsNothing);
  });

  testWidgets('the four tabs are the ones we expect', (tester) async {
    await bootApp(tester);

    for (final tab in ['Home', 'Food Log', 'Nutrition', 'Insights']) {
      expect(find.text(tab), findsWidgets, reason: '$tab is missing');
    }
  });
}
