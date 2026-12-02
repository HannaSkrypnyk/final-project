# Datenwörterbuch

Datensatz des fiktiven Lieferdienstes «YizhaPoruch» (fünf Städte in der Ukraine, Zeitraum 01.01.2024 – 31.12.2025). Alle Geldbeträge sind in ukrainischen Hrywnja (UAH). Die Beziehungen zwischen den Tabellen zeigt das ER-Diagramm [`er_diagram.png`](er_diagram.png).

Die Rohdaten sind bewusst „roh“: Sie enthalten Duplikate, Lücken, Schreibfehler und unmögliche Werte. Wie sie bereinigt wurden, steht im [README](../README.md) (Abschnitt „Daten“) und in [`sql/02_quality_checks.sql`](../sql/02_quality_checks.sql).

## Übersicht der Tabellen

| Tabelle | Zeilen (roh) | Inhalt | Schlüssel |
|---|---|---|---|
| `orders` | 55.078 | Bestellungen (eine Zeile = eine Bestellung) | PK `order_id`; FK `customer_id`, `restaurant_id`, `courier_id` |
| `customers` | 7.025 | Kunden | PK `customer_id`; Stadt als Text `city` |
| `restaurants` | 186 | Partnerrestaurants | PK `restaurant_id`; FK `city` |
| `couriers` | 375 | Kurier:innen | PK `courier_id`; FK `city` |
| `cities` | 5 | Städte mit Koordinaten | PK `city` |
| `weather_daily` | 3.798 | Wetter pro Tag und Stadt (bis 31.01.2026) | PK (`city`, `date`) |
| `marketing_spend` | 480 | Marketingausgaben: Monat × Stadt × Kanal | (`month`, `city`, `channel`) |
| `ab_test_sessions` | 32.000 | Sitzungen des A/B-Tests des neuen Checkouts, 15.10. – 30.11.2025 | PK `session_id`; FK `customer_id` |
| `new_orders` | 300 | Neue Bestellungen vom Januar 2026 ohne tatsächliche Lieferzeit (für die Prognose, Block 5) | PK `order_id` |

Hinweis zu den Verknüpfungen: `orders` hat keine Spalte mit der Stadt. Die Stadt einer Bestellung ist die Stadt des Restaurants und wird über `restaurant_id` per JOIN geholt. Das Wetter wird über zwei Felder verbunden: Stadt des Restaurants und Datum der Bestellung.

## `orders`

| Spalte | Beschreibung |
|---|---|
| `order_id` | Primärschlüssel der Bestellung |
| `customer_id` | Kunde (FK auf `customers`) |
| `restaurant_id` | Restaurant (FK auf `restaurants`) |
| `courier_id` | Kurier:in (FK auf `couriers`); bei stornierten Bestellungen leer |
| `order_datetime` | Datum und Uhrzeit der Bestellung |
| `platform` | Plattform der Bestellung: `ios`, `android` oder `web` |
| `payment_method` | Zahlungsart (Rohdaten: 16 Schreibweisen, nach Bereinigung 4 Werte) |
| `items_count` | Anzahl der Positionen |
| `subtotal_uah` | Warenwert (Essen) |
| `discount_uah` | Rabatt durch Promo-Code |
| `delivery_fee_uah` | Liefergebühr |
| `total_uah` | Gesamtbetrag, den der Kunde zahlt: `subtotal_uah − discount_uah + delivery_fee_uah` |
| `tip_uah` | Trinkgeld für den Kurier |
| `promo_code` | `WELCOME20` (erste Bestellung, −20 %), `FRIDAY15` (Freitag, −15 %), `FREEDEL` (kostenlose Lieferung), `SUMMER10` (Sommer 2025, −10 %); leer = ohne Code |
| `distance_km` | Entfernung vom Restaurant zum Kunden |
| `status` | `delivered` oder `cancelled` |
| `cancel_reason` | Stornierungsgrund (nur bei `cancelled`) |
| `prep_time_min` | Tatsächliche Zubereitungszeit des Restaurants in Minuten (erst nach der Zubereitung bekannt) |
| `promised_time_min` | Lieferzeit, die die App dem Kunden zugesagt hat (hängt nur von der Distanz ab) |
| `delivery_time_min` | Tatsächliche Zeit von der Bestellung bis zur Lieferung; ist sie größer als `promised_time_min`, ist die Bestellung verspätet |
| `customer_rating` | Bewertung des Kunden von 1 bis 5; nicht jeder Kunde bewertet, viele leere Werte sind normal |

## `customers`

| Spalte | Beschreibung |
|---|---|
| `customer_id` | Primärschlüssel |
| `signup_date` | Registrierungsdatum (ab Juni 2023) |
| `city` | Stadt des Kunden (Rohdaten: 18 Schreibweisen, nach Bereinigung 5 Städte) |
| `age` | Alter |
| `gender` | Geschlecht: `F` oder `M` (leere Werte werden zu `unknown`) |
| `acquisition_channel` | Akquisekanal: `organic`, `google_ads`, `instagram`, `tiktok`, `referral` |
| `device_os` | Hauptgerät des Kunden |
| `loyalty_member` | 1, wenn der Kunde im Loyalty-Programm ist (kostenlose Lieferung) |

## `restaurants`

| Spalte | Beschreibung |
|---|---|
| `restaurant_id` | Primärschlüssel |
| `restaurant_name` | Name des Restaurants |
| `city` | Stadt (FK auf `cities`) |
| `cuisine` | Küche |
| `price_level` | Preisniveau von 1 bis 3 |
| `avg_prep_time_min` | Angegebene durchschnittliche Zubereitungszeit in Minuten |
| `commission_rate` | Anteil an `subtotal_uah`, den das Restaurant an den Dienst zahlt |
| `partner_since` | Beginn der Partnerschaft |

## `couriers`

| Spalte | Beschreibung |
|---|---|
| `courier_id` | Primärschlüssel |
| `city` | Stadt (FK auf `cities`) |
| `vehicle_type` | Fahrzeug: `bike`, `scooter` oder `car` |
| `employment_type` | Anstellung: `full-time` oder `part-time` |
| `hire_date` | Einstellungsdatum |
| `courier_age` | Alter der Kurier:in |

## `cities`

| Spalte | Beschreibung |
|---|---|
| `city` | Primärschlüssel (Name der Stadt) |
| `region` | Region |
| `latitude`, `longitude` | Koordinaten (für die Karte in Tableau) |
| `population_k` | Einwohner in Tausend |
| `launch_date` | Startdatum des Dienstes in der Stadt |

## `weather_daily`

| Spalte | Beschreibung |
|---|---|
| `city`, `date` | zusammengesetzter Primärschlüssel |
| `condition` | Wetterlage: `clear`, `cloudy`, `rain`, `snow` |
| `temp_c` | Durchschnittstemperatur in °C |
| `precipitation_mm` | Niederschlag in Millimetern |

## `marketing_spend`

| Spalte | Beschreibung |
|---|---|
| `month` | erster Tag des Monats |
| `city` | Stadt |
| `channel` | Kanal (wie `acquisition_channel`) |
| `spend_uah` | Ausgaben in UAH (bei `referral`: Boni für Einladungen); für `organic` gibt es keine Ausgaben |

## `ab_test_sessions`

Jede Zeile ist eine Sitzung, in der der Kunde bis zum Bezahlvorgang gekommen ist.

| Spalte | Beschreibung |
|---|---|
| `session_id` | Primärschlüssel |
| `customer_id` | Kunde (FK auf `customers`) |
| `session_datetime` | Datum und Uhrzeit der Sitzung |
| `device_os` | Plattform der Sitzung (iOS, Android, Web); Grundlage der Auswertung nach Plattform |
| `city` | Stadt der Sitzung |
| `test_group` | `control` (alter Checkout) oder `treatment` (neuer „Ein-Klick“-Checkout) |
| `checkout_time_sec` | Sekunden, die der Kunde auf dem Bezahlbildschirm verbracht hat |
| `converted` | 1, wenn die Sitzung mit einer Bestellung endete |
| `order_value_uah` | Bestellwert (nur bei `converted = 1`) |

## `new_orders`

Gleiche Struktur wie `orders`, aber ohne die erst nach der Lieferung bekannten Angaben (insbesondere ohne tatsächliche Lieferzeit). 300 Bestellungen vom Januar 2026, für die in Block 5 die Lieferzeit vorhergesagt wird (Ergebnis: [`notebooks/predictions.csv`](../notebooks/predictions.csv)).

## Kennzahlen

Alle Umsatzkennzahlen gelten nur für `status = 'delivered'`.

| Kennzahl | Formel |
|---|---|
| GMV (Umsatzvolumen) | Summe von `total_uah` |
| Durchschnittsbon (AOV) | GMV / Anzahl gelieferter Bestellungen |
| Plattform-Einnahmen | `subtotal_uah × commission_rate + delivery_fee_uah − discount_uah` |
| Stornoquote | stornierte / alle Bestellungen |
| Verspätungsquote | gelieferte Bestellungen mit `delivery_time_min > promised_time_min` / gelieferte Bestellungen |
| CAC (Kosten pro gewonnenem Kunden) | Ausgaben des Kanals / Anzahl neuer Kunden dieses Kanals |
| Conversion im A/B-Test | Sitzungen mit `converted = 1` / alle Sitzungen der Gruppe |

## Abgeleitete Spalten (in der bereinigten Tabelle)

| Spalte | Beschreibung |
|---|---|
| `city` | Stadt des Restaurants (über JOIN) |
| `order_date` | Datum der Bestellung (aus `order_datetime`) |
| `is_late` | 1, wenn `delivery_time_min > promised_time_min`, sonst 0; bei stornierten Bestellungen leer |
| `platform_revenue` | Plattform-Einnahmen (Formel oben), nur für gelieferte Bestellungen |
