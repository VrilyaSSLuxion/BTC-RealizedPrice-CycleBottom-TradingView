//+------------------------------------------------------------------+
//| BTC_RealizedPrice_v1.mq5                                         |
//| BTC Realized Price - Multi-Source-Dashboard & Zyklus-Boden-Modell|
//| MT5-Version des TradingView-Indikators "RP Multi" (Pine v3)      |
//|                                                                  |
//| Für BTCUSD im Tages-, Wochen- oder Monatschart.                  |
//| Realized Price ab 2010 ist eingebaut. Neue Tage holt der Dienst  |
//| BTC_RealizedPrice_Update_v1 (Indikatoren dürfen in MT5 nicht     |
//| selbst ins Internet).                                            |
//|                                                                  |
//| Puffer für iCustom/CopyBuffer (EMPTY_VALUE = kein Wert):         |
//|    0 = Realized Price      1 = Support-Band    3 = 200-Wochen-MA |
//|   11 = BUY (Schlusskurs)  12 = SELL (Schlusskurs)                |
//|   13 = Boden-Score %      14 = MVRV  15 = Puell  16 = AHR999     |
//|   18 = Lage (1 = über, -1 = unter dem Realized Price)            |
//|                                                                  |
//| Daten: Coin Metrics Community Data (CC BY-NC 4.0)                |
//| Keine Anlageberatung.                                            |
//+------------------------------------------------------------------+
#property copyright "VrilyaSS"
#property link      "https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView"
#property version   "1.00"
#property description "Bitcoin Realized Price, 10 Zyklus-Indikatoren und Boden-Wahrscheinlichkeit"
#property description "BUY/SELL bei Kreuzung des Realized Price, Dashboard, Backtest der Kreuzungen"
#property description "Daten: Coin Metrics Community Data (CC BY-NC 4.0). Keine Anlageberatung."
#property indicator_chart_window
#property indicator_buffers 19
#property indicator_plots   17
#property indicator_type1   DRAW_LINE
#property indicator_type2   DRAW_LINE
#property indicator_type3   DRAW_LINE
#property indicator_type4   DRAW_LINE
#property indicator_type5   DRAW_LINE
#property indicator_type6   DRAW_LINE
#property indicator_type7   DRAW_LINE
#property indicator_type8   DRAW_LINE
#property indicator_type9   DRAW_LINE
#property indicator_type10  DRAW_LINE
#property indicator_type11  DRAW_LINE
#property indicator_type12  DRAW_NONE
#property indicator_type13  DRAW_NONE
#property indicator_type14  DRAW_NONE
#property indicator_type15  DRAW_NONE
#property indicator_type16  DRAW_NONE
#property indicator_type17  DRAW_NONE

#include <BTC_RealizedPrice/BTC_RealizedPrice_Kern_v1.mqh>
#include <BTC_RealizedPrice/BTC_RealizedPrice_Tafel_v1.mqh>

enum ENUM_RP_PAY
  {
   RP_FREE = 0,           // Free (kostenlos)
   RP_PAID = 1            // Paid (kostenpflichtig)
  };
enum ENUM_RP_ALERTMODE
  {
   RP_AT_CLOSE = 0,       // Bei Kerzenschluss (bestätigt)
   RP_AT_ONCE  = 1        // Sofort (kann wieder verschwinden)
  };

input group "=== Realized Price ==="
input int                InpLag         = 1;               // Verzug in Tagen (1 = nur veröffentlichte Werte, 0 = wie TradingView)
input bool               InpSmooth      = false;           // EMA-Glättung
input int                InpSmoothLen   = 30;              // EMA-Länge in Kerzen
input double             InpManualRp    = 0.0;             // Notfall: aktueller Realized Price von Hand, wenn kein Update läuft (0 = aus)

input group "=== Weitere Quellen von Hand (0 = leer) ==="
input double             InpGnRp        = 0.0;             // Glassnode: Realized Price in $
input ENUM_RP_PAY        InpGnType      = RP_PAID;         // Glassnode: Art
input double             InpCqRp        = 0.0;             // CryptoQuant: Realized Price in $
input ENUM_RP_PAY        InpCqType      = RP_PAID;         // CryptoQuant: Art
input double             InpCgRp        = 0.0;             // CoinGlass: Realized Price in $
input ENUM_RP_PAY        InpCgType      = RP_FREE;         // CoinGlass: Art
input double             InpBmRp        = 0.0;             // Bitcoin Magazine Pro: Realized Price in $
input ENUM_RP_PAY        InpBmType      = RP_FREE;         // Bitcoin Magazine Pro: Art

#include <BTC_RealizedPrice/BTC_RealizedPrice_Score_v1.mqh>

input group "=== Boden-Wahrscheinlichkeit ==="
input bool               InpScoreBg     = true;            // Hintergrund grün färben, wenn der Score erreicht ist
input double             InpScoreThr    = 60.0;            // Score-Schwelle in %

input group "=== Backtest der Kreuzungen ==="
input int                InpSustain     = 30;              // Nachhaltiger Bruch ab ... Tagen
input int                InpMaxCycles   = 5;               // Zyklen im Dashboard (0-8)

input group "=== BUY/SELL-Signale ==="
input bool               InpShowLabels  = true;            // BUY/SELL anzeigen
input bool               InpLabelInfo   = true;            // Datum und Preis dazuschreiben (wenn Platz ist)
input int                InpConfirm     = 0;               // Kreuzung muss ... Tage bestehen (0 = sofort)

input group "=== Darstellung ==="
input color              InpRpColor     = C'247,147,26';   // Realized Price: Farbe
input int                InpRpWidth     = 3;               // Realized Price: Stärke (1-5)
input bool               InpShowBand    = true;            // Support-Band anzeigen
input double             InpBandPct     = 75.0;            // Support-Band bei ... % des Realized Price
input bool               InpShowLevels  = true;            // 200-Wochen-MA und Mining-Kosten anzeigen
input bool               InpShowSrc     = false;           // Linien der einzelnen Quellen anzeigen
input bool               InpShowSthLth  = false;           // STH- und LTH-Realized-Price anzeigen
input int                InpRecent      = 120;             // Linien der Handwerte: letzte ... Kerzen

input group "=== Dashboard ==="
input bool               InpShowDash    = true;            // Dashboard anzeigen (Klick auf die Kopfzeile klappt es ein)
input ENUM_RP_CORNER     InpDashPos     = RP_LEFT_UPPER;   // Position
input int                InpDashFont    = 8;               // Schriftgröße (7-14)
input bool               InpShowBt      = true;            // Backtest-Zeilen anzeigen
input int                InpDashX       = 10;              // Abstand seitlich (Pixel)
input int                InpDashY       = 20;              // Abstand oben/unten (Pixel)

input group "=== Alarme: Wie? (alles standardmäßig aus) ==="
input bool               InpAlertPopup  = false;           // Popup-Fenster
input bool               InpAlertPush   = false;           // Push aufs Handy
input bool               InpAlertMail   = false;           // E-Mail
input bool               InpAlertSound  = false;           // Nur Ton
input string             InpSoundFile   = "alert.wav";     // Ton-Datei

input group "=== Alarme: Wofür? ==="
input ENUM_RP_ALERTMODE  InpAlertMode   = RP_AT_CLOSE;     // Zeitpunkt
input bool               InpAlertBuy    = true;            // BUY: Kurs kreuzt den Realized Price nach oben
input bool               InpAlertSell   = true;            // SELL: Kurs kreuzt den Realized Price nach unten
input bool               InpAlertScore  = true;            // Boden-Wahrscheinlichkeit erreicht die Schwelle

//--- Puffer ---------------------------------------------------------
double BufRp[], BufBand[], BufRaw[], BufMa[], BufMine[], BufGn[], BufCq[], BufCg[], BufBm[], BufSth[], BufLth[];
double BufBuy[], BufSell[], BufScore[], BufMvrv[], BufPuell[], BufAhr[], BufEma[], BufState[];

#define PFX       "BTCRP_"
#define C_GREEN   C'76,175,80'
#define C_RED     C'242,54,69'

struct SSignal
  {
   datetime          t;
   bool              buy;
   double            price, rp, edge;     // Schlusskurs, Realized Price, Tief bzw. Hoch der Kerze
   bool              info;                // zeigt gerade Datum und Preis
   bool              made;                // Bild mit Datum und Preis ist erzeugt
  };

CRpData  g_data;
CRpPanel g_dash;
CRpCanvas g_bg;
SRpState g_state;                         // Stand nach der letzten geschlossenen Kerze
SRpState g_live;                          // Stand einschließlich der laufenden Kerze
SRpScore g_score;                         // Score der laufenden Kerze
SSignal  g_sig[];
int      g_nSig = 0;
int      g_next = 0;                      // nächste noch nicht verarbeitete Kerze
int      g_total = 0;
int      g_lag, g_sustain, g_confirm, g_len;
int      g_extDay = 0, g_extTry = 0;      // Verlängerung der Preisreihe mit Broker-Kursen
int      g_infoW = 0;                     // Breite eines Labels mit Datum und Preis
bool     g_full = true, g_draw = true, g_folded = false, g_scoreHigh = false, g_scoreInit = false, g_uiPending = false;
bool     g_liveBuy = false, g_liveSell = false, g_onceBuy = false, g_onceSell = false, g_onceScore = false;
double   g_lastClose = 0.0, g_lastLow = 0.0, g_lastHigh = 0.0;
datetime g_lastTime = 0, g_firstTime = 0;
ulong    g_uiAt = 0, g_dashAt = 0, g_fileAt = 0, g_forceAt = 0;
string   g_bgKey = "", g_res[];

//+------------------------------------------------------------------+
void SetLine(const int plot, double &buf[], const string name, const color c, const int width, const bool visible)
  {
   SetIndexBuffer(plot, buf, INDICATOR_DATA);
   PlotIndexSetDouble(plot, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetString(plot, PLOT_LABEL, name);
   PlotIndexSetInteger(plot, PLOT_LINE_COLOR, c);
   PlotIndexSetInteger(plot, PLOT_LINE_WIDTH, width);
   PlotIndexSetInteger(plot, PLOT_SHOW_DATA, visible);
  }

int OnInit()
  {
   g_lag     = MathMax(0, InpLag);
   g_sustain = MathMax(1, InpSustain);
   g_confirm = MathMax(0, InpConfirm);
   g_len     = MathMax(1, InpSmoothLen);
   g_draw    = !(MQLInfoInteger(MQL_TESTER) && !MQLInfoInteger(MQL_VISUAL_MODE));

   SetLine(0,  BufRp,    "Realized Price",               InpRpColor,                       MathMax(1, MathMin(5, InpRpWidth)), true);
   SetLine(1,  BufBand,  "Support-Band",                 C'180,60,70',                     1, InpShowBand);
   SetLine(2,  BufRaw,   "Realized Price (ungeglättet)", RpMix(InpRpColor, clrGray, 0.5),  1, InpShowSrc && InpSmooth);
   SetLine(3,  BufMa,    "200-Wochen-MA",                C'224,64,251',                    2, InpShowLevels && InpWmaOn);
   SetLine(4,  BufMine,  "Mining-Produktionskosten",     C'253,216,53',                    2, InpShowLevels && InpMineOn && InpMineVal > 0.0);
   SetLine(5,  BufGn,    "Glassnode RP",                 C'0,188,212',                     1, InpShowSrc && InpGnRp > 0.0);
   SetLine(6,  BufCq,    "CryptoQuant RP",               C'33,150,243',                    1, InpShowSrc && InpCqRp > 0.0);
   SetLine(7,  BufCg,    "CoinGlass RP",                 C'0,137,123',                     1, InpShowSrc && InpCgRp > 0.0);
   SetLine(8,  BufBm,    "Bitcoin Magazine Pro RP",      C'156,39,176',                    1, InpShowSrc && InpBmRp > 0.0);
   SetLine(9,  BufSth,   "STH Realized Price",           C'0,230,118',                     1, InpShowSthLth && InpSthVal > 0.0);
   SetLine(10, BufLth,   "LTH Realized Price",           C'160,40,90',                     1, InpShowSthLth && InpLthRpVal > 0.0);
   SetLine(11, BufBuy,   "BUY",                          clrNONE,                          1, true);
   SetLine(12, BufSell,  "SELL",                         clrNONE,                          1, true);
   SetLine(13, BufScore, "Boden-Wahrscheinlichkeit %",   clrNONE,                          1, true);
   SetLine(14, BufMvrv,  "MVRV",                         clrNONE,                          1, true);
   SetLine(15, BufPuell, "Puell Multiple",               clrNONE,                          1, true);
   SetLine(16, BufAhr,   "AHR999",                       clrNONE,                          1, true);
   SetIndexBuffer(17, BufEma,   INDICATOR_CALCULATIONS);
   SetIndexBuffer(18, BufState, INDICATOR_CALCULATIONS);
   IndicatorSetInteger(INDICATOR_DIGITS, 2);
   IndicatorSetString(INDICATOR_SHORTNAME, "BTC Realized Price v1");

   g_data.Manual(InpManualRp);
   if(!g_data.Load())
     {
      Print("BTC Realized Price: eingebaute Daten konnten nicht gelesen werden.");
      return(INIT_FAILED);
     }
   g_folded = (GlobalVariableCheck(FoldVar()) && GlobalVariableGet(FoldVar()) > 0.5);
   g_full = true;
   if(g_draw)
     {
      CleanObjects();
      MakeLabel(LabelRes(-1), true,  "▲ BUY");
      MakeLabel(LabelRes(-2), false, "▼ SELL");
     }
   EventSetTimer(1);
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   EventKillTimer();
   if(!g_draw)
      return;
   g_dash.Hide();
   CleanObjects();
   g_bg.Free();
   ChartRedraw();
  }

string FoldVar(void) { return(PFX + "zu_" + (string)ChartID()); }

void CleanObjects(void)
  {
   ObjectsDeleteAll(0, PFX);
   for(int i = 0; i < ArraySize(g_res); i++)
      ResourceFree(g_res[i]);
   ArrayFree(g_res);
   g_bgKey = "";
  }

//+------------------------------------------------------------------+
//| Berechnung                                                       |
//+------------------------------------------------------------------+
//--- Aktuelle Serverzeit (vor dem ersten Tick: Zeit der letzten Kerze)
datetime Now(const datetime lastBar) { return(MathMax(TimeCurrent(), lastBar)); }

//--- Alle Werte einer Kerze in die Puffer schreiben
void CalcBar(const int i, const datetime t, const double close, const datetime now, const bool live, SRpScore &sc)
  {
   const int day = RpEndDay(t, _Period, now);
   const double raw = g_data.Rp(day - g_lag);
   double puell, ahr, ma;
   g_data.Calc(day, close, puell, ahr, ma);

   const double prev = (i > 0 ? BufEma[i - 1] : EMPTY_VALUE);
   const double a = 2.0 / (g_len + 1.0);
   BufEma[i]   = (!RpHas(raw) ? prev : !RpHas(prev) ? raw : a * raw + (1.0 - a) * prev);
   BufRp[i]    = (InpSmooth ? BufEma[i] : raw);
   BufRaw[i]   = (InpSmooth && InpShowSrc ? raw : EMPTY_VALUE);
   BufBand[i]  = (InpShowBand && RpHas(BufRp[i]) ? BufRp[i] * InpBandPct / 100.0 : EMPTY_VALUE);
   BufMa[i]    = (InpShowLevels && InpWmaOn ? ma : EMPTY_VALUE);
   BufMvrv[i]  = (RpHas(raw) && raw > 0.0 ? close / raw : EMPTY_VALUE);
   BufPuell[i] = puell;
   BufAhr[i]   = ahr;
   BufBuy[i]   = EMPTY_VALUE;
   BufSell[i]  = EMPTY_VALUE;

   RpScore(close, BufMvrv[i], puell, ma, ahr, live, sc);
   BufScore[i] = sc.score;
  }

//--- Linien der Handwerte nur über den letzten N Kerzen
void ManualLines(const int i, const bool on)
  {
   BufMine[i] = (on && InpShowLevels && InpMineOn ? RpMan(InpMineVal) : EMPTY_VALUE);
   BufGn[i]   = (on && InpShowSrc ? RpMan(InpGnRp) : EMPTY_VALUE);
   BufCq[i]   = (on && InpShowSrc ? RpMan(InpCqRp) : EMPTY_VALUE);
   BufCg[i]   = (on && InpShowSrc ? RpMan(InpCgRp) : EMPTY_VALUE);
   BufBm[i]   = (on && InpShowSrc ? RpMan(InpBmRp) : EMPTY_VALUE);
   BufSth[i]  = (on && InpShowSthLth ? RpMan(InpSthVal)   : EMPTY_VALUE);
   BufLth[i]  = (on && InpShowSthLth ? RpMan(InpLthRpVal) : EMPTY_VALUE);
  }

int OnCalculate(const int rates_total, const int prev_calculated, const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[], const long &volume[], const int &spread[])
  {
   if(rates_total < 2)
      return(0);
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);

   const int live = rates_total - 1;
   const datetime now = Now(time[live]);
   if(prev_calculated <= 0 || prev_calculated > rates_total || g_next > live || time[0] != g_firstTime)
      g_full = true;

   //--- Preisreihe einmal am Tag bis gestern verlängern; fehlen die Broker-Kurse noch, später neu rechnen
   const int today = RpDay(now);
   if(today != g_extDay)
     {
      g_extDay = today;
      g_extTry = (g_data.Extend(_Symbol, today) ? 0 : 10);
     }

   const bool full = g_full;
   if(full)
     {
      g_full = false;
      g_firstTime = time[0];
      g_next = 0;
      g_nSig = 0;
      g_state.Reset();
      ArrayInitialize(BufEma, EMPTY_VALUE);
      if(g_draw)
        {
         ObjectsDeleteAll(0, PFX + "S");
         ObjectDelete(0, PFX + "LIVE");
        }
     }

   //--- Geschlossene Kerzen: jede genau einmal
   SRpScore sc;
   const int from = g_next;
   for(; g_next < live; g_next++)
     {
      const int i = g_next;
      bool buy, sell;
      CalcBar(i, time[i], close[i], now, false, sc);
      RpStep(g_state, time[i], low[i], close[i], BufRp[i], g_sustain, g_confirm, buy, sell);
      BufState[i] = g_state.state;
      ManualLines(i, i >= live - InpRecent);
      if(buy)
        {
         BufBuy[i] = close[i];
         AddSignal(time[i], true, close[i], BufRp[i], low[i]);
        }
      if(sell)
        {
         BufSell[i] = close[i];
         AddSignal(time[i], false, close[i], BufRp[i], high[i]);
        }
      //--- Alarm nur für die eben geschlossene Kerze, nie für die Historie
      if(!full && i == live - 1)
        {
         if(InpAlertMode == RP_AT_CLOSE)
           {
            if(buy && InpAlertBuy)
               Notify("BUY", close[i], BufRp[i]);
            if(sell && InpAlertSell)
               Notify("SELL", close[i], BufRp[i]);
            RpScore(close[i], BufMvrv[i], BufPuell[i], MaOf(i, time[i], close[i], now), BufAhr[i], true, sc);
            CheckScore(sc.score, true);
           }
         g_onceBuy = g_onceSell = g_onceScore = false;
        }
     }
   if(!full && g_next > from)
      for(int i = MathMax(0, from - InpRecent - 1); i < live - InpRecent; i++)
         ManualLines(i, false);

   //--- Laufende Kerze: auf einer Kopie des Zustands auswerten
   CalcBar(live, time[live], close[live], now, true, g_score);
   ManualLines(live, true);
   g_live = g_state;
   RpStep(g_live, time[live], low[live], close[live], BufRp[live], g_sustain, g_confirm, g_liveBuy, g_liveSell);
   BufState[live] = g_live.state;
   if(g_liveBuy)
      BufBuy[live] = close[live];
   if(g_liveSell)
      BufSell[live] = close[live];
   if(!g_scoreInit)
     {
      g_scoreInit = true;
      g_scoreHigh = (RpHas(g_score.score) && g_score.score >= InpScoreThr);
     }
   if(InpAlertMode == RP_AT_ONCE && !full)
     {
      if(g_liveBuy && !g_onceBuy && InpAlertBuy)
         Notify("BUY", close[live], BufRp[live]);
      if(g_liveSell && !g_onceSell && InpAlertSell)
         Notify("SELL", close[live], BufRp[live]);
      g_onceBuy  = (g_onceBuy || g_liveBuy);
      g_onceSell = (g_onceSell || g_liveSell);
      if(CheckScore(g_score.score, !g_onceScore))
         g_onceScore = true;                            // höchstens eine Meldung je Kerze
     }

   g_total = rates_total;
   g_lastTime = time[live];
   g_lastClose = close[live];
   g_lastLow = low[live];
   g_lastHigh = high[live];
   if(g_draw)
     {
      if(full || GetTickCount64() - g_uiAt >= 250)
         UpdateUi(full);
      else
         g_uiPending = true;
     }
   return(rates_total);
  }

//--- 200-Wochen-MA auch dann liefern, wenn die Linie ausgeblendet ist
double MaOf(const int i, const datetime t, const double close, const datetime now)
  {
   double puell, ahr, ma;
   g_data.Calc(RpEndDay(t, _Period, now), close, puell, ahr, ma);
   return(ma);
  }

void OnTimer()
  {
   const ulong ms = GetTickCount64();
   //--- Broker-Kurse waren noch nicht geladen
   if(g_extTry > 0)
     {
      g_extTry--;
      if(g_data.Extend(_Symbol, g_extDay))
        {
         g_extTry = 0;
         g_full = true;
        }
     }
   //--- Neue Werte vom Update-Dienst
   if(ms - g_fileAt >= 15000)
     {
      g_fileAt = ms;
      if(g_data.FileChanged() && g_data.Load())
        {
         g_extDay = 0;
         g_full = true;
        }
     }
   //--- Neu rechnen, auch wenn gerade kein Tick kommt
   if(g_full && g_total > 0 && ms - g_forceAt >= 5000)
     {
      g_forceAt = ms;
      ChartSetSymbolPeriod(0, _Symbol, _Period);
     }
   if(g_draw && g_total > 0 && (g_uiPending || ViewKey() != g_bgKey))
      UpdateUi(false);
  }

void OnChartEvent(const int id, const long &lparam, const double &dparam, const string &sparam)
  {
   if(!g_draw || g_total == 0)
      return;
   if(id == CHARTEVENT_CHART_CHANGE)
      UpdateUi(false);
   if(id == CHARTEVENT_OBJECT_CLICK && g_dash.HeadHit(sparam, (int)lparam, (int)dparam))
     {
      g_folded = !g_folded;
      GlobalVariableSet(FoldVar(), g_folded ? 1.0 : 0.0);
      UpdateUi(true);
     }
  }

//+------------------------------------------------------------------+
//| Alarme                                                           |
//+------------------------------------------------------------------+
void Notify(const string what, const double price, const double rp)
  {
   Send(StringFormat("%s, %s: %s - Kurs %s $ %s Realized Price %s $", _Symbol, RpTfName(_Period), what, RpUsd(price),
                     what == "BUY" ? "steigt über" : "fällt unter", RpUsd(rp)));
  }

//--- Meldet, wenn der Score die Schwelle von unten erreicht; Rückgabe true = gemeldet
bool CheckScore(const double score, const bool allowed)
  {
   const bool high = (RpHas(score) && score >= InpScoreThr), send = (high && !g_scoreHigh && InpAlertScore && allowed);
   if(send)
      Send(StringFormat("%s, %s: Boden-Wahrscheinlichkeit erreicht %s %%", _Symbol, RpTfName(_Period), RpNum(score, 0)));
   g_scoreHigh = high;
   return(send);
  }

void Send(const string msg)
  {
   if(InpAlertPopup)
      Alert(msg);
   if(InpAlertSound)
      PlaySound(InpSoundFile);
   if(InpAlertPush)
      SendNotification(msg);
   if(InpAlertMail)
      SendMail("BTC Realized Price", msg);
  }

//+------------------------------------------------------------------+
//| BUY/SELL-Labels                                                  |
//+------------------------------------------------------------------+
string BarName(const datetime t, const bool kurz)
  {
   MqlDateTime x;
   TimeToStruct(t, x);
   static const string mon[12] = {"Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"};
   if(_Period == PERIOD_MN1)
      return(kurz ? StringFormat("%02d/%04d", x.mon, x.year) : mon[x.mon - 1] + " " + (string)x.year);
   if(kurz)
      return(RpDateDe(t));
   if(_Period == PERIOD_W1)
      return("Woche ab " + RpDateDe(t));
   return(RpDateDe(t) + (_Period < PERIOD_D1 ? StringFormat(" %02d:%02d", x.hour, x.min) : ""));
  }

//--- Name des Bildes: -1 = BUY, -2 = SELL, sonst eigenes Bild des Signals
string LabelRes(const int k)
  {
   return("::" + PFX + (k == -1 ? "BUY" : k == -2 ? "SELL" : "S" + (string)k) + "_" + (string)ChartID());
  }

//--- Kästchen mit Spitze wie in TradingView; Rückgabe = Breite in Pixeln
int MakeLabel(const string res, const bool buy, const string l1, const string l2 = "", const string l3 = "")
  {
   int w1 = 0, h1 = 0, w2 = 0, h2 = 0, w3 = 0, h3 = 0;
   TextSetFont("Segoe UI", -85, FW_BOLD);
   RpTextSize(l1, w1, h1);
   TextSetFont("Segoe UI", -80, FW_NORMAL);
   if(l2 != "")
      RpTextSize(l2, w2, h2);
   if(l3 != "")
      RpTextSize(l3, w3, h3);
   const int tip = RpPx(5), gap = RpPx(4);
   const int w = (MathMax(w1, MathMax(w2, w3)) + 2 * RpPx(6)) | 1, h = h1 + h2 + h3 + 2 * RpPx(2), mid = w / 2;
   const int y0 = (buy ? gap + tip : 0);
   CRpCanvas cv;
   if(!cv.Size(w, gap + tip + h))
      return(0);
   const uint c = ColorToARGB(buy ? C_GREEN : C_RED, 255);
   cv.Rect(1, y0, w - 2, y0 + h - 1, c);
   cv.Rect(0, y0 + 1, w - 1, y0 + h - 2, c);
   for(int k = 0; k < tip; k++)
      cv.Rect(mid - k, buy ? gap + k : h + tip - 1 - k, mid + k, buy ? gap + k : h + tip - 1 - k, c);
   TextSetFont("Segoe UI", -85, FW_BOLD);
   cv.Text(mid, y0 + RpPx(2), l1, clrWhite, TA_CENTER | TA_TOP);
   TextSetFont("Segoe UI", -80, FW_NORMAL);
   if(l2 != "")
      cv.Text(mid, y0 + RpPx(2) + h1, l2, clrWhite, TA_CENTER | TA_TOP);
   if(l3 != "")
      cv.Text(mid, y0 + RpPx(2) + h1 + h2, l3, clrWhite, TA_CENTER | TA_TOP);
   if(!cv.Upload(res))
      return(0);
   const int n = ArraySize(g_res);
   ArrayResize(g_res, n + 1, 64);
   g_res[n] = res;
   return(w);
  }

void ShowLabel(const string obj, const datetime t, const bool buy, const double edge, const string res, const string tip)
  {
   if(ObjectFind(0, obj) < 0)
     {
      if(!ObjectCreate(0, obj, OBJ_BITMAP, 0, t, edge))
         return;
      ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, obj, OBJPROP_BACK, false);
     }
   ObjectSetInteger(0, obj, OBJPROP_ANCHOR, buy ? ANCHOR_UPPER : ANCHOR_LOWER);
   ObjectSetString(0, obj, OBJPROP_BMPFILE, res);
   ObjectSetString(0, obj, OBJPROP_TOOLTIP, tip);
   ObjectMove(0, obj, 0, t, edge);
  }

string SignalTip(const bool buy, const datetime t, const double price, const double rp)
  {
   return((buy ? "BUY" : "SELL") + " - " + BarName(t, false) + "\nSchluss " + RpUsd(price) + " $\nRealized Price " + RpUsd(rp) + " $");
  }

void AddSignal(const datetime t, const bool buy, const double price, const double rp, const double edge)
  {
   if(ArrayResize(g_sig, g_nSig + 1, 128) <= g_nSig)
      return;
   SSignal s;
   s.t = t;
   s.buy = buy;
   s.price = price;
   s.rp = rp;
   s.edge = edge;
   s.info = s.made = false;
   g_sig[g_nSig] = s;
   if(g_draw && InpShowLabels)
      ShowLabel(PFX + "S" + (string)g_nSig, t, buy, edge, LabelRes(buy ? -1 : -2), SignalTip(buy, t, price, rp));
   g_nSig++;
  }

//--- Datum und Preis nur an Labels, neben denen genug Platz ist
void LabelDetails(const double barPx)
  {
   if(!InpShowLabels || !InpLabelInfo || g_nSig == 0)
      return;
   if(g_infoW == 0)
     {
      int w = 0, h = 0, w2 = 0;
      TextSetFont("Segoe UI", -80, FW_NORMAL);
      RpTextSize("00.00.0000", w, h);
      RpTextSize("000.000 $", w2, h);
      g_infoW = MathMax(w, w2) + 2 * RpPx(6) + RpPx(2);
     }
   for(int k = 0; k < g_nSig; k++)
     {
      bool room = true;
      for(int m = k - 2; m <= k + 2 && room; m += 4)
         if(m >= 0 && m < g_nSig)                       // BUY und SELL wechseln sich ab: Nachbar gleicher Art ist 2 weiter
            room = (MathAbs(iBarShift(_Symbol, _Period, g_sig[m].t) - iBarShift(_Symbol, _Period, g_sig[k].t)) * barPx >= g_infoW);
      if(room == g_sig[k].info)
         continue;
      if(room && !g_sig[k].made)
         g_sig[k].made = (MakeLabel(LabelRes(k), g_sig[k].buy, g_sig[k].buy ? "▲ BUY" : "▼ SELL", BarName(g_sig[k].t, true), RpUsd(g_sig[k].price) + " $") > 0);
      g_sig[k].info = room;
      ObjectSetString(0, PFX + "S" + (string)k, OBJPROP_BMPFILE, room && g_sig[k].made ? LabelRes(k) : LabelRes(g_sig[k].buy ? -1 : -2));
     }
  }

//+------------------------------------------------------------------+
//| Oberfläche                                                       |
//+------------------------------------------------------------------+
void UpdateUi(const bool force)
  {
   g_uiAt = GetTickCount64();
   g_uiPending = false;
   if(InpShowLabels && (g_liveBuy || g_liveSell))
      ShowLabel(PFX + "LIVE", g_lastTime, g_liveBuy, g_liveBuy ? g_lastLow : g_lastHigh, LabelRes(g_liveBuy ? -1 : -2),
                SignalTip(g_liveBuy, g_lastTime, g_lastClose, BufRp[g_total - 1]) + "\n(laufende Kerze, noch nicht bestätigt)");
   else
      ObjectDelete(0, PFX + "LIVE");
   const bool moved = (force || ViewKey() != g_bgKey);
   DrawBackground(force);
   //--- Die Tabelle folgt dem Kurs einmal pro Sekunde, das schont den Prozessor
   if(moved || g_uiAt - g_dashAt >= 1000)
     {
      g_dashAt = g_uiAt;
      DrawDash();
     }
   else
      g_uiPending = true;
   ChartRedraw();
  }

//--- Kennung des sichtbaren Ausschnitts: nur bei Änderung neu zeichnen
string ViewKey(void)
  {
   return(StringFormat("%d;%d;%d;%d;%d;%.8g;%.8g;%d;%d;%.8g", (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS), (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0),
                       (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR), (int)ChartGetInteger(0, CHART_VISIBLE_BARS), (int)ChartGetInteger(0, CHART_SCALE),
                       ChartGetDouble(0, CHART_PRICE_MAX, 0), ChartGetDouble(0, CHART_PRICE_MIN, 0), g_total,
                       (int)(RpHas(g_score.score) && g_score.score >= InpScoreThr), g_total > 0 && RpHas(BufRp[g_total - 1]) ? BufRp[g_total - 1] : 0.0));
  }

//--- Rote Zone zwischen Realized Price und Support-Band, grüne Streifen bei hohem Score.
//    Liegt als durchsichtige Fläche hinter den Kerzen.
void DrawBackground(const bool force)
  {
   const string key = ViewKey();
   if(!force && key == g_bgKey)
      return;
   g_bgKey = key;
   const int w = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS), h = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
   const int first = (int)ChartGetInteger(0, CHART_FIRST_VISIBLE_BAR), vis = (int)ChartGetInteger(0, CHART_VISIBLE_BARS);
   const double pmax = ChartGetDouble(0, CHART_PRICE_MAX, 0), pmin = ChartGetDouble(0, CHART_PRICE_MIN, 0);
   if(w < 10 || h < 10 || vis < 2 || first < 1 || first >= g_total || pmax <= pmin)
      return;
   //--- Lage der Kerzen in Pixeln: erste und letzte sichtbare Kerze messen
   const int i0 = g_total - 1 - first, i1 = MathMin(g_total - 1, i0 + vis - 1);
   int x0, x1, yTop, yBot;
   if(i1 <= i0 || !ChartTimePriceToXY(0, 0, iTime(_Symbol, _Period, first), pmax, x0, yTop) ||
      !ChartTimePriceToXY(0, 0, iTime(_Symbol, _Period, g_total - 1 - i1), pmin, x1, yBot))
      return;
   const double bar = (double)(x1 - x0) / (i1 - i0);
   if(bar <= 0.0 || yBot <= yTop)
      return;
   LabelDetails(bar);
   if(!InpShowBand && !InpScoreBg)
      return;
   if(!g_bg.Size(w, h))
      return;

   const uint cGreen = ColorToARGB(C_GREEN, 38), cRed = ColorToARGB(C_RED, 34), cBoth = ColorToARGB(RpMix(C_GREEN, C_RED, 0.45), 68);
   bool stripe[];
   ArrayResize(stripe, w);
   ArrayInitialize(stripe, false);
   if(InpScoreBg)
      for(int i = i0; i <= i1; i++)
        {
         if(!RpHas(BufScore[i]) || BufScore[i] < InpScoreThr)
            continue;
         int e = i;                                     // zusammenhängende Kerzen als ein Streifen
         while(e < i1 && RpHas(BufScore[e + 1]) && BufScore[e + 1] >= InpScoreThr)
            e++;
         const int a = (int)MathFloor(x0 + (i - i0 - 0.5) * bar), b = MathMax(a, (int)MathFloor(x0 + (e - i0 + 0.5) * bar) - 1);
         g_bg.Rect(a, 0, b, h - 1, cGreen);
         for(int x = MathMax(0, a); x <= MathMin(w - 1, b); x++)
            stripe[x] = true;
         i = e;
        }
   if(InpShowBand)
     {
      const double k = (yBot - yTop) / (pmax - pmin), q = InpBandPct / 100.0;
      for(int x = MathMax(0, x0); x <= MathMin(w - 1, x1); x++)
        {
         const double f = (x - x0) / bar;
         const int i = MathMin(i1 - 1, i0 + (int)f);
         if(i < 0 || !RpHas(BufRp[i]) || !RpHas(BufRp[i + 1]))
            continue;
         const double rp = BufRp[i] + (BufRp[i + 1] - BufRp[i]) * MathMin(1.0, f - (i - i0));
         const double y1 = yTop + (pmax - rp) * k, y2 = yTop + (pmax - rp * q) * k;
         if(y2 < 0 || y1 > h)
            continue;
         g_bg.Column(x, (int)MathMax(-1.0, y1), (int)MathMin(h, y2), stripe[x] ? cBoth : cRed);
        }
     }
   RpShowCanvas(g_bg, PFX + "BG", 0, 0, true);
  }

string StatusText(const bool on, const double s)  { return(!on ? "aus" : !RpHas(s) ? "n/a" : s == 1.0 ? "● AKTIV" : "○ inaktiv"); }
color  StatusColor(const bool on, const double s) { return(!on ? RP_C_OFF : !RpHas(s) ? RP_C_WARN : s == 1.0 ? RP_C_ON : RP_C_OFF); }

//--- Abstand eines Werts zur Schwelle, z. B. "Schw. <1,00 · -3,0 %"
string ThrText(const double v, const double thr, const string op, const int digits)
  {
   return("Schw. " + op + RpNum(thr, digits) + (!RpHas(v) || thr == 0.0 ? "" : " · " + RpPct(v / thr - 1.0)));
  }

void DashIndicator(const string name, const string value, const string type, const string dev, const bool on, const int sig, const string off = "")
  {
   string st = StatusText(on, g_score.sig[sig]);
   if(off != "" && on && g_score.sig[sig] == 0.0)
      st = off;
   g_dash.Row(name, value, type, dev, st, StatusColor(on, g_score.sig[sig]));
  }

void DrawDash(void)
  {
   if(!InpShowDash)
      return;
   BuildDash(g_folded);
   g_dash.Draw(PFX + "DASH", InpDashPos, InpDashX, DashY(), DashFont(), g_folded ? "[ + ]" : "[ – ]", !g_folded);
   if(g_dash.Fits())
      return;
   BuildDash(true);                                     // Fenster zu niedrig: nur die Kurzfassung
   g_dash.Draw(PFX + "DASH", InpDashPos, InpDashX, DashY(), DashFont(), "Fenster zu klein für alles");
  }

void BuildDash(const bool folded)
  {
   const int i = g_total - 1;
   const double c = g_lastClose, rp = BufRp[i], raw = (BufMvrv[i] > 0.0 && RpHas(BufMvrv[i]) ? c / BufMvrv[i] : EMPTY_VALUE);
   const datetime now = Now(g_lastTime);
   const int today = RpEndDay(g_lastTime, _Period, now), used = MathMin(today - g_lag, g_data.LastDay());
   const bool stale = (today - g_data.LastDay() > 2 && !MQLInfoInteger(MQL_TESTER));
   const double sc = g_score.score;

   g_dash.Begin();
   g_dash.Wide("₿ Realized Price · Multi-Source & Zyklus-Boden-Modell", RP_C_HEAD, RP_C_TXT);
   g_dash.Big("Boden-Wahrscheinlichkeit: " + (RpHas(sc) ? RpNum(sc, 0) + " %" : "–"), RpHas(sc) ? RpMix(RP_C_BAD, RP_C_ON, sc / 100.0) : RP_C_OFF, clrWhite);
   g_dash.Wide(StringFormat("%d von %d verfügbaren Signalen aktiv (gewichtet) · BTC %s $", g_score.active, g_score.avail, RpUsd(c)), RP_C_BG, RP_C_TXT);
   if(_Period < PERIOD_D1)
      g_dash.Wide("⚠ Bitte Tageschart (D1) oder höher verwenden.", RP_C_BG, RP_C_WARN);
   if(!RpIsBtc(_Symbol))
      g_dash.Wide("⚠ Der Indikator ist für BTC-Charts gedacht.", RP_C_BG, RP_C_WARN);
   else if(StringFind(SymbolInfoString(_Symbol, SYMBOL_CURRENCY_PROFIT), "USD") < 0)
      g_dash.Wide("⚠ Der Realized Price ist in US-Dollar, dieser Chart nicht.", RP_C_BG, RP_C_WARN);
   if(stale)
      g_dash.Wide("⚠ Realized Price vom " + RpDateDe(RpDayTime(g_data.LastDay())) + (InpManualRp > 0.0 ? " – danach gilt dein Handwert." : " – bitte den Update-Dienst starten."), RP_C_BG, RP_C_WARN);

   if(folded)
     {
      g_dash.Wide("Realized Price " + RpUsd(rp) + " $ · BTC " + (RpHas(rp) ? RpPct(c / rp - 1.0) : "–") + (g_live.state == 1 ? " (darüber)" : g_live.state == -1 ? " (darunter)" : ""),
                  RP_C_BG, g_live.state == 1 ? RP_C_ON : RP_C_BAD);
      return;
     }

   g_dash.Row("Quelle / Indikator", "Wert", "Typ", "Abw. BTC-Preis", "Status", RP_C_TXT, RP_C_HEAD);

   //--- Realized Price je Quelle, gruppiert Free -> Paid
   const string name[5]  = {"Coin Metrics", "Glassnode", "CryptoQuant", "CoinGlass", "Bitcoin Magazine Pro"};
   double val[5];
   val[0] = raw;
   val[1] = RpMan(InpGnRp);
   val[2] = RpMan(InpCqRp);
   val[3] = RpMan(InpCgRp);
   val[4] = RpMan(InpBmRp);
   ENUM_RP_PAY pay[5];
   pay[0] = RP_FREE;
   pay[1] = InpGnType;
   pay[2] = InpCqType;
   pay[3] = InpCgType;
   pay[4] = InpBmType;
   double sum = 0.0;
   int n = 0;
   for(int p = 0; p < 2; p++)
     {
      g_dash.Wide(p == 0 ? "Realized Price – kostenlos (Free)" : "Realized Price – kostenpflichtig (Paid)", RP_C_SEC, RP_C_TXT);
      for(int k = 0; k < 5; k++)
        {
         if((int)pay[k] != p)
            continue;
         const bool has = RpHas(val[k]);
         g_dash.Row(name[k], RpUsd(val[k]), p == 0 ? "Free" : "Paid", has ? RpPct(c / val[k] - 1.0) : "–",
                    k > 0 ? (has ? "manuell" : "manuell – leer") : !has ? "keine Daten" : (stale ? "alt: " : "Stand ") + StringSubstr(RpDateDe(RpDayTime(used)), 0, 6),
                    !has || (k == 0 && stale) ? RP_C_WARN : k > 0 ? RP_C_TXT : RP_C_ON);
         if(has)
           {
            sum += val[k];
            n++;
           }
        }
     }
   const double avg = (n > 0 ? sum / n : EMPTY_VALUE);
   g_dash.Row("Ø Realized Price (" + (string)n + (n == 1 ? " Quelle)" : " Quellen)"), RpUsd(avg), "Mix", RpHas(avg) ? RpPct(c / avg - 1.0) : "–",
              !RpHas(avg) ? "–" : c >= avg ? "BTC darüber" : "BTC darunter", !RpHas(avg) ? RP_C_OFF : c >= avg ? RP_C_ON : RP_C_BAD, RP_C_HEAD, clrWhite);

   //--- Zyklus-Indikatoren
   const double ma = MaOf(i, g_lastTime, c, now), mine = RpMan(InpMineVal), sth = RpMan(InpSthVal), lth = RpMan(InpLthRpVal);
   const double lthV = RpMan(InpLthVal), risk = RpMan(InpRiskVal), rhodl = RpMan(InpRhodlVal), rr = RpMan(InpRrVal);
   g_dash.Wide("Zyklus-Indikatoren (Boden-Signale)", RP_C_SEC, RP_C_TXT);
   DashIndicator("MVRV Ratio", RpNum(BufMvrv[i], 2), "Free · berechnet", ThrText(BufMvrv[i], InpMvrvThr, "<", 2), InpMvrvOn, RP_S_MVRV);
   DashIndicator("LTH-SOPR", RpNum(lthV, 2), "Paid · manuell", ThrText(lthV, InpLthThr, "<", 2), InpLthOn, RP_S_LTH);
   DashIndicator("Puell Multiple (≈)", RpNum(BufPuell[i], 2), "Free · berechnet", ThrText(BufPuell[i], InpPuellThr, "<", 2), InpPuellOn, RP_S_PUELL);
   DashIndicator("200-Wochen-MA", RpUsd(ma), "Free · berechnet", RpHas(ma) ? RpPct(c / ma - 1.0) : "–", InpWmaOn, RP_S_WMA);
   DashIndicator("Mining-Produktionskosten", RpUsd(mine), "Free · manuell", RpHas(mine) ? RpPct(c / mine - 1.0) : "–", InpMineOn, RP_S_MINE);
   DashIndicator("AHR999 Index", RpNum(BufAhr[i], 2), "Free · berechnet", ThrText(BufAhr[i], InpAhrThr, "<", 2), InpAhrOn, RP_S_AHR);
   DashIndicator("On-Chain Risk Indicator", RpNum(risk, 3), "Free · manuell", ThrText(risk, InpRiskThr, "<", 2), InpRiskOn, RP_S_RISK);
   DashIndicator("RHODL Ratio", RpNum(rhodl, 1), "Free · manuell", ThrText(rhodl, InpRhodlThr, InpRhodlDir == RP_ABOVE ? ">" : "<", 2), InpRhodlOn, RP_S_RHODL);
   DashIndicator("STH/LTH RP Crossover", RpHas(sth) && RpHas(lth) ? RpUsd(sth) + " / " + RpUsd(lth) : "–", "Paid · manuell",
                 RpHas(sth) && RpHas(lth) ? "STH vs LTH " + RpPct(sth / lth - 1.0) : "Werte eintragen", InpSlOn, RP_S_SL, "○ ausstehend");
   DashIndicator("Reserve Risk", RpNum(rr, 4), "Free · manuell", ThrText(rr, InpRrThr, "<", 4), InpRrOn, RP_S_RR);

   //--- Backtest & Zyklus-Analyse
   if(InpShowBt)
     {
      const string runs = (g_live.phaseStart > 0 ? "läuft: " + RpNum((double)(g_lastTime - g_live.phaseStart) / RP_SECDAY, 0) + " T" : "");
      g_dash.Wide("Backtest · Realized-Price-Kreuzungen (Schwelle " + (string)g_sustain + " Tage)", RP_C_SEC, RP_C_TXT, true);
      g_dash.Row("Bull-Signale (↑ über RP)", (string)g_live.bullCross, "gesamt", StringFormat("nachhaltig %d · kurz %d", g_live.bullSust, g_live.bullShort), g_live.state == 1 ? runs : "", RP_C_ON, RP_C_BG, RP_C_TXT, true);
      g_dash.Row("Bear-Signale (↓ unter RP)", (string)g_live.bearCross, "gesamt", StringFormat("Bruch %d · Dip %d", g_live.bearSust, g_live.bearShort), g_live.state == -1 ? runs : "", RP_C_BAD, RP_C_BG, RP_C_TXT, true);
      g_dash.Row("Aktueller Abstand zum RP", RpHas(rp) ? RpPct(c / rp - 1.0) : "–", "", g_live.state == -1 ? "akt. Max-DD " + RpPct(g_live.phaseMinDev) : "",
                 g_live.state == 1 ? "über RP" : g_live.state == -1 ? "unter RP" : "–", g_live.state == 1 ? RP_C_ON : RP_C_BAD, RP_C_BG, RP_C_TXT, true);
      g_dash.Row("Tiefster Drawdown unter RP", RpPct(g_live.worstDD), "alle Zyklen", "", "", RP_C_TXT, RP_C_BG, RP_C_TXT, true);
      for(int k = g_live.nCyc - 1; k >= MathMax(0, g_live.nCyc - MathMin(8, InpMaxCycles)); k--)
         g_dash.Row("Zyklus ab " + RpDateDe(g_live.cyc[k].start), RpPct(g_live.cyc[k].dd), "Max-DD", RpNum(g_live.cyc[k].days, 0) + " Tage unter RP", "Bruch", RP_C_BAD, RP_C_BG, RP_C_TXT, true);
     }
  }

int DashFont(void) { return(MathMax(7, MathMin(14, InpDashFont))); }

//--- Platz lassen für das Handelsfeld (oben links) und das MT5-Symbol (unten links)
int DashY(void)
  {
   if(InpDashPos == RP_LEFT_UPPER && ChartGetInteger(0, CHART_SHOW_ONE_CLICK))
      return(InpDashY + RpPx(70));
   return(InpDashY + (InpDashPos == RP_LEFT_LOWER ? RpPx(42) : 0));
  }
//+------------------------------------------------------------------+
