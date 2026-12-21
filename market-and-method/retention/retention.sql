-- One row per buyer. SQLite date values are ISO calendar dates.
WITH invoices AS (
  SELECT DISTINCT buyer, invoice, day FROM sales
), first_seen AS (
  SELECT buyer, MIN(day) AS start FROM invoices GROUP BY buyer
), eligible AS (
  SELECT * FROM first_seen
  WHERE date(start, '+90 days') <= (SELECT MAX(day) FROM invoices)
), flags AS (
  SELECT e.buyer,
         MAX(i.day > e.start) AS later,
         COUNT(DISTINCT i.invoice) > 1 AS another_invoice
  FROM eligible e JOIN invoices i ON i.buyer=e.buyer
  WHERE i.day BETWEEN e.start AND date(e.start, '+90 days')
  GROUP BY e.buyer
)
SELECT COUNT(*), SUM(later), SUM(another_invoice),
       SUM(another_invoice AND NOT later) FROM flags;
