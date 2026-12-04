# Diet Tracker

A Flutter app for logging food and seeing how your eating **patterns over time** compare with dietary patterns that national health data associates with type 2 diabetes and heart disease.

**Team 9:** Aaron Tran, Benjamin Gebhard

> **Not medical advice.** Diet Tracker does not diagnose conditions or estimate a person's chance of disease. Talk with a healthcare professional about your health.

---

## What's in the app

| Tab | What it does |
| --- | --- |
| **Home** | Today's calories and nutrients at a glance. Profile icon in the top right. |
| **Food Log** | Search foods, choose a serving size, log them by date. |
| **Nutrition** | Daily targets with progress bars, calorie breakdown, weekly trend charts, 7-day averages. |
| **Insights** | Pattern summary and risk cards from a model. Currently uses placeholder rules (see [Plugging in the model](#plugging-in-the-model)). |

Food data comes from the USDA **FNDDS 2021-2023** (Food and Nutrient Database for Dietary Studies). Logs and profile data are stored locally on the device.

---

## Requirements

- [Flutter](https://docs.flutter.dev/get-started/install) 3.33 or newer (includes Dart 3)
- Google Chrome (the app is currently run as a web app)
- Python 3.9+ (only needed to rebuild the food database)

Check your setup:

```
flutter doctor
```

---

## 1. Install the Flutter dependencies

From the project root:

```
flutter pub get
```

If you are starting from a fresh project, these are the packages the app uses:

```
flutter pub add sqflite
flutter pub add path
flutter pub add sqflite_common_ffi_web
flutter pub add shared_preferences
```

### One-time web setup for SQLite

Running in Chrome needs two helper files (a web worker and SQLite WebAssembly) in the `web/` folder. Generate them once:

```
dart run sqflite_common_ffi_web:setup
```

You should see `sqflite_sw.js` and `sqlite3.wasm` appear in `web/`. If they are already there, skip this step.

---

## 2. Make sure the food database is in place

The app reads a prebuilt SQLite file from `assets/database/`. Check that:

1. The file exists at `assets/database/food_database_v2.db` (or whatever name the project currently uses).
2. `pubspec.yaml` lists the assets folder:

   ```yaml
   flutter:
     assets:
       - assets/database/
   ```

3. The filename matches in **both** places inside `lib/database/database_helper.dart`:

   ```dart
   final path = join(databasePath, 'food_database_v2.db');
   ...
   'assets/database/food_database_v2.db'
   ```

If the file is missing or you need to change the data, rebuild it using the next section.

---

## 3. Rebuilding the food database (only if needed)

### Setup

```
pip install pandas openpyxl
```

### Expected folder layout

The scripts expect the USDA files in a `food_data/` folder at the project root, and the scripts in a folder one level below the root (for example `scripts/`):

```
project-root/
├── food_data/
│   ├── 2021-2023 FNDDS At A Glance - Foods and Beverages.xlsx
│   ├── 2021-2023 FNDDS At A Glance - FNDDS Nutrient Values.xlsx
│   └── 2021-2023 FNDDS At A Glance - Portions and Weights.xlsx
├── scripts/
│   ├── inspect_food_data.py
│   ├── build_food_database.py
│   ├── validate_food_database.py
│   ├── clean_food_database.py
│   ├── create_sqlite_database.py
│   ├── test_sqlite_database.py
│   └── check_database_columns.py
└── lib/ ...
```

The Excel filenames must match exactly, including the spaces. Download them from the [USDA FNDDS page](https://www.ars.usda.gov/northeast-area/beltsville-md-bhnrc/beltsville-human-nutrition-research-center/food-surveys-research-group/docs/fndds-download-databases/) if you don't have them.

### Run the scripts in this order

Run them from the **project root**, because some scripts use paths relative to where you run them:

```
python scripts/inspect_food_data.py        # optional: look at the raw files
python scripts/build_food_database.py      # merges foods + nutrients + portions into a CSV
python scripts/validate_food_database.py   # optional: checks for missing values and duplicates
python scripts/clean_food_database.py      # removes human milk entries
python scripts/create_sqlite_database.py   # creates food_data/food_database.db
python scripts/test_sqlite_database.py     # optional: sanity checks
python scripts/check_database_columns.py   # optional: prints columns and a sample row
```

`create_sqlite_database.py` builds two tables:

- `food_servings`: one row per food and serving size, with nutrients already calculated for that serving.
- `foods`: one row per food with a cleaned display name and search fields. The app's search uses this table.

### Copy it into the app

1. Copy `food_data/food_database.db` into `assets/database/` (rename it to match `database_helper.dart`).
2. **Use a new filename each time you rebuild** (`food_database_v3.db`, and so on) and update both strings in `database_helper.dart`. The app only copies the bundled database to the device if the file doesn't already exist, so reusing the old name means the old copy keeps being used.

---

## 4. Run the app

```
flutter run -d chrome --web-port 5000
```

Pinning the port matters. Chrome stores the app's data per address, so a random port each time looks like a brand new app with an empty food log.

Use **hot restart** (`R` in the terminal) rather than hot reload after changing providers, database code or `main.dart`.

---

## Project structure

```
lib/
├── main.dart                      # App shell, bottom navigation, Home screen
├── database/
│   ├── database_helper.dart       # Read-only food database (search, servings)
│   └── food_log_helper.dart       # The user's food log (SQLite, read/write)
├── models/
│   ├── risk_result.dart           # RiskInput / RiskResult: the contract with the model
│   └── user_profile.dart          # Age, sex, height, weight, activity (metric storage)
├── services/
│   ├── risk_service.dart          # RiskService interface + placeholder MockRiskService
│   └── profile_service.dart       # Saves/loads the profile on the device
└── screens/
    ├── add_food_screen.dart
    ├── food_detail_screen.dart
    ├── food_log_screen.dart
    ├── nutrition_screen.dart
    ├── insights_screen.dart
    └── profile_screen.dart
```

---

## Plugging in the model

The Insights screen only talks to the `RiskService` interface in `lib/services/risk_service.dart`:

```dart
abstract class RiskService {
  Future<List<RiskResult>> assess(RiskInput input);
}
```

Today it uses `MockRiskService`, which is simple threshold rules so the UI has something to show. **It is not a statistical model.**

To use the real model:

1. Create a class that implements `RiskService` (for example by applying exported coefficients, or by calling an API with `input.toJson()`).
2. Return a list of `RiskResult` objects, one per condition. `RiskResult.fromJson` exists if the model returns JSON.
3. Pass it in from `main.dart`:

   ```dart
   InsightsScreen(key: _insightsKey, service: ModelRiskService())
   ```

**What the model receives (`RiskInput`):**

| Field | Notes |
| --- | --- |
| `averages` | Daily averages over days with entries: `calories`, `protein_g`, `carbs_g`, `fat_g`, `sugar_g`, `fiber_g`, `saturated_fat_g`, `sodium_mg` |
| `daysLogged`, `windowDays` | How many days had entries, out of the 7, 14 or 30 day window |
| `age` | Whole years (the app requires 18+) |
| `sex` | `female`, `male` or `other` |
| `heightCm`, `weightKg`, `bmi` | Always metric, whatever units the user typed. `bmi` is computed. |
| `activityLevel` | `sedentary`, `light`, `moderate` or `active` |

Profile fields are `null` if the user hasn't set up a profile yet.

**What it returns (`RiskResult`):** `condition`, `title`, `level` (`lower`, `moderate`, `higher`), `drivers`, `message` and an optional `suggestion`. Use "associated with" wording, not diagnosis or probability.

### Before the final demo

In `lib/screens/insights_screen.dart`:

- Set `_showDemoPicker` to `false` to remove the sample-data preview box.
- Raise `_minDaysForInsights` (currently 3) so results are based on enough days.

---

## Troubleshooting

**`no such table: foods`**
The app is using an old copy of the database. Rename the asset (new `_vN` name, updated in `database_helper.dart`) and rerun. As a fallback, clear site data in Chrome (DevTools, Application, Storage, Clear site data). That also erases the food log.

**Food names show as "null"**
The search results use `display_name`, not `food_name`. Make sure `add_food_screen.dart` is the latest version.

**The Insights tab still shows the old placeholder text**
`main.dart` still has its own `InsightsScreen` class at the bottom. Delete it so the one imported from `screens/insights_screen.dart` is used.

**Food log is empty after restarting**
Chrome treats each port as a separate site. Run with `--web-port 5000` every time.

**Search is empty or slow on first run**
The first launch copies the database into the browser's storage. Give it a few seconds.

**Python scripts can't find the Excel or CSV files**
Run them from the project root and check the filenames in `food_data/` match exactly.

---

## Data source

Nutrient and portion data: USDA Agricultural Research Service, *Food and Nutrient Database for Dietary Studies (FNDDS) 2021-2023*.