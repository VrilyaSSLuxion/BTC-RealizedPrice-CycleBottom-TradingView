# BTC Realized Price · Multi-Source & Zyklus-Boden-Modell

**Indikator** und **Strategie** für Bitcoin: für TradingView (Pine Script v6) und für MetaTrader 5 (Indikator + Expert Advisor). Das Skript zeigt den **Realized Price** aus mehreren Datenquellen und prüft 10 Zyklus-Indikatoren. Daraus berechnet es eine **Boden-Wahrscheinlichkeit** in % und wertet historisch alle Kreuzungen des Preises mit dem Realized Price aus.

> Kein Anlageberatungs-Tool. Die Signale sind Modell-Ausgaben, keine Kauf- oder Verkaufsempfehlungen.

---

## Inhalt

| Datei | Was |
|---|---|
| [`BTC_RealizedPrice_MultiSource_CycleBottom.pine`](BTC_RealizedPrice_MultiSource_CycleBottom.pine) | **Indikator**: Dashboard, Linien, Labels, Alerts |
| [`BTC_RealizedPrice_CycleBottom_STRATEGY.pine`](BTC_RealizedPrice_CycleBottom_STRATEGY.pine) | **Strategie**: gleiche Logik + Ein-/Ausstiege für den Strategietester |
| [`CHANGELOG.md`](CHANGELOG.md) | Was sich in jeder Version geändert hat |
| [`MT5/`](MT5/README.md) | **MetaTrader 5**: Indikator, Expert Advisor und Update-Dienst, mit Anleitung |
| [`backtests/`](backtests/) | Backtest-Ergebnisse |

### Versionen

Alle Stände liegen als Commits mit Tag und als [Release](https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView/releases) zum Herunterladen vor. Was sich jeweils geändert hat, steht ausführlich in der [CHANGELOG.md](CHANGELOG.md).

| Tag | Datum | Inhalt |
|---|---|---|
| `v1` | 25.11.2026 | Erster Indikator: Multi-Source-Dashboard, 10 Zyklus-Indikatoren, Meta-Score, Backtest, Buy/Sell-Labels |
| `v2` | 25.11.2026 | Strategie-Version dazu: 3 Entry-Modi, Short optional, Stop-Loss, MVRV-Take-Profit, Performance im Dashboard |
| `v4` | 30.12.2026 | **MetaTrader-5-Version**: Indikator, Expert Advisor und Update-Dienst. Dazu Backtest 2015–2026. TradingView-Dateien unverändert. |
| `v3` | 18.12.2026 | Kompilier-Fix in TradingView: `input.time()` braucht eine feste Zahl, Inline-Warnungen bereinigt, Kurznamen ≤ 10 Zeichen, `calc_on_every_tick` in der Strategie. **Strategie in TradingView fehlerfrei kompiliert.** |

---

## MetaTrader 5

[![MT5-Version im Wochenchart](MT5/bilder/indikator-und-ea-wochenchart.png)](MT5/README.md)

Gleiche Logik wie in TradingView, der Realized Price ab 2010 ist eingebaut. Installation, Einstellungen und Unterschiede: [MT5/README.md](MT5/README.md). ZIP zum Herunterladen: [Releases](https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView/releases).

---

## Schnellstart (TradingView)

1. TradingView → **Pine Editor** → Inhalt einer `.pine`-Datei komplett einfügen.
   Ob Indikator oder Strategie, entscheidet die erste Code-Zeile (`indicator(...)` bzw. `strategy(...)`). Die Vorlage beim Anlegen des Skripts spielt keine Rolle.
2. **Speichern** → **Zum Chart hinzufügen**.
3. Chart: **BTCUSD**, Zeiteinheit **1D** oder höher (z. B. `INDEX:BTCUSD`, `BITSTAMP:BTCUSD`). Auf Minuten-Charts zeigt das Dashboard eine Warnung.
4. In den Einstellungen die **manuellen Werte** eintragen (siehe unten), sonst stehen diese Zeilen auf „n/a“.

---

## Aufbau

```mermaid
flowchart LR
    A[COINMETRICS:BTC_MARKETCAPREAL<br/>Realized Cap] --> C[Realized Price<br/>= Realized Cap / Umlaufmenge]
    B[GLASSNODE:BTC_SUPPLY<br/>Fallback: CRYPTOCAP:BTC / Preis] --> C
    M[Manuelle RP-Werte<br/>Glassnode · CryptoQuant<br/>CoinGlass · BM Pro] --> AV[Ø Realized Price]
    C --> AV
    C --> X[Kreuzungen Preis ↔ RP<br/>Buy/Sell + Backtest]
    C --> I1[MVRV]
    P[BTC-Preis 1D/1W] --> I2[Puell ≈ · AHR999 · 200W-MA]
    MI[Manuelle Indikatoren<br/>LTH-SOPR · Mining-Kosten · Risk<br/>RHODL · STH/LTH-RP · Reserve Risk] --> S
    I1 --> S[Meta-Score<br/>Boden-Wahrscheinlichkeit %]
    I2 --> S
    X --> ST[Strategie:<br/>Entry / Exit]
    S --> ST
```

### 1 · Realized Price aus mehreren Quellen

- **Live über TradingView:** `COINMETRICS:BTC_MARKETCAPREAL` (Realized Cap) geteilt durch die Umlaufmenge `GLASSNODE:BTC_SUPPLY`. Liefert das Supply-Symbol nichts, nimmt das Skript `CRYPTOCAP:BTC` (Market Cap) geteilt durch den BTC-Tagesschluss. Beide Symbole sind in den Einstellungen änderbar.
- **Manuelle Masken:** Glassnode, CryptoQuant, CoinGlass, Bitcoin Magazine Pro. Für jede Quelle stellst du **Free** oder **Paid** ein. Das Dashboard gruppiert danach, markiert diese Quellen als „manuell“ und bildet den **Ø Realized Price** aus allen gefüllten Quellen.
- Optional **EMA-Glättung** der Hauptlinie (Standard aus, Länge 30).

### 2 · Zyklus-Indikatoren

Jeder Indikator hat einen eigenen **An/Aus-Schalter**, eine **Schwelle** und ein **Gewicht**. Er liefert 1 (Signal aktiv), 0 (inaktiv) oder „n/a“ (aus oder kein Wert).

| Indikator | Herkunft | Boden-Signal (Standard) | Startwert |
|---|---|---|---|
| MVRV Ratio | berechnet: Preis / Realized Price | < 1,0 | live |
| LTH-SOPR | manuell (Paid) | < 1,0 | 0,94 |
| Puell Multiple (≈) | berechnet: Tages-Emission × Preis / 365-Tage-Mittel, Blockbelohnung nach Halving-Schema | < 0,6 | live |
| 200-Wochen-MA | berechnet | Preis < MA × 1,0 | live |
| Mining-Produktionskosten | manuell | Preis < Kosten (+ Toleranz %) | 62.862 $ |
| AHR999 | berechnet: (Preis / 200-Tage-geom. Mittel) × (Preis / Wachstumsbewertung) | < 0,45 | live |
| On-Chain Risk Indicator | manuell | < 0,1 | 0,167 |
| RHODL Ratio | manuell | Richtung wählbar, Standard **> 4,0** | 4,5 |
| STH/LTH Realized Price | manuell (Paid) | STH-RP > LTH-RP (Bull-Bestätigung) | leer |
| Reserve Risk | manuell | < 0,0026 | leer |

### 3 · Meta-Score „Boden-Wahrscheinlichkeit“

```
Score = Σ (Gewicht × Signal) / Σ Gewicht   – nur über Indikatoren, die an sind und einen Wert haben
```

Der Score steht groß oben im Dashboard. Ab einer Schwelle (Standard 60 %) färbt er optional den Chart-Hintergrund grün und löst einen Alert aus.

### 4 · Backtest & Zyklus-Analyse

- Zählt alle Kreuzungen des Schlusskurses mit dem Realized Price: **Bull** (von unten nach oben) und **Bear** (von oben nach unten).
- Unterscheidet **kurze Dips** von **nachhaltigen Brüchen**. Ein Bruch gilt ab einer einstellbaren Dauer als nachhaltig (Standard 30 Tage).
- Zeigt je Zyklus unter dem RP den **maximalen Drawdown** (Tief / RP − 1) und die Dauer, dazu den tiefsten Drawdown aller Zyklen und den **aktuellen Abstand** zum RP in %.

### 5 · Buy/Sell-Labels

- **Buy** (grün, unter der Kerze): Preis kreuzt den RP nach oben.
- **Sell** (rot, über der Kerze): Preis kreuzt den RP nach unten.
- **Bestätigungsfilter:** Die Kreuzung muss X Tage Bestand haben (0 = sofort). Fällt der Preis vorher zurück, verfällt das Signal.

### 6 · Darstellung

- Realized Price als dicke Hauptlinie (Farbe und Stärke einstellbar).
- **Support-Band** bei 75 % des RP (historische Kapitulationszone), rot gefüllt.
- Optional: Einzelquellen, 200-Wochen-MA, Mining-Kosten, STH/LTH-RP.
- Dashboard mit den Spalten **Quelle/Indikator · Wert · Typ · Abweichung zum BTC-Preis · Status**.

---

## Strategie-Version

Gleiche Berechnung wie der Indikator. Dazu kommt die Eingabegruppe **„8 · Strategie“**:

| Einstellung | Standard |
|---|---|
| Entry-Modus | **RP-Kreuzung** (bestätigter Buy) · *RP-Kreuzung + Score-Filter* (Score war in den letzten N Kerzen ≥ X %) · *Score-Schwelle* (Score kreuzt X % von unten) |
| Exit | bestätigter Sell (Kreuzung nach unten) |
| Short-Trades | aus (an: Sell-Signal eröffnet Short) |
| Stop-Loss | aus, sonst 30 % vom Einstieg |
| Take-Profit | aus, sonst bei MVRV > 3,5 |
| Kapital / Größe / Gebühr | 10.000 $ · 100 % des Kapitals · 0,1 % |
| Backtest ab | 01.01.2011 |
| Ausführung | zum Eröffnungskurs der nächsten Kerze (kein Blick in die Zukunft) |

Das Dashboard zeigt zusätzlich Netto-Gewinn im Vergleich zu Buy & Hold, Trades, Trefferquote, Profit-Faktor, Max. Drawdown und die offene Position.

---

## Eigenheiten und Grenzen

- **Manuelle Werte gelten nur für die letzte Kerze.** TradingView hat für Glassnode-, SOPR-, RHODL- usw. Werte keine Historie. In der Vergangenheit rechnen Score, Hintergrundfarbe und Score-Filter der Strategie deshalb **nur mit den 4 berechneten Indikatoren** (MVRV, Puell, 200W-MA, AHR999).
- **Puell Multiple ist eine Näherung:** Emission aus dem Halving-Schema × Preis, ohne Transaktionsgebühren. Das Halving 2028 ist geschätzt (15.04.2028).
- **RHODL-Richtung:** Standard ist „hoher Wert = Boden“, so war es vorgegeben. Klassisch markieren hohe RHODL-Werte eher Hochs. Die Richtung lässt sich auf „<“ umstellen.
- **Datenquellen-Symbole:** Liefert `COINMETRICS:BTC_MARKETCAPREAL` keine Daten, steht oben im Dashboard eine Warnung. Das Symbol lässt sich in den Einstellungen ändern.
- **Alerts:** Der Indikator nutzt `alertcondition()` (Buy, Sell, Score). Strategien erlauben das nicht. Dort lösen `alert()`-Aufrufe und Order-Fills aus. Beim Alert die Strategie selbst als Bedingung wählen.
- Die Strategie rechnet mit `calc_on_every_tick = true`. Ohne diese Einstellung würde das Dashboard auf der laufenden Kerze erst nach Kerzenschluss erscheinen.

---

## Backtest-Ergebnisse

- **MT5, BTCUSD 2015–2026:** [Tag, Woche und Monat in 24 Einstellungen](backtests/MT5_BTCUSD_2015-2026.md), verglichen mit Kaufen und Halten. Kurz: Die reine RP-Kreuzung war im Tageschart ×51, einfaches Halten mit denselben Kosten ×99.
- **TradingView:** noch offen (BTCUSD 1D ab 2011, je Entry-Modus).

---

## Roadmap

- [x] TradingView-Indikator (v1)
- [x] TradingView-Strategie (v2)
- [x] In TradingView fehlerfrei kompiliert (v3, Strategie)
- [x] **MT5-Version**: Indikator, EA und Update-Dienst (v4)
- [x] Backtest in MT5 je Einstiegs-Modus (v4)
- [ ] Backtest in TradingView je Entry-Modus
- [ ] MT4-Version (Indikator + EA)

---

Realized-Price-Daten der MT5-Version: Coin Metrics Community Data ([CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/), nicht kommerziell).

Idee mit DeepSeek, umgesetzt mit Claude (Anthropic). Inspiriert von Open-Source-Ansätzen wie „Realized Price by Baal Hadad v2“, aber eigenständig neu aufgebaut.
