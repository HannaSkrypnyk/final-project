-- KF1. Wie haben sich Bestellungen, Umsatz und Durchschnittsbon 2024–2025 entwickelt? Gibt es Saisonalität?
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
    COUNT(*)                                      AS orders_total,
    COUNTIF(status = 'delivered')                 AS orders_delivered,
    SUM(IF(status = 'delivered', total_uah, 0))   AS gmv_uah
  FROM orders_clean
  GROUP BY order_month
)
SELECT
  order_month,
  orders_total,
  orders_delivered,
  ROUND(gmv_uah, 0)                                              AS gmv_uah,
  ROUND(SAFE_DIVIDE(gmv_uah, orders_delivered), 2)               AS aov_uah,
  ROUND(SAFE_DIVIDE(gmv_uah - LAG(gmv_uah, 1)  OVER (ORDER BY order_month),
                    LAG(gmv_uah, 1)  OVER (ORDER BY order_month)) * 100, 1) AS gmv_mom_pct,
  ROUND(SAFE_DIVIDE(gmv_uah - LAG(gmv_uah, 12) OVER (ORDER BY order_month),
                    LAG(gmv_uah, 12) OVER (ORDER BY order_month)) * 100, 1) AS gmv_yoy_pct
FROM monthly
ORDER BY order_month;
-- Antwort: Der GMV stieg von 12,11 Mio. UAH (2024) auf 19,48 Mio. UAH (2025), +60,8 %, bei stabilem Durchschnittsbon (ca. 600 UAH); saisonale Spitzen im Oktober–Dezember (Dezember 2025: 4.067 Bestellungen), Tiefs im Juni/Juli.


-- KF2. Welche Städte, Küchen und Restaurants bringen dem Service das meiste Geld?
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
base AS (
  SELECT
    o.city,
    r.cuisine,
    r.restaurant_id,
    r.restaurant_name,
    o.total_uah,
    o.platform_revenue
  FROM orders_clean o
  JOIN `dta_yizha_poruch.restaurants` r ON r.restaurant_id = o.restaurant_id
  WHERE o.status = 'delivered'
),
by_city AS (
  SELECT 'city' AS dimension, city AS name,
         COUNT(DISTINCT restaurant_id) AS restaurants_cnt,
         SUM(total_uah) AS gmv_uah, SUM(platform_revenue) AS platform_revenue_uah
  FROM base
  GROUP BY city
),
by_cuisine AS (
  SELECT 'cuisine' AS dimension, cuisine AS name,
         COUNT(DISTINCT restaurant_id) AS restaurants_cnt,
         SUM(total_uah) AS gmv_uah, SUM(platform_revenue) AS platform_revenue_uah
  FROM base
  GROUP BY cuisine
),
rest_agg AS (
  SELECT restaurant_id,
         CONCAT(restaurant_name, ' (', city, ')') AS name,
         SUM(total_uah) AS gmv_uah, SUM(platform_revenue) AS platform_revenue_uah
  FROM base
  GROUP BY restaurant_id, restaurant_name, city
),
by_restaurant AS (
  SELECT 'restaurant' AS dimension, name, 1 AS restaurants_cnt, gmv_uah, platform_revenue_uah
  FROM (
    SELECT *, ROW_NUMBER() OVER (ORDER BY platform_revenue_uah DESC) AS rnk
    FROM rest_agg
  )
  WHERE rnk <= 10
),
combined AS (
  SELECT * FROM by_city
  UNION ALL SELECT * FROM by_cuisine
  UNION ALL SELECT * FROM by_restaurant
)
SELECT
  dimension,
  name,
  restaurants_cnt,
  ROUND(gmv_uah, 0)                                                              AS gmv_uah,
  ROUND(platform_revenue_uah, 0)                                                 AS platform_revenue_uah,
  ROUND(100 * platform_revenue_uah / (SELECT SUM(platform_revenue) FROM base), 1) AS platform_revenue_share_pct,
  ROUND(100 * restaurants_cnt / (SELECT COUNT(DISTINCT restaurant_id) FROM base), 1) AS restaurants_share_pct
FROM combined
ORDER BY dimension, platform_revenue_uah DESC;
-- Antwort: Kyiv liefert 40,9 % der Plattform-Einnahmen (bei 37,6 % der Restaurants), Pizza und Sushi je 22,5 % (zusammen 45 %); 
-- das stärkste Restaurant ist Big Patty (Kyiv) mit 162.863 UAH (2,4 %), die Top-10 zusammen nur 17,4 % — der Umsatz ist breit verteilt.


-- KF3. Was beeinflusst die Lieferzeit und den Anteil verspäteter Bestellungen: Entfernung, Wetter, Uhrzeit, Fahrzeug, Erfahrung?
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
base AS (
  SELECT
    o.delivery_time_min,
    o.is_late,
    COALESCE(w.condition, 'no data')               AS weather,
    COALESCE(c.vehicle_type, 'unknown')            AS vehicle_type,
    EXTRACT(HOUR FROM o.order_datetime)            AS order_hour,
    o.distance_km,
    DATE_DIFF(o.order_date, c.hire_date, DAY)      AS courier_days
  FROM orders_clean o
  LEFT JOIN `dta_yizha_poruch.weather_daily` w ON w.city = o.city AND w.date = o.order_date
  LEFT JOIN `dta_yizha_poruch.couriers` c      ON c.courier_id = o.courier_id
  WHERE o.status = 'delivered'
),
factors AS (
  SELECT 'weather' AS factor, weather AS grp, delivery_time_min, is_late FROM base
  UNION ALL
  SELECT 'vehicle_type', vehicle_type, delivery_time_min, is_late FROM base
  UNION ALL
  SELECT 'order_hour',
         IF(order_hour IN (12, 13, 18, 19, 20), '2) peak (12-13, 18-20)', '1) off-peak'),
         delivery_time_min, is_late FROM base
  UNION ALL
  SELECT 'distance',
         CASE WHEN distance_km < 2 THEN '1) 0-2 km'
              WHEN distance_km < 4 THEN '2) 2-4 km'
              WHEN distance_km < 6 THEN '3) 4-6 km'
              ELSE '4) 6+ km' END,
         delivery_time_min, is_late FROM base
  UNION ALL
  SELECT 'courier_experience',
         CASE WHEN courier_days < 60   THEN '1) under 60 days'
              WHEN courier_days <= 180 THEN '2) 60-180 days'
              ELSE '3) over 180 days' END,
         delivery_time_min, is_late FROM base
)
SELECT
  factor,
  grp,
  COUNT(*)                          AS orders_delivered,
  ROUND(AVG(delivery_time_min), 1)  AS avg_delivery_min,
  ROUND(AVG(is_late), 3)            AS late_share
FROM factors
GROUP BY factor, grp
ORDER BY factor, grp;
-- Antwort: Die Entfernung bestimmt vor allem die Lieferdauer (31,0 Min. bei 0–2 km vs. 53,8 Min. bei 6+ km), 
-- Verspätungen entstehen dagegen vor allem bei Schnee (48,2 % vs. 25,0 % bei klarem Wetter), 
-- mit dem Fahrrad (41,4 % vs. 18,8 % beim Scooter), bei neuen Kurieren (45,7 % vs. 25,3 %) und in den Stoßzeiten (38,7 % vs. 19,6 %); 
-- Fahrrad bei Schnee: 71,8 % verspätet.


-- KF4. Wie hängen Verspätungen und Wetter mit Kundenbewertungen und Stornierungen zusammen?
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
rating_by_delay AS (
  SELECT
    'avg_rating_by_delay' AS topic,
    CASE
      WHEN delivery_time_min - promised_time_min <= 0  THEN '1) on time'
      WHEN delivery_time_min - promised_time_min <= 10 THEN '2) up to 10 min late'
      WHEN delivery_time_min - promised_time_min <= 20 THEN '3) 10-20 min late'
      ELSE                                                  '4) over 20 min late'
    END                                AS grp,
    COUNT(customer_rating)             AS n_orders,
    ROUND(AVG(customer_rating), 2)     AS value
  FROM orders_clean
  WHERE status = 'delivered'
  GROUP BY grp
),
cancel_by_weather AS (
  SELECT
    'cancel_rate_pct_by_weather'       AS topic,
    w.condition                        AS grp,
    COUNT(*)                           AS n_orders,
    ROUND(100 * COUNTIF(o.status = 'cancelled') / COUNT(*), 2) AS value
  FROM orders_clean o
  JOIN `dta_yizha_poruch.weather_daily` w ON w.city = o.city AND w.date = o.order_date
  GROUP BY w.condition
),
cancel_reasons AS (
  SELECT
    'cancel_reason_share_pct'          AS topic,
    cancel_reason                      AS grp,
    COUNT(*)                           AS n_orders,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS value
  FROM orders_clean
  WHERE status = 'cancelled'
  GROUP BY cancel_reason
)
SELECT * FROM rating_by_delay
UNION ALL SELECT * FROM cancel_by_weather
UNION ALL SELECT * FROM cancel_reasons
ORDER BY topic, grp;
-- Antwort: Verspätete Bestellungen werden im Schnitt mit 3,35 statt 4,51 bewertet (−1,16 Punkte), über 20 Min. Verspätung sinkt die Bewertung auf 2,56; bei Schnee werden 6,5 % der Bestellungen storniert (klar: 3,96 %), und 44,4 % der Stornierungen gehen auf long_wait und courier_not_found zurück.


-- KF5. Welche Akquisitionskanäle bringen die wertvollsten Kunden, und wie viel kostet ein Kunde?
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
-- Antwort: 
-- TikTok ist der am wenigsten effiziente Kanal: Ein Kunde bringt 348 UAH Plattform-Einnahmen, kostet aber 414 UAH (−66 UAH pro Kunde); 
-- Referral ist am besten (1.590 UAH Einnahmen bei nur 100 UAH CAC, Verhältnis 15,9).


-- KF6. Funktionieren Promo-Codes: Erhöhen sie den Warenkorb und die Wiederholungskäufe?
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
  SELECT customer_id, COUNT(*) AS orders_cnt
  FROM orders_clean
  WHERE status = 'delivered'
  GROUP BY customer_id
),
promo_stats AS (
  SELECT
    COALESCE(promo_code, 'no_promo')  AS promo,
    COUNT(*)                          AS orders_delivered,
    AVG(subtotal_uah)                 AS avg_subtotal,
    SUM(discount_clean)               AS total_discount,
    AVG(platform_revenue)             AS rev_per_order
  FROM orders_clean
  WHERE status = 'delivered'
  GROUP BY promo
),
welcome_repeat AS (
  SELECT
    'WELCOME20' AS promo,
    ROUND(100 * COUNTIF(co.orders_cnt >= 2) / COUNT(*), 1) AS repeat_share_pct
  FROM (
    SELECT DISTINCT customer_id
    FROM orders_clean
    WHERE status = 'delivered' AND promo_code = 'WELCOME20'
  ) w
  JOIN customer_orders co ON co.customer_id = w.customer_id
)
SELECT
  p.promo,
  p.orders_delivered,
  ROUND(p.avg_subtotal, 2)                                                        AS avg_subtotal_uah,
  ROUND(100 * (p.avg_subtotal / (SELECT avg_subtotal FROM promo_stats WHERE promo = 'no_promo') - 1), 1)
                                                                                  AS subtotal_vs_no_promo_pct,
  ROUND(p.total_discount, 0)                                                      AS total_discount_uah,
  ROUND(p.rev_per_order, 1)                                                       AS platform_revenue_per_order_uah,
  r.repeat_share_pct
FROM promo_stats p
LEFT JOIN welcome_repeat r ON r.promo = p.promo
ORDER BY p.orders_delivered DESC;
-- Antwort: Promo-Codes erhöhen den Warenkorb nur geringfügig (+1,2 % bis +6,4 % gegenüber 586 UAH ohne Code) und senken die Plattform-Einnahmen pro Bestellung deutlich (z. B. WELCOME20: 41 statt 140 UAH); 71,3 % der WELCOME20-Kunden bestellen erneut — ohne Vergleichsgruppe ist ein Effekt auf Wiederholungskäufe nicht belegt.


-- KF7. Soll der neue Checkout für alle Nutzer eingeführt werden (A/B-Test)?
SELECT
  COALESCE(device_os, 'all')                                      AS platform,
  test_group,
  COUNT(*)                                                        AS sessions,
  SUM(converted)                                                  AS conversions,
  ROUND(AVG(converted), 4)                                        AS conversion_rate,
  ROUND(AVG(IF(converted = 1, order_value_uah, NULL)), 2)         AS avg_order_value_uah,
  APPROX_QUANTILES(checkout_time_sec, 100)[OFFSET(50)]            AS median_checkout_sec
FROM `dta_yizha_poruch.ab_test_sessions`
GROUP BY GROUPING SETS ((test_group), (device_os, test_group))
ORDER BY platform, test_group;
-- Antwort: 
-- Der neue Checkout erhöht die Conversion von 11,20 % auf 12,42 % (+1,22 Prozentpunkte, +10,9 % relativ) und senkt die Checkout-Zeit von 83 auf 70 s; 
-- der Effekt ist auf iOS am stärksten (+2,01 Prozentpunkte) und auf Android am schwächsten (+0,47), 
-- der Warenkorb ist leicht niedriger (−1,3 %). 
-- Die statistische Signifikanz wird in Python geprüft(p=0,0008, gilt nur für iOS).



