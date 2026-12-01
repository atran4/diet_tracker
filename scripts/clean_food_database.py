import pandas as pd
from pathlib import Path

project_dir = Path(__file__).resolve().parent.parent

input_path = project_dir / "food_data" / "food_database.csv"
output_path = project_dir / "food_data" / "food_database_clean.csv"

df = pd.read_csv(input_path)

# Standardize column names
df.columns = (
    df.columns
    .str.strip()
    .str.lower()
    .str.replace(" ", "_")
)

# Exclude human milk
clean_df = df[df["food_code"] != 11000000].copy()

clean_df.to_csv(output_path, index=False)

print(f"Original rows: {len(df):,}")
print(f"Clean rows: {len(clean_df):,}")
print(f"Removed rows: {len(df) - len(clean_df):,}")
print(f"Saved to: {output_path}")