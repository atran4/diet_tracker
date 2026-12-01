import pandas as pd
from pathlib import Path

# Locate the database
project_dir = Path(__file__).resolve().parent.parent
csv_path = project_dir / "food_data" / "food_database.csv"

df = pd.read_csv(csv_path)

# Standardize column names
df.columns = (
    df.columns
    .str.strip()
    .str.lower()
    .str.replace(" ", "_")
)

print("CSV columns:", df.columns.tolist())

nutrient_columns = [
    "calories",
    "protein_g",
    "carbs_g",
    "sugar_g",
    "fiber_g",
    "fat_g",
    "saturated_fat_g",
    "sodium_mg"
]

print("\n========== DATABASE VALIDATION ==========\n")

# 1. Basic database information
print("1. DATABASE SIZE")
print(f"Total rows: {len(df):,}")
print(f"Unique food codes: {df['food_code'].nunique():,}")
print(f"Unique food names: {df['food_name'].nunique():,}")

# 2. Missing nutrient values
print("\n2. MISSING NUTRIENT VALUES")

missing_rows = df[nutrient_columns].isna().all(axis=1)
partial_missing_rows = (
    df[nutrient_columns].isna().any(axis=1)
    & ~missing_rows
)

print(f"Rows missing all nutrient values: {missing_rows.sum():,}")
print(f"Rows missing some nutrient values: {partial_missing_rows.sum():,}")

missing_foods = df.loc[missing_rows, "food_code"].nunique()
print(f"Unique foods missing all nutrient values: {missing_foods:,}")

valid_rows = df[~missing_rows]
valid_foods = valid_rows["food_code"].nunique()

print(f"Unique foods with at least one valid serving: {valid_foods:,}")

# 3. Duplicate serving options
print("\n3. DUPLICATE SERVING OPTIONS")

duplicate_rows = df.duplicated(
    subset=["food_code", "serving", "serving_weight_g"],
    keep=False
)

print(f"Rows involved in exact duplicate serving options: {duplicate_rows.sum():,}")

# Same food and serving description, potentially different weights
duplicate_labels = df.duplicated(
    subset=["food_code", "serving"],
    keep=False
)

print(f"Rows sharing a food code and serving description: {duplicate_labels.sum():,}")

# 4. Show examples of missing data
print("\n4. EXAMPLES OF FOODS MISSING NUTRIENTS")

print(
    df.loc[missing_rows, ["food_code", "food_name", "serving"]]
    .drop_duplicates()
    .head(10)
    .to_string(index=False)
)

# 5. Check portion weights
print("\n5. PORTION WEIGHT CHECK")

print(f"Zero or negative weights: {(df['serving_weight_g'] <= 0).sum():,}")
print(f"Missing portion weights: {df['serving_weight_g'].isna().sum():,}")

print("\n========== VALIDATION COMPLETE ==========")