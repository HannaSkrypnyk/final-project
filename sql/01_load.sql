-- 01_load.sql
-- Projekt: Analyse des Lieferdienstes «YizhaPoruch»
-- Zweck: Kontrolle, ob alle 9 CSV-Dateien vollständig in BigQuery geladen wurden.

SELECT 'orders'           AS table_name, COUNT(*) AS row_cnt, 55078 AS expected FROM `dta_yizha_poruch.orders`
UNION ALL SELECT 'customers',         COUNT(*), 7025  FROM `dta_yizha_poruch.customers`
UNION ALL SELECT 'restaurants',       COUNT(*), 186   FROM `dta_yizha_poruch.restaurants`
UNION ALL SELECT 'couriers',          COUNT(*), 375   FROM `dta_yizha_poruch.couriers`
UNION ALL SELECT 'cities',            COUNT(*), 5     FROM `dta_yizha_poruch.cities`
UNION ALL SELECT 'weather_daily',     COUNT(*), 3798  FROM `dta_yizha_poruch.weather_daily`
UNION ALL SELECT 'marketing_spend',   COUNT(*), 480   FROM `dta_yizha_poruch.marketing_spend`
UNION ALL SELECT 'ab_test_sessions',  COUNT(*), 32000 FROM `dta_yizha_poruch.ab_test_sessions`
UNION ALL SELECT 'new_orders',        COUNT(*), 300   FROM `dta_yizha_poruch.new_orders`;
-- Ergebnis: Alle 9 Tabellen wurden geladen, die Zeilenanzahl stimmt mit dem README überein.

-- Frage: Haben alle Spalten den richtigen Datentyp (Datum = DATE/TIMESTAMP, Beträge = Zahlen)?
SELECT table_name, column_name, data_type
FROM `dta_yizha_poruch.INFORMATION_SCHEMA.COLUMNS`
WHERE table_name IN ('orders','customers','restaurants','couriers','cities',
                     'weather_daily','marketing_spend','ab_test_sessions','new_orders')
ORDER BY table_name, ordinal_position;
-- Ergebnis: Alle 9 Tabellen geladen, Zeilenanzahl und Datentypen korrekt.
