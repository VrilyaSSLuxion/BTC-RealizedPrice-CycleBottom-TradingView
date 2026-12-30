//+------------------------------------------------------------------+
//| BTC_RealizedPrice_Tafel_v1.mqh                                   |
//| Zeichenfläche und Tabelle (Dashboard) für Indikator und EA       |
//+------------------------------------------------------------------+
#ifndef BTC_REALIZEDPRICE_TAFEL_V1
#define BTC_REALIZEDPRICE_TAFEL_V1

//--- Farben wie im TradingView-Dashboard
#define RP_C_BG     C'19,23,34'
#define RP_C_HEAD   C'42,46,57'
#define RP_C_SEC    C'30,58,95'
#define RP_C_LINE   C'54,58,69'
#define RP_C_TXT    C'209,212,220'
#define RP_C_ON     C'38,166,154'
#define RP_C_OFF    C'120,123,134'
#define RP_C_WARN   C'255,152,0'
#define RP_C_BAD    C'239,83,80'

enum ENUM_RP_CORNER
  {
   RP_LEFT_UPPER   = 0,   // Oben links
   RP_RIGHT_UPPER  = 1,   // Oben rechts
   RP_LEFT_LOWER   = 2,   // Unten links
   RP_RIGHT_LOWER  = 3,   // Unten rechts
   RP_RIGHT_CENTER = 4    // Mitte rechts
  };

//--- Farbe zwischen a (0) und b (1)
color RpMix(const color a, const color b, const double t)
  {
   const double k = MathMax(0.0, MathMin(1.0, t));
   const int r = (int)MathRound((a         & 0xFF) * (1.0 - k) + (b         & 0xFF) * k);
   const int g = (int)MathRound(((a >> 8)  & 0xFF) * (1.0 - k) + ((b >> 8)  & 0xFF) * k);
   const int l = (int)MathRound(((a >> 16) & 0xFF) * (1.0 - k) + ((b >> 16) & 0xFF) * k);
   return((color)(r | (g << 8) | (l << 16)));
  }

//--- Pixelmaße an die Bildschirm-Skalierung anpassen
int RpPx(const double px) { return((int)MathRound(px * TerminalInfoInteger(TERMINAL_SCREEN_DPI) / 96.0)); }

//--- Breite und Höhe eines Textes in der zuletzt gesetzten Schrift
void RpTextSize(const string s, int &w, int &h)
  {
   uint a = 0, b = 0;
   TextGetSize(s, a, b);
   w = (int)a;
   h = (int)b;
  }

//+------------------------------------------------------------------+
//| Zeichenfläche mit Transparenz                                    |
//+------------------------------------------------------------------+
class CRpCanvas
  {
private:
   string            m_res;
   int               m_w, m_h;
   uint              m_px[];

public:
                     CRpCanvas(void) : m_res(""), m_w(0), m_h(0) {}
   int               W(void) const   { return(m_w); }
   int               H(void) const   { return(m_h); }
   string            Res(void) const { return(m_res); }

   bool              Size(const int w, const int h)
     {
      if(w < 1 || h < 1 || ArrayResize(m_px, w * h) != w * h)
         return(false);
      m_w = w;
      m_h = h;
      ArrayInitialize(m_px, 0);
      return(true);
     }

   //--- Rechteck einschließlich der Randpixel
   void              Rect(int x1, int y1, int x2, int y2, const uint c)
     {
      x1 = MathMax(x1, 0);
      y1 = MathMax(y1, 0);
      x2 = MathMin(x2, m_w - 1);
      y2 = MathMin(y2, m_h - 1);
      if(x1 > x2)
         return;
      for(int y = y1; y <= y2; y++)
         ArrayFill(m_px, y * m_w + x1, x2 - x1 + 1, c);
     }

   void              Column(const int x, int y1, int y2, const uint c)
     {
      if(x < 0 || x >= m_w)
         return;
      y1 = MathMax(y1, 0);
      y2 = MathMin(y2, m_h - 1);
      for(int i = y1 * m_w + x; y1 <= y2; y1++, i += m_w)
         m_px[i] = c;
     }

   void              Text(const int x, const int y, const string s, const color c, const uint align)
     { TextOut(s, x, y, align, m_px, m_w, m_h, ColorToARGB(c, 255), COLOR_FORMAT_ARGB_NORMALIZE); }

   bool              Upload(const string res)
     {
      if(m_res != "" && m_res != res)
         ResourceFree(m_res);
      m_res = res;
      return(ResourceCreate(m_res, m_px, m_w, m_h, 0, 0, 0, COLOR_FORMAT_ARGB_NORMALIZE));
     }

   void              Free(void)
     {
      if(m_res != "")
         ResourceFree(m_res);
      m_res = "";
      ArrayFree(m_px);
      m_w = m_h = 0;
     }
  };

//--- Fläche als Objekt mit festen Bildschirm-Koordinaten zeigen
bool RpShowCanvas(CRpCanvas &cv, const string obj, const int x, const int y, const bool back)
  {
   if(!cv.Upload("::" + obj + "_" + (string)ChartID()))
      return(false);
   if(ObjectFind(0, obj) < 0)
     {
      if(!ObjectCreate(0, obj, OBJ_BITMAP_LABEL, 0, 0, 0))
         return(false);
      ObjectSetInteger(0, obj, OBJPROP_BACK, back);
      ObjectSetInteger(0, obj, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, obj, OBJPROP_HIDDEN, true);
      ObjectSetInteger(0, obj, OBJPROP_ZORDER, back ? -10 : 10);
      ObjectSetString(0, obj, OBJPROP_TOOLTIP, "\n");
     }
   ObjectSetInteger(0, obj, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, obj, OBJPROP_YDISTANCE, y);
   return(ObjectSetString(0, obj, OBJPROP_BMPFILE, cv.Res()));
  }

//+------------------------------------------------------------------+
//| Tabelle mit 5 Spalten                                            |
//+------------------------------------------------------------------+
struct SRpRow
  {
   int               kind;          // 0 = Zeile, 1 = über alle Spalten, 2 = groß
   string            t[5];
   color             bg, fg, st;
   bool              opt;           // darf entfallen, wenn das Fenster zu niedrig ist
  };

class CRpPanel
  {
private:
   CRpCanvas         m_cv;
   SRpRow            m_row[];
   int               m_n;
   string            m_key, m_drawn;
   string            m_obj;
   int               m_x, m_y, m_headH;
   bool              m_fits;

   void              Add(const int kind, const string a, const string b, const string c, const string d, const string e,
                         const color bg, const color fg, const color st, const bool opt)
     {
      if(ArrayResize(m_row, m_n + 1, 48) <= m_n)
         return;
      m_row[m_n].kind = kind;
      m_row[m_n].t[0] = a;
      m_row[m_n].t[1] = b;
      m_row[m_n].t[2] = c;
      m_row[m_n].t[3] = d;
      m_row[m_n].t[4] = e;
      m_row[m_n].bg = bg;
      m_row[m_n].fg = fg;
      m_row[m_n].st = st;
      m_row[m_n].opt = opt;
      m_key += a + "|" + b + "|" + c + "|" + d + "|" + e + "|" + (string)(int)bg + (string)(int)st + "\n";
      m_n++;
     }

   static void       Font(const int pt, const bool big) { TextSetFont("Segoe UI", big ? -17 * pt : -10 * pt, big ? FW_BOLD : FW_NORMAL); }

public:
                     CRpPanel(void) : m_n(0), m_key(""), m_drawn(""), m_obj(""), m_x(0), m_y(0), m_headH(0), m_fits(true) {}

   bool              Fits(void) const { return(m_fits); }

   void              Begin(void)     { m_n = 0; m_key = ""; }
   void              Wide(const string s, const color bg, const color fg, const bool opt = false) { Add(1, s, "", "", "", "", bg, fg, fg, opt); }
   void              Big(const string s, const color bg, const color fg)                          { Add(2, s, "", "", "", "", bg, fg, fg, false); }
   void              Row(const string a, const string b, const string c, const string d, const string e,
                         const color st = RP_C_TXT, const color bg = RP_C_BG, const color fg = RP_C_TXT, const bool opt = false)
     { Add(0, a, b, c, d, e, bg, fg, st, opt); }

   //--- Klick auf die Kopfzeile?
   bool              HeadHit(const string obj, const int x, const int y) const
     { return(m_obj != "" && obj == m_obj && x >= m_x && x < m_x + m_cv.W() && y >= m_y && y < m_y + m_headH); }

   void              Hide(void)
     {
      if(m_obj != "")
         ObjectDelete(0, m_obj);
      m_cv.Free();
      m_drawn = "";
      m_obj = "";
     }

   //--- Zeichnet nur, wenn sich Inhalt, Platz oder Lage geändert haben
   //    mustFit: passt die Tabelle auch verkleinert nicht ins Fenster, wird nichts gezeichnet (Fits() = false)
   bool              Draw(const string obj, const ENUM_RP_CORNER corner, const int dx, const int dy, int pt, const string headMark, const bool mustFit = false)
     {
      m_fits = true;
      const int cw = (int)ChartGetInteger(0, CHART_WIDTH_IN_PIXELS), ch = (int)ChartGetInteger(0, CHART_HEIGHT_IN_PIXELS, 0);
      const string key = m_key + StringFormat("#%d;%d;%d;%d;%d;%d;%s", cw, ch, (int)corner, dx, dy, pt, headMark);
      if(key == m_drawn && ObjectFind(0, obj) >= 0)
         return(false);
      if(cw < 50 || ch < 50 || m_n == 0)
         return(false);
      m_fits = false;

      //--- Schrift verkleinern und Zusatzzeilen weglassen, bis die Tabelle ins Fenster passt
      bool optional = true;
      int rowH = 0, bigH = 0, col[5], total = 0, th = 0;
      const int room = ch - dy - RpPx(4), pad = RpPx(6);
      for(;;)
        {
         int w = 0, h = 0;
         ArrayInitialize(col, 0);
         int wide = 0;
         Font(pt, true);
         for(int i = 0; i < m_n; i++)
            if(m_row[i].kind == 2)
              {
               RpTextSize(m_row[i].t[0], w, h);
               bigH = h + RpPx(4);
               wide = MathMax(wide, w + 2 * pad);
              }
         Font(pt, false);
         RpTextSize("Ägq●", w, h);
         rowH = h + RpPx(2);
         total = 1;
         for(int i = 0; i < m_n; i++)
           {
            if(m_row[i].opt && !optional)
               continue;
            total += (m_row[i].kind == 2 ? bigH : rowH);
            if(m_row[i].kind == 1)
              {
               RpTextSize(m_row[i].t[0] + (i == 0 ? "   " + headMark : ""), w, h);
               wide = MathMax(wide, w + 2 * pad);
              }
            if(m_row[i].kind == 0)
               for(int k = 0; k < 5; k++)
                 {
                  if(m_row[i].t[k] == "")
                     continue;                        // Spalten ohne Inhalt bekommen keinen Platz
                  RpTextSize(m_row[i].t[k], w, h);
                  col[k] = MathMax(col[k], w + 2 * pad);
                 }
           }
         th = 1;
         for(int k = 0; k < 5; k++)
            th += col[k];
         if(th < wide)
           {
            col[0] += wide - th;
            th = wide;
           }
         if(total <= room)
            break;
         if(pt > 7)
            pt--;
         else if(optional)
            optional = false;
         else if(mustFit)
            return(false);                              // Aufrufer zeigt die Kurzfassung
         else
            break;
        }
      m_fits = true;

      if(!m_cv.Size(th, total))
         return(false);
      m_cv.Rect(0, 0, th - 1, total - 1, ColorToARGB(RP_C_LINE, 255));
      int y = 1;
      m_headH = rowH;
      for(int i = 0; i < m_n; i++)
        {
         if(m_row[i].opt && !optional)
            continue;
         const int h = (m_row[i].kind == 2 ? bigH : rowH);
         const uint bg = ColorToARGB(m_row[i].bg, 255);
         if(m_row[i].kind != 0)
           {
            Font(pt, m_row[i].kind == 2);
            m_cv.Rect(1, y, th - 2, y + h - 2, bg);
            m_cv.Text(1 + pad, y + (h - 1) / 2, m_row[i].t[0], m_row[i].fg, TA_LEFT | TA_VCENTER);
            if(i == 0)
               m_cv.Text(th - 1 - pad, y + (h - 1) / 2, headMark, m_row[i].fg, TA_RIGHT | TA_VCENTER);
           }
         else
           {
            Font(pt, false);
            int x = 1, last = 0;
            for(int k = 0; k < 5; k++)
               if(col[k] > 0)
                  last = k;
            for(int k = 0; k <= last; k++)
              {
               if(col[k] == 0)
                  continue;
               const int x2 = (k == last ? th - 2 : x + col[k] - 2);
               m_cv.Rect(x, y, x2, y + h - 2, bg);
               const color c = (k == 4 ? m_row[i].st : m_row[i].fg);
               if(k == 0)
                  m_cv.Text(x + pad, y + (h - 1) / 2, m_row[i].t[k], c, TA_LEFT | TA_VCENTER);
               else if(k == 1 || k == 3)
                  m_cv.Text(x2 - pad, y + (h - 1) / 2, m_row[i].t[k], c, TA_RIGHT | TA_VCENTER);
               else
                  m_cv.Text((x + x2) / 2, y + (h - 1) / 2, m_row[i].t[k], c, TA_CENTER | TA_VCENTER);
               x += col[k];
              }
           }
         y += h;
        }

      const bool right = (corner == RP_RIGHT_UPPER || corner == RP_RIGHT_LOWER || corner == RP_RIGHT_CENTER);
      m_x = (right ? MathMax(0, cw - th - dx) : dx);
      m_y = (corner == RP_LEFT_LOWER || corner == RP_RIGHT_LOWER ? MathMax(0, ch - total - dy) :
             corner == RP_RIGHT_CENTER ? MathMax(0, (ch - total) / 2) : dy);
      m_obj = obj;
      if(!RpShowCanvas(m_cv, obj, m_x, m_y, false))
         return(false);
      m_drawn = key;
      return(true);
     }
  };

#endif
