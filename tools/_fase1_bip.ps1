# Bipa EAN: limpa + digita cada digito via WM_CHAR ASCII + Enter #13 no edCODBARRA.
param([string]$Ean = '7899589830886')
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class Bip {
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
  [DllImport("user32.dll", CharSet=CharSet.Ansi)] public static extern bool SetWindowText(IntPtr h, string s);
  [DllImport("user32.dll", EntryPoint="SendMessageA", CharSet=CharSet.Ansi)] public static extern int SendMessageA(IntPtr h, uint m, int w, StringBuilder s);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  public const uint WM_GETTEXT=0x000D, WM_GETTEXTLENGTH=0x000E, WM_CHAR=0x0102, WM_CLEAR=0x0303, EM_SETSEL=0x00B1;
  public static IntPtr FindMain() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    IntPtr found=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      if(sb.ToString().IndexOf("JURUNENSE",StringComparison.OrdinalIgnoreCase)>=0){ found=h; return false; }
      return true; }, IntPtr.Zero);
    return found;
  }
  public static string GetTextA(IntPtr h){
    int n=(int)SendMessage(h,WM_GETTEXTLENGTH,IntPtr.Zero,IntPtr.Zero);
    var sb=new StringBuilder(n+1); SendMessageA(h,(int)WM_GETTEXT,n+1,sb); return sb.ToString();
  }
  public static IntPtr FindCodBarra(IntPtr main) {
    IntPtr best=IntPtr.Zero; int bestScore=-1;
    EnumChildWindows(main,(c,l)=>{ var cl=new StringBuilder(64); GetClassName(c,cl,64);
      if(cl.ToString()!="TEdit") return true;
      RECT r; GetWindowRect(c,out r); int w=r.R-r.L; int ht=r.B-r.T;
      if(w>=170 && w<=220 && ht>=20 && ht<=40 && r.T>300){
        int score = 1000 - Math.Abs(w-194) + (r.T/10);
        if(score>bestScore){ bestScore=score; best=c; }
      }
      return true; }, IntPtr.Zero);
    return best;
  }
  public static int Dismiss() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    int n=0;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(64); GetWindowText(h,sb,64); string title=sb.ToString();
      if(title=="Warning"||title=="Information"||title=="Error"||title=="Confirm"||title.IndexOf("Confirm")>=0){
        EnumChildWindows(h,(c,x)=>{ var t2=new StringBuilder(32); GetWindowText(c,t2,32);
          string b=t2.ToString();
          if(b=="OK"||b=="Yes"||b=="Sim"){ SendMessage(c,(uint)0x00F5,IntPtr.Zero,IntPtr.Zero); n++; }
          return true; }, IntPtr.Zero);
      }
      return true; }, IntPtr.Zero);
    return n;
  }
  public static string DoBip(string ean) {
    int d=Dismiss();
    System.Threading.Thread.Sleep(250);
    IntPtr main=FindMain(); if(main==IntPtr.Zero) return "sem main dismissed="+d;
    ShowWindow(main,9); SetForegroundWindow(main);
    IntPtr cod=FindCodBarra(main); if(cod==IntPtr.Zero) return "sem edCODBARRA";
    uint tid=GetWindowThreadProcessId(main, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true);
    SetForegroundWindow(main); SetFocus(cod);
    // limpar: select all + replace via SetWindowText ANSI
    SendMessage(cod, EM_SETSEL, (IntPtr)0, (IntPtr)(-1));
    SetWindowText(cod, "");
    System.Threading.Thread.Sleep(50);
    // digitar cada digito como WM_CHAR (ASCII '0'..'9') — OnKeyPress do PDV
    foreach(char ch in ean){
      SendMessage(cod, WM_CHAR, (IntPtr)((int)ch), IntPtr.Zero);
      System.Threading.Thread.Sleep(15);
    }
    System.Threading.Thread.Sleep(80);
    string before=GetTextA(cod);
    // Enter
    SendMessage(cod, WM_CHAR, (IntPtr)13, IntPtr.Zero);
    AttachThreadInput(cur,tid,false);
    System.Threading.Thread.Sleep(500);
    int d2=Dismiss();
    string after=GetTextA(cod);
    RECT rr; GetWindowRect(cod,out rr);
    return "dismissed="+d+"/"+d2+" h="+cod.ToInt64()+" T="+rr.T+" W="+(rr.R-rr.L)+" before=["+before+"] after=["+after+"]";
  }
}
"@
[Bip]::DoBip($Ean)
