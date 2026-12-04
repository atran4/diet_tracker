# Diet Tracker
# Created with the assistance of generative AI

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
| **Insights** | Pattern summary and risk cards from the NHANES model (see [The risk model](#the-risk-model)). |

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

1. The file exists at `assets/database/food_database.db`.
2. `pubspec.yaml` lists the assets folder:

   ```yaml
   flutter:
     assets:
       - assets/database/
   ```

3. The filename matches in **both** places inside `lib/database/database_helper.dart`:

   ```dart
   final path = join(databasePath, 'food_database.db');
   ...
   'assets/database/food_database.db'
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
│   ├── risk_service.dart          # RiskService interface + MockRiskService (threshold rules)
│   ├── nhanes_risk_service.dart   # The real model: scores against NHANES coefficients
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

## The risk model

The Insights screen talks only to the `RiskService` interface in
`lib/services/risk_service.dart`:

```dart
abstract class RiskService {
  Future<List<RiskResult>> assess(RiskInput input);
}
```

`NhanesRiskService` is the real implementation and the default. It reads
`assets/model/risk_model.json` and scores the user's averages against
logistic regressions fitted on NHANES 2017-2018. `MockRiskService` is still
there as simple threshold rules; pass it in to compare:

```dart
InsightsScreen(key: _insightsKey, service: MockRiskService())
```

### Rebuilding the model

`scripts/build_risk_model.py` fits the regressions and writes the JSON. It
downloads the NHANES files it needs, but the USDA added-sugars file has to
be fetched by hand from the
[FPED download page](https://www.ars.usda.gov/northeast-area/beltsville-md-bhnrc/beltsville-human-nutrition-research-center/food-surveys-research-group/docs/fped-databases/)
and saved as `food_data/fped_dr1tot_1718.sas7bdat`.

```
pip install pandas numpy statsmodels
python scripts/build_risk_model.py
```

### What the model does and does not do

Two outcomes are fitted, both among adults never diagnosed with the
condition: blood sugar in the prediabetic range (HbA1c 5.7% or higher) and
elevated blood pressure (130/80 or higher).

The shipped fit adjusts for age, calories and sex but **not** BMI. Weight
gain is one of the ways diet leads to these conditions, so adjusting for it
hides part of what we are trying to show. Both fits are in the JSON, under
`outcomes` and `bmi_adjusted`.

The screen does not show a probability. Age swamps every nutrient in this
model, so a raw probability would mostly tell the user how old they are.
What it shows is how far the eating pattern moves the odds compared with an
average US adult diet.

A nutrient is only named as a driver when its coefficient reaches p < 0.05.
That leaves added sugar and sodium for prediabetes and sodium for blood
pressure. Saturated fat and fiber are not significant here, and fiber's
coefficient for prediabetes points the opposite way to the known biology,
which is what an underpowered estimate looks like.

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

**What it returns (`RiskResult`):** `condition`, `title`, `level` (`lower`,
`moderate`, `higher`), `drivers`, `message` and an optional `suggestion`.
Use "associated with" wording, not diagnosis or probability.

---

## Tests

```
flutter test
```

`test/nhanes_risk_service_test.dart` covers the model scoring on its own.
`test/insights_flow_test.dart` drives the real Insights screen against a
real SQLite database, so it covers food logs through aggregation and the
model to the rendered cards.

Database work in widget tests has to go through `tester.runAsync()`. The
fake clock `testWidgets` uses never completes real file I/O, so a plain
`await` on a query hangs until the test times out.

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

**Insights says "Unable to load insights"**
The model asset is missing. Run `python scripts/build_risk_model.py` to
write `assets/model/risk_model.json`, then restart.

**Food log is empty after restarting**
Chrome treats each port as a separate site. Run with `--web-port 5000` every time.

**Search is empty or slow on first run**
The first launch copies the database into the browser's storage. Give it a few seconds.

**Python scripts can't find the Excel or CSV files**
Run them from the project root and check the filenames in `food_data/` match exactly.
The `.csv` files are intermediate build products and are not in git; rebuild
them with the scripts above.

---

## Data source

Nutrient and portion data: USDA Agricultural Research Service, *Food and Nutrient Database for Dietary Studies (FNDDS) 2021-2023*.