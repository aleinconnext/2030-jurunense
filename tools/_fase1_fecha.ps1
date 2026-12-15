# Enter no edVLPAGO (Height~38, Top alto) do Fechamento — PostMessage #13.
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class Fecha {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll", EntryPoint="SendMessageA", CharSet=CharSet.Ansi)] public static extern int SendMessageA(IntPtr h, uint m, int w, StringBuilder s);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  public const uint WM_CHAR=0x0102, WM_GETTEXT=0x000D, WM_GETTEXTLENGTH=0x000E;
  public static string GetText(IntPtr h){
    int n=(int)SendMessage(h,WM_GETTEXTLENGTH,IntPtr.Zero,IntPtr.Zero);
    var sb=new StringBuilder(n+1); SendMessageA(h,(int)WM_GETTEXT,n+1,sb); return sb.ToString();
  }
  public static string Run() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    IntPtr fecha=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      if(sb.ToString().IndexOf("Fechamento",StringComparison.OrdinalIgnoreCase)>=0){ fecha=h; return false; }
      return true; }, IntPtr.Zero);
    if(fecha==IntPtr.Zero) return "sem Fechamento";
    IntPtr pago=IntPtr.Zero; int bestH=0; string info="";
    EnumChildWindows(fecha,(c,x)=>{ var cl=new StringBuilder(64); GetClassName(c,cl,64);
      if(cl.ToString()!="TEdit") return true;
      RECT r; GetWindowRect(c,out r); int w=r.R-r.L; int ht=r.B-r.T;
      string tx=GetText(c);
      info += "T="+r.T+" W="+w+" H="+ht+" ["+tx+"]; ";
      // edVLPAGO: Height 38, Width 170
      if(ht>=34 && w>=150 && w<=190){ pago=c; bestH=ht; }
      return true; }, IntPtr.Zero);
    if(pago==IntPtr.Zero) return "sem edVLPAGO "+info;
    uint tid=GetWindowThreadProcessId(fecha, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(fecha); SetFocus(pago);
    PostMessage(pago, WM_CHAR, (IntPtr)13, IntPtr.Zero);
    AttachThreadInput(cur,tid,false);
    return "Enter edVLPAGO h="+pago.ToInt64()+" H="+bestH+" text=["+GetText(pago)+"] edits="+info;
  }
}
"@
[Fecha]::Run()
