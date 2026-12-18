# Änderungen je Version

Jede Version ist ein Git-Tag (`v1`, `v2`, …) und ein [Release](https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView/releases) mit den `.pine`-Dateien genau dieses Stands zum Herunterladen.

| Version | Indikator | Strategie |
|---|---|---|
| v1 | ✅ neu | – |
| v2 | unverändert | ✅ neu |
| v3 | geändert | geändert |

---

## v3 – 18.12.2026 · Kompilier-Fix für TradingView

**Grund:** Beim Einfügen in den Pine Editor meldete TradingView einen Fehler und 18 Warnungen.

**Strategie**
- **Fehler behoben:** Für das Startdatum war `input.time(timestamp("UTC", 2011, 1, 1, 0, 0), …)` eingetragen. `input.time()` braucht aber eine feste Zahl. Jetzt steht dort `1293840000000` (= 01.01.2011 00:00 UTC). In den Einstellungen erscheint weiterhin ein normales Datumsfeld.
- Kurzname `RP Strategy` → `RP Strat` (TradingView erlaubt max. 10 Zeichen).
- `calc_on_every_tick = true` ergänzt. Damit erscheint das Dashboard auch auf der laufenden Kerze, nicht erst nach Kerzenschluss.

**Indikator und Strategie**
- **Warnungen behoben:** Bei Eingaben in einer Zeile (`inline`) steht der Titel jetzt nur noch am ersten Feld. Beispiel: „MVRV Ratio < Schwelle · Gewicht“ statt „MVRV Ratio <“ + „Gew.“. Betrifft EMA-Glättung, alle 10 Zyklus-Indikatoren, Score-Hintergrund, Linienstärke, Support-Band, Entry-Score und Stop-Loss.
- Kurzname des Indikators `RP Multi-Source` → `RP Multi`.

**Rechenlogik:** unverändert.
**Geprüft:** Die Strategie kompiliert in TradingView ohne Fehler und Warnungen. Der Indikator ist nicht separat kompiliert, nutzt aber denselben Code.

---

## v2 – 25.11.2026 · Strategie-Version

**Neu:** `BTC_RealizedPrice_CycleBottom_STRATEGY.pine`. Gleiche Berechnung wie der Indikator v1, dazu:
- Eingabegruppe „8 · Strategie“ mit 3 Entry-Modi: *RP-Kreuzung* (Standard), *RP-Kreuzung + Score-Filter*, *Score-Schwelle*.
- Exit bei bestätigter Kreuzung nach unten. Optional: Short-Trades, Stop-Loss in %, Take-Profit bei MVRV > 3,5.
- Standard: 10.000 $ Startkapital, 100 % je Trade, 0,1 % Gebühr, Backtest ab 2011, Ausführung zum Eröffnungskurs der nächsten Kerze.
- Dashboard-Zeilen: Netto-Gewinn vs. Buy & Hold, Trades, Trefferquote, Profit-Faktor, Max. Drawdown, offene Position.
- `alertcondition()` durch `alert()` ersetzt (in Strategien nicht erlaubt). Buy/Sell-Labels standardmäßig aus, weil der Strategietester die Orders ohnehin markiert.

**Indikator:** unverändert.

---

## v1 – 25.11.2026 · Erster Indikator

**Neu:** `BTC_RealizedPrice_MultiSource_CycleBottom.pine`
- Realized Price live über `COINMETRICS:BTC_MARKETCAPREAL` / Umlaufmenge, manuelle Werte für Glassnode, CryptoQuant, CoinGlass, Bitcoin Magazine Pro (Free/Paid), Ø aller Quellen.
- 10 Zyklus-Indikatoren mit An/Aus, Schwelle und Gewicht: MVRV, LTH-SOPR, Puell (≈), 200W-MA, Mining-Kosten, AHR999, On-Chain Risk, RHODL, STH/LTH-RP, Reserve Risk.
- Meta-Score „Boden-Wahrscheinlichkeit“ in %.
- Backtest der RP-Kreuzungen: kurze Dips vs. nachhaltige Brüche (> 30 Tage), Max-Drawdown je Zyklus, aktueller Abstand.
- Buy/Sell-Labels mit Bestätigungsfilter (X Tage), Support-Band 75 %, Dashboard, Alerts.

> Hinweis: v1 und v2 wurden damals direkt in der Datei bearbeitet und nicht als nummerierte Kopien gespeichert. Die Stände hier sind aus dem heutigen Code zurückgerechnet. Zurückgenommen wurden genau die Änderungen von v3, die Rechenlogik ist identisch.
