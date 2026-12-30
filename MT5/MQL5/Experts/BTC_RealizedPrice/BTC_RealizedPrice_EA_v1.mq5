//+------------------------------------------------------------------+
//| BTC_RealizedPrice_EA_v1.mq5                                      |
//| Expert Advisor zur "BTC Realized Price Cycle-Bottom Strategy"    |
//| MT5-Version der TradingView-Strategie "RP Strat" (Pine v3)       |
//|                                                                  |
//| Einstieg Long, wenn eine Kerze über dem Realized Price schließt, |
//| nachdem der Kurs vorher darunter lag. Ausstieg, wenn eine Kerze  |
//| wieder darunter schließt. Optional: Score-Filter, Score-Schwelle,|
//| Short, Stop-Loss, Take-Profit nach MVRV.                         |
//|                                                                  |
//| Gerechnet wird nur mit geschlossenen Kerzen, gehandelt zum       |
//| Beginn der nächsten Kerze (wie im TradingView-Strategietester).  |
//| Die Signale sind dieselben wie im Indikator BTC_RealizedPrice_v1 |
//| in der gleichen Zeiteinheit. Der Indikator wird nicht gebraucht. |
//|                                                                  |
//| War der PC beim Signal aus: Ausstiege holt der EA immer nach,    |
//| Einstiege nur für die zuletzt geschlossene Kerze.                |
//|                                                                  |
//| Daten: Coin Metrics Community Data (CC BY-NC 4.0)                |
//| Keine Anlageberatung. Bitte zuerst im Demokonto testen.          |
//+------------------------------------------------------------------+
#property copyright "VrilyaSS"
#property link      "https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView"
#property version   "1.00"
#property description "Handelt Bitcoin nach der Kreuzung mit dem Realized Price (Tages-, Wochen- oder Monatschart)."
#property description "Daten: Coin Metrics Community Data (CC BY-NC 4.0). Keine Anlageberatung."

#include <Trade/Trade.mqh>
#include <BTC_RealizedPrice/BTC_RealizedPrice_Kern_v1.mqh>
#include <BTC_RealizedPrice/BTC_RealizedPrice_Tafel_v1.mqh>

enum ENUM_RP_ENTRY
  {
   RP_ENTRY_CROSS  = 0,   // RP-Kreuzung
   RP_ENTRY_FILTER = 1,   // RP-Kreuzung + Score-Filter
   RP_ENTRY_SCORE  = 2    // Score-Schwelle
  };
enum ENUM_RP_SIZE
  {
   RP_SIZE_EQUITY = 0,    // Prozent vom Kapital (wie TradingView)
   RP_SIZE_LOTS   = 1,    // Feste Lots
   RP_SIZE_RISK   = 2     // Risiko in % bis zum Stop-Loss
  };

input group "=== Strategie ==="
input ENUM_TIMEFRAMES InpTf         = PERIOD_CURRENT;  // Zeiteinheit der Signale (aktuell = wie der Chart)
input ENUM_RP_ENTRY   InpEntry      = RP_ENTRY_CROSS;  // Einstieg
input double          InpEntryScore = 50.0;            // Einstiegs-Score in % (für Score-Filter und Score-Schwelle)
input int             InpScoreBars  = 365;             // Score-Filter: Score in den letzten ... Kerzen erreicht
input int             InpConfirm    = 0;               // Kreuzung muss ... Tage bestehen (0 = sofort)
input bool            InpShort      = false;           // Auch Short handeln (SELL-Signal = Short)
input bool            InpStopOn     = false;           // Stop-Loss benutzen
input double          InpStopPct    = 30.0;            // Stop-Loss in % vom Einstieg
input bool            InpTpOn       = false;           // Take-Profit nach MVRV benutzen
input double          InpTpMvrv     = 3.5;             // Take-Profit, wenn MVRV größer als
input datetime        InpStart      = D'2011.01.01';   // Erst ab diesem Datum handeln

input group "=== Positionsgröße ==="
input ENUM_RP_SIZE    InpSizeMode   = RP_SIZE_EQUITY;  // Berechnung
input double          InpSizePct    = 100.0;           // Prozent vom Kapital (100 = ganzes Kapital, ohne Hebel)
input double          InpLots       = 0.01;            // Feste Lots
input double          InpRiskPct    = 2.0;             // Risiko je Trade in % (nur mit Stop-Loss)

input group "=== Ausführung ==="
input long            InpMagic      = 25112026;        // Magic Number (Kennung der eigenen Trades)
input double          InpMaxSpread  = 3.0;             // Mit dem Einstieg warten, solange der Spread größer ist als ... % vom Kurs (0 = egal)
input double          InpMaxSlip    = 0.5;             // Erlaubte Kursabweichung bei der Ausführung in %
input string          InpComment    = "RP EA";         // Kommentar

input group "=== Realized Price ==="
input int             InpLag        = 1;               // Verzug in Tagen (1 = nur veröffentlichte Werte, 0 = wie TradingView)
input bool            InpSmooth     = false;           // EMA-Glättung
input int             InpSmoothLen  = 30;              // EMA-Länge in Kerzen
input bool            InpAutoUpdate = true;            // Neue Tageswerte selbst laden (Adresse muss in MT5 erlaubt sein)
input int             InpMaxAge     = 7;               // Kein Einstieg, wenn der letzte Wert älter ist als ... Tage
input double          InpManualRp   = 0.0;             // Notfall: aktueller Realized Price von Hand (0 = aus)

#include <BTC_RealizedPrice/BTC_RealizedPrice_Score_v1.mqh>

input group "=== Anzeige und Meldungen ==="
input bool            InpShowPanel  = true;            // Info-Tafel anzeigen
input ENUM_RP_CORNER  InpPanelPos   = RP_LEFT_LOWER;   // Position
input int             InpPanelFont  = 8;               // Schriftgröße (7-14)
input bool            InpPush       = false;           // Push aufs Handy bei jedem Trade

#define PFX "BTCRPEA_"

enum ENUM_RP_WANT { WANT_NONE, WANT_LONG, WANT_SHORT, WANT_FLAT };

struct SBar
  {
   datetime          t;
   double            close, rp, mvrv, score;
   bool              buy, sell;
  };

CTrade    g_trade;
CRpData   g_data;
CRpPanel  g_panel;
SRpState  g_state;
SBar      g_last, g_prev;                // letzte und vorletzte geschlossene Kerze
SBar      g_sig;                         // letztes Signal
double    g_scores[];                    // Score je geschlossener Kerze (kein Wert = 0)
int       g_nScores = 0;
double    g_ema = EMPTY_VALUE;
datetime  g_firstBar = 0, g_bar = 0;     // erste Kerze der Historie, laufende Kerze
int       g_extDay = 0;
bool      g_full = true, g_draw = true;
ENUM_TIMEFRAMES g_tf;
ENUM_RP_WANT g_want = WANT_NONE;
string    g_reason = "", g_note = "", g_updInfo = "";
ENUM_RP_UPDATE g_updState = RP_UPD_CURRENT;
ulong     g_tryAt = 0, g_updAt = 0, g_uiAt = 0, g_barsAt = 0;
int       g_bars = 0;                    // zuletzt gesehene Kerzenzahl
int       g_tries = 0, g_updFails = 0;

//+------------------------------------------------------------------+
int OnInit()
  {
   g_tf = (InpTf == PERIOD_CURRENT ? (ENUM_TIMEFRAMES)_Period : InpTf);
   const string cur = SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT);
   if(!RpIsBtc(_Symbol) || StringFind(cur, "USD") < 0)
     {
      Alert("Realized Price EA: Dieser EA handelt nur Bitcoin gegen US-Dollar (z. B. BTCUSD), nicht ", _Symbol, ".");
      return(INIT_PARAMETERS_INCORRECT);
     }
   if((InpStopOn && (InpStopPct <= 0.0 || InpStopPct >= 100.0)) || (InpSizeMode == RP_SIZE_RISK && !InpStopOn) || InpSizePct <= 0.0 || InpLots <= 0.0 || InpRiskPct <= 0.0)
     {
      Alert("Realized Price EA: Bitte Einstellungen prüfen. Der Stop-Loss muss zwischen 0 und 100 % liegen, und \"Risiko in %\" braucht einen Stop-Loss.");
      return(INIT_PARAMETERS_INCORRECT);
     }
   g_trade.SetExpertMagicNumber(InpMagic);
   g_trade.SetTypeFillingBySymbol(_Symbol);
   g_trade.LogLevel(LOG_LEVEL_ERRORS);

   g_data.Manual(InpManualRp);
   if(!g_data.Load())
      return(INIT_FAILED);
   g_draw = (InpShowPanel && !(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE)));
   g_full = true;
   g_bar = 0;
   g_bars = 0;
   g_extDay = 0;
   g_want = WANT_NONE;
   ZeroMemory(g_sig);
   if(!MQLInfoInteger(MQL_TESTER))
     {
      EventSetTimer(2);
      Print("Realized Price EA: gestartet, Signale aus der Zeiteinheit ", RpTfName(g_tf), ", Daten bis ", RpDateDe(RpDayTime(g_data.LastDay())), ".");
     }
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(g_draw)
     {
      g_panel.Hide();
      ChartRedraw();
     }
  }

void OnTick()
  {
   Check();
   Execute();
   if(g_draw && GetTickCount64() - g_uiAt >= 1000)
      DrawPanel();
  }

//--- Neue Kerze? Dann die gerade geschlossene auswerten und entscheiden
void Check(void)
  {
   const datetime bar = iTime(_Symbol, g_tf, 0);
   if(bar <= 0)
      return;
   if(!MQLInfoInteger(MQL_TESTER))
     {
      //--- MT5 lädt Historie im Hintergrund nach: warten, bis sich 3 Sekunden lang nichts mehr ändert, dann (neu) auswerten
      const int n = Bars(_Symbol, g_tf);
      if(g_bars == 0 || n > g_bars + 1)
        {
         g_barsAt = GetTickCount64();
         g_full = true;
         g_bar = 0;
        }
      g_bars = n;
      if(n < 3 || (g_bar == 0 && GetTickCount64() - g_barsAt < 3000))
         return;
     }
   if(bar == g_bar || !Evaluate(bar))
      return;
   const bool start = (g_bar == 0);
   g_bar = bar;
   Decide(start);
  }

void OnTimer()
  {
   const ulong ms = GetTickCount64();
   //--- Neue Tageswerte: alle 30 Minuten nachsehen, nach einem Fehler früher
   const bool failed = (g_updState == RP_UPD_URL || g_updState == RP_UPD_ERROR);
   const ulong pause = (!failed ? 1800000 : g_updFails <= 3 ? 20000 : 120000);
   if(InpAutoUpdate && TerminalInfoInteger(TERMINAL_CONNECTED) && (g_updAt == 0 || ms - g_updAt >= pause))
     {
      g_updAt = ms;
      string info;
      const ENUM_RP_UPDATE r = RpUpdate(info);
      g_updFails = (r == RP_UPD_URL || r == RP_UPD_ERROR ? g_updFails + 1 : 0);
      if(r != g_updState || r == RP_UPD_NEW)
         Print("Realized Price EA: ", info);
      g_updState = r;
      g_updInfo = info;
     }
   if(g_data.FileChanged() && g_data.Load())
     {
      g_full = true;
      g_extDay = 0;
      g_bar = 0;                                        // letzte Kerze mit den neuen Werten noch einmal prüfen
     }
   Check();
   Execute();
   if(g_draw && ms - g_uiAt >= 1000)
      DrawPanel();
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(g_draw && id == CHARTEVENT_CHART_CHANGE)
      DrawPanel();
  }

//+------------------------------------------------------------------+
//| Signale: alle neuen geschlossenen Kerzen auswerten               |
//+------------------------------------------------------------------+
bool Evaluate(const datetime bar)
  {
   const int today = RpDay(TimeCurrent());
   if(today != g_extDay)
     {
      g_extDay = today;
      g_data.Extend(_Symbol, today);
     }
   const datetime first = (datetime)SeriesInfoInteger(_Symbol, g_tf, SERIES_FIRSTDATE);
   if(first != g_firstBar)
     {
      g_firstBar = first;                               // es wurde mehr Historie geladen
      g_full = true;
     }
   MqlRates r[];
   int n;
   if(g_full)
     {
      n = CopyRates(_Symbol, g_tf, 1, Bars(_Symbol, g_tf) - 1, r);
      if(n < 1)
         return(false);
      g_full = false;
      g_state.Reset();
      g_ema = EMPTY_VALUE;
      g_nScores = 0;
      ZeroMemory(g_last);
      ZeroMemory(g_sig);
     }
   else
     {
      n = CopyRates(_Symbol, g_tf, g_last.t + 1, bar - 1, r);
      if(n < 1)
         return(false);
     }
   if(ArrayResize(g_scores, g_nScores + n, 1024) < 0)
      return(false);
   for(int i = 0; i < n; i++)
     {
      if(r[i].time <= g_last.t || r[i].time >= bar)
         continue;
      const int day = RpEndDay(r[i].time, g_tf, TimeCurrent());
      const double raw = g_data.Rp(day - MathMax(0, InpLag));
      const double a = 2.0 / (MathMax(1, InpSmoothLen) + 1.0);
      g_ema = (!RpHas(raw) ? g_ema : !RpHas(g_ema) ? raw : a * raw + (1.0 - a) * g_ema);
      g_prev = g_last;
      g_last.t = r[i].time;
      g_last.close = r[i].close;
      g_last.rp = (InpSmooth ? g_ema : raw);
      g_last.mvrv = RpRatio(r[i].close, raw);
      double puell, ahr, ma;
      g_data.Calc(day, r[i].close, puell, ahr, ma);
      SRpScore sc;
      RpScore(r[i].close, g_last.mvrv, puell, ma, ahr, false, sc);
      g_last.score = (RpHas(sc.score) ? sc.score : 0.0);
      RpStep(g_state, r[i].time, r[i].low, r[i].close, g_last.rp, 30, MathMax(0, InpConfirm), g_last.buy, g_last.sell);
      if(g_last.buy || g_last.sell)
         g_sig = g_last;
      g_scores[g_nScores++] = g_last.score;
     }
   return(g_nScores > 0);
  }

//+------------------------------------------------------------------+
//| Entscheidung zum Beginn einer neuen Kerze (Regeln wie in Pine)   |
//+------------------------------------------------------------------+
void Decide(const bool start)
  {
   //--- Was noch nicht ausgeführt werden konnte (Markt zu, Spread zu groß), bleibt bis zum Gegensignal vorgemerkt
   if((g_want == WANT_LONG && g_last.sell) || ((g_want == WANT_SHORT || g_want == WANT_FLAT) && g_last.buy))
      g_want = WANT_NONE;
   g_tries = 0;
   g_tryAt = 0;
   if(g_last.t < InpStart)
      return;

   bool seen = false;
   for(int i = g_nScores - 1; i >= MathMax(0, g_nScores - MathMax(1, InpScoreBars)) && !seen; i--)
      seen = (g_scores[i] >= InpEntryScore);
   const double before = (g_nScores > 1 ? g_scores[g_nScores - 2] : 0.0);
   const bool goLong = (InpEntry == RP_ENTRY_CROSS  ? g_last.buy :
                        InpEntry == RP_ENTRY_FILTER ? g_last.buy && seen :
                        g_last.score >= InpEntryScore && before < InpEntryScore);
   const bool goShort = (InpShort && g_last.sell);
   const int pos = Position();
   //--- Letztes Signal zeigt gegen die Position und ist jünger als sie. Das gilt auch, wenn der PC beim Signal aus war.
   const bool against = (pos != 0 && g_sig.t > 0 && (pos > 0 ? g_sig.sell : g_sig.buy) && g_sig.t >= EntryBar());

   if(goLong && pos <= 0)
     {
      g_want = WANT_LONG;
      g_reason = (InpEntry == RP_ENTRY_SCORE ? "Score erreicht " + RpNum(g_last.score, 0) + " %" : "Kurs über Realized Price");
     }
   else if(goShort && pos >= 0)
     {
      g_want = WANT_SHORT;
      g_reason = "Kurs unter Realized Price";
     }
   else if(against)
     {
      g_want = WANT_FLAT;
      g_reason = (pos > 0 ? "Kurs unter Realized Price" : "Kurs über Realized Price") + (g_sig.t < g_last.t ? " (Signal vom " + RpDateDe(g_sig.t) + " nachgeholt)" : "");
     }
   else if(pos > 0 && InpTpOn && RpHas(g_last.mvrv) && g_last.mvrv > InpTpMvrv)
     {
      g_want = WANT_FLAT;
      g_reason = "Take-Profit bei MVRV " + RpNum(g_last.mvrv, 2);
     }

   //--- Nach einem Neustart mitten in der Kerze: nichts doppelt handeln und nur, wenn die Lage noch stimmt
   if(start && (g_want == WANT_LONG || g_want == WANT_SHORT) && !MQLInfoInteger(MQL_TESTER))
     {
      const double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
      const bool still = (InpEntry == RP_ENTRY_SCORE || !RpHas(g_last.rp) || (g_want == WANT_LONG ? bid > g_last.rp : bid < g_last.rp));
      if(!still || TradedSince(g_bar))
        {
         Print("Realized Price EA: Signal der letzten Kerze wird nicht nachgeholt (", still ? "schon gehandelt" : "Kurs ist inzwischen wieder auf der anderen Seite", ").");
         g_want = WANT_NONE;
        }
     }
  }

//--- 1 = Long, -1 = Short, 0 = keine eigene Position
int Position(void)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
      if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return(PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1 : -1);
   return(0);
  }

//--- Beginn der Kerze, in der die eigene Position eröffnet wurde
datetime EntryBar(void)
  {
   for(int i = PositionsTotal() - 1; i >= 0; i--)
      if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic)
         return(iTime(_Symbol, g_tf, iBarShift(_Symbol, g_tf, (datetime)PositionGetInteger(POSITION_TIME))));
   return(0);
  }

bool TradedSince(const datetime t)
  {
   if(!HistorySelect(t, TimeCurrent() + 60))
      return(false);
   for(int i = HistoryDealsTotal() - 1; i >= 0; i--)
     {
      const ulong d = HistoryDealGetTicket(i);
      if(HistoryDealGetInteger(d, DEAL_MAGIC) == InpMagic && HistoryDealGetString(d, DEAL_SYMBOL) == _Symbol && HistoryDealGetInteger(d, DEAL_ENTRY) == DEAL_ENTRY_IN)
         return(true);
     }
   return(false);
  }

//+------------------------------------------------------------------+
//| Ausführung                                                       |
//+------------------------------------------------------------------+
void Execute(void)
  {
   if(g_want == WANT_NONE)
      return;
   //--- Nach einem Fehlschlag (Markt zu, kein Kurs) in größeren Abständen erneut versuchen
   const ulong ms = GetTickCount64();
   if(g_tries > 0 && ms - g_tryAt < (ulong)MathMin(300, 10 * g_tries) * 1000)
      return;
   MqlTick q;
   if(!SymbolInfoTick(_Symbol, q) || q.bid <= 0.0 || q.ask <= 0.0)
      return;
   if(!MQLInfoInteger(MQL_TESTER) && (!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)))
     {
      g_note = "Algo-Trading ist aus – Signal wartet.";
      return;
     }
   g_note = "";
   g_trade.SetDeviationInPoints((ulong)MathMax(1.0, q.ask * MathMax(0.0, InpMaxSlip) / 100.0 / _Point));

   //--- Erst die Gegenposition schließen
   const int pos = Position();
   const bool wantLong = (g_want == WANT_LONG), entry = (wantLong || g_want == WANT_SHORT);
   if(pos != 0 && (g_want == WANT_FLAT || (wantLong ? pos < 0 : pos > 0)))
     {
      if(!CloseAll())
        {
         Failed("Schließen");
         return;
        }
      Report(StringFormat("%s geschlossen bei %s $ – %s", pos > 0 ? "Long" : "Short", RpUsd(pos > 0 ? q.bid : q.ask), g_reason));
     }
   if(!entry || (wantLong ? pos > 0 : pos < 0))
     {
      g_want = WANT_NONE;
      return;
     }

   //--- Einstieg nur mit aktuellen Daten und normalem Spread
   const int age = RpDay(TimeCurrent()) - g_data.LastDay();
   if(age > InpMaxAge && InpManualRp <= 0.0)
     {
      g_note = "Realized Price ist " + (string)age + " Tage alt – kein Einstieg.";
      return;
     }
   if(InpMaxSpread > 0.0 && (q.ask - q.bid) / q.bid * 100.0 > InpMaxSpread)
     {
      g_note = "Spread zu groß – Einstieg wartet.";
      return;
     }
   const double price = (wantLong ? q.ask : q.bid);
   const double sl = (InpStopOn ? StopPrice(wantLong, price) : 0.0);
   const double lots = Lots(wantLong, price, sl);
   if(lots <= 0.0)
     {
      g_want = WANT_NONE;                                // Grund steht in g_note
      Print("Realized Price EA: ", g_note);
      return;
     }
   if(!(wantLong ? g_trade.Buy(lots, _Symbol, 0.0, sl, 0.0, InpComment) : g_trade.Sell(lots, _Symbol, 0.0, sl, 0.0, InpComment)) ||
      (g_trade.ResultRetcode() != TRADE_RETCODE_DONE && g_trade.ResultRetcode() != TRADE_RETCODE_PLACED))
     {
      Failed(wantLong ? "Kauf" : "Verkauf");
      return;
     }
   g_want = WANT_NONE;
   g_tries = 0;
   Report(StringFormat("%s %s Lot bei %s $ – %s (Realized Price %s $)", wantLong ? "Long" : "Short", DoubleToString(lots, 2), RpUsd(g_trade.ResultPrice() > 0.0 ? g_trade.ResultPrice() : price), g_reason, RpUsd(g_last.rp)));
  }

void Failed(const string what)
  {
   g_tries++;
   g_tryAt = GetTickCount64();
   g_note = what + " abgelehnt: " + g_trade.ResultRetcodeDescription() + " – neuer Versuch folgt.";
   if(g_tries <= 3 || g_tries % 20 == 0)
      Print("Realized Price EA: ", g_note);
  }

void Report(const string msg)
  {
   if(MQLInfoInteger(MQL_OPTIMIZATION))
      return;
   Print("Realized Price EA: ", msg);
   if(InpPush && !MQLInfoInteger(MQL_TESTER))
      SendNotification("Realized Price EA " + _Symbol + ": " + msg);
  }

bool CloseAll(void)
  {
   bool ok = true;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
     {
      const ulong ticket = PositionGetTicket(i);
      if(ticket > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic)
         ok = (g_trade.PositionClose(ticket) && g_trade.ResultRetcode() == TRADE_RETCODE_DONE && ok);
     }
   return(ok);
  }

double StopPrice(const bool isLong, const double price)
  {
   const double tick = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE), _Point);
   const double raw = price * (isLong ? 1.0 - InpStopPct / 100.0 : 1.0 + InpStopPct / 100.0);
   return(NormalizeDouble(MathRound(raw / tick) * tick, _Digits));
  }

double Lots(const bool isLong, const double price, const double sl)
  {
   const double step = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP), vmin = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), vmax = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);
   const double tickVal = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE), tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   const double equity = AccountInfoDouble(ACCOUNT_EQUITY);
   if(step <= 0.0 || tickVal <= 0.0 || tickSize <= 0.0)
     {
      g_note = "Symboldaten fehlen, kein Einstieg.";
      return(0.0);
     }
   double lots = InpLots;
   if(InpSizeMode == RP_SIZE_EQUITY)
      lots = equity * InpSizePct / 100.0 / (price / tickSize * tickVal);          // Gegenwert = Anteil vom Kapital
   if(InpSizeMode == RP_SIZE_RISK)
      lots = equity * InpRiskPct / 100.0 / (MathAbs(price - sl) / tickSize * tickVal);
   lots = MathMin(vmax, NormalizeDouble(MathFloor(lots / step + 1e-9) * step, 8));
   if(lots < vmin)
     {
      g_note = StringFormat("Kapital zu klein: nötig sind mindestens %s Lot (%s $).", DoubleToString(vmin, 2), RpUsd(vmin * price / tickSize * tickVal));
      return(0.0);
     }
   double margin = 0.0;
   if(OrderCalcMargin(isLong ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lots, price, margin) && margin > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
     {
      g_note = "Zu wenig freie Margin für " + DoubleToString(lots, 2) + " Lot.";
      return(0.0);
     }
   return(lots);
  }

//+------------------------------------------------------------------+
//| Info-Tafel                                                       |
//+------------------------------------------------------------------+
void DrawPanel(void)
  {
   g_uiAt = GetTickCount64();
   const double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   const int day = MathMin(g_data.LastDay(), RpDay(TimeCurrent()) - MathMax(0, InpLag));       // neuester Tageswert
   const double rp = g_data.Rp(day);
   static const string mode[3] = {"RP-Kreuzung", "RP-Kreuzung + Score-Filter", "Score-Schwelle"};
   g_panel.Begin();
   g_panel.Wide("Realized Price EA v1 · " + mode[(int)InpEntry] + (InpShort ? " · Long/Short" : " · nur Long"), RP_C_HEAD, RP_C_TXT);
   g_panel.Row("Signale", RpTfName(g_tf), "", "", "");
   g_panel.Row("Realized Price", g_nScores > 0 ? RpUsd(rp) + " $ (Stand " + RpDateDe(RpDayTime(day)) + ")" : "lade Kurse …", "", "", "");
   if(g_nScores > 0)
     {
      g_panel.Row("BTC", RpUsd(bid) + " $" + (RpHas(rp) && rp > 0.0 ? " (" + RpPct(bid / rp - 1.0) + ")" : ""), "", "", "");
      g_panel.Row("Lage", g_state.state == 1 ? "über dem Realized Price" : g_state.state == -1 ? "unter dem Realized Price" : "–", "", "", "");
      g_panel.Row("Boden-Score (berechnet)", RpNum(g_last.score, 0) + " %", "", "", "");
      g_panel.Row("Letztes Signal", g_sig.t > 0 ? (g_sig.buy ? "BUY " : "SELL ") + RpDateDe(g_sig.t) + " bei " + RpUsd(g_sig.close) + " $" : "noch keins", "", "", "");
     }
   double lots = 0.0, profit = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
      if(PositionGetTicket(i) > 0 && PositionGetString(POSITION_SYMBOL) == _Symbol && PositionGetInteger(POSITION_MAGIC) == InpMagic)
        {
         lots += PositionGetDouble(POSITION_VOLUME) * (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY ? 1.0 : -1.0);
         profit += PositionGetDouble(POSITION_PROFIT) + PositionGetDouble(POSITION_SWAP);
        }
   g_panel.Row("Position", lots == 0.0 ? "keine" : StringFormat("%s %s Lot, %s %s", lots > 0.0 ? "LONG" : "SHORT", DoubleToString(MathAbs(lots), 2), RpNum(profit, 2), AccountInfoString(ACCOUNT_CURRENCY)), "", "", "");
   if(g_bar > 0)
      g_panel.Row("Nächste Prüfung", RpDateDe(NextBar()) + " " + TimeToString(NextBar(), TIME_MINUTES) + " (MT5-Zeit)", "", "", "");
   string note = g_note;
   if(note == "" && !MQLInfoInteger(MQL_TESTER) && (!TerminalInfoInteger(TERMINAL_TRADE_ALLOWED) || !MQLInfoInteger(MQL_TRADE_ALLOWED)))
      note = "Algo-Trading ist aus – der EA handelt nicht.";
   if(note == "" && g_updState == RP_UPD_URL)
      note = "Update: " + RP_HOST + " in MT5 erlauben (siehe Anleitung).";
   if(note == "" && g_updState == RP_UPD_ERROR && g_updFails > 3)
      note = g_updInfo;
   if(note != "")                                       // unten links sitzt das MT5-Symbol, deshalb rückt die Tafel dort höher
      g_panel.Wide("⚠ " + note, RP_C_BG, RP_C_WARN);
   if(g_panel.Draw(PFX + "TAFEL", InpPanelPos, 10, InpPanelPos == RP_LEFT_LOWER ? RpPx(62) : 20, MathMax(7, MathMin(14, InpPanelFont)), ""))
      ChartRedraw();
  }

datetime NextBar(void)
  {
   if(g_tf != PERIOD_MN1)
      return(g_bar + PeriodSeconds(g_tf));
   MqlDateTime x;
   TimeToStruct(g_bar, x);
   if(++x.mon > 12) { x.mon = 1; x.year++; }
   x.day = 1;
   return(StructToTime(x));
  }
//+------------------------------------------------------------------+
