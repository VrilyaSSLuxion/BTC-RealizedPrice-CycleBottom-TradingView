# BTC Realized Price für MetaTrader 5 (v1)

MT5-Version des TradingView-Indikators und der Strategie aus diesem Repo. Gleiche Rechenlogik, gleiches Dashboard, dazu ein Expert Advisor.

![Indikator und EA im Wochenchart](bilder/indikator-und-ea-wochenchart.png)

| Programm | Art | Was es macht |
|---|---|---|
| `BTC_RealizedPrice_v1` | **Indikator** | Realized Price, rote Kapitulationszone, 200-Wochen-MA, BUY/SELL mit Datum und Preis, Dashboard mit 10 Zyklus-Indikatoren und Boden-Wahrscheinlichkeit, Alarme |
| `BTC_RealizedPrice_EA_v1` | **Expert Advisor** | handelt die Kreuzungen (gleiche Signale wie der Indikator, braucht ihn aber nicht) |
| `BTC_RealizedPrice_Update_v1` | **Dienst** | holt jeden Tag den neuen Realized Price aus dem Internet |

> Keine Anlageberatung. Den EA bitte zuerst im **Demokonto** laufen lassen.

---

## Installieren

1. Die ZIP-Datei aus dem [Release](https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView/releases) entpacken.
2. In MT5: **Datei → Dateiordner öffnen**. Den Ordner `MQL5` aus der ZIP dort hineinkopieren (Windows führt die Ordner zusammen, vorhandene Dateien bleiben).
3. MT5 neu starten oder im **Navigator** (Strg+N) mit der rechten Maustaste auf **Aktualisieren** gehen.
4. Chart **BTCUSD** öffnen, Zeiteinheit **Tag, Woche oder Monat**. Den Indikator aus dem Ordner `BTC_RealizedPrice` auf den Chart ziehen.

Der Realized Price ab 2010 ist fest eingebaut, der Indikator zeigt also sofort die ganze Historie.

### Täglich aktuell bleiben (einmal einrichten)

MT5 hat selbst keine On-Chain-Daten, und Indikatoren dürfen nicht ins Internet. Das übernimmt der Dienst:

1. **Extras → Optionen → Experten**: „WebRequest für die folgende URLs erlauben“ anhaken, in die Liste doppelklicken und eintragen:
   `https://community-api.coinmetrics.io`
2. Navigator → **Dienste** → Rechtsklick auf `BTC_RealizedPrice_Update_v1` → **Dienst starten** → OK.

Ab dann startet der Dienst mit MT5 von allein. Der Wert von gestern wird im Lauf des Tages veröffentlicht. Im Dashboard steht das Datum in der Zeile „Coin Metrics“. Der EA lädt die Werte auch ohne den Dienst selbst (Schritt 1 reicht dafür).

Ohne Update rechnet der Indikator mit dem letzten bekannten Wert weiter und warnt nach drei Tagen im Dashboard. Zur Not lässt sich der aktuelle Wert in den Einstellungen von Hand eintragen.

---

## Indikator

![Tageschart mit den Signalen von 2022](bilder/indikator-tageschart-2022.png)

- **BUY** (grün): Kerze schließt über dem Realized Price, nachdem der Kurs vorher darunter lag. **SELL** (rot): umgekehrt. Datum und Preis stehen am Signal, sobald genug Platz ist. Sonst mit der Maus daraufzeigen.
- **Grüner Hintergrund:** Boden-Wahrscheinlichkeit ab 60 % (einstellbar).
- **Dashboard einklappen:** auf die Kopfzeile klicken. In sehr kleinen Fenstern erscheint automatisch die Kurzfassung.
- **Handwerte** (LTH-SOPR, Mining-Kosten, RHODL …) gelten nur für die aktuelle Kerze und müssen gelegentlich angepasst werden. In der Historie zählen die vier berechneten Indikatoren: MVRV, Puell, 200-Wochen-MA und AHR999.
- **Alarme** (Popup, Push, E-Mail, Ton) sind standardmäßig aus.
- Für eigene Programme: Die Puffernummern für `iCustom` stehen im Kopf der `.mq5`-Datei.

---

## Expert Advisor

**Regel:** Kauf, wenn eine Kerze über dem Realized Price schließt. Verkauf, wenn wieder eine darunter schließt. Gehandelt wird zu Beginn der nächsten Kerze.

| Einstellung | Standard | |
|---|---|---|
| Zeiteinheit der Signale | wie der Chart | Tag, Woche oder Monat |
| Einstieg | RP-Kreuzung | oder mit Score-Filter, oder ab Score-Schwelle |
| Kreuzung muss … Tage bestehen | 0 | 7 vermeidet viele Fehlsignale im Tageschart |
| Short | aus | sehr riskant, siehe unten |
| Stop-Loss / Take-Profit nach MVRV | aus | 30 % / MVRV über 3,5 |
| Positionsgröße | 100 % vom Kapital, ohne Hebel | oder feste Lots, oder Risiko in % bis zum Stop |

- **War der PC beim Signal aus:** Einen verpassten Ausstieg holt der EA beim nächsten Start nach. Einen Einstieg holt er nur für die zuletzt geschlossene Kerze nach.
- **Swap:** Bitcoin-CFDs kosten beim Halten Zinsen (bei RoboForex derzeit 4,75 % im Jahr). Bei Trades über Jahre ist das viel Geld.
- **Short mit vollem Kapital** hat im Test das Konto geleert, weil sich der Kurs verdoppelt hat.
- Der EA handelt nur Bitcoin gegen US-Dollar und kauft nicht, wenn die Daten älter als 7 Tage sind.

### Backtest, ehrlich

BTCUSD bei RoboForex, 01.01.2015 bis 28.12.2026, 10.000 $, 100 % Kapital, nur Long, mit Spread und Swap:

| Zeiteinheit | Einstieg | aus 10.000 $ wurden | größter Rückgang | Trades |
|---|---|---:|---:|---:|
| Tag | RP-Kreuzung | 512.000 $ (×51) | 86 % | 12 |
| Tag | RP-Kreuzung + Take-Profit MVRV | 511.000 $ (×51) | 76 % | 12 |
| Tag | Score-Schwelle | 1.411.000 $ (×141) | 82 % | 6 |
| Woche | RP-Kreuzung | 212.000 $ (×21) | 88 % | 7 |
| Woche | RP-Kreuzung + Take-Profit MVRV | 502.000 $ (×50) | 76 % | 7 |
| Monat | RP-Kreuzung | 388.000 $ (×39) | 89 % | 4 |
| – | **Kaufen und Halten** (gleicher Swap) | **988.000 $ (×99)** | 86 % | 1 |

- Die reine Kreuzung war **schlechter als einfaches Halten**, bei ähnlich großen Rückgängen. Sie steigt erst aus, wenn der größte Teil des Falls vorbei ist.
- Die Score-Schwelle sieht besser aus, beruht aber auf 6 Trades und Schwellen, die man heute im Nachhinein kennt.
- Alle 24 getesteten Einstellungen: [`backtests/`](../backtests/MT5_BTCUSD_2015-2026.md).

---

## Unterschiede zu TradingView

| | TradingView | MT5 |
|---|---|---|
| Realized Price | live von Coin Metrics | eingebaut ab 2010, täglich über den Dienst |
| Wert für eine Kerze | Wert desselben Tages | Wert vom **Vortag** (einstellbar). Nur der ist zu dem Zeitpunkt schon veröffentlicht, so ändern sich Signale nicht nachträglich. |
| Wochenkerzen | Montag bis Sonntag | **Sonntag bis Samstag** (vorgegeben von MT5). Wochen-Signale können deshalb abweichen, z. B. BUY am 30.10.2022 statt am 05.09.2022. |
| Tagesschluss | 24 Uhr UTC | Mitternacht der Broker-Zeit, 2 bis 3 Stunden früher |
| Puell, AHR999, 200W-MA | aus den Kursen des Charts | aus der Tagesreihe von Coin Metrics, deshalb auch bei kurzer Broker-Historie vollständig |

**Kursfehler 2014:** Die Kurse von RoboForex enthalten im Februar 2014 den Zusammenbruch der Börse Mt. Gox (103 $, während Bitcoin sonst bei rund 560 $ stand). Das SELL/BUY-Paar von Februar/März 2014 ist deshalb kein echtes Signal.

---

## Geprüft

- Alle drei Programme kompilieren ohne Fehler und Warnungen (MT5 Build 6410).
- **Indikator:** jeder Wert auf rund 27.000 Kerzen (H4, Tag, Woche, Monat) gegen eine unabhängige Python-Rechnung, Abweichung unter 0,0001 %. Alle Signale gleich, auch beim Mitrechnen Kerze für Kerze.
- **EA:** jeder Trade aus 144 Einstellungs-Kombinationen im Strategietester gegen eine unabhängige Simulation. Alle gleich, außer bei Short mit vollem Kapital, wo das Konto vorher leer war.
- **Dienst:** echter Abruf neuer Tage, dazu der Fall ohne freigegebene Adresse.
- **Nicht geprüft:** echte Orders beim Broker. Der EA hat bisher nur im Strategietester gehandelt.

---

## Selbst kompilieren

Quelltexte liegen unter `MQL5/`. Den Ordner wie oben kopieren, die `.mq5` im MetaEditor öffnen und F7 drücken. Gemeinsame Teile stehen in `MQL5/Include/BTC_RealizedPrice/`.

## Daten und Lizenz

Realized Price und Preis: [Coin Metrics Community Data](https://coinmetrics.io/community-network-data/), Lizenz [CC BY-NC 4.0](https://creativecommons.org/licenses/by-nc/4.0/): frei nutzbar mit Quellenangabe, **nicht für kommerzielle Zwecke**. Realized Price = Preis / MVRV.
