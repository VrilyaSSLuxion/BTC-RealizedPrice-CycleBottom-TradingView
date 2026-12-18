# UEBERGABE – BTC Realized Price · Zyklus-Boden (Indikator + Strategie, TradingView)

**Gestartet auf:** Lenovo M700 (alter PC) – 25.11.2026 (Idee mit Deepseek, umgesetzt mit Claude)
**Erstellt:** 06.12.2026 für den Umzug auf den UM890Pro

## Was das Programm macht
- **Indikator** `BTC_RealizedPrice_MultiSource_CycleBottom.pine`: zeigt den Bitcoin-**Realized Price** (aus mehreren Datenquellen), MVRV und eine **Boden-Wahrscheinlichkeit (Score)**, um Zyklus-Tiefs zu erkennen.
- **Strategie** `BTC_RealizedPrice_CycleBottom_STRATEGY.pine`: gleiche Berechnung + Backtest. Einstiegsmodi: RP-Kreuzung (Standard), RP-Kreuzung + Score-Filter, Score-Schwelle. Ausstieg bei bestätigter Kreuzung nach unten, optional Stop-Loss in % und Take-Profit bei MVRV > 3,5. Short standardmäßig aus. Start 10.000 $, 100 % pro Trade, 0,1 % Gebühr, ab 2011, Ausführung zum Eröffnungskurs der nächsten Kerze (kein Blick in die Zukunft).

## Stand
- Beide Skripte fertig geschrieben. Offen: in TradingView kompilieren/testen, Ergebnisse auswerten, Einstellungen optimieren.

## Technik
**Pine Script** (TradingView). Start: TradingView → Pine-Editor → Inhalt der `.pine`-Datei einfügen → Speichern → „Zum Chart hinzufügen" (BTCUSD, Tages-/Wochenchart). Am Handy: in der TradingView-App sichtbar, sobald das Skript im Konto gespeichert ist.

## Wichtigste Dateien
| Datei | Wofür |
|---|---|
| `BTC_RealizedPrice_MultiSource_CycleBottom.pine` | Indikator |
| `BTC_RealizedPrice_CycleBottom_STRATEGY.pine` | Strategie mit Backtest (Eingabegruppe „8 · Strategie") |

## Login / Logo / Reiter
Keine.
