# PostMessage WM_CHAR no form principal (evita travar SendMessage em modal).
param([Parameter(Mandatory)][string]$Char)
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class Tecla {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  public const uint WM_CHAR=0x0102;
  public static string Run(char ch) {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    IntPtr main=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      if(sb.ToString().IndexOf("JURUNENSE",StringComparison.OrdinalIgnoreCase)>=0){ main=h; return false; }
      return true; }, IntPtr.Zero);
    if(main==IntPtr.Zero) return "sem main";
    ShowWindow(main,9);
    uint tid=GetWindowThreadProcessId(main, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(main); SetFocus(main);
    PostMessage(main, WM_CHAR, (IntPtr)((int)ch), IntPtr.Zero);
    AttachThreadInput(cur,tid,false);
    return "posted '"+ch+"' h="+main.ToInt64();
  }
}
"@
$c = $Char.ToUpperInvariant()[0]
[Tecla]::Run($c)
