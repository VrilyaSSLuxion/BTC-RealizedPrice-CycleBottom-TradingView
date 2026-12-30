//+------------------------------------------------------------------+
//| BTC_RealizedPrice_Score_v1.mqh                                   |
//| Die 10 Zyklus-Indikatoren und die Boden-Wahrscheinlichkeit       |
//| (gleiche Eingaben in Indikator und EA, Werte wie im Pine-Skript) |
//+------------------------------------------------------------------+
#ifndef BTC_REALIZEDPRICE_SCORE_V1
#define BTC_REALIZEDPRICE_SCORE_V1

#include "BTC_RealizedPrice_Kern_v1.mqh"

enum ENUM_RP_DIR
  {
   RP_ABOVE = 0,          // > (hoher Wert = Boden, Vorgabe)
   RP_BELOW = 1           // < (niedriger Wert = Boden, klassisch)
  };

input group "=== Zyklus-Indikatoren: berechnet (live und in der Historie) ==="
input bool        InpMvrvOn   = true;        // MVRV Ratio: an/aus
input double      InpMvrvThr  = 1.0;         // MVRV: Boden, wenn kleiner als
input double      InpMvrvW    = 1.0;         // MVRV: Gewicht
input bool        InpPuellOn  = true;        // Puell Multiple: an/aus
input double      InpPuellThr = 0.6;         // Puell: Boden, wenn kleiner als
input double      InpPuellW   = 1.0;         // Puell: Gewicht
input bool        InpWmaOn    = true;        // 200-Wochen-MA: an/aus
input double      InpWmaFac   = 1.0;         // 200W-MA: Boden, wenn Preis < MA x Faktor
input double      InpWmaW     = 1.0;         // 200W-MA: Gewicht
input bool        InpAhrOn    = true;        // AHR999: an/aus
input double      InpAhrThr   = 0.45;        // AHR999: Boden, wenn kleiner als
input double      InpAhrW     = 1.0;         // AHR999: Gewicht

input group "=== Zyklus-Indikatoren: von Hand (nur aktuelle Kerze, 0 = leer) ==="
input bool        InpLthOn    = true;        // LTH-SOPR: an/aus
input double      InpLthVal   = 0.94;        // LTH-SOPR: Wert
input double      InpLthThr   = 1.0;         // LTH-SOPR: Boden, wenn kleiner als
input double      InpLthW     = 1.0;         // LTH-SOPR: Gewicht
input bool        InpMineOn   = true;        // Mining-Produktionskosten: an/aus
input double      InpMineVal  = 62862.0;     // Mining-Kosten: Wert in $
input double      InpMineTol  = 0.0;         // Mining-Kosten: Toleranz in %
input double      InpMineW    = 1.0;         // Mining-Kosten: Gewicht
input bool        InpRiskOn   = true;        // On-Chain Risk: an/aus
input double      InpRiskVal  = 0.167;       // On-Chain Risk: Wert
input double      InpRiskThr  = 0.1;         // On-Chain Risk: Boden, wenn kleiner als
input double      InpRiskW    = 1.0;         // On-Chain Risk: Gewicht
input bool        InpRhodlOn  = true;        // RHODL Ratio: an/aus
input double      InpRhodlVal = 4.5;         // RHODL: Wert
input ENUM_RP_DIR InpRhodlDir = RP_ABOVE;    // RHODL: Richtung
input double      InpRhodlThr = 4.0;         // RHODL: Schwelle
input double      InpRhodlW   = 1.0;         // RHODL: Gewicht
input bool        InpSlOn     = true;        // STH-RP über LTH-RP: an/aus
input double      InpSthVal   = 0.0;         // STH Realized Price in $
input double      InpLthRpVal = 0.0;         // LTH Realized Price in $
input double      InpSlW      = 1.0;         // STH/LTH: Gewicht
input bool        InpRrOn     = true;        // Reserve Risk: an/aus
input double      InpRrVal    = 0.0;         // Reserve Risk: Wert
input double      InpRrThr    = 0.0026;      // Reserve Risk: Boden, wenn kleiner als
input double      InpRrW      = 1.0;         // Reserve Risk: Gewicht

enum ENUM_RP_SIG { RP_S_MVRV, RP_S_LTH, RP_S_PUELL, RP_S_WMA, RP_S_MINE, RP_S_AHR, RP_S_RISK, RP_S_RHODL, RP_S_SL, RP_S_RR, RP_S_COUNT };

struct SRpScore
  {
   double            sig[RP_S_COUNT];    // 1 = aktiv, 0 = inaktiv, EMPTY_VALUE = aus / kein Wert
   double            score;              // 0-100 % oder EMPTY_VALUE
   int               avail, active;
  };

double RpSig(const bool on, const double v, const double thr, const bool below)
  {
   if(!on || !RpHas(v))
      return(EMPTY_VALUE);
   return((below ? v < thr : v > thr) ? 1.0 : 0.0);
  }

double RpRatio(const double a, const double b) { return(RpHas(b) && b > 0.0 ? a / b : EMPTY_VALUE); }

//--- withManual: nur für die aktuelle Kerze, denn die Handwerte haben keine Historie
void RpScore(const double close, const double mvrv, const double puell, const double ma200w, const double ahr,
             const bool withManual, SRpScore &r)
  {
   const double lth   = (withManual ? RpMan(InpLthVal)   : EMPTY_VALUE);
   const double mine  = (withManual ? RpMan(InpMineVal)  : EMPTY_VALUE);
   const double risk  = (withManual ? RpMan(InpRiskVal)  : EMPTY_VALUE);
   const double rhodl = (withManual ? RpMan(InpRhodlVal) : EMPTY_VALUE);
   const double rr    = (withManual ? RpMan(InpRrVal)    : EMPTY_VALUE);
   const double sl    = (withManual && InpSthVal > 0.0 && InpLthRpVal > 0.0 ? InpSthVal / InpLthRpVal : EMPTY_VALUE);

   r.sig[RP_S_MVRV]  = RpSig(InpMvrvOn,  mvrv,                   InpMvrvThr,               true);
   r.sig[RP_S_LTH]   = RpSig(InpLthOn,   lth,                    InpLthThr,                true);
   r.sig[RP_S_PUELL] = RpSig(InpPuellOn, puell,                  InpPuellThr,              true);
   r.sig[RP_S_WMA]   = RpSig(InpWmaOn,   RpRatio(close, ma200w), InpWmaFac,                true);
   r.sig[RP_S_MINE]  = RpSig(InpMineOn,  RpRatio(close, mine),   1.0 + InpMineTol / 100.0, true);
   r.sig[RP_S_AHR]   = RpSig(InpAhrOn,   ahr,                    InpAhrThr,                true);
   r.sig[RP_S_RISK]  = RpSig(InpRiskOn,  risk,                   InpRiskThr,               true);
   r.sig[RP_S_RHODL] = RpSig(InpRhodlOn, rhodl,                  InpRhodlThr,              InpRhodlDir == RP_BELOW);
   r.sig[RP_S_SL]    = RpSig(InpSlOn,    sl,                     1.0,                      false);
   r.sig[RP_S_RR]    = RpSig(InpRrOn,    rr,                     InpRrThr,                 true);

   const double w[RP_S_COUNT] = {InpMvrvW, InpLthW, InpPuellW, InpWmaW, InpMineW, InpAhrW, InpRiskW, InpRhodlW, InpSlW, InpRrW};
   double sum = 0.0, act = 0.0;
   r.avail = r.active = 0;
   for(int i = 0; i < RP_S_COUNT; i++)
     {
      if(!RpHas(r.sig[i]))
         continue;
      sum += w[i];
      act += w[i] * r.sig[i];
      r.avail++;
      if(r.sig[i] == 1.0)
         r.active++;
     }
   r.score = (sum > 0.0 ? 100.0 * act / sum : EMPTY_VALUE);
  }

#endif
