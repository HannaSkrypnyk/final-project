# YizhaPoruch: Analyse eines Lieferdienstes

Abschlussprojekt der Weiterbildung zur Datenanalystin bei der DT Akademie.

## Aufgabe

Gegeben sind die Daten des fiktiven Lieferdienstes «YizhaPoruch» (fünf Städte in der Ukraine, 01.01.2024 – 31.12.2025). Das Projekt beantwortet acht Fragen der Geschäftsführung: Wachstum und Geld (CEO), Lieferzeit und Kurier:innen (Betrieb), Kanäle und Promo-Codes (Marketing) sowie den neuen Checkout (Produktteam).

**Kurz gesagt:** Der GMV wuchs 2025 um 60,8 % bei stabilem Durchschnittsbon (ca. 600 UAH) und 40,6 % mehr aktiven Kunden, aber 28,9 % der gelieferten Bestellungen kommen später als zugesagt. Der neue Checkout steigert die Conversion signifikant, und ein XGBoost-Modell halbiert den Fehler der Lieferzeit-Prognose gegenüber der heutigen Zusage.

## Daten

Neun Tabellen mit 55.078 Bestellungen, 7.025 Kunden, 186 Restaurants, 375 Kurier:innen, 5 Städten, Wetter pro Tag und Stadt, Marketingausgaben, 32.000 Sitzungen des A/B-Tests und 300 neuen Bestellungen für die Prognose. Beschreibung aller Spalten: [`docs/data\_dictionary.md`](docs/data_dictionary.md), Beziehungen zwischen den Tabellen: [`docs/er\_diagram.png`](docs/er_diagram.png). Die Rohdaten enthalten Fehler, die vor der Analyse bereinigt wurden (Zeilenzahlen aus der Rohtabelle, inklusive Duplikate):

|Problem|Zeilen|Entscheidung|
|-|-|-|
|Doppelte `order\_id` in orders (vollständige Kopien)|140|entfernen|
|Doppelte `customer\_id` in customers (vollständige Kopien)|25|entfernen|
|`payment\_method`: 16 Schreibweisen statt 4|600|`LOWER(TRIM())`|
|`customers.city`: 18 Schreibweisen statt 5|212|`LOWER(TRIM())` und Zuordnung (Kiev → Kyiv, Odessa → Odesa, Kharkov → Kharkiv, Lvov → Lviv, Dnepr → Dnipro)|
|`discount\_uah` < 0 (Vorzeichenfehler, `total\_uah` stimmt nach `ABS`)|6|`ABS(discount\_uah)`|
|`distance\_km` = 0|12|Bestellung entfernen|
|`distance\_km` > 50 (max. 392,24)|8|Bestellung entfernen|
|`delivery\_time\_min` < 0|4|Bestellung entfernen|
|`delivery\_time\_min` > 300 (max. 890)|15|Bestellung entfernen|
|`age` unmöglich (< 16 oder > 90)|6|auf leer setzen, Kunde bleibt|
|`age` fehlt|382|leer belassen|
|`gender` fehlt|563|durch `unknown` ersetzen|
|Wetter fehlt (12 Kombinationen Stadt/Datum)|163 Bestellungen|Bestellungen behalten (LEFT JOIN)|
|`vehicle\_type` fehlt (4 Kurier:innen)|548 gelieferte Bestellungen|durch `unknown` ersetzen, Bestellungen behalten|
|Normal leer: `courier\_id` (nur storniert) 344, `prep\_time\_min` und `delivery\_time\_min` (nur storniert) je 2.249, `cancel\_reason` (leer bei gelieferten) 52.829, `promo\_code` (ohne Code) 44.091, `customer\_rating` (nicht jeder bewertet) 31.447|je Spalte genannt|beibehalten|

Ergebnis: 54.899 Bestellungen und 7.000 Kunden. Die Bereinigung in Python (`clean\_orders`, `clean\_customers`) liefert dieselben Zahlen wie SQL.

Die Google-Tabelle (Block 1) ersetzt unmögliche Werte durch leere Zellen und behält die Bestellungen (54.938 Zeilen nach Entfernen der Duplikate, 52.694 gelieferte Bestellungen); IQR-Ausreißer sind nur markiert, nicht gelöscht. SQL, Python und Tableau entfernen die 39 betroffenen Bestellungen (54.899 Zeilen, 52.655 gelieferte). Einzelne Zahlen weichen deshalb minimal ab; maßgeblich sind SQL, Python und Tableau.

Alle Kennzahlen (GMV, Durchschnittsbon, Plattform-Einnahmen, Lieferzeit, Verspätungen, Bewertungen) beziehen sich auf gelieferte Bestellungen; Stornoquote und Bestellzahl auf alle Bestellungen. Plattform-Einnahmen = Warenkorb × Provision + Liefergebühr − Rabatt. Das Änderungsprotokoll der Bereinigung steht im Blatt `changes\_db` der Google-Tabelle, die SQL-Prüfungen in [`sql/02\_quality\_checks.sql`](sql/02_quality_checks.sql).

## Schlüsselfragen und Antworten

Signifikanzniveau bei allen Tests: α = 0,05 (bei drei Plattform-Tests Bonferroni: α = 0,0167). Zu jeder Antwort stehen die SQL-Abfrage in [`sql/03\_key\_questions.sql`](sql/03_key_questions.sql) (KF = Schlüsselfrage) und, wo vorhanden, der Test im Notebook [`notebooks/01\_eda\_tests.ipynb`](notebooks/01_eda_tests.ipynb).

1. **Wie entwickelten sich Bestellungen, Umsatz und Durchschnittsbon, gibt es Saisonalität?** Der GMV stieg 2025 um 60,8 % auf 19,48 Mio. UAH, die Bestellungen um 60,2 % (33.803), der Durchschnittsbon blieb mit ca. 600 UAH stabil (−0,1 %). Spitzen im Oktober bis Dezember (Dezember 2025: 4.067 Bestellungen, GMV 2,34 Mio. UAH), Tiefs im Juni und Juli; das Wachstum des GMV zum Vorjahresmonat verlangsamt sich von +124 % im Januar 2025 auf +42,5 % im Dezember 2025 (niedrige Basis 2024). → KF1
2. **Welche Städte, Küchen und Restaurants bringen das meiste Geld?** Kyiv liefert 40,9 % der Plattform-Einnahmen (bei 37,6 % der Restaurants), danach Lviv 17,4 %, Odesa 15,7 %, Kharkiv 13,3 % und Dnipro 12,7 %. Pizza und Sushi bringen je 22,5 % der Einnahmen. Der Umsatz ist breit verteilt: Die Top-10-Restaurants machen zusammen nur 17,4 % aus, und 103 von 186 Restaurants (55,4 %) erzeugen 80 % des GMV. → KF2
3. **Was beeinflusst Lieferzeit und Verspätungen?** Vor allem die Distanz (31,0 Min. bei 0–2 km, 53,8 Min. bei 6+ km; Korrelation r = 0,58, ca. +3,8 Min. je km). Verspätet sind insgesamt 28,9 % der Lieferungen, häufiger bei Schnee (48,2 % vs. 25,0 % bei klarem Wetter), mit dem Fahrrad (41,4 % vs. 18,8 % beim Scooter), in den Stoßzeiten 12–13 und 18–20 Uhr (38,7 % vs. 19,6 %) und bei neuen Kurier:innen unter 60 Tagen (45,7 % vs. 25,3 % bei über 180 Tagen); Fahrrad bei Schnee: 48,7 Min. und 71,8 % verspätet. Das Wetter wirkt auf die Lieferzeit signifikant (ANOVA und Kruskal–Wallis, p < 0,001; Schnee 42,6, Regen 39,3, klar 36,6, bewölkt 36,5 Min.), der Effekt ist aber klein (η² = 0,025). Für die Kurier-Erfahrung wurde kein eigener Test gerechnet; im Modell (Frage 8) gehört sie nicht zu den wichtigsten Faktoren. → KF3
4. **Wie hängen Verspätung und Wetter mit Bewertungen und Stornierungen zusammen?** Pünktliche Bestellungen werden mit 4,51 bewertet, verspätete mit 3,35 (über 20 Min. Verspätung: 2,56); der Unterschied ist signifikant (Mann–Whitney, p < 0,001). Bei Schnee werden 6,5 % der Bestellungen storniert, bei klarem Wetter 3,96 % (χ² = 82,4, p < 0,001, aber schwacher Zusammenhang: Cramérs V = 0,04). 44,4 % der Stornierungen sind servicebedingt (long\_wait 29,1 %, courier\_not\_found 15,3 %). → KF4
5. **Welche Kanäle bringen die wertvollsten Kunden, was kostet ein Kunde?** Referral ist am besten: 1.590 UAH Plattform-Einnahmen pro Kunde bei einem CAC von 100 UAH (Verhältnis 15,9). TikTok ist am schwächsten: 348 UAH Einnahmen pro Kunde bei 414 UAH CAC (−66 UAH pro Kunde). Dazwischen Organic 1.178 UAH (ohne Ausgaben), Google Ads 958 UAH (CAC 403) und Instagram 666 UAH (CAC 366). Die Kanäle wurden nur beschreibend verglichen, ohne Signifikanztest. → KF5
6. **Wirken Promo-Codes?** Nur 20 % der gelieferten Bestellungen nutzen einen Code, die Rabatte kosten 659.397 UAH. Der Warenkorb ist mit Code nur 1,2 % (FREEDEL) bis 6,4 % (FRIDAY15) höher als ohne Code (586,27 UAH); freitags liegt FRIDAY15 um 33 UAH (+5,6 %) über den übrigen Freitagsbestellungen (623,7 vs. 590,5 UAH, Welch-Test, p < 0,001). Die Plattform-Einnahmen pro Bestellung sinken deutlich: 140 UAH ohne Code, nur 41 UAH bei WELCOME20. Loyalty-Mitglieder bestellen häufiger (Ø 9,3 vs. 7,0 Bestellungen je Kunde, Mann–Whitney, p < 0,001). Beides sind Zusammenhänge, keine Ursachen: Die Kunden haben selbst entschieden, einen Code zu nutzen oder Mitglied zu werden. Auch die 71,3 % wiederkehrenden WELCOME20-Kunden sind ohne Vergleichsgruppe kein Beleg für einen Effekt. → KF6
7. **Soll der neue Checkout für alle starten?** Ja, stufenweise: Die Conversion stieg von 11,20 % (Control, 15.802 Sitzungen) auf 12,42 % (Treatment, 16.198 Sitzungen), +1,22 Prozentpunkte (+10,9 % relativ; χ² = 11,31, p = 0,0008; 95 %-Konfidenzintervall +0,51 bis +1,93 Punkte). Die Checkout-Zeit sinkt im Median von 83 auf 70 Sekunden (Mann–Whitney, p < 0,001); der Bestellwert ändert sich nicht signifikant (576,77 → 569,33 UAH, Welch-Test, p = 0,396). Nach Plattform ist der Effekt nur bei iOS gesichert: iOS +2,02 Punkte (p = 0,0005), Web +1,27 (p = 0,18), Android +0,47 (p = 0,40). Empfehlung: iOS sofort, Android und Web gestaffelt; erwartet werden ca. 390 zusätzliche Bestellungen pro Monat (ca. 270 davon durch iOS allein) und ca. 222.000 UAH Bestellwert. Die Gruppen sind leicht ungleich groß (Test auf 50:50: p = 0,027), das sollte mit dem Produktteam geklärt werden. → KF7
8. **Lässt sich die Lieferzeit vorab genauer vorhersagen?** Ja: Das XGBoost-Modell sagt die Lieferzeit mit einem mittleren Fehler (MAE) von 4,2 Minuten voraus statt 8,5 Minuten bei der heutigen Zusage, also 51 % genauer (R² = 0,79; Test auf Bestellungen von Oktober bis Dezember 2025, Training bis 30.09.2025; lineare Modelle, Ridge und LASSO: MAE 4,5). Die wichtigsten Faktoren sind Distanz, Zubereitungszeit des Restaurants, Fahrzeugtyp und Stoßzeit; bei Schnee verlängert sich die Lieferzeit mit dem Fahrrad um ca. 10 Minuten, mit dem Auto um ca. 3. Für die 300 neuen Bestellungen vom Januar 2026 (Prognose in [`notebooks/predictions.csv`](notebooks/predictions.csv)) liegen laut Prognose 86 (29 %) später als zugesagt, am häufigsten Fahrrad bei Schnee (87 %, 30 Bestellungen). Das Modell macht die Zusage genauer, senkt den Anteil verspäteter Bestellungen aber nicht von selbst. Die Zubereitungszeit der Bestellung (`prep\_time\_min`) wurde bewusst nicht verwendet, da sie erst nach der Zubereitung bekannt ist. → [`notebooks/02\_model.ipynb`](notebooks/02_model.ipynb)

## Werkzeuge

* Google Sheets: Bereinigung, Änderungsprotokoll (`changes\_db`), Ausreißer nach IQR, Monats-Pivot, Hypothesen
* SQL (BigQuery): Datenqualität, Kennzahlen, Antworten auf die Fragen 1–7
* Tableau Public: vier Dashboards und eine Story
* Python (Google Colab): pandas, numpy, scipy, scikit-learn, xgboost, matplotlib, seaborn

## Python-Aufgabe

Zwei Notebooks, mit `random\_state = 42` und `Restart \& Run All` geprüft; Pakete in [`notebooks/requirements.txt`](notebooks/requirements.txt).

**EDA und Tests** ([`notebooks/01\_eda\_tests.ipynb`](notebooks/01_eda_tests.ipynb)): Die Bereinigung in Python entspricht SQL. Die Checkout-Zeit ist stark schief verteilt, deshalb wird sie mit Mann–Whitney und Medianen verglichen. Von 13 Tests (Tabelle 4.17, Datei `tests\_summary.csv`) sind signifikant: Conversion und Checkout-Zeit im A/B-Test, die iOS-Conversion, die Bewertung verspäteter Bestellungen, Wetter und Lieferzeit, Wetter und Stornierung, Distanz und Lieferzeit, der Warenkorb mit FRIDAY15 und die Bestellhäufigkeit der Loyalty-Mitglieder. Nicht signifikant sind der Bestellwert im A/B-Test sowie die Conversion bei Android und Web. Promo-Codes und Loyalty zeigen nur Zusammenhänge, weil die Kunden selbst entscheiden; kausal ist nur der A/B-Test.

**Modell** ([`notebooks/02\_model.ipynb`](notebooks/02_model.ipynb)): Regression auf die Lieferzeit (`delivery\_time\_min`), nur gelieferte Bestellungen, Hauptmetrik MAE in Minuten. Aufteilung nach Zeit (Training vor dem 01.10.2025 mit 42.328 Zeilen, Test Oktober bis Dezember 2025), Kreuzvalidierung mit `TimeSeriesSplit`, Pipeline mit Skalierung und One-Hot-Kodierung. Baselines auf dem Test: Mittelwert MAE 8,9 Min. und heutige Zusage MAE 8,5 Min. Modelle: lineare Regression 4,5, Ridge 4,5, LASSO 4,5 und XGBoost 4,2 Min. (RMSE 5,3, R² 0,79). Ridge und LASSO helfen kaum, weil es mit 42.328 Zeilen und 50 Merkmalen wenig zu regularisieren gibt; LASSO setzt trotzdem 31 von 50 Koeffizienten auf 0, darunter alle Kundenmerkmale (Alter, Geschlecht, Kanal). XGBoost ist besser, weil Wetter und Fahrzeug zusammenwirken (Schnee gegenüber klar: Fahrrad +9,7 Min., Auto +3,4, Scooter +4,0). Die Fehleranalyse zeigt in allen Gruppen (Wetter, Fahrzeug, Distanz) einen MAE von 4,1 bis 4,3 Min. ohne systematische Über- oder Unterschätzung. Datenleck: Mit der erst nach der Zubereitung bekannten `prep\_time\_min` sinkt der MAE des linearen Modells von 4,50 auf 3,41, doch das Merkmal ist zum Zeitpunkt der Prognose nicht verfügbar.

## Empfehlungen

1. **Verspätungen gezielt senken.** Zu Stoßzeiten (12–13 und 18–20 Uhr: 38,7 % vs. 19,6 % verspätet) mehr Kurier:innen einplanen, weite Bestellungen bei Schnee nicht an Fahrradkurier:innen vergeben (48,7 Min., 71,8 % verspätet) und neue Kurier:innen in Stoßzeiten begleiten.
2. **Marketingbudget umschichten.** TikTok kostet 414 UAH pro Kunde und bringt 348 UAH Einnahmen. Mittel schrittweise zu Referral verschieben (1.590 UAH Einnahmen bei 100 UAH CAC) und dabei beobachten, ob der Kanal die zusätzliche Menge hergibt.
3. **Promo-Codes prüfen.** Die Codes kosten 659.397 UAH, bei WELCOME20 bleiben nur 41 UAH Plattform-Einnahmen je Bestellung (ohne Code 140 UAH). Ob ein Code mehr Bestellungen auslöst, ist nicht belegt; vor einer Ausweitung einen kontrollierten Test wie beim Checkout durchführen.
4. **Zubereitungszeit der Restaurants in der Zusage berücksichtigen.** Die heutige Zusage hängt nur von der Distanz ab (Korrelation r = 0,97). Im Modell ist die angegebene Zubereitungszeit des Restaurants der zweitwichtigste Faktor (LASSO: +5,6 Min. Lieferzeit je Standardabweichung von ca. 5,4 Min.). Die Zusage sollte die Modellprognose (mit kleinem Puffer) nutzen, und Restaurants mit langer Zubereitung sollten geprüft werden, indem angegebene und tatsächliche Zubereitungszeit verglichen werden.

## Einschränkungen und nächste Schritte

**Einschränkungen**

* Unterschiede zwischen Gruppen (Kanäle, Promo-Codes, Loyalty, Kurier-Erfahrung) zeigen Zusammenhänge, keine Ursachen. Kausal belegt ist nur der A/B-Test, weil die Gruppen zufällig zugeteilt wurden. Für die Kanäle und die Kurier-Erfahrung gibt es keine Signifikanztests.
* Der Kundenwert pro Kanal bezieht alle 7.000 Kunden ein (auch Registrierungen 2023), der CAC nur Neukunden 2024–2025; der Vergleich ist näherungsweise.
* „Erste Bestellung“ ist die erste im Datensatz; bei Registrierungen 2023 kann die tatsächlich erste früher liegen. Der Januar 2024 (49 % Neukunden) ist ein Artefakt des Datenstarts.
* Der Unterschied bei neuen Kurier:innen (45,7 % vs. 25,3 % verspätet) sollte nicht allein der Erfahrung zugeschrieben werden: Im Modell hat das Merkmal „neuer Kurier“ kaum zusätzlichen Erklärungswert.
* Das Modell nutzt das Tageswetter als Vorhersage und nimmt an, dass der Kurier schon bei der Prognose zugewiesen ist. Sehr lange Lieferungen (über ca. 70 Minuten) werden eher zu kurz vorhergesagt. In den Daten für Januar 2026 fehlen bei 13 Bestellungen das Alter und bei 2 der Fahrzeugtyp.
* Beim A/B-Test sind die Gruppen leicht ungleich groß (15.802 vs. 16.198), und die Plattform-Ergebnisse für Android und Web sind nicht signifikant.
* Es gibt kein Wetter für 163 Bestellungen und keinen Fahrzeugtyp für 548 gelieferte Bestellungen; sie sind in den Auswertungen als `Null` bzw. `unknown` enthalten.

**Nächste Schritte**

* Checkout: zuerst iOS ausrollen, bei Android und Web weiter testen und das ungleiche Gruppenverhältnis mit dem Produktteam klären.
* Promo-Codes und Loyalty-Programm in einem kontrollierten Test prüfen, bevor mehr Budget fließt.
* Die Modell-Zusage zunächst in einem kleinen A/B-Test prüfen (Verspätungsanteil und Bewertungen) und das Modell regelmäßig mit neuen Daten neu trainieren.
* Kanäle und Kurier-Erfahrung mit Signifikanztests absichern und dabei Fahrzeugtyp und Tageszeit berücksichtigen.

## Links

* Tableau Public (Dashboards und Story): https://public.tableau.com/views/DTA\_Yizha\_Poruch/StoryYizhaPoruch
* Präsentation: [`presentation/`](presentation/) · **TODO: Link zur Präsentation einfügen**
* Google-Tabelle (Block 1, Bereinigung und erste Auswertung): **TODO: Link zur Google-Tabelle einfügen**

## Repository-Struktur

```
├── README.md
├── data/                        CSV-Dateien des Datensatzes, inkl. orders\_clean.csv und customers\_clean.csv
├── docs/
│   ├── data\_dictionary.md       Beschreibung aller Tabellen und Spalten
│   └── er\_diagram.png           ER-Diagramm der 9 Tabellen
├── sql/
│   ├── 01\_load.sql
│   ├── 02\_quality\_checks.sql
│   └── 03\_key\_questions.sql
├── tableau/
│   ├── dashboard.twbx           Tableau-Arbeitsmappe
│   └── screenshots/             vier Dashboards
├── presentation/
│   ├── index.html               oder Link auf die Folien
│   └── presentation.pdf
├── spreadsheets/                Export der Google-Tabelle (Block 1)
└── notebooks/
    ├── 01\_eda\_tests.ipynb       Block 4: Analyse und statistische Tests
    ├── 02\_model.ipynb           Block 5: Prognose der Lieferzeit
    ├── predictions.csv          Prognose für 300 neue Bestellungen (Januar 2026)
    └── requirements.txt
```

Die Notebooks lesen die CSV-Dateien aus `data/` über die Variable `DATA` am Anfang (aus `notebooks/` heraus `../data`, in Colab der Pfad im Drive). Beim Ausführen erzeugen sie außerdem `tests\_summary.csv` und `model\_comparison.csv`.

## Autorin

**TODO: Vorname Nachname**, Teilnehmerin der Weiterbildung Datenanalyse an der DT Akademie · **TODO: LinkedIn / GitHub / E-Mail**

