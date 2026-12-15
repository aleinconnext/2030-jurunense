# Abre tecla (J/O), preenche valor e clica Imprimir (ClientToScreen).
param(
  [ValidateSet('J','O')][string]$Tecla = 'J',
  [string]$Valor = '10,00'
)
Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class ValorCx {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool ClientToScreen(IntPtr h, ref POINT p);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, IntPtr e);
  [DllImport("user32.dll")] public static extern bool SetWindowText(IntPtr h, string s);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  public const uint WM_CHAR=0x0102, MOUSEEVENTF_LEFTDOWN=2, MOUSEEVENTF_LEFTUP=4;
  public static IntPtr FindTitle(string part) {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    IntPtr found=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      if(sb.ToString().IndexOf(part, StringComparison.OrdinalIgnoreCase)>=0){ found=h; return false; }
      return true; }, IntPtr.Zero);
    return found;
  }
  public static int DismissInfo() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    int n=0;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(64); GetWindowText(h,sb,64); string title=sb.ToString();
      if(title=="Informação"||title=="Information"||title=="Warning"||title=="Error"){
        EnumChildWindows(h,(c,x)=>{ var t2=new StringBuilder(32); GetWindowText(c,t2,32);
          if(t2.ToString()=="OK"){ SendMessage(c,0x00F5,IntPtr.Zero,IntPtr.Zero); n++; }
          return true; }, IntPtr.Zero);
      }
      return true; }, IntPtr.Zero);
    return n;
  }
  public static string Run(char tecla, string valor) {
    DismissInfo();
    IntPtr main=FindTitle("JURUNENSE"); if(main==IntPtr.Zero) return "sem main";
    ShowWindow(main,9);
    uint tid=GetWindowThreadProcessId(main, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(main); SetFocus(main);
    PostMessage(main, WM_CHAR, (IntPtr)((int)tecla), IntPtr.Zero);
    AttachThreadInput(cur,tid,false);
    System.Threading.Thread.Sleep(800);
    string titulo = (tecla=='J'||tecla=='j') ? "Sangria" : "Suprimento";
    IntPtr dlg=FindTitle(titulo); if(dlg==IntPtr.Zero) return "sem "+titulo;
    IntPtr edit=IntPtr.Zero;
    EnumChildWindows(dlg,(c,x)=>{ var cl=new StringBuilder(64); GetClassName(c,cl,64);
      if(cl.ToString()=="TEdit") edit=c; return true; }, IntPtr.Zero);
    if(edit==IntPtr.Zero) return "sem edit";
    tid=GetWindowThreadProcessId(dlg, IntPtr.Zero); cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(dlg); SetFocus(edit);
    SetWindowText(edit, valor);
    System.Threading.Thread.Sleep(100);
    POINT pt; pt.X=6+164+27; pt.Y=50+131+20;
    ClientToScreen(dlg, ref pt);
    SetCursorPos(pt.X, pt.Y);
    System.Threading.Thread.Sleep(80);
    mouse_event(MOUSEEVENTF_LEFTDOWN,0,0,0,IntPtr.Zero);
    System.Threading.Thread.Sleep(40);
    mouse_event(MOUSEEVENTF_LEFTUP,0,0,0,IntPtr.Zero);
    AttachThreadInput(cur,tid,false);
    System.Threading.Thread.Sleep(1500);
    int d=DismissInfo();
    System.Threading.Thread.Sleep(500);
    d += DismissInfo();
    bool ainda=FindTitle(titulo)!=IntPtr.Zero;
    return titulo+" valor="+valor+" click="+pt.X+","+pt.Y+" dismissed="+d+" aindaAberta="+ainda;
  }
}
"@
[ValorCx]::Run($Tecla[0], $Valor)
