# Envia Enter real (KEYDOWN/KEYUP/CHAR) no edCODBARRA mais largo.
param([string]$Ean = '')
Add-Type @"
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices;
public class EnterPdv {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll", EntryPoint="SendMessageW")] public static extern IntPtr SendMessageStr(IntPtr h, uint m, IntPtr w, string s);
  [DllImport("user32.dll", EntryPoint="SendMessageW")] public static extern IntPtr SendMessageSB(IntPtr h, uint m, IntPtr w, StringBuilder s);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [DllImport("user32.dll")] public static extern uint SendInput(uint n, INPUT[] i, int s);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct INPUT { public int type; public KEYBDINPUT ki; }
  [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
  public const uint WM_SETTEXT=0x000C, WM_CHAR=0x0102, WM_KEYDOWN=0x0100, WM_KEYUP=0x0101, WM_GETTEXT=0x000D, WM_GETTEXTLENGTH=0x000E;
  public const int INPUT_KEYBOARD=1; public const uint KEYUP=2;
  public static IntPtr FindMain() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    IntPtr found=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      string tlt=sb.ToString();
      if(tlt.IndexOf("JURUNENSE",StringComparison.OrdinalIgnoreCase)>=0){ found=h; return false; }
      return true; }, IntPtr.Zero);
    return found;
  }
  public static IntPtr FindCod(IntPtr main) {
    IntPtr cod=IntPtr.Zero; int bestW=0;
    EnumChildWindows(main,(c,l)=>{ var cl=new StringBuilder(64); GetClassName(c,cl,64);
      if(cl.ToString()=="TEdit"){ RECT r; GetWindowRect(c,out r); int w=r.R-r.L;
        if(w>bestW && w>200){ bestW=w; cod=c; } }
      return true; }, IntPtr.Zero);
    return cod;
  }
  public static string GetText(IntPtr h){ int n=(int)SendMessage(h,WM_GETTEXTLENGTH,IntPtr.Zero,IntPtr.Zero); var sb=new StringBuilder(n+1); SendMessageSB(h,WM_GETTEXT,(IntPtr)(n+1),sb); return sb.ToString(); }
  public static string Run(string ean) {
    IntPtr main=FindMain(); if(main==IntPtr.Zero) return "sem main";
    ShowWindow(main,9); SetForegroundWindow(main);
    IntPtr cod=FindCod(main); if(cod==IntPtr.Zero) return "sem edit";
    uint tid=GetWindowThreadProcessId(main, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true);
    SetForegroundWindow(main); SetFocus(cod);
    if(!string.IsNullOrEmpty(ean)) SendMessageStr(cod, WM_SETTEXT, IntPtr.Zero, ean);
    string before=GetText(cod);
    System.Threading.Thread.Sleep(80);
    // 1) SendMessage KEYDOWN/UP (OnKeyDown)
    SendMessage(cod, WM_KEYDOWN, (IntPtr)0x0D, IntPtr.Zero);
    SendMessage(cod, WM_KEYUP, (IntPtr)0x0D, IntPtr.Zero);
    System.Threading.Thread.Sleep(50);
    // 2) SendMessage CHAR (OnKeyPress)
    SendMessage(cod, WM_CHAR, (IntPtr)13, IntPtr.Zero);
    System.Threading.Thread.Sleep(80);
    // 3) SendInput VK_RETURN como reforço
    var d=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=0x0D}};
    var u=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=0x0D,dwFlags=KEYUP}};
    SendInput(1,new[]{d},Marshal.SizeOf(typeof(INPUT)));
    System.Threading.Thread.Sleep(40);
    SendInput(1,new[]{u},Marshal.SizeOf(typeof(INPUT)));
    AttachThreadInput(cur,tid,false);
    System.Threading.Thread.Sleep(500);
    string after=GetText(cod);
    return "before=["+before+"] after=["+after+"] h="+cod.ToInt64();
  }
}
"@
[EnterPdv]::Run($Ean)
