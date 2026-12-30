//+------------------------------------------------------------------+
//| BTC_RealizedPrice_Kern_v1.mqh                                    |
//| Gemeinsamer Rechenkern von Indikator, EA und Update-Dienst       |
//|                                                                  |
//|  1) Tagesreihe Realized Price + Preis: ab 2010 fest eingebaut,   |
//|     neuere Tage aus Common\Files\BTC_RealizedPrice_Update.csv    |
//|  2) Puell Multiple, AHR999 und 200-Wochen-MA aus dieser Reihe    |
//|  3) Kreuzungs-Logik 1:1 wie im Pine-Skript (TradingView)         |
//|  4) Herunterladen neuer Tageswerte (nur EA und Dienst, denn      |
//|     Indikatoren dürfen in MT5 nicht ins Internet)                |
//|                                                                  |
//| Daten: Coin Metrics Community Data, Lizenz CC BY-NC 4.0          |
//|        https://creativecommons.org/licenses/by-nc/4.0/           |
//+------------------------------------------------------------------+
#ifndef BTC_REALIZEDPRICE_KERN_V1
#define BTC_REALIZEDPRICE_KERN_V1

#resource "BTC_RealizedPrice_Daten_v1.csv" as string RP_CSV

#define RP_UPDATEFILE  "BTC_RealizedPrice_Update.csv"
#define RP_HOST        "https://community-api.coinmetrics.io"
#define RP_SECDAY      86400
#define RP_GENESIS     14247      // 03.01.2009 (Genesis-Block) in Tagen seit 1970
#define RP_MAXCYCLES   64

//+------------------------------------------------------------------+
//| Kleine Helfer                                                    |
//+------------------------------------------------------------------+
bool   RpHas(const double v)          { return(v != EMPTY_VALUE); }
int    RpDay(const datetime t)        { return((int)((long)t / RP_SECDAY)); }
datetime RpDayTime(const int day)     { return((datetime)((long)day * RP_SECDAY)); }

//--- Manueller Wert: 0 = nicht eingetragen
double RpMan(const double v)          { return(v > 0.0 ? v : EMPTY_VALUE); }

string RpDateDe(const datetime t)
  {
   MqlDateTime x;
   TimeToStruct(t, x);
   return(StringFormat("%02d.%02d.%04d", x.day, x.mon, x.year));
  }

string RpDateIso(const int day)
  {
   string s = TimeToString(RpDayTime(day), TIME_DATE);
   StringReplace(s, ".", "-");
   return(s);
  }

//--- Zahl in deutscher Schreibweise: 49.330 oder 0,94
string RpNum(const double v, const int digits)
  {
   if(!RpHas(v) || !MathIsValidNumber(v))
      return("–");
   string s = DoubleToString(MathAbs(v), digits), frac = "";
   const int p = StringFind(s, ".");
   if(p >= 0)
     {
      frac = "," + StringSubstr(s, p + 1);
      s = StringSubstr(s, 0, p);
     }
   for(int i = StringLen(s) - 3; i > 0; i -= 3)
      s = StringSubstr(s, 0, i) + "." + StringSubstr(s, i);
   const bool zero = (StringToDouble(DoubleToString(MathAbs(v), digits)) == 0.0);
   return((v < 0.0 && !zero ? "-" : "") + s + frac);
  }

//--- Preis: ganze Dollar, bei kleinen Kursen mit Nachkommastellen
string RpUsd(const double v)          { return(RpNum(v, RpHas(v) && MathAbs(v) < 100.0 ? 2 : 0)); }

//--- Anteil als Prozent mit Vorzeichen: 0.123 -> +12,3 %
string RpPct(const double v)
  {
   if(!RpHas(v) || !MathIsValidNumber(v))
      return("–");
   return((v >= 0.0 ? "+" : "") + RpNum(v * 100.0, 1) + " %");
  }

//--- Blockbelohnung nach Halving-Schema (2028 geschätzt)
double RpReward(const int day)
  {
   const datetime t = RpDayTime(day);
   if(t < D'2012.11.28') return(50.0);
   if(t < D'2016.07.09') return(25.0);
   if(t < D'2020.05.11') return(12.5);
   if(t < D'2024.04.20') return(6.25);
   if(t < D'2028.04.15') return(3.125);
   return(1.5625);
  }

//--- Letzter Kalendertag einer Kerze (laufende Kerze: höchstens heute)
int RpEndDay(const datetime barOpen, const ENUM_TIMEFRAMES tf, const datetime now)
  {
   int d;
   if(tf == PERIOD_MN1)
     {
      MqlDateTime x;
      TimeToStruct(barOpen, x);
      x.day = 1;
      if(++x.mon > 12) { x.mon = 1; x.year++; }
      d = RpDay(StructToTime(x)) - 1;
     }
   else
      d = RpDay(barOpen + PeriodSeconds(tf) - 1);
   return(MathMin(d, MathMax(RpDay(now), RpDay(barOpen))));
  }

//--- Ist das ein Bitcoin-Symbol?
bool RpIsBtc(const string symbol)
  {
   string s = symbol;
   StringToUpper(s);
   return(StringFind(s, "BTC") >= 0 || StringFind(s, "XBT") >= 0 || StringFind(s, "BITCOIN") >= 0);
  }

string RpTfName(const ENUM_TIMEFRAMES tf)
  {
   switch(tf == PERIOD_CURRENT ? _Period : tf)
     {
      case PERIOD_MN1: return("1 Monat");
      case PERIOD_W1:  return("1 Woche");
      case PERIOD_D1:  return("1 Tag");
     }
   return(StringSubstr(EnumToString(tf == PERIOD_CURRENT ? _Period : tf), 7));
  }

//+------------------------------------------------------------------+
//| Tagesreihe: Realized Price und Preis                             |
//+------------------------------------------------------------------+
class CRpData
  {
private:
   int               m_first;       // erster Tag (Tage seit 1970)
   int               m_nRp;         // Anzahl Tage mit Realized Price
   int               m_nPx;         // Anzahl Tage mit Preis (inkl. Verlängerung mit Broker-Kursen)
   int               m_builtin;     // letzter fest eingebauter Tag
   int               m_week0;       // laufende Nummer der ersten Woche (Mo-So)
   double            m_manual;      // von Hand eingetragener Realized Price für Tage ohne Daten
   double            m_rp[];
   double            m_px[];
   double            m_sRev[];      // Präfixsumme: Tages-Emission in USD
   double            m_sLog[];      // Präfixsumme: ln(Preis)
   double            m_sWk[];       // Präfixsumme: Wochenschlusskurse (Sonntag UTC)
   datetime          m_fileTime;

   void              BuildSums(void);
   static datetime   FileTime(void)
     {
      ResetLastError();
      const long t = FileGetInteger(RP_UPDATEFILE, FILE_MODIFY_DATE, true);
      ResetLastError();
      return(t > 0 ? (datetime)t : 0);
     }

public:
                     CRpData(void) : m_first(0), m_nRp(0), m_nPx(0), m_builtin(0), m_week0(0), m_manual(0.0), m_fileTime(0) {}

   void              Manual(const double rp)  { m_manual = rp; }
   bool              Load(void);
   void              Set(const int day, const double rp, const double px);
   void              AddText(string text);
   bool              Extend(const string symbol, const int today);
   bool              FileChanged(void) const  { return(FileTime() != m_fileTime); }
   int               FirstDay(void) const     { return(m_first); }
   int               LastDay(void) const      { return(m_first + m_nRp - 1); }
   int               BuiltinDay(void) const   { return(m_builtin); }
   double            RpRaw(const int day) const { return(m_rp[day - m_first]); }
   double            PxRaw(const int day) const { return(m_px[day - m_first]); }
   double            Rp(const int day) const;
   void              Calc(const int day, const double close, double &puell, double &ahr, double &ma200w) const;
  };

//--- Einen Tag eintragen; Lücken werden mit dem letzten Wert gefüllt
void CRpData::Set(const int day, const double rp, const double px)
  {
   if(rp <= 0.0 || px <= 0.0 || !MathIsValidNumber(rp) || !MathIsValidNumber(px))
      return;
   if(m_nRp == 0)
      m_first = day;
   const int i = day - m_first;
   if(i < 0 || i > 40000)
      return;
   if(i >= m_nRp)
     {
      if(ArrayResize(m_rp, i + 1, 1024) < 0 || ArrayResize(m_px, i + 1, 1024) < 0)
         return;
      for(int k = m_nRp; k < i; k++)
        {
         m_rp[k] = m_rp[m_nRp - 1];
         m_px[k] = m_px[m_nRp - 1];
        }
      m_nRp = i + 1;
      m_nPx = m_nRp;
     }
   m_rp[i] = rp;
   m_px[i] = px;
  }

//--- Zeilen "2026-12-28;49329.88;48938.6" lesen; alles andere (Kommentare) wird übergangen
void CRpData::AddText(string text)
  {
   string line[], f[];
   const int n = StringSplit(text, '\n', line);
   for(int i = 0; i < n; i++)
     {
      if(StringLen(line[i]) < 14 || StringGetCharacter(line[i], 0) != '2' || StringSplit(line[i], ';', f) < 3 || StringLen(f[0]) != 10)
         continue;
      StringReplace(f[0], "-", ".");
      Set(RpDay(StringToTime(f[0])), StringToDouble(f[1]), StringToDouble(f[2]));
     }
  }

bool CRpData::Load(void)
  {
   m_nRp = 0;
   m_nPx = 0;
   AddText(RP_CSV);
   m_builtin = LastDay();
   m_fileTime = FileTime();
   if(m_fileTime > 0)
     {
      const int h = FileOpen(RP_UPDATEFILE, FILE_READ | FILE_TXT | FILE_ANSI | FILE_COMMON | FILE_SHARE_READ | FILE_SHARE_WRITE);
      if(h != INVALID_HANDLE)
        {
         string text = "";
         while(!FileIsEnding(h))
            text += FileReadString(h) + "\n";
         FileClose(h);
         AddText(text);
        }
      else
         m_fileTime = 0;            // gerade gesperrt: beim nächsten Prüfen erneut versuchen
     }
   BuildSums();
   return(m_nRp > 0);
  }

//--- Preisreihe bis gestern mit den Tagesschlusskursen des Brokers verlängern.
//    So stimmen Puell, AHR999 und 200W-MA auch dann, wenn länger kein Update lief.
//    Rückgabe false = Broker-Kurse sind noch nicht geladen (später erneut versuchen).
bool CRpData::Extend(const string symbol, const int today)
  {
   if(m_nRp == 0)
      return(true);
   const int need = today - m_first;                 // Preise für die Tage vor heute
   m_nPx = m_nRp;
   if(need <= m_nPx)
     {
      BuildSums();
      return(true);
     }
   if(ArrayResize(m_px, need, 1024) < 0)
      return(false);
   for(int k = m_nPx; k < need; k++)
      m_px[k] = EMPTY_VALUE;
   MqlRates r[];
   ResetLastError();
   const int n = CopyRates(symbol, PERIOD_D1, RpDayTime(m_first + m_nPx), RpDayTime(today) - 1, r);
   for(int k = 0; k < n; k++)
     {
      const int i = RpDay(r[k].time) - m_first;
      if(i >= m_nPx && i < need && r[k].close > 0.0)
         m_px[i] = r[k].close;
     }
   for(int k = m_nPx; k < need; k++)
      if(!RpHas(m_px[k]))
         m_px[k] = m_px[k - 1];
   m_nPx = need;
   BuildSums();
   return(n > 0);
  }

void CRpData::BuildSums(void)
  {
   ArrayResize(m_sRev, m_nPx);
   ArrayResize(m_sLog, m_nPx);
   if(m_nPx == 0)
      return;
   m_week0 = (m_first + 3) / 7;                      // Tag 0 (01.01.1970) war ein Donnerstag
   ArrayResize(m_sWk, (m_first + m_nPx - 1 + 3) / 7 - m_week0 + 1);
   double rev = 0.0, lg = 0.0, wk = 0.0;
   for(int i = 0; i < m_nPx; i++)
     {
      const int day = m_first + i;
      rev += 144.0 * RpReward(day) * m_px[i];
      lg  += MathLog(m_px[i]);
      m_sRev[i] = rev;
      m_sLog[i] = lg;
      if((day + 3) % 7 == 6)                         // Sonntag = Wochenschluss
        {
         wk += m_px[i];
         m_sWk[(day + 3) / 7 - m_week0] = wk;
        }
     }
  }

//--- Realized Price eines Tages; nach dem letzten bekannten Tag gilt der letzte (oder der manuelle) Wert
double CRpData::Rp(const int day) const
  {
   const int i = day - m_first;
   if(i < 0 || m_nRp == 0)
      return(EMPTY_VALUE);
   if(i < m_nRp)
      return(m_rp[i]);
   return(m_manual > 0.0 ? m_manual : m_rp[m_nRp - 1]);
  }

//--- Berechnete Zyklus-Indikatoren für eine Kerze, die am Tag "day" mit "close" endet
void CRpData::Calc(const int day, const double close, double &puell, double &ahr, double &ma200w) const
  {
   puell = ahr = ma200w = EMPTY_VALUE;
   const int i = day - m_first;
   if(i < 1 || i > m_nPx || close <= 0.0)
      return;
   //--- Puell Multiple (Näherung): Tages-Emission in USD / Mittel über 365 Tage
   if(i >= 364)
     {
      const double rev = 144.0 * RpReward(day) * close;
      puell = rev / ((m_sRev[i - 1] - (i >= 365 ? m_sRev[i - 365] : 0.0) + rev) / 365.0);
     }
   //--- AHR999 = (Preis / geometrisches 200-Tage-Mittel) x (Preis / Wachstumsbewertung)
   if(i >= 199)
     {
      const double gma = MathExp((m_sLog[i - 1] - (i >= 200 ? m_sLog[i - 200] : 0.0) + MathLog(close)) / 200.0);
      const double growth = MathPow(10.0, 5.84 * MathLog10((double)(day - RP_GENESIS)) - 17.01);
      ahr = (close / gma) * (close / growth);
     }
   //--- 200-Wochen-MA: 199 abgeschlossene Wochen (Mo-So) + aktueller Kurs
   const int w = (day + 3) / 7 - m_week0;
   if(w >= 199)
      ma200w = (m_sWk[w - 1] - (w >= 200 ? m_sWk[w - 200] : 0.0) + close) / 200.0;
  }

//+------------------------------------------------------------------+
//| Kreuzungen, Phasen und bestätigte Signale (wie im Pine-Skript)   |
//+------------------------------------------------------------------+
struct SRpCycle
  {
   datetime          start;         // Beginn der Phase unter dem Realized Price
   double            days;
   double            dd;            // tiefster Stand unter dem Realized Price
  };

struct SRpState
  {
   int               state;         // 1 = über RP, -1 = unter RP, 0 = noch unbekannt
   datetime          phaseStart;
   double            phaseMinDev;
   int               bullCross, bearCross;
   int               bullSust, bullShort;   // Über-RP-Phasen länger / kürzer als N Tage
   int               bearSust, bearShort;   // nachhaltige Brüche / kurze Dips unter RP
   double            worstDD;
   bool              upPend, dnPend;
   datetime          upTime, dnTime;
   int               nCyc;
   SRpCycle          cyc[RP_MAXCYCLES];

   void              Reset(void)
     {
      state = bullCross = bearCross = bullSust = bullShort = bearSust = bearShort = nCyc = 0;
      phaseStart = upTime = dnTime = 0;
      phaseMinDev = worstDD = EMPTY_VALUE;
      upPend = dnPend = false;
     }
  };

void RpStep(SRpState &s, const datetime t, const double low, const double close, const double rp,
            const int sustainDays, const int confirmDays, bool &buy, bool &sell)
  {
   const bool valid   = (RpHas(rp) && rp > 0.0);
   const bool crossUp = (valid && s.state == -1 && close > rp);
   const bool crossDn = (valid && s.state ==  1 && close < rp);
   const double dev   = (valid ? low / rp - 1.0 : 0.0);
   const double days  = (double)(t - s.phaseStart) / RP_SECDAY;

   if(valid && s.state == 0)
     {
      s.state = (close >= rp ? 1 : -1);
      s.phaseStart = t;
      s.phaseMinDev = MathMin(0.0, dev);
     }
   else if(crossUp)
     {
      //--- Ende einer Phase unter dem RP: kurzer Dip oder nachhaltiger Bruch?
      s.bullCross++;
      if(days > sustainDays)
        {
         s.bearSust++;
         if(s.nCyc == RP_MAXCYCLES)
           {
            for(int k = 1; k < RP_MAXCYCLES; k++)
               s.cyc[k - 1] = s.cyc[k];
            s.nCyc--;
           }
         s.cyc[s.nCyc].start = s.phaseStart;
         s.cyc[s.nCyc].days  = days;
         s.cyc[s.nCyc].dd    = s.phaseMinDev;
         s.nCyc++;
         s.worstDD = (RpHas(s.worstDD) ? MathMin(s.worstDD, s.phaseMinDev) : s.phaseMinDev);
        }
      else
         s.bearShort++;
      s.state = 1;
      s.phaseStart = t;
      s.phaseMinDev = EMPTY_VALUE;
     }
   else if(crossDn)
     {
      s.bearCross++;
      if(days > sustainDays)
         s.bullSust++;
      else
         s.bullShort++;
      s.state = -1;
      s.phaseStart = t;
      s.phaseMinDev = MathMin(0.0, dev);
     }
   else if(valid && s.state == -1)
      s.phaseMinDev = MathMin(s.phaseMinDev, dev);

   //--- Bestätigung: Kreuzung muss X Tage Bestand haben (0 = sofort)
   buy = sell = false;
   if(crossUp) { s.upPend = true; s.upTime = t; s.dnPend = false; }
   if(crossDn) { s.dnPend = true; s.dnTime = t; s.upPend = false; }
   if(s.upPend && valid && close > rp && (double)(t - s.upTime) / RP_SECDAY >= confirmDays)
     {
      buy = true;
      s.upPend = false;
     }
   if(s.dnPend && valid && close < rp && (double)(t - s.dnTime) / RP_SECDAY >= confirmDays)
     {
      sell = true;
      s.dnPend = false;
     }
  }

//+------------------------------------------------------------------+
//| Neue Tageswerte laden (nur EA und Dienst)                        |
//+------------------------------------------------------------------+
enum ENUM_RP_UPDATE
  {
   RP_UPD_CURRENT,        // schon aktuell
   RP_UPD_NEW,            // neue Tage gespeichert
   RP_UPD_WAIT,           // Wert von gestern noch nicht veröffentlicht
   RP_UPD_URL,            // Adresse in MT5 nicht erlaubt
   RP_UPD_ERROR           // Netz- oder Datenfehler
  };

ENUM_RP_UPDATE RpUpdate(string &info)
  {
   CRpData d;
   d.Load();
   const int gestern = RpDay(TimeGMT()) - 1;
   const int vorher  = d.LastDay();
   if(vorher >= gestern)
     {
      info = "Realized Price ist aktuell (Stand " + RpDateDe(RpDayTime(vorher)) + ").";
      return(RP_UPD_CURRENT);
     }
   const string url = RP_HOST + "/v4/timeseries/asset-metrics?assets=btc&metrics=CapMVRVCur,PriceUSD&frequency=1d&format=csv&page_size=10000&start_time="
                      + RpDateIso(vorher - 7);
   char post[], res[];
   string head;
   ResetLastError();
   const int code = WebRequest("GET", url, "", 15000, post, res, head);
   const int err = GetLastError();
   if(code < 100 || code > 599)                      // kein HTTP-Code: Aufruf ist schon in MT5 gescheitert
     {
      if(err == 4014)
        {
         info = "MT5 darf die Adresse noch nicht aufrufen. Bitte einmal eintragen: Extras > Optionen > Experten > "
                "\"WebRequest für die folgende URLs erlauben\" anhaken und " + RP_HOST + " hinzufügen.";
         return(RP_UPD_URL);
        }
      info = "Keine Verbindung zu Coin Metrics (Fehler " + (string)err + ").";
      return(RP_UPD_ERROR);
     }
   if(code != 200)
     {
      info = "Coin Metrics antwortet mit Code " + (string)code + ".";
      return(RP_UPD_ERROR);
     }
   //--- Antwort: asset,time,CapMVRVCur,PriceUSD
   string line[], f[];
   const int n = StringSplit(CharArrayToString(res, 0, WHOLE_ARRAY, CP_UTF8), '\n', line);
   int cT = -1, cM = -1, cP = -1;
   for(int i = 0; i < n; i++)
     {
      StringTrimRight(line[i]);
      const int k = StringSplit(line[i], ',', f);
      if(cT < 0)
        {
         for(int c = 0; c < k; c++)
           {
            if(f[c] == "time")       cT = c;
            if(f[c] == "CapMVRVCur") cM = c;
            if(f[c] == "PriceUSD")   cP = c;
           }
         if(cT < 0 || cM < 0 || cP < 0)
           {
            info = "Unerwartete Antwort von Coin Metrics.";
            return(RP_UPD_ERROR);
           }
         continue;
        }
      if(k <= MathMax(cT, MathMax(cM, cP)))
         continue;
      const double mvrv = StringToDouble(f[cM]), px = StringToDouble(f[cP]);
      if(mvrv <= 0.0 || px <= 0.0)
         continue;                                   // Wert fehlt noch
      string iso = StringSubstr(f[cT], 0, 10);
      StringReplace(iso, "-", ".");
      const int day = RpDay(StringToTime(iso));
      const double rp = px / mvrv, alt = d.Rp(day);
      //--- Der Realized Price bewegt sich langsam: Ausreißer sind Datenfehler
      if(day < vorher - 8 || day > gestern + 1 || !RpHas(alt) || rp > alt * 1.3 || rp < alt * 0.7)
         continue;
      d.Set(day, rp, px);
     }
   if(d.LastDay() <= vorher)
     {
      info = "Noch kein neuer Tageswert veröffentlicht (Stand " + RpDateDe(RpDayTime(vorher)) + ").";
      return(RP_UPD_WAIT);
     }
   //--- Erst in eine Zwischendatei schreiben, dann austauschen
   const string tmp = "BTC_RealizedPrice_" + (string)GetTickCount64() + ".tmp";
   const int h = FileOpen(tmp, FILE_WRITE | FILE_TXT | FILE_ANSI | FILE_COMMON);
   if(h == INVALID_HANDLE)
     {
      info = "Datei kann nicht geschrieben werden (Fehler " + (string)GetLastError() + ").";
      return(RP_UPD_ERROR);
     }
   FileWriteString(h, "# Datum;RealizedPrice;Preis - Quelle: Coin Metrics Community Data (CC BY-NC 4.0)\r\n");
   for(int day = MathMax(d.FirstDay(), d.BuiltinDay() - 7); day <= d.LastDay(); day++)
      FileWriteString(h, RpDateIso(day) + ";" + DoubleToString(d.RpRaw(day), 4) + ";" + DoubleToString(d.PxRaw(day), 4) + "\r\n");
   FileClose(h);
   if(!FileMove(tmp, FILE_COMMON, RP_UPDATEFILE, FILE_COMMON | FILE_REWRITE))
     {
      info = "Datei kann nicht ersetzt werden (Fehler " + (string)GetLastError() + ").";
      FileDelete(tmp, FILE_COMMON);
      return(RP_UPD_ERROR);
     }
   info = "Realized Price aktualisiert: " + RpUsd(d.RpRaw(d.LastDay())) + " $ (Stand " + RpDateDe(RpDayTime(d.LastDay())) + ", "
          + (string)(d.LastDay() - vorher) + (d.LastDay() - vorher == 1 ? " neuer Tag)." : " neue Tage).");
   return(RP_UPD_NEW);
  }

#endif
