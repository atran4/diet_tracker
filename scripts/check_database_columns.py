import sqlite3

connection = sqlite3.connect("food_data/food_database.db")
cursor = connection.cursor()

cursor.execute("PRAGMA table_info(food_servings)")

print("DATABASE COLUMNS:")
for column in cursor.fetchall():
    print(column[1])

print("\nSAMPLE RECORD:")
cursor.execute("SELECT * FROM food_servings LIMIT 1")
print(cursor.fetchone())

connection.close()