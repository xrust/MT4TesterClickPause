//+------------------------------------------------------------------+
//|                                             TesterClickPause.mq4 |
//|           Copyright © 2026, Rustamzhan Salidzhanov Aka foreXrust |
//|                                           https://mt-remote.app/ |
//+------------------------------------------------------------------+
#property copyright "Copyright © 2026, Rustamzhan Salidzhanov Aka foreXrust"
#property link      "https://mt-remote.app/"
#property version   "2.03"
#property strict
#property description "Does not trade. Attach it to any ordinary (live) chart, not to the tester."
#property description "A click on the chart of the visual strategy tester pauses it (or a double click"
#property description "pauses and resumes it, the mode is an input)."
#property description "The tester gives no chart events to an EA that runs in it, so the clicks"
#property description "are watched from outside (the mouse state through user32.dll)."
#property description "Needs 'Allow DLL imports'."

struct POINT { int x; int y; };
struct RECT  { int left; int top; int right; int bottom; };

#import "user32.dll"
void  keybd_event(int bVk, int bScan, int dwFlags, int dwExtraInfo);
int   PostMessageW(int hWnd, int Msg, int wParam, int lParam);
int   GetAncestor(int hWnd, int gaFlags);
short GetAsyncKeyState(int vKey);
int   GetCursorPos(POINT &p);
int   GetClientRect(int hWnd, RECT &rc);
int   ClientToScreen(int hWnd, POINT &p);
int   IsWindowVisible(int hWnd);
int   FindWindowExW(int hParent, int hAfter, int cls, int title);
int   GetWindowTextW(int hWnd, ushort &buf[], int maxCount);
int   GetDoubleClickTime();
int   GetClassNameW(int hWnd, ushort &buf[], int maxCount);
#import

#define VK_LBUTTON       0x01
#define VK_PAUSE         0x13
#define SCAN_PAUSE       0x45
#define KEYEVENTF_KEYUP  0x0002
#define WM_KEYDOWN       0x0100
#define WM_KEYUP         0x0101
#define GA_ROOT          2

enum ENUM_CLICK_MODE
{
   MODE_PAUSE_ONLY    = 0,   // A click pauses the tester only (resume with its button)
   MODE_DOUBLE_TOGGLE = 1    // A double click pauses and resumes
};

enum ENUM_PAUSE_METHOD
{
   METHOD_KEY       = 0,   // Keyboard event (the focused window gets the Pause key)
   METHOD_POST_WND  = 1,   // Post the Pause key to the tester chart window
   METHOD_POST_ROOT = 2    // Post the Pause key to the terminal window
};

input string            TitlePart   = "visual";     // The tester chart window title contains
input ENUM_PAUSE_METHOD PauseMethod = METHOD_KEY;   // How to press Pause
input ENUM_CLICK_MODE   ClickMode   = MODE_PAUSE_ONLY;  // Click mode
input int               DoubleClickMs = 0;          // Time between the clicks, ms (0 - the system double click time)
input int               ClickGapMs  = 300;          // After Pause ignore clicks, ms
input int               MoveTol     = 6;            // A click is not a drag: moved less than, px
input bool              Diag        = true;         // Show the state on the chart and in the log

int      Root = 0, Vis = 0;                         // the terminal window, the tester chart window
uint     LastFind = 0, LastClick = 0;
bool     WasDown = false, PressInside = false, Dumped = false;
POINT    PressPt;
int      CntPress = 0, CntClicks = 0;
int      Chain = 0;                                 // clicks in the current row
uint     ChainT = 0;                                // the time of the last click of the row
POINT    ChainPt;                                   // where it was
string   LastInfo = "";

//+------------------------------------------------------------------+
//| The text of a window                                             |
//+------------------------------------------------------------------+
string WndText(int h)
{
   ushort buf[256];
   ArrayInitialize(buf, 0);
   if(GetWindowTextW(h, buf, 256) <= 0) return("");
   return(ShortArrayToString(buf));
}

//+------------------------------------------------------------------+
//| The client rectangle of a window on the screen                   |
//+------------------------------------------------------------------+
bool ScreenRect(int h, RECT &r)
{
   RECT c;
   POINT o;
   o.x = 0; o.y = 0;
   if(GetClientRect(h, c) == 0 || ClientToScreen(h, o) == 0) return(false);
   r.left = o.x; r.top = o.y; r.right = o.x + c.right; r.bottom = o.y + c.bottom;
   return(true);
}

//+------------------------------------------------------------------+
//| The tester chart window: a visible big descendant of the         |
//| terminal window with TitlePart in its title                      |
//+------------------------------------------------------------------+
int FindVisual(int parent, int depth, bool dump)
{
   int ch = 0;
   while(true)
   {
      ch = FindWindowExW(parent, ch, 0, 0);
      if(ch == 0) break;
      string tx = WndText(ch);
      RECT r;
      bool ok = ScreenRect(ch, r);
      if(dump && (tx != "" || depth <= 2))
         PrintFormat("TesterClickPause: window %d depth %d visible %d size %dx%d \"%s\"", ch, depth, IsWindowVisible(ch), ok ? r.right - r.left : -1, ok ? r.bottom - r.top : -1, tx);
      string low = tx, part = TitlePart;
      StringToLower(low); StringToLower(part);
      if(!dump && ok && StringFind(low, part) >= 0 && IsWindowVisible(ch) != 0 && r.right - r.left > 200 && r.bottom - r.top > 150) return(ch);
      if(depth < 4)
      {
         int f = FindVisual(ch, depth + 1, dump);
         if(f != 0) return(f);
      }
   }
   return(0);
}

//+------------------------------------------------------------------+
//| The Pause button of the tester: a Button with the text "| |"     |
//| (the tester runs) or ">>" (paused)                               |
//+------------------------------------------------------------------+
int PauseBtn = 0;

bool IsPauseText(string tx)
{
   return(tx == "| |" || tx == ">>");
}

string WndClass(int h)
{
   ushort cb[128];
   ArrayInitialize(cb, 0);
   GetClassNameW(h, cb, 128);
   return(ShortArrayToString(cb));
}

int FindPauseButton(int parent, int depth)
{
   int ch = 0;
   while(true)
   {
      ch = FindWindowExW(parent, ch, 0, 0);
      if(ch == 0) break;
      if(IsPauseText(WndText(ch)) && IsWindowVisible(ch) != 0 && WndClass(ch) == "Button") return(ch);
      if(depth < 6)
      {
         int f = FindPauseButton(ch, depth + 1);
         if(f != 0) return(f);
      }
   }
   return(0);
}

//+------------------------------------------------------------------+
//| 1 - the tester runs, 0 - paused, -1 - the button is not found    |
//+------------------------------------------------------------------+
int TesterRunning()
{
   if(PauseBtn == 0 || !IsPauseText(WndText(PauseBtn))) PauseBtn = FindPauseButton(Root, 1);
   if(PauseBtn == 0) return(-1);
   return(WndText(PauseBtn) == "| |" ? 1 : 0);
}

//+------------------------------------------------------------------+
void Refresh(bool force)
{
   uint now = GetTickCount();
   if(!force && Vis != 0 && IsWindowVisible(Vis) != 0 && now - LastFind < 1000) return;
   if(!force && now - LastFind < 500) return;
   LastFind = now;
   Vis = FindVisual(Root, 1, false);
   if(Vis == 0 && !Dumped && Diag)
   {
      Dumped = true;
      Print("TesterClickPause: the tester chart window is not found; the windows of the terminal:");
      FindVisual(Root, 1, true);
   }
}

//+------------------------------------------------------------------+
bool Inside(const POINT &p)
{
   RECT r;
   if(Vis == 0 || IsWindowVisible(Vis) == 0 || !ScreenRect(Vis, r)) return(false);
   return(p.x >= r.left && p.x < r.right && p.y >= r.top && p.y < r.bottom);
}

//+------------------------------------------------------------------+
void Show()
{
   if(!Diag) return;
   int run = TesterRunning();
   Comment(StringFormat("TesterClickPause\ntester chart window: %s, tester: %s\nclicks on it: %d, Pause pressed: %d\n%s",
           Vis != 0 ? "found" : "not found - start a visual test", run > 0 ? "running" : (run == 0 ? "paused" : "?"), CntClicks, CntPress, LastInfo));
}

//+------------------------------------------------------------------+
//| Pause / Resume of the tester: the Pause key                      |
//+------------------------------------------------------------------+
void PressPause()
{
   CntPress++;
   if(PauseMethod == METHOD_KEY)
   {
      keybd_event(VK_PAUSE, SCAN_PAUSE, 0, 0);
      keybd_event(VK_PAUSE, SCAN_PAUSE, KEYEVENTF_KEYUP, 0);
      Print("TesterClickPause: Pause key sent (keybd_event)");
      return;
   }
   int w = (PauseMethod == METHOD_POST_WND) ? Vis : Root;
   int twoBits = 3;                                  // bits 30 and 31 of lParam: the key was down, now released
   int r1 = PostMessageW(w, WM_KEYDOWN, VK_PAUSE, 1 | (SCAN_PAUSE << 16));
   int r2 = PostMessageW(w, WM_KEYUP, VK_PAUSE, (twoBits << 30) | 1 | (SCAN_PAUSE << 16));
   Print("TesterClickPause: Pause key posted to window ", w, ", results ", r1, "/", r2);
}

//+------------------------------------------------------------------+
int OnInit()
{
   if(!TerminalInfoInteger(TERMINAL_DLLS_ALLOWED))
   {
      Alert("TesterClickPause: allow DLL imports (Tools - Options - Expert Advisors, and in the EA settings)");
      return(INIT_FAILED);
   }
   if(MQLInfoInteger(MQL_TESTER))
   {
      Alert("TesterClickPause: attach it to an ordinary chart, not to the tester");
      return(INIT_FAILED);
   }
   Root = GetAncestor((int)ChartGetInteger(0, CHART_WINDOW_HANDLE), GA_ROOT);
   Refresh(true);
   EventSetMillisecondTimer(15);
   Print("TesterClickPause: started, the terminal window ", Root, ", the tester chart window ", Vis);
   Show();
   return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   EventKillTimer();
   Comment("");
}

//+------------------------------------------------------------------+
void OnTick()
{
}

//+------------------------------------------------------------------+
//| The mouse: a left button down and up on the tester chart window, |
//| without a drag, is a click. MODE_PAUSE_ONLY: a click presses     |
//| Pause if the tester runs. MODE_DOUBLE_TOGGLE: two clicks in a row|
//| (not later than the double click time, at one place) press it    |
//+------------------------------------------------------------------+
void OnTimer()
{
   bool down = (GetAsyncKeyState(VK_LBUTTON) < 0);
   if(down == WasDown) { Refresh(false); return; }
   POINT pt;
   GetCursorPos(pt);
   if(down)                                          // pressed
   {
      Refresh(true);
      PressPt = pt;
      PressInside = Inside(pt);
   }
   else                                              // released
   {
      int dx = pt.x - PressPt.x, dy = pt.y - PressPt.y;
      if(PressInside && MathAbs(dx) < MoveTol && MathAbs(dy) < MoveTol && Inside(pt))
      {
         CntClicks++;
         uint now = GetTickCount();
         uint gap = (uint)(DoubleClickMs > 0 ? DoubleClickMs : GetDoubleClickTime());
         if(Chain > 0 && now - ChainT <= gap && MathAbs(pt.x - ChainPt.x) < MoveTol && MathAbs(pt.y - ChainPt.y) < MoveTol) Chain++;
         else Chain = 1;                              // the row is broken (late or far): a new one
         ChainT = now; ChainPt = pt;
         int need = (ClickMode == MODE_DOUBLE_TOGGLE) ? 2 : 1;
         LastInfo = StringFormat("last click %d,%d, in a row %d of %d", pt.x, pt.y, Chain, need);
         if(Chain >= need)
         {
            Chain = 0;
            int run = TesterRunning();
            if(ClickMode == MODE_PAUSE_ONLY && run != 1)
               LastInfo += run == 0 ? ": paused already, nothing to do" : ": the tester Pause button is not found";
            else if(now - LastClick >= (uint)ClickGapMs)
            {
               LastClick = now;
               PressPause();
            }
         }
         Show();
      }
   }
   WasDown = down;
}
//+------------------------------------------------------------------+
