import pandas as pd
import sqlite3
from pathlib import Path

project_dir = Path(__file__).resolve().parent.parent

csv_path = project_dir / "food_data" / "food_database_clean.csv"
db_path = project_dir / "food_data" / "food_database.db"

# Load cleaned food data
df = pd.read_csv(csv_path)

# Standardize column names
df.columns = (
    df.columns
    .str.strip()
    .str.lower()
    .str.replace(" ", "_")
)

# Create SQLite database
connection = sqlite3.connect(db_path)

# Write data into SQLite
df.to_sql(
    "food_servings",
    connection,
    if_exists="replace",
    index=False
)

# Create an index for faster food searches
connection.execute("""
    CREATE INDEX idx_food_name
    ON food_servings(food_name)
""")

connection.commit()
connection.close()

print("SQLite database created!")
print(f"Food-serving records: {len(df):,}")
print(f"Database location: {db_path}")