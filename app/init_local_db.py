"""Initialiseer lokale SQLite-database voor ontwikkeling en testen."""
import sqlite3
import os

DB_PATH = os.path.join(os.path.dirname(__file__), 'local.db')

with open(os.path.join(os.path.dirname(__file__), 'init_db.sql')) as f:
    sql = f.read()

conn = sqlite3.connect(DB_PATH)
conn.executescript(sql)
conn.commit()
conn.close()
print(f"Lokale database aangemaakt: {DB_PATH}")
