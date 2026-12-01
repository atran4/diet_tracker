import pandas as pd
from pathlib import Path

# File locations
DATA_DIR = Path("food_data")
OUTPUT_DIR = Path("food_data")

foods_file = DATA_DIR / "2021-2023 FNDDS At A Glance - Foods and Beverages.xlsx"
nutrients_file = DATA_DIR / "2021-2023 FNDDS At A Glance - FNDDS Nutrient Values.xlsx"
portions_file = DATA_DIR / "2021-2023 FNDDS At A Glance - Portions and Weights.xlsx"


def load_excel(path):
    df = pd.read_excel(path, header=1, dtype={"Food code": str})

    # Clean column names, including embedded line breaks
    df.columns = (
        df.columns.astype(str)
        .str.replace("\n", " ", regex=False)
        .str.strip()
    )

    return df


# Load all three datasets
foods = load_excel(foods_file)
nutrients = load_excel(nutrients_file)
portions = load_excel(portions_file)

print("Files loaded successfully.")

# Select the nutrients our app needs
nutrient_columns = [
    "Food code",
    "Energy (kcal)",
    "Protein (g)",
    "Carbohydrate (g)",
    "Sugars, total (g)",
    "Fiber, total dietary (g)",
    "Total Fat (g)",
    "Fatty acids, total saturated (g)",
    "Sodium (mg)"
]

nutrients = nutrients[nutrient_columns]

# Select food information
foods = foods[
    [
        "Food code",
        "Main food description",
        "Additional food description"
    ]
]

# Select portion information
portions = portions[
    [
        "Food code",
        "Portion description",
        "Portion weight (g)"
    ]
]

# Connect foods to their nutrient values
database = foods.merge(
    nutrients,
    on="Food code",
    how="left"
)

# Connect foods to their portion sizes
database = database.merge(
    portions,
    on="Food code",
    how="left"
)

# Convert portion weights to numeric values
database["Portion weight (g)"] = pd.to_numeric(
    database["Portion weight (g)"],
    errors="coerce"
)

# Remove portions without a usable weight
database = database[
    database["Portion weight (g)"] > 0
].copy()

# Calculate nutrients for the selected serving.
# USDA nutrient values are expressed per 100 grams.
nutrient_names = [
    "Energy (kcal)",
    "Protein (g)",
    "Carbohydrate (g)",
    "Sugars, total (g)",
    "Fiber, total dietary (g)",
    "Total Fat (g)",
    "Fatty acids, total saturated (g)",
    "Sodium (mg)"
]

for nutrient in nutrient_names:
    database[nutrient] = (
        database[nutrient]
        * database["Portion weight (g)"] / 100
    )

# Rename columns for easier use in Flutter
database = database.rename(columns={
    "Main food description": "food_name",
    "Additional food description": "additional_description",
    "Portion description": "serving",
    "Portion weight (g)": "serving_weight_g",
    "Energy (kcal)": "calories",
    "Protein (g)": "protein_g",
    "Carbohydrate (g)": "carbs_g",
    "Sugars, total (g)": "sugar_g",
    "Fiber, total dietary (g)": "fiber_g",
    "Total Fat (g)": "fat_g",
    "Fatty acids, total saturated (g)": "saturated_fat_g",
    "Sodium (mg)": "sodium_mg"
})

# Save the finished database
output_file = OUTPUT_DIR / "food_database.csv"

database.to_csv(output_file, index=False)

# Report results
print("\nDatabase created!")
print("Total food-serving combinations:", len(database))
print("Unique foods:", database["Food code"].nunique())
print("Saved to:", output_file)

print("\nSample results:")
print(database.head(5).to_string(index=False))