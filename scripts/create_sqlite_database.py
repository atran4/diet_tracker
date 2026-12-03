import re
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

# ---------- food_servings (unchanged) ----------
df.to_sql(
    "food_servings",
    connection,
    if_exists="replace",
    index=False
)

# Replaces the old idx_food_name. Searching no longer uses this table,
# but serving lookups by food_code do.
connection.execute("""
    CREATE INDEX IF NOT EXISTS idx_servings_food_code
    ON food_servings(food_code)
""")

# ---------- foods (new, one row per food, used for search) ----------
def make_display_name(main, additional):
    name = str(main).strip()
    is_generic = bool(re.search(r",\s*NFS$", name))
    name = re.sub(r",\s*NFS$", "", name)  # "Almond milk, NFS" -> "Almond milk"
    if pd.notna(additional) and str(additional).strip():
        name += f" ({str(additional).strip()})"
    return name, is_generic

foods = (
    df[["food_code", "food_name", "additional_description"]]
    .drop_duplicates(subset="food_code")
    .copy()
)

foods[["display_name", "is_generic"]] = foods.apply(
    lambda r: pd.Series(
        make_display_name(r["food_name"], r["additional_description"])
    ),
    axis=1,
)
foods["is_generic"] = foods["is_generic"].astype(int)

# Leading space lets LIKE '% word%' match the start of any word
foods["search_name"] = (
    " " + foods["display_name"]
        .str.lower()
        .str.replace(r"[^a-z0-9 ]", " ", regex=True)
        .str.replace(r"\s+", " ", regex=True)
        .str.strip()
)
foods["name_len"] = foods["display_name"].str.len()

foods[["food_code", "display_name", "search_name", "is_generic", "name_len"]].to_sql(
    "foods",
    connection,
    if_exists="replace",
    index=False
)

connection.execute("""
    CREATE INDEX IF NOT EXISTS idx_foods_search
    ON foods(search_name)
""")

connection.commit()
connection.close()

print("SQLite database created!")
print(f"Food-serving records: {len(df):,}")
print(f"Unique foods: {len(foods):,}")
print(f"Database location: {db_path}")