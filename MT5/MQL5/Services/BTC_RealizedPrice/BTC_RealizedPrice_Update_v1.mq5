//+------------------------------------------------------------------+
//| BTC_RealizedPrice_Update_v1.mq5  (Dienst)                        |
//| Holt jeden Tag den neuen Bitcoin Realized Price von Coin Metrics |
//| und legt ihn für Indikator und EA ab:                            |
//|   Common\Files\BTC_RealizedPrice_Update.csv                      |
//|                                                                  |
//| Einrichten (einmalig):                                           |
//|  1) Extras > Optionen > Experten: "WebRequest für die folgende   |
//|     URLs erlauben" anhaken und diese Adresse eintragen:          |
//|     https://community-api.coinmetrics.io                         |
//|  2) Navigator (Strg+N) > Dienste: Rechtsklick auf diesen Dienst  |
//|     > "Dienst starten" > OK                                      |
//| Danach startet der Dienst mit MT5 von allein. Er handelt nicht.  |
//|                                                                  |
//| Daten: Coin Metrics Community Data (CC BY-NC 4.0)                |
//+------------------------------------------------------------------+
#property service
#property copyright "VrilyaSS"
#property link      "https://github.com/VrilyaSSLuxion/BTC-RealizedPrice-CycleBottom-TradingView"
#property version   "1.00"
#property description "Lädt täglich den Bitcoin Realized Price für Indikator und EA"

#include <BTC_RealizedPrice/BTC_RealizedPrice_Kern_v1.mqh>

input int InpMinutes = 60;     // Prüfen alle ... Minuten (mindestens 10)

void OnStart()
  {
   ENUM_RP_UPDATE last = (ENUM_RP_UPDATE)-1;
   int fails = 0;
   while(!IsStopped())
     {
      //--- Direkt nach dem Start von MT5 ist das Netz oft noch nicht bereit
      for(int i = 0; i < 120 && !IsStopped() && !TerminalInfoInteger(TERMINAL_CONNECTED); i++)
         Sleep(1000);
      string info;
      const ENUM_RP_UPDATE r = RpUpdate(info);
      //--- Nur Neues melden, damit das Protokoll nicht vollläuft
      if(r != last || r == RP_UPD_NEW)
         Print("BTC Realized Price: ", info);
      last = r;
      //--- Fehlt nur die Freigabe der Adresse oder das Netz, öfter nachsehen
      const bool failed = (r == RP_UPD_URL || r == RP_UPD_ERROR);
      fails = (failed ? fails + 1 : 0);
      const int sek = (!failed ? 60 * MathMax(10, InpMinutes) : fails <= 3 ? 20 : 120);
      for(int i = 0; i < sek && !IsStopped(); i++)
         Sleep(1000);
     }
  }
