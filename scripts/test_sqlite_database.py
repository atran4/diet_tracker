import sqlite3
from pathlib import Path

project_dir = Path(__file__).resolve().parent.parent
db_path = project_dir / "food_data" / "food_database.db"

connection = sqlite3.connect(db_path)
cursor = connection.cursor()

print("\n========== SQLITE TEST ==========\n")

# 1. Count records
cursor.execute("SELECT COUNT(*) FROM food_servings")
print("Total records:", cursor.fetchone()[0])

# 2. Count unique foods
cursor.execute("SELECT COUNT(DISTINCT food_code) FROM food_servings")
print("Unique foods:", cursor.fetchone()[0])

# 3. Search for milk
cursor.execute("""
    SELECT food_name, serving, calories, protein_g
    FROM food_servings
    WHERE food_name LIKE '%Milk%'
    LIMIT 5
""")

print("\nMilk search results:")
for row in cursor.fetchall():
    print(row)

# 4. Check for human milk
cursor.execute("""
    SELECT COUNT(*)
    FROM food_servings
    WHERE food_code = 11000000
""")

print("\nHuman milk records:", cursor.fetchone()[0])

connection.close()

print("\n========== TEST COMPLETE ==========")