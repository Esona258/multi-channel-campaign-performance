"""Run python check.py for boundary tests or pass the original CSV as an argument."""
import csv
import hashlib
import sys
import sqlite3
from pathlib import Path
from datetime import datetime

QUERY = Path(__file__).with_name("retention.sql").read_text(encoding="utf-8")
SOURCE = "2c5835a2020cffcdac51e63e518c7005bb11a32597fb3493763330eb3f3b3d61"


def calculate(rows):
    db = sqlite3.connect(":memory:")
    try:
        db.execute("CREATE TABLE sales(buyer TEXT, invoice TEXT, day TEXT)")
        db.executemany("INSERT INTO sales VALUES(?,?,?)", rows)
        if db.execute("""SELECT invoice FROM sales GROUP BY invoice
                         HAVING COUNT(DISTINCT buyer)>1 OR COUNT(DISTINCT day)>1""").fetchone():
            raise ValueError("Check invoices linked to multiple days or customers")
        return db.execute(QUERY).fetchone()
    finally:
        db.close()


def test():
    # A: multiple lines, B: same day only, C: both, D: day 91,
    # E: one day short of eligibility, F: return on day 90.
    rows = [('A','1','08-02'),('A','1','08-02'),('B','2','08-02'),
            ('B','3','08-02'),('C','4','08-01'),('C','5','08-01'),
            ('C','6','08-02'),('D','7','08-01'),('D','8','10-31'),
            ('E','9','08-03'),('E','10','08-04'),('F','11','08-02'),
            ('F','12','10-31')]
    if calculate((b,i,'2025-'+d) for b,i,d in rows) != (5,2,3,1):
        raise ValueError("Boundary fixture failed")
    print("Calendar and invoice boundary checks passed")


def run(path):
    if hashlib.sha256(path.read_bytes()).hexdigest() != SOURCE:
        raise ValueError("Different snapshot. Review the schema and dates first.")
    with path.open(encoding="utf-8-sig", newline="") as src:
        reader = csv.reader(src)
        next(reader)
        rows = [(r[1],r[0],datetime.strptime(r[6],'%Y-%m-%d %H:%M:%S').date().isoformat())
                for r in reader]
    result = calculate(rows)
    if result != (1776,509,540,31):
        raise ValueError("Investigate cohort discrepancy", result)
    print("Eligible, later-day, any second invoice, same-day only", result)


if __name__ == "__main__":
    test()
    if len(sys.argv) == 2:
        run(Path(sys.argv[1]))
