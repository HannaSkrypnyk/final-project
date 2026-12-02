-- 02_quality_checks.sql
-- Check 1a: Anzahl NULL-Werte pro Spalte in orders
-- Frage: In welchen Spalten fehlen Werte, und ist das ein Fehler oder normal?
SELECT
  COUNT(*) - COUNT(order_id)          AS order_id_nulls,
  COUNT(*) - COUNT(customer_id)       AS customer_id_nulls,
  COUNT(*) - COUNT(restaurant_id)     AS restaurant_id_nulls,
  COUNT(*) - COUNT(courier_id)        AS courier_id_nulls,    
  COUNT(*) - COUNT(order_datetime)    AS order_datetime_nulls,
  COUNT(*) - COUNT(platform)          AS platform_nulls,
  COUNT(*) - COUNT(payment_method)    AS payment_method_nulls,
  COUNT(*) - COUNT(items_count)       AS items_count_nulls,
  COUNT(*) - COUNT(subtotal_uah)      AS subtotal_uah_nulls,
  COUNT(*) - COUNT(discount_uah)      AS discount_uah_nulls,
  COUNT(*) - COUNT(delivery_fee_uah)  AS delivery_fee_uah_nulls,
  COUNT(*) - COUNT(total_uah)         AS total_uah_nulls,
  COUNT(*) - COUNT(tip_uah)           AS tip_uah_nulls,
  COUNT(*) - COUNT(promo_code)        AS promo_code_nulls,    
  COUNT(*) - COUNT(distance_km)       AS distance_km_nulls,
  COUNT(*) - COUNT(status)            AS status_nulls,
  COUNT(*) - COUNT(cancel_reason)     AS cancel_reason_nulls,  
  COUNT(*) - COUNT(prep_time_min)     AS prep_time_min_nulls,  
  COUNT(*) - COUNT(promised_time_min) AS promised_time_min_nulls,
  COUNT(*) - COUNT(delivery_time_min) AS delivery_time_min_nulls,
  COUNT(*) - COUNT(customer_rating)   AS customer_rating_nulls,  
  COUNT(*)                            AS total_rows    
FROM `dta_yizha_poruch.orders`;
-- Ergebnis: prep_time_min und delivery_time_min sind nur bei stornierten Bestellungen leer (je 2.249) — das ist normal.
-- cancel_reason ist nur bei gelieferten Bestellungen leer (52.829), da ein Grund nur bei Stornierung angegeben wird — normal.
-- promo_code (44.091) = Bestellung ohne Promo-Code, 
-- customer_rating (31.447) = nicht jeder Kunde bewertet — ebenfalls normal.
-- courier_id fehlt bei 344 Bestellungen — nur stornierte Bestellungen (siehe Check 1c).


-- Check 1b: Anzahl NULL-Werte pro Spalte in customers
SELECT
  COUNT(*)                                AS total_rows,
  COUNT(*) - COUNT(customer_id)           AS customer_id_nulls,
  COUNT(*) - COUNT(signup_date)           AS signup_date_nulls,
  COUNT(*) - COUNT(city)                  AS city_nulls,
  COUNT(*) - COUNT(age)                   AS age_nulls,
  COUNT(*) - COUNT(gender)                AS gender_nulls,
  COUNT(*) - COUNT(acquisition_channel)   AS acquisition_channel_nulls,
  COUNT(*) - COUNT(device_os)             AS device_os_nulls,
  COUNT(*) - COUNT(loyalty_member)        AS loyalty_member_nulls
FROM `dta_yizha_poruch.customers`;
-- Ergebnis: age fehlt bei 382 Kunden (5,4 %) — Fehler. gender fehlt bei 563 Kunden (8,0 %) — wird durch 'unknown' ersetzt. Alle anderen Spalten sind vollständig.

-- Check 1c: Fehlende Werte nach Bestellstatus
-- Frage: Fehlen prep_time, delivery_time, courier_id und cancel_reason nur bei stornierten Bestellungen?
SELECT
  status,
  COUNT(*)                              AS orders_cnt,
  COUNTIF(courier_id IS NULL)           AS courier_id_nulls,
  COUNTIF(prep_time_min IS NULL)        AS prep_time_nulls,
  COUNTIF(delivery_time_min IS NULL)    AS delivery_time_nulls,
  COUNTIF(cancel_reason IS NULL)        AS cancel_reason_nulls
FROM `dta_yizha_poruch.orders`
GROUP BY status
ORDER BY orders_cnt DESC;
-- Ergebnis: Bei gelieferten Bestellungen (52.829) fehlt weder courier_id noch prep_time_min noch delivery_time_min.
-- Bei stornierten Bestellungen (2.249) fehlen prep_time_min und delivery_time_min immer, courier_id bei 344 (Stornierung vor der Kurierzuweisung).  Kein Datenfehler. status enthält nur 'delivered' und 'cancelled'.


-- Check 2a: doppelte order_id in orders
-- Frage: Gibt es Bestellungen, die mehrfach vorkommen?
SELECT order_id, COUNT(*) AS cnt
FROM `dta_yizha_poruch.orders`
GROUP BY order_id
HAVING COUNT(*) > 1
ORDER BY cnt DESC;
-- Ergebnis: 140 order_id kommen genau zweimal vor (cnt = 2) — insgesamt 140 überflüssige Zeilen.
-- Es handelt sich um vollständige Kopien (siehe Check 2d). Entscheidung: entfernen.

-- Check 2b: doppelte customer_id in customers
SELECT customer_id, COUNT(*) AS cnt
FROM `dta_yizha_poruch.customers`
GROUP BY customer_id
HAVING COUNT(*) > 1
ORDER BY cnt DESC;
-- Ergebnis: 25 customer_id kommen genau zweimal vor (cnt = 2). Es handelt sich um vollständige Kopien (siehe Check 2d).

-- Check 2c: Zusammenfassung — wie viele Zeilen sind überflüssig?
SELECT
  (SELECT COUNT(*) - COUNT(DISTINCT order_id)    FROM `dta_yizha_poruch.orders`)    AS orders_duplicate_rows,
  (SELECT COUNT(*) - COUNT(DISTINCT customer_id) FROM `dta_yizha_poruch.customers`) AS customers_duplicate_rows;
-- Ergebnis: orders hat 140 überflüssige Zeilen, customers hat 25 überflüssige Zeilen.

-- Check 2d: Sind die doppelten Zeilen vollständige Kopien?
-- Frage: Unterscheiden sich doppelte order_id / customer_id in anderen Spalten?
SELECT
  (SELECT COUNT(*) FROM `dta_yizha_poruch.orders`)
    - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM `dta_yizha_poruch.orders`))    AS orders_full_dup_rows,
  (SELECT COUNT(*) FROM `dta_yizha_poruch.customers`)
    - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM `dta_yizha_poruch.customers`)) AS customers_full_dup_rows;
-- Ergebnis: Alle 140 doppelten Zeilen in orders und alle 25 in customers sind vollständige Kopien (alle Spalten identisch).
-- Entscheidung: Duplikate werden entfernt (ROW_NUMBER() ... rn = 1), es geht keine Information verloren.

-- Check 3a: Wertebereiche in orders
-- Frage: Gibt es unmögliche Werte (negative Beträge, Distanz 0, extreme Lieferzeiten)?
SELECT
  MIN(order_datetime)      AS min_datetime,   MAX(order_datetime)      AS max_datetime,
  MIN(items_count)         AS min_items,      MAX(items_count)         AS max_items,
  MIN(subtotal_uah)        AS min_subtotal,   MAX(subtotal_uah)        AS max_subtotal,
  MIN(discount_uah)        AS min_discount,   MAX(discount_uah)        AS max_discount,
  MIN(delivery_fee_uah)    AS min_fee,        MAX(delivery_fee_uah)    AS max_fee,
  MIN(total_uah)           AS min_total,      MAX(total_uah)           AS max_total,
  MIN(distance_km)         AS min_distance,   MAX(distance_km)         AS max_distance,
  MIN(promised_time_min)   AS min_promised,   MAX(promised_time_min)   AS max_promised,
  MIN(delivery_time_min)   AS min_delivery,   MAX(delivery_time_min)   AS max_delivery,
  MIN(customer_rating)     AS min_rating,     MAX(customer_rating)     AS max_rating
FROM `dta_yizha_poruch.orders`;
-- Ergebnis: Zeitraum 01.01.2024 – 31.12.2025 korrekt; items_count, Beträge (außer discount), Bewertungen (1–5) plausibel.
-- Unmögliche Werte: discount_uah < 0 (min −150), distance_km = 0 und > 50 (max 392,24), delivery_time_min < 0 (min −30) und > 300 (max 890).
-- Anzahl der betroffenen Zeilen wird in Check 3c ermittelt.

-- Check 3c: Anzahl der Zeilen mit unmöglichen Werten in orders
-- Frage: Wie viele Bestellungen sind von den unmöglichen Werten betroffen?
SELECT
  COUNTIF(discount_uah < 0)        AS discount_negative,
  COUNTIF(distance_km = 0)         AS distance_zero,
  COUNTIF(distance_km > 50)        AS distance_over_50,
  COUNTIF(delivery_time_min < 0)   AS delivery_negative,
  COUNTIF(delivery_time_min > 300) AS delivery_over_300
FROM `dta_yizha_poruch.orders`;
-- Ergebnis: discount_uah < 0: 6 Zeilen, distance_km = 0: 12, distance_km > 50: 8, delivery_time_min < 0: 4, delivery_time_min > 300: 15.
-- Entscheidung: negative Rabatte → ABS(); Zeilen mit unmöglicher Distanz oder Lieferzeit werden im CTE orders_clean entfernt.

-- Check 3b: Wertebereiche in customers
-- Frage: Gibt es unmögliche Werte bei age oder signup_date?
SELECT
  MIN(age)         AS min_age,     MAX(age)         AS max_age,
  MIN(signup_date) AS min_signup,  MAX(signup_date) AS max_signup,
  COUNTIF(age < 16 OR age > 90) AS age_impossible
FROM `dta_yizha_poruch.customers`;
-- Ergebnis: signup_date von 02.06.2023 bis 19.12.2025 plausibel. age von 0 bis 150 — 6 Kunden mit unmöglichem Alter (< 16 oder > 90).
-- Entscheidung: unmögliches Alter wird in customers_clean auf NULL gesetzt (Kunde bleibt erhalten, da Bestellungen vorhanden). 

-- Check 4a: Alle Werte von payment_method mit Anzahl
-- Frage: Gibt es verschiedene Schreibweisen derselben Zahlungsart?
SELECT payment_method, COUNT(*) AS cnt
FROM `dta_yizha_poruch.orders`
GROUP BY payment_method
ORDER BY cnt DESC;
-- Ergebnis: 16 Schreibweisen statt 4 Zahlungsarten (Groß-/Kleinschreibung und Leerzeichen am Ende). 600 Zeilen betroffen.
-- Entscheidung: LOWER(TRIM(payment_method)) → 4 eindeutige Werte (card, google_pay, apple_pay, cash). 

-- Check 4b: Alle Werte von customers.city mit Anzahl
-- Frage: Gibt es Schreibfehler bei den Städtenamen (Kiev, kyiv, Odessa ...)?
SELECT city, COUNT(*) AS cnt
FROM `dta_yizha_poruch.customers`
GROUP BY city
ORDER BY cnt DESC;
-- Ergebnis: 18 Schreibweisen statt 5 Städte (Groß-/Kleinschreibung, Leerzeichen, alternative Namen wie Kiev, Odessa, Kharkov, Lvov, Dnepr). 212 Zeilen betroffen.
-- Entscheidung: LOWER(TRIM()) + CASE-Zuordnung in customers_clean → genau 5 Städte. 


-- Check 5: Bestellungen ohne Wetterdaten
-- Frage: Für wie viele Bestellungen fehlt der Eintrag in weather_daily (Stadt des Restaurants + Bestelldatum)?
SELECT COUNT(*) AS orders_without_weather
FROM `dta_yizha_poruch.orders` o
JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = o.restaurant_id
LEFT JOIN `dta_yizha_poruch.weather_daily` w
       ON w.city = r.city AND w.date = DATE(o.order_datetime)
WHERE w.date IS NULL;
-- Ergebnis: Für 163 Bestellungen gibt es keinen Eintrag in weather_daily.
-- Entscheidung: Bestellungen bleiben erhalten (LEFT JOIN), Wetterspalten sind dort NULL — GMV hängt nicht vom Wetter ab. 

-- Check 6: Stimmt total_uah mit subtotal_uah - discount_uah + delivery_fee_uah überein?
-- Frage: Wie viele Bestellungen haben einen inkonsistenten Gesamtbetrag?
SELECT
  COUNTIF(ABS(total_uah - (subtotal_uah - discount_uah + delivery_fee_uah)) > 0.01)                 AS total_mismatch,
  COUNTIF(discount_uah < 0)                                                                         AS discount_negative,
  COUNTIF(discount_uah < 0
          AND ABS(total_uah - (subtotal_uah - ABS(discount_uah) + delivery_fee_uah)) <= 0.01)       AS fixed_by_abs
FROM `dta_yizha_poruch.orders`;
-- Ergebnis: 6 Bestellungen mit total_uah ≠ subtotal_uah − discount_uah + delivery_fee_uah — genau die 6 mit negativem discount_uah.
-- Nach ABS(discount_uah) stimmt der Gesamtbetrag in allen 6 Fällen → Vorzeichenfehler bestätigt. Weitere Abweichungen gibt es nicht. 


-- 2.4 CTE orders_clean
-- Frage: Wie sehen die bereinigten Bestelldaten aus (ohne Duplikate und unmögliche Werte, mit Stadt und Datum)?
WITH dedup AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)          AS order_date,
         LOWER(TRIM(d.payment_method))   AS payment_clean,
         ABS(d.discount_uah)             AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                             AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                             AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT COUNT(*) AS rows_after_cleaning FROM orders_clean;
-- Ergebnis: Vorher 55.078 Zeilen, nachher 54.899 Zeilen (−179 = 140 Duplikate + 39 Bestellungen mit unmöglicher Distanz oder Lieferzeit).
-- Stornierte Bestellungen bleiben erhalten (2.249 vor der Bereinigung).


-- 2.4 CTE customers_clean
-- Frage: Wie sehen die bereinigten Kundendaten aus (ohne Duplikate, 5 saubere Städte, plausibles Alter)?
WITH customers_dedup AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
customers_clean AS (
  SELECT
    customer_id,
    signup_date,
    CASE
      WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
      WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
      WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
      WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
      WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
      ELSE TRIM(city)
    END                                       AS city,
    IF(age BETWEEN 16 AND 90, age, NULL)      AS age,
    COALESCE(gender, 'unknown')               AS gender,
    acquisition_channel,
    device_os,
    loyalty_member
  FROM customers_dedup
  WHERE rn = 1
)
SELECT
  COUNT(*)                            AS rows_after_cleaning,
  COUNT(DISTINCT city)                AS cities,
  COUNT(DISTINCT gender)              AS genders,
  COUNT(DISTINCT acquisition_channel) AS channels,
  COUNTIF(age IS NULL)                AS age_nulls
FROM customers_clean;
-- Ergebnis: Vorher 7.025 Zeilen, nachher 7.000 Zeilen (−25 Duplikate). Genau 5 Städte, 3 Werte bei gender (F, M, unknown), 5 Akquisitionskanäle.
-- age ist bei 386 Kunden NULL (fehlend oder unmöglich).


-- 2.5 KPI pro Jahr
-- Frage: Wie haben sich Bestellungen, Umsatz (GMV), Durchschnittsbon und Plattform-Einnahmen 2024 vs. 2025 entwickelt? (Schlüsselfrage 1)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  EXTRACT(YEAR FROM order_date)                                              AS order_year,
  COUNT(*)                                                                   AS orders_total,
  COUNTIF(status = 'delivered')                                              AS orders_delivered,
  ROUND(COUNTIF(status = 'cancelled') / COUNT(*), 4)                         AS cancel_rate,
  ROUND(SUM(IF(status = 'delivered', total_uah, 0)), 0)                      AS gmv_uah,
  ROUND(SAFE_DIVIDE(SUM(IF(status = 'delivered', total_uah, 0)),
                    COUNTIF(status = 'delivered')), 2)                       AS aov_uah,
  ROUND(SUM(platform_revenue), 0)                                            AS platform_revenue_uah,
  COUNT(DISTINCT customer_id)                                                AS active_customers
FROM orders_clean
GROUP BY order_year
ORDER BY order_year;
-- Ergebnis: Von 2024 auf 2025 stieg der GMV um 60,8 % (12,11 Mio. → 19,48 Mio. UAH), die Plattform-Einnahmen um 60,9 % (2,56 → 4,12 Mio. UAH)
-- und die Zahl der Bestellungen um 60,2 % (21.096 → 33.803). Aktive Kunden: +40,6 % (3.227 → 4.538).
-- Der Durchschnittsbon blieb stabil (600,49 → 599,71 UAH, −0,1 %), die Stornoquote sank von 4,38 % auf 3,90 %.
-- Das Wachstum kommt also aus mehr Bestellungen (mehr Kunden, die häufiger bestellen), nicht aus einem höheren Bon.


-- 2.6 Monatliche Entwicklung
-- Frage: In welchen Monaten gibt es die meisten und die wenigsten Bestellungen? Gibt es Saisonalität? (Schlüsselfrage 1)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  DATE_TRUNC(order_date, MONTH)                                              AS order_month,
  COUNT(*)                                                                   AS orders_total,
  COUNTIF(status = 'delivered')                                              AS orders_delivered,
  ROUND(COUNTIF(status = 'cancelled') / COUNT(*), 4)                         AS cancel_rate,
  ROUND(SUM(IF(status = 'delivered', total_uah, 0)), 0)                      AS gmv_uah,
  ROUND(SAFE_DIVIDE(SUM(IF(status = 'delivered', total_uah, 0)),
                    COUNTIF(status = 'delivered')), 2)                       AS aov_uah,
  ROUND(SUM(platform_revenue), 0)                                            AS platform_revenue_uah,
  COUNT(DISTINCT customer_id)                                                AS active_customers
FROM orders_clean
GROUP BY order_month
ORDER BY order_month;
-- Ergebnis: Die meisten Bestellungen gibt es im Dezember (2024: 2.872, 2025: 4.067 — Maximum), die wenigsten im Januar 2024 (1.292); 2025 liegt das Minimum im Juli (2.283).
-- Saisonalität vorhanden: Spitzen im Oktober–Dezember, Tief im Sommer (Juni/Juli). 2025: Jan → Jul −19 %, Jul → Dez +78 %.
-- Der Durchschnittsbon bleibt stabil (ca. 585–625 UAH), die Stornoquote sinkt über den Zeitraum (6,4 % → 3,2 %), im Dezember ist sie etwas höher.
-- Das Wachstum gegenüber dem Vorjahresmonat verlangsamt sich: Jan 2025 +118 %, Dez 2025 +42 %.


-- 2.7a GMV, Plattform-Einnahmen und Durchschnittsbon pro Stadt
-- Frage: Welche Städte bringen am meisten Geld? Wie viele Bestellungen pro 1.000 Einwohner? (Schlüsselfrage 2)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  o.city,
  COUNTIF(o.status = 'delivered')                                                AS orders_delivered,
  ROUND(SUM(IF(o.status = 'delivered', o.total_uah, 0)), 0)                      AS gmv_uah,
  ROUND(SUM(o.platform_revenue), 0)                                              AS platform_revenue_uah,
  ROUND(SAFE_DIVIDE(SUM(IF(o.status = 'delivered', o.total_uah, 0)),
                    COUNTIF(o.status = 'delivered')), 2)                         AS aov_uah,
  c.population_k,
  ROUND(COUNTIF(o.status = 'delivered') / c.population_k, 2)                     AS orders_per_1000_residents
FROM orders_clean o
JOIN `dta_yizha_poruch.cities` c ON c.city = o.city
GROUP BY o.city, c.population_k
ORDER BY gmv_uah DESC;
-- Ergebnis: Kyiv bringt mit 12,74 Mio. UAH die meiste Umsatz (40,3 % des GMV, 40,9 % der Plattform-Einnahmen), danach Lviv (17,3 %), Odesa (15,4 %), Kharkiv (14,1 %), Dnipro (12,9 %).
-- Pro 1.000 Einwohner bestellt Lviv am häufigsten (13,5 Bestellungen), Kharkiv am seltensten (5,1) — dort liegt das größte Potenzial.
-- Der Durchschnittsbon ist in Dnipro am höchsten (656 UAH), in Lviv am niedrigsten (562 UAH).


-- 2.7b GMV, Plattform-Einnahmen und Durchschnittsbon pro Küche (nur Küchen mit > 1.000 gelieferten Bestellungen)
-- Frage: Welche Küchen bringen am meisten Geld? (Schlüsselfrage 2)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  r.cuisine,
  COUNTIF(o.status = 'delivered')                                                AS orders_delivered,
  ROUND(SUM(IF(o.status = 'delivered', o.total_uah, 0)), 0)                      AS gmv_uah,
  ROUND(SUM(o.platform_revenue), 0)                                              AS platform_revenue_uah,
  ROUND(SAFE_DIVIDE(SUM(IF(o.status = 'delivered', o.total_uah, 0)),
                    COUNTIF(o.status = 'delivered')), 2)                         AS aov_uah
FROM orders_clean o
JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = o.restaurant_id
GROUP BY r.cuisine
HAVING COUNTIF(o.status = 'delivered') > 1000
ORDER BY gmv_uah DESC;
-- Ergebnis: Alle 9 Küchen haben mehr als 1.000 gelieferte Bestellungen (HAVING schließt keine Küche aus).
-- Sushi (24,3 % des GMV, Durchschnittsbon 807 UAH) und Pizza (23,0 %, meiste Bestellungen: 11.913) zusammen ca. 47 % des GMV.
-- Bei den Plattform-Einnahmen liegt Pizza knapp vor Sushi (1,503 vs. 1,502 Mio. UAH). Coffee hat den niedrigsten Bon (315 UAH) und nur 1,5 % des GMV.


-- 2.8 Duplikat-Falle nach JOIN
-- Frage: Warum steigt die Zeilenanzahl nach dem JOIN mit der rohen Tabelle customers, und warum nicht mit customers_clean?
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
customers_dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
customers_clean AS (
  SELECT
    customer_id, signup_date,
    CASE
      WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
      WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
      WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
      WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
      WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
      ELSE TRIM(city)
    END                                   AS city,
    IF(age BETWEEN 16 AND 90, age, NULL)  AS age,
    COALESCE(gender, 'unknown')           AS gender,
    acquisition_channel, device_os, loyalty_member
  FROM customers_dedup
  WHERE rn = 1
)
SELECT
  (SELECT COUNT(*) FROM orders_clean)                                                         AS rows_orders_clean,
  (SELECT COUNT(*) FROM orders_clean o
     JOIN `dta_yizha_poruch.customers` c ON c.customer_id = o.customer_id)                    AS rows_after_join_raw_customers,
  (SELECT COUNT(*) FROM orders_clean o
     JOIN customers_clean c ON c.customer_id = o.customer_id)                                 AS rows_after_join_clean_customers;
-- Ergebnis: orders_clean hat 54.899 Zeilen. Nach dem JOIN mit der rohen Tabelle customers: 55.094 Zeilen (+195).
-- Grund: 25 customer_id kommen in customers doppelt vor, daher werden deren 195 Bestellungen beim JOIN verdoppelt (Many-to-Many-Effekt).
-- Nach dem JOIN mit customers_clean: weiterhin 54.899 Zeilen, da customer_id dort eindeutig ist.
-- Lehre: Vor jedem JOIN den Schlüssel auf Eindeutigkeit prüfen, sonst werden GMV, Bestellungen und Durchschnittswerte verfälscht.


-- 2.9 INNER JOIN vs. LEFT JOIN mit weather_daily
-- Frage: Wie viele Bestellungen "verliert" der INNER JOIN, und welcher JOIN ist für die GMV-Berechnung richtig?
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  (SELECT COUNT(*) FROM orders_clean)                                                    AS rows_orders_clean,
  (SELECT COUNT(*) FROM orders_clean o
     JOIN `dta_yizha_poruch.weather_daily` w
       ON w.city = o.city AND w.date = o.order_date)                                     AS rows_inner_join,
  (SELECT COUNT(*) FROM orders_clean o
     LEFT JOIN `dta_yizha_poruch.weather_daily` w
       ON w.city = o.city AND w.date = o.order_date)                                     AS rows_left_join,
  (SELECT ROUND(SUM(IF(status = 'delivered', total_uah, 0)), 0) FROM orders_clean)       AS gmv_all,
  (SELECT ROUND(SUM(IF(o.status = 'delivered', o.total_uah, 0)), 0) FROM orders_clean o
     JOIN `dta_yizha_poruch.weather_daily` w
       ON w.city = o.city AND w.date = o.order_date)                                     AS gmv_inner_join,
  (SELECT ROUND(SUM(IF(o.status = 'delivered', o.total_uah, 0)), 0) FROM orders_clean o
     LEFT JOIN `dta_yizha_poruch.weather_daily` w
       ON w.city = o.city AND w.date = o.order_date)                                     AS gmv_left_join;
-- Ergebnis: INNER JOIN liefert 54.736 Zeilen, LEFT JOIN 54.899 — der INNER JOIN verliert 163 Bestellungen (Tage ohne Wetterdaten).
-- GMV: 31.502.141 UAH (INNER) vs. 31.593.547 UAH (LEFT) — Differenz 91.406 UAH (ca. 0,3 %).
-- Für die GMV-Berechnung ist der LEFT JOIN richtig, da der Umsatz nicht vom Wetter abhängt und keine Bestellung verloren gehen darf.
-- INNER JOIN nur bei reinen Wetteranalysen sinnvoll (dort werden Bestellungen ohne Wetter nicht gebraucht).


-- 2.10.1 Lieferzeit und Verspätungsanteil nach Wetter und Fahrzeugtyp
-- Frage: Wie beeinflussen Wetter und Fahrzeugtyp die Lieferzeit und den Anteil verspäteter Bestellungen? (Schlüsselfrage 3)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  w.condition,
  c.vehicle_type,
  COUNT(*)                         AS orders_delivered,
  ROUND(AVG(o.delivery_time_min), 1) AS avg_delivery_min,
  ROUND(AVG(o.is_late), 3)         AS late_share
FROM orders_clean o
JOIN `dta_yizha_poruch.weather_daily` w ON w.city = o.city AND w.date = o.order_date
JOIN `dta_yizha_poruch.couriers` c      ON c.courier_id = o.courier_id
WHERE o.status = 'delivered'
GROUP BY w.condition, c.vehicle_type
ORDER BY w.condition, c.vehicle_type;
-- Ergebnis: Bei klarem und bewölktem Wetter gibt es kaum Unterschiede. Fahrräder sind am stärksten betroffen:
-- bei Regen +4,8 Min. (44,1 vs. 39,3), bei Schnee +9,4 Min. (48,7) und 71,8 % verspätete Bestellungen (klar: 34,9 %).
-- Auto (+3,2 Min. bei Schnee) und Scooter (+4,2 Min.) reagieren deutlich schwächer. Fahrräder sind auch bei klarem Wetter langsamer als Scooter (+5,2 Min.).
-- Hinweis: 548 gelieferte Bestellungen gehören zu 4 Kurieren ohne vehicle_type (als unknown ausgewiesen, siehe Check 7).


-- Check 7: Fehlende Werte und Duplikate in couriers
-- Frage: Wie viele Kuriere haben keinen vehicle_type (und fehlen weitere Werte)?
SELECT
  COUNT(*)                          AS couriers_total,
  COUNT(DISTINCT courier_id)        AS distinct_ids,
  COUNTIF(vehicle_type IS NULL)     AS vehicle_type_nulls,
  COUNTIF(employment_type IS NULL)  AS employment_type_nulls,
  COUNTIF(hire_date IS NULL)        AS hire_date_nulls,
  COUNTIF(courier_age IS NULL)      AS courier_age_nulls
FROM `dta_yizha_poruch.couriers`;
-- Ergebnis: couriers hat 375 Zeilen mit eindeutiger courier_id. vehicle_type fehlt bei 4 Kurieren (betrifft 548 gelieferte Bestellungen, ca. 1 %),
-- alle anderen Spalten sind vollständig.
-- Entscheidung: Bestellungen behalten, fehlender vehicle_type → 'unknown' (COALESCE); bei Aussagen zum Fahrzeugtyp wird 'unknown' nicht berücksichtigt.


-- 2.10.2 Lieferzeit und Verspätungsanteil nach Bestellstunde
-- Frage: Zu welchen Uhrzeiten dauert die Lieferung am längsten und wann sind die meisten Bestellungen verspätet? (Schlüsselfrage 3)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  EXTRACT(HOUR FROM order_datetime)    AS order_hour,
  COUNT(*)                             AS orders_delivered,
  ROUND(AVG(delivery_time_min), 1)     AS avg_delivery_min,
  ROUND(AVG(is_late), 3)               AS late_share
FROM orders_clean
WHERE status = 'delivered'
GROUP BY order_hour
ORDER BY order_hour;
-- Ergebnis: Zu den Stoßzeiten 12–13 Uhr und 18–20 Uhr dauert die Lieferung ca. 40 Min. (sonst 34–35 Min.), und 38–39 % der Bestellungen sind verspätet (sonst 18–21 %).
-- Der Verspätungsanteil steigt sprunghaft nur in diesen Zeitfenstern, nicht schon bei hohem Aufkommen (z. B. 11 Uhr und 21 Uhr: ca. 20 %).
-- In den Nachtstunden gibt es sehr wenige Bestellungen (31–61 pro Stunde), die Anteile sind dort wenig aussagekräftig.


-- 2.10.3 Lieferzeit und Verspätungsanteil nach Distanzgruppe
-- Frage: Wie stark hängen Lieferzeit und Verspätungen von der Entfernung ab? (Schlüsselfrage 3)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  CASE
    WHEN distance_km < 2 THEN '1) 0-2 km'
    WHEN distance_km < 4 THEN '2) 2-4 km'
    WHEN distance_km < 6 THEN '3) 4-6 km'
    ELSE                      '4) 6+ km'
  END                                  AS distance_group,
  COUNT(*)                             AS orders_delivered,
  ROUND(AVG(delivery_time_min), 1)     AS avg_delivery_min,
  ROUND(AVG(is_late), 3)               AS late_share
FROM orders_clean
WHERE status = 'delivered'
GROUP BY distance_group
ORDER BY distance_group;
-- Ergebnis: Die Lieferzeit steigt mit der Entfernung: 31,0 Min. (0–2 km), 35,7 (2–4 km), 42,3 (4–6 km), 53,8 Min. (6+ km), also +22,8 Min. zwischen nächster und weitester Gruppe — mit zunehmender Entfernung immer stärker.
-- Der Verspätungsanteil bleibt bis 6 km fast konstant (27–30 %), weil die versprochene Lieferzeit ebenfalls von der Distanz abhängt; erst ab 6 km steigt er auf 36,1 %.
-- 51 % der Bestellungen liegen bei 2–4 km, nur 8 % bei 6+ km.


-- 2.10.4 Lieferzeit und Verspätungsanteil nach Erfahrung des Kuriers
-- Frage: Liefern erfahrene Kuriere schneller und pünktlicher als neue? (Schlüsselfrage 3)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  CASE
    WHEN DATE_DIFF(o.order_date, c.hire_date, DAY) < 60   THEN '1) unter 60 Tage'
    WHEN DATE_DIFF(o.order_date, c.hire_date, DAY) <= 180 THEN '2) 60-180 Tage'
    ELSE                                                       '3) über 180 Tage'
  END                                                      AS experience_group,
  COUNT(*)                                                 AS orders_delivered,
  ROUND(AVG(o.delivery_time_min), 1)                       AS avg_delivery_min,
  ROUND(AVG(o.is_late), 3)                                 AS late_share,
  COUNTIF(DATE_DIFF(o.order_date, c.hire_date, DAY) < 0)   AS orders_before_hire
FROM orders_clean o
JOIN `dta_yizha_poruch.couriers` c ON c.courier_id = o.courier_id
WHERE o.status = 'delivered'
GROUP BY experience_group
ORDER BY experience_group;
-- Ergebnis: Neue Kuriere (unter 60 Tage) liefern im Schnitt 41,6 Min. und sind zu 45,7 % verspätet; Kuriere mit über 180 Tagen Erfahrung 36,6 Min. und 25,3 % (+5,0 Min., +20,4 Prozentpunkte).
-- Mittlere Gruppe (60–180 Tage): 38,5 Min., 32,2 %. Keine Bestellungen vor dem Einstellungsdatum (orders_before_hire = 0).


-- 2.11.1 Durchschnittliche Bewertung: pünktlich vs. verspätet
-- Frage: Bewerten Kunden verspätete Bestellungen schlechter? (Schlüsselfrage 4)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  is_late,
  COUNT(*)                         AS orders_delivered,
  COUNT(customer_rating)           AS rated_orders,
  ROUND(AVG(customer_rating), 2)   AS avg_rating
FROM orders_clean
WHERE status = 'delivered'
GROUP BY is_late
ORDER BY is_late;
-- Ergebnis: Pünktliche Bestellungen werden im Schnitt mit 4,51 bewertet (16.803 Bewertungen), verspätete mit 3,35 (6.735 Bewertungen) — ein Unterschied von 1,16 Punkten.
-- Der Anteil bewerteter Bestellungen ist in beiden Gruppen ähnlich (44,9 % vs. 44,3 %).
-- Insgesamt sind 28,9 % der gelieferten Bestellungen verspätet (15.199 von 52.655). Signifikanz wird in Python getestet.


-- 2.11.2 Durchschnittliche Bewertung nach Größe der Verspätung
-- Frage: Wird die Bewertung schlechter, je größer die Verspätung ist? (Schlüsselfrage 4)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  CASE
    WHEN delivery_time_min - promised_time_min <= 0  THEN '1) pünktlich'
    WHEN delivery_time_min - promised_time_min <= 10 THEN '2) bis 10 Min.'
    WHEN delivery_time_min - promised_time_min <= 20 THEN '3) 10-20 Min.'
    ELSE                                                  '4) über 20 Min.'
  END                                AS delay_group,
  COUNT(*)                           AS orders_delivered,
  COUNT(customer_rating)             AS rated_orders,
  ROUND(AVG(customer_rating), 2)     AS avg_rating
FROM orders_clean
WHERE status = 'delivered'
GROUP BY delay_group
ORDER BY delay_group;
-- Ergebnis: Die Bewertung sinkt mit der Größe der Verspätung: pünktlich 4,51 → bis 10 Min. 3,45 → 10–20 Min. 3,07 → über 20 Min. 2,56.
-- Schon eine kleine Verspätung (bis 10 Min.) kostet 1,06 Punkte; jede weitere Stufe etwa 0,4–0,5 Punkte.
-- 78 % der verspäteten Bestellungen sind höchstens 10 Min. zu spät (11.915 von 15.199), nur 3,4 % mehr als 20 Min. (521).


-- 2.11.3a Stornoquote nach Wetter
-- Frage: Werden bei schlechtem Wetter mehr Bestellungen storniert? (Schlüsselfrage 4)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  w.condition,
  COUNT(*)                                              AS orders_total,
  COUNTIF(o.status = 'cancelled')                       AS orders_cancelled,
  ROUND(COUNTIF(o.status = 'cancelled') / COUNT(*), 4)  AS cancel_rate
FROM orders_clean o
JOIN `dta_yizha_poruch.weather_daily` w ON w.city = o.city AND w.date = o.order_date
GROUP BY w.condition
ORDER BY cancel_rate DESC;
-- Ergebnis 2.11.3a: Die Stornoquote ist bei Schnee mit 6,5 % deutlich höher als bei klarem Wetter (3,96 %), bei Regen (4,04 %) und bewölktem Himmel (3,55 %) gibt es kaum Unterschiede.
-- Signifikanz wird in Python mit dem χ²-Test geprüft. 


-- 2.11.3b Häufigste Stornierungsgründe
-- Frage: Was sind die Top-Gründe für Stornierungen? (Schlüsselfrage 4)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  cancel_reason,
  COUNT(*)                                       AS orders_cancelled,
  ROUND(COUNT(*) / SUM(COUNT(*)) OVER (), 3)     AS share
FROM orders_clean
WHERE status = 'cancelled'
GROUP BY cancel_reason
ORDER BY orders_cancelled DESC;
-- Ergebnis 2.11.3b: Häufigste Gründe: customer_changed_mind (40,9 %), long_wait (29,1 %), courier_not_found (15,3 %), restaurant_closed (14,7 %).
-- 44,4 % der Stornierungen (long_wait + courier_not_found) hängen mit dem Service selbst zusammen. courier_not_found (344) entspricht den 344 stornierten Bestellungen ohne courier_id.


-- 2.12.1 CAC pro Akquisitionskanal
-- Frage: Wie viel kostet ein neuer Kunde pro Kanal (Marketingausgaben 2024–2025 / Neukunden 2024–2025)? (Schlüsselfrage 5)
WITH customers_dedup AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
spend AS (
  SELECT channel, SUM(spend_uah) AS spend_uah
  FROM `dta_yizha_poruch.marketing_spend`
  WHERE month BETWEEN DATE '2024-01-01' AND DATE '2025-12-01'
  GROUP BY channel
),
new_customers AS (
  SELECT acquisition_channel AS channel, COUNT(*) AS new_customers
  FROM customers_dedup
  WHERE rn = 1
    AND signup_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31'
  GROUP BY acquisition_channel
)
SELECT
  n.channel,
  s.spend_uah,
  n.new_customers,
  ROUND(SAFE_DIVIDE(s.spend_uah, n.new_customers), 0) AS cac_uah
FROM new_customers n
LEFT JOIN spend s ON s.channel = n.channel
ORDER BY cac_uah DESC;
-- Ergebnis: CAC 2024–2025: TikTok 414 UAH, Google Ads 403 UAH, Instagram 366 UAH, Referral 100 UAH; Organic ohne Ausgaben (CAC = 0).
-- Organic bringt die meisten Neukunden (1.781 von 5.901 = 30 %), Referral ist der günstigste bezahlte Kanal.
-- Ob ein Kanal effizient ist, zeigt erst der Vergleich mit den Einnahmen pro Kunde (Schritt 2.12.2).



-- 2.12.2 Kundenwert pro Akquisitionskanal
-- Frage: Wie viele Bestellungen, wie viel GMV und wie viel Plattform-Einnahmen bringt ein Kunde pro Kanal? (Schlüsselfrage 5)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
customers_dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
customers_clean AS (
  SELECT
    customer_id, signup_date,
    CASE
      WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
      WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
      WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
      WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
      WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
      ELSE TRIM(city)
    END                                   AS city,
    IF(age BETWEEN 16 AND 90, age, NULL)  AS age,
    COALESCE(gender, 'unknown')           AS gender,
    acquisition_channel, device_os, loyalty_member
  FROM customers_dedup
  WHERE rn = 1
),
customer_orders AS (
  SELECT
    customer_id,
    COUNT(*)                                   AS orders_cnt,
    SUM(IF(status = 'delivered', total_uah, 0)) AS gmv_uah,
    SUM(platform_revenue)                      AS revenue_uah
  FROM orders_clean
  GROUP BY customer_id
)
SELECT
  c.acquisition_channel,
  COUNT(*)                                                    AS customers,
  ROUND(SUM(IFNULL(co.orders_cnt, 0)) / COUNT(*), 2)          AS orders_per_customer,
  ROUND(SUM(IFNULL(co.gmv_uah, 0)) / COUNT(*), 0)             AS gmv_per_customer_uah,
  ROUND(SUM(IFNULL(co.revenue_uah, 0)) / COUNT(*), 0)         AS revenue_per_customer_uah
FROM customers_clean c
LEFT JOIN customer_orders co ON co.customer_id = c.customer_id
GROUP BY c.acquisition_channel
ORDER BY revenue_per_customer_uah DESC;
-- Ergebnis: Referral-Kunden sind am wertvollsten (13,18 Bestellungen, 7.581 UAH GMV und 1.590 UAH Plattform-Einnahmen pro Kunde), danach Organic (1.178 UAH), Google Ads (958 UAH), Instagram (666 UAH).
-- TikTok-Kunden bestellen am seltensten (3,0 Bestellungen) und bringen nur 348 UAH Plattform-Einnahmen pro Kunde.
-- Hinweis: Kennzahlen pro Kunde beziehen alle 7.000 Kunden ein (auch Registrierungen aus 2023), der CAC nur die Neukunden 2024–2025 — der Vergleich ist daher näherungsweise.


-- 2.12.3 Kundenwert vs. CAC pro Kanal
-- Frage: Welcher Kanal ist am wenigsten effizient (Einnahmen pro Kunde im Vergleich zu den Akquisitionskosten)? (Schlüsselfrage 5)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
customers_dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
customers_clean AS (
  SELECT
    customer_id, signup_date,
    CASE
      WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
      WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
      WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
      WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
      WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
      ELSE TRIM(city)
    END                                   AS city,
    IF(age BETWEEN 16 AND 90, age, NULL)  AS age,
    COALESCE(gender, 'unknown')           AS gender,
    acquisition_channel, device_os, loyalty_member
  FROM customers_dedup
  WHERE rn = 1
),
customer_orders AS (
  SELECT
    customer_id,
    COUNT(*)                                    AS orders_cnt,
    SUM(IF(status = 'delivered', total_uah, 0)) AS gmv_uah,
    SUM(platform_revenue)                       AS revenue_uah
  FROM orders_clean
  GROUP BY customer_id
),
channel_value AS (
  SELECT
    c.acquisition_channel                                       AS channel,
    COUNT(*)                                                    AS customers,
    ROUND(SUM(IFNULL(co.orders_cnt, 0)) / COUNT(*), 2)          AS orders_per_customer,
    ROUND(SUM(IFNULL(co.revenue_uah, 0)) / COUNT(*), 0)         AS revenue_per_customer_uah
  FROM customers_clean c
  LEFT JOIN customer_orders co ON co.customer_id = c.customer_id
  GROUP BY c.acquisition_channel
),
spend AS (
  SELECT channel, SUM(spend_uah) AS spend_uah
  FROM `dta_yizha_poruch.marketing_spend`
  WHERE month BETWEEN DATE '2024-01-01' AND DATE '2025-12-01'
  GROUP BY channel
),
new_customers AS (
  SELECT acquisition_channel AS channel, COUNT(*) AS new_customers
  FROM customers_clean
  WHERE signup_date BETWEEN DATE '2024-01-01' AND DATE '2025-12-31'
  GROUP BY acquisition_channel
),
cac AS (
  SELECT n.channel,
         ROUND(SAFE_DIVIDE(s.spend_uah, n.new_customers), 0) AS cac_uah
  FROM new_customers n
  LEFT JOIN spend s ON s.channel = n.channel
)
SELECT
  v.channel,
  v.customers,
  v.orders_per_customer,
  v.revenue_per_customer_uah,
  IFNULL(c.cac_uah, 0)                                              AS cac_uah,
  ROUND(SAFE_DIVIDE(v.revenue_per_customer_uah, c.cac_uah), 2)      AS revenue_to_cac_ratio,
  ROUND(v.revenue_per_customer_uah - IFNULL(c.cac_uah, 0), 0)       AS net_per_customer_uah
FROM channel_value v
LEFT JOIN cac c ON c.channel = v.channel
ORDER BY net_per_customer_uah DESC;
-- Ergebnis: Referral ist am effizientesten (1.590 UAH Plattform-Einnahmen pro Kunde bei einem CAC von 100 UAH, Verhältnis 15,9), danach Google Ads (2,38) und Instagram (1,82).
-- TikTok ist am wenigsten effizient: 348 UAH Einnahmen pro Kunde bei einem CAC von 414 UAH (Verhältnis 0,84, −66 UAH pro Kunde) — der Kanal amortisiert sich nicht.
-- Organic hat keine Marketingausgaben (CAC = 0) und bringt 1.178 UAH pro Kunde.
-- Antwort Schlüsselfrage 5: TikTok ist der schwächste Kanal — ein TikTok-Kunde bringt 348 UAH Einnahmen, kostet aber 414 UAH; Referral ist 15,9-mal rentabler als sein CAC.



-- 2.13.1 Kennzahlen pro Promo-Code
-- Frage: Erhöhen Promo-Codes den Warenkorb (subtotal), und was kosten sie? (Schlüsselfrage 6)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT
  COALESCE(promo_code, 'no_promo')   AS promo,
  COUNT(*)                           AS orders_delivered,
  ROUND(AVG(subtotal_uah), 2)        AS avg_subtotal_uah,
  ROUND(SUM(discount_clean), 0)      AS total_discount_uah,
  ROUND(SUM(platform_revenue), 0)    AS platform_revenue_uah
FROM orders_clean
WHERE status = 'delivered'
GROUP BY promo
ORDER BY orders_delivered DESC;
-- Ergebnis: Nur 20 % der gelieferten Bestellungen nutzen einen Promo-Code (10.480 von 52.655). Der Durchschnitts-subtotal ist mit Promo-Code etwas höher (+1,2 % bei FREEDEL bis +6,4 % bei FRIDAY15 gegenüber 586,27 UAH ohne Code).
-- Die Rabatte kosten insgesamt 659.397 UAH (WELCOME20: 355.840, FRIDAY15: 220.039, SUMMER10: 83.518). FREEDEL erscheint nicht in discount_uah (entgangene Liefergebühr).
-- Plattform-Einnahmen pro Bestellung: ohne Code 140 UAH, WELCOME20 nur 41 UAH, FRIDAY15 53 UAH, SUMMER10 85 UAH, FREEDEL 118 UAH.
-- Ob der höhere Warenkorb wirklich am Promo-Code liegt, wird in Python getestet.


-- 2.13.2 Wiederholungskäufe nach WELCOME20
-- Frage: Wie viele Kunden, die WELCOME20 genutzt haben, haben mindestens eine weitere Bestellung gemacht? (Schlüsselfrage 6)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
customer_orders AS (
  SELECT
    customer_id,
    COUNT(*) AS orders_cnt
  FROM orders_clean
  WHERE status = 'delivered'
  GROUP BY customer_id
),
welcome_customers AS (
  SELECT DISTINCT customer_id
  FROM orders_clean
  WHERE status = 'delivered' AND promo_code = 'WELCOME20'
)
SELECT
  COUNT(*)                                       AS welcome_customers,
  COUNTIF(co.orders_cnt >= 2)                    AS customers_with_repeat_order,
  ROUND(COUNTIF(co.orders_cnt >= 2) / COUNT(*), 3) AS repeat_share
FROM welcome_customers w
JOIN customer_orders co ON co.customer_id = w.customer_id;
-- Ergebnis: 3.472 Kunden haben WELCOME20 genutzt (jeder genau einmal), davon haben 2.474 mindestens eine weitere Bestellung gemacht — 71,3 %.
-- Einschränkung: Ohne Vergleichsgruppe (Neukunden ohne Promo-Code) lässt sich nicht sagen, ob der Code die Wiederkaufrate erhöht; Neukunden von Ende 2025 hatten zudem wenig Zeit für eine zweite Bestellung.



-- 2.14.1 A/B-Test: Kennzahlen pro Testgruppe
-- Frage: Sind die Gruppen etwa gleich groß, und wie unterscheiden sich Conversion, Warenkorbwert und Checkout-Zeit? (Schlüsselfrage 7)
SELECT
  test_group,
  COUNT(*)                                                       AS sessions,
  SUM(converted)                                                 AS conversions,
  ROUND(AVG(converted), 4)                                       AS conversion_rate,
  ROUND(AVG(IF(converted = 1, order_value_uah, NULL)), 2)        AS avg_order_value_uah,
  APPROX_QUANTILES(checkout_time_sec, 100)[OFFSET(50)]           AS median_checkout_sec
FROM `dta_yizha_poruch.ab_test_sessions`
GROUP BY test_group
ORDER BY test_group;
-- Ergebnis: Control: 15.802 Sessions, Conversion 11,20 %; Treatment: 16.198 Sessions, Conversion 12,42 % (+1,22 Prozentpunkte, +10,9 % relativ).
-- Die Gruppen sind etwa gleich groß (49,4 % / 50,6 %).
-- Durchschnittlicher Warenkorbwert: 576,77 UAH (Control) vs. 569,33 UAH (Treatment, −1,3 %). Median der Checkout-Zeit: 83 s vs. 70 s (−13 s).
-- Einnahmen pro Session (Conversion × Warenkorb): ca. 64,6 vs. 70,7 UAH (+9,5 %). Statistische Signifikanz wird in Python geprüft (Block 4).



-- 2.14.2 A/B-Test: Kennzahlen pro Testgruppe und Betriebssystem
-- Frage: Unterscheidet sich der Effekt des neuen Checkouts je nach device_os? (Schlüsselfrage 7)
SELECT
  device_os,
  test_group,
  COUNT(*)                                                       AS sessions,
  SUM(converted)                                                 AS conversions,
  ROUND(AVG(converted), 4)                                       AS conversion_rate,
  ROUND(AVG(IF(converted = 1, order_value_uah, NULL)), 2)        AS avg_order_value_uah,
  APPROX_QUANTILES(checkout_time_sec, 100)[OFFSET(50)]           AS median_checkout_sec
FROM `dta_yizha_poruch.ab_test_sessions`
GROUP BY device_os, test_group
ORDER BY device_os, test_group;
-- Ergebnis: Der Effekt des neuen Checkouts ist auf iOS am stärksten (Conversion 11,45 % → 13,46 %, +2,01 Prozentpunkte), auf Web +1,27 Prozentpunkte (9,12 % → 10,39 %), auf Android nur +0,47 Prozentpunkte (11,60 % → 12,07 %).
-- Die Checkout-Zeit sinkt auf allen Plattformen gleich (Median 83 s → 70 s). Der Warenkorbwert ist auf iOS im Treatment niedriger (−2,7 %), auf Web leicht höher (+1,1 %).
-- Die Gruppen sind in jeder Plattform etwa gleich groß. Ob der Effekt je Plattform signifikant ist, wird in Python mit Bonferroni-Korrektur geprüft (α = 0,05 / 3).



-- 2.15 ROW_NUMBER: Bestellnummer in der Kundenhistorie
-- Frage: Unterscheiden sich Durchschnittsbon und Promo-Anteil zwischen der ersten und den folgenden Bestellungen?
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
numbered AS (
  SELECT
    *,
    ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime, order_id) AS order_number
  FROM orders_clean
  WHERE status = 'delivered'
)
SELECT
  CASE WHEN order_number = 1 THEN '1) erste Bestellung' ELSE '2) Folgebestellungen' END AS order_group,
  COUNT(*)                                          AS orders_delivered,
  ROUND(AVG(total_uah), 2)                          AS aov_uah,
  ROUND(AVG(IF(promo_code IS NOT NULL, 1, 0)), 3)   AS promo_share
FROM numbered
GROUP BY order_group
ORDER BY order_group;
-- Ergebnis: Die erste Bestellung hat einen niedrigeren Durchschnittsbon (557,89 UAH) als die Folgebestellungen (605,65 UAH, +8,6 %), und 61,7 % der ersten Bestellungen nutzen einen Promo-Code (Folgebestellungen: 14,3 %).
-- Der niedrigere Bon der Erstbestellung liegt vor allem an den Rabatten (total_uah ist nach Rabatt).
-- Einschränkung: „Erste Bestellung“ = erste Bestellung im Datensatz (2024–2025); bei Kunden mit Registrierung 2023 kann die tatsächlich erste Bestellung früher liegen. 6.218 von 7.000 Kunden haben mindestens eine gelieferte Bestellung. 


-- 2.16 RANK: Top-3-Restaurants nach GMV pro Stadt (2025)
-- Frage: Welche Restaurants bringen in jeder Stadt den meisten Umsatz? (Schlüsselfrage 2)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
restaurant_gmv AS (
  SELECT
    o.city,
    o.restaurant_id,
    r.restaurant_name,
    ROUND(SUM(o.total_uah), 0) AS gmv_uah
  FROM orders_clean o
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = o.restaurant_id
  WHERE o.status = 'delivered'
    AND EXTRACT(YEAR FROM o.order_date) = 2025
  GROUP BY o.city, o.restaurant_id, r.restaurant_name
),
ranked AS (
  SELECT
    *,
    RANK() OVER (PARTITION BY city ORDER BY gmv_uah DESC) AS rnk
  FROM restaurant_gmv
)
SELECT city, rnk, restaurant_name, gmv_uah
FROM ranked
WHERE rnk <= 3
ORDER BY city, rnk;
-- Ergebnis: Top-1 pro Stadt 2025: Dnipro – Little Maki (426.252 UAH), Kharkiv – Happy Maki (256.482), Kyiv – Big Patty (424.583), Lviv – Fresh Patty (277.945), Odesa – Lucky Pizzeria (262.171). Keine Gleichstände.
-- Das stärkste Restaurant in Dnipro erzielt fast so viel GMV wie das stärkste in Kyiv, obwohl Kyiv insgesamt viel mehr Umsatz bringt. Über das gesamte Netzwerk ist der Umsatz jedoch nur gering konzentriert (siehe Pareto-Analyse 2.18.2).


-- 2.17 LAG: Veränderung des monatlichen GMV
-- Frage: Wie verändert sich der GMV gegenüber dem Vormonat und dem gleichen Monat des Vorjahres? (Schlüsselfrage 1)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
monthly AS (
  SELECT
    DATE_TRUNC(order_date, MONTH)                 AS order_month,
    SUM(IF(status = 'delivered', total_uah, 0))   AS gmv_uah
  FROM orders_clean
  GROUP BY order_month
)
SELECT
  order_month,
  ROUND(gmv_uah, 0) AS gmv_uah,
  ROUND(SAFE_DIVIDE(gmv_uah - LAG(gmv_uah, 1)  OVER (ORDER BY order_month),
                    LAG(gmv_uah, 1)  OVER (ORDER BY order_month)) * 100, 1) AS mom_change_pct,
  ROUND(SAFE_DIVIDE(gmv_uah - LAG(gmv_uah, 12) OVER (ORDER BY order_month),
                    LAG(gmv_uah, 12) OVER (ORDER BY order_month)) * 100, 1) AS yoy_change_pct
FROM monthly
ORDER BY order_month;
-- Ergebnis: Der GMV wächst in beiden Jahren in denselben Monaten besonders stark gegenüber dem Vormonat: August (+17,8 % / +16,2 %), Oktober (+22,4 % / +18,7 %) und Dezember (+15,2 % / +15,0 %); Rückgänge im Juni/Juli (2024: −5,2 % / −4,9 %, 2025: −7,5 % / −4,3 %), größter Rückgang im April 2025 (−11,2 %).
-- Gegenüber dem gleichen Vorjahresmonat verlangsamt sich das Wachstum 2025 von +124,1 % (Januar) auf +42,5 % (Dezember); ab Mai liegt es relativ stabil bei +43–58 %. Die hohen Werte zu Jahresbeginn entstehen durch die niedrige Basis 2024.
-- KPI Dezember 2025: GMV 2.339.360 UAH, +15,0 % zum Vormonat, +42,5 % zum Vorjahresmonat.



-- 2.18.1 Kumulierter GMV seit Jahresbeginn
-- Frage: Wie entwickelt sich der GMV im Laufe des Jahres kumuliert (Year-to-Date)? (Schlüsselfrage 1)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
monthly AS (
  SELECT
    DATE_TRUNC(order_date, MONTH)                 AS order_month,
    SUM(IF(status = 'delivered', total_uah, 0))   AS gmv_uah
  FROM orders_clean
  GROUP BY order_month
)
SELECT
  order_month,
  ROUND(gmv_uah, 0) AS gmv_uah,
  ROUND(SUM(gmv_uah) OVER (
          PARTITION BY EXTRACT(YEAR FROM order_month)
          ORDER BY order_month
          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 0) AS ytd_gmv_uah
FROM monthly
ORDER BY order_month;
-- Ergebnis: Kumulierter GMV (YTD) endet 2024 bei 12.113.085 UAH und 2025 bei 19.480.462 UAH (stimmt mit Abfrage 2.5 überein).
-- Bis Ende Juni sind 40,9 % (2024) bzw. 45,8 % (2025) des Jahres-GMV erreicht; das vierte Quartal liefert 36 % (2024) bzw. 32 % (2025).
-- Schon im September 2025 übersteigt der kumulierte GMV (13,24 Mio. UAH) den gesamten GMV von 2024 (12,11 Mio. UAH).

-- 2.18.2 Pareto-Prinzip: Wie viele Restaurants erzeugen 80 % des GMV?
-- Frage: Wie stark ist der Umsatz auf wenige Restaurants konzentriert? (Schlüsselfrage 2)
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
restaurant_gmv AS (
  SELECT
    o.restaurant_id,
    r.restaurant_name,
    SUM(o.total_uah) AS gmv_uah
  FROM orders_clean o
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = o.restaurant_id
  WHERE o.status = 'delivered'
  GROUP BY o.restaurant_id, r.restaurant_name
),
cum AS (
  SELECT
    *,
    ROW_NUMBER() OVER (ORDER BY gmv_uah DESC)                                   AS restaurant_rank,
    SUM(gmv_uah) OVER (ORDER BY gmv_uah DESC
                       ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)         AS cum_gmv,
    SUM(gmv_uah) OVER ()                                                         AS total_gmv
  FROM restaurant_gmv
)
SELECT
  COUNT(*)                                          AS restaurants_for_80pct,
  (SELECT COUNT(*) FROM cum)                        AS restaurants_total,
  ROUND(COUNT(*) / (SELECT COUNT(*) FROM cum), 3)   AS share_of_restaurants
FROM cum
WHERE cum_gmv - gmv_uah < 0.8 * total_gmv;
-- Ergebnis: 103 von 186 Restaurants (55,4 %) erzeugen 80 % des GMV — das klassische 80/20-Prinzip gilt hier nicht, der Umsatz ist breit verteilt.
-- Geringe Abhängigkeit von wenigen Partnern; die übrigen 83 Restaurants (44,6 %) tragen nur 20 % zum GMV bei.


-- 2.19 LEAD: Abstand zwischen zwei Bestellungen eines Kunden
-- Frage: Wie viele Tage liegen im Schnitt zwischen zwei Bestellungen — je Akquisitionskanal und je Loyalitätsstatus?
WITH dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
  FROM `dta_yizha_poruch.orders`
),
orders_clean AS (
  SELECT d.* EXCEPT (rn),
         r.city,
         DATE(d.order_datetime)        AS order_date,
         LOWER(TRIM(d.payment_method)) AS payment_clean,
         ABS(d.discount_uah)           AS discount_clean,
         CASE WHEN d.status = 'delivered'
              THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
         END                           AS platform_revenue,
         CASE WHEN d.status = 'delivered'
              THEN IF(d.delivery_time_min > d.promised_time_min, 1, 0)
         END                           AS is_late
  FROM dedup d
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = d.restaurant_id
  WHERE d.rn = 1
    AND d.distance_km > 0 AND d.distance_km <= 50
    AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
),
customers_dedup AS (
  SELECT *, ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
  FROM `dta_yizha_poruch.customers`
),
customers_clean AS (
  SELECT
    customer_id, signup_date,
    CASE
      WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
      WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
      WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
      WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
      WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
      ELSE TRIM(city)
    END                                   AS city,
    IF(age BETWEEN 16 AND 90, age, NULL)  AS age,
    COALESCE(gender, 'unknown')           AS gender,
    acquisition_channel, device_os, loyalty_member
  FROM customers_dedup
  WHERE rn = 1
),
next_orders AS (
  SELECT
    customer_id,
    order_date,
    LEAD(order_date) OVER (PARTITION BY customer_id ORDER BY order_datetime, order_id) AS next_order_date
  FROM orders_clean
  WHERE status = 'delivered'
),
gaps AS (
  SELECT
    customer_id,
    DATE_DIFF(next_order_date, order_date, DAY) AS days_to_next
  FROM next_orders
  WHERE next_order_date IS NOT NULL
)
SELECT
  'acquisition_channel'                  AS dimension,
  c.acquisition_channel                  AS value,
  COUNT(*)                               AS intervals,
  ROUND(AVG(g.days_to_next), 1)          AS avg_days_between_orders
FROM gaps g
JOIN customers_clean c ON c.customer_id = g.customer_id
GROUP BY c.acquisition_channel
UNION ALL
SELECT
  'loyalty_member'                       AS dimension,
  CAST(c.loyalty_member AS STRING)       AS value,
  COUNT(*)                               AS intervals,
  ROUND(AVG(g.days_to_next), 1)          AS avg_days_between_orders
FROM gaps g
JOIN customers_clean c ON c.customer_id = g.customer_id
GROUP BY c.loyalty_member
ORDER BY dimension, avg_days_between_orders;
-- Ergebnis: Durchschnittlicher Abstand zwischen zwei Bestellungen: Referral 16,9 Tage, Organic 20,1, Google Ads 20,6, Instagram 23,8, TikTok 27,8 Tage.
-- Loyalty-Mitglieder bestellen alle 17,6 Tage, Nicht-Mitglieder alle 21,5 Tage (−18 %).
-- Einschränkung: Es werden nur Kunden mit mindestens zwei Bestellungen berücksichtigt; der Vergleich zeigt einen Zusammenhang, keinen Nachweis von Ursache und Wirkung. 





