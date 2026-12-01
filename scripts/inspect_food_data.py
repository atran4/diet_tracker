import pandas as pd
from pathlib import Path

# Location of our USDA Excel files
DATA_DIR = Path("food_data")

files = {
    "Foods and Beverages": 
        "2021-2023 FNDDS At A Glance - Foods and Beverages.xlsx",

    "Nutrient Values": 
        "2021-2023 FNDDS At A Glance - FNDDS Nutrient Values.xlsx",

    "Portions and Weights": 
        "2021-2023 FNDDS At A Glance - Portions and Weights.xlsx"
}

for name, filename in files.items():
    path = DATA_DIR / filename

    print("\n" + "=" * 60)
    print(name)
    print("=" * 60)

    df = pd.read_excel(path, header=1)

    print("\nColumns:")
    print(df.columns.tolist())

    print("\nFirst 3 rows:")
    print(df.head(3).to_string(index=False))

    print("\nTotal rows:", len(df))