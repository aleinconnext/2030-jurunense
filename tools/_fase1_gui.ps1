# Helpers GUI para testes Fase 1 (PDV Delphi nativo).
param(
  [ValidateSet('Bring','Login','Key','Dismiss','List')]
  [string]$Action = 'List',
  [string]$Text = '',
  [string]$Key = ''
)

Add-Type @"
using System; using System.Text; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Threading;
public class PdvGui {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool MoveWindow(IntPtr h, int x, int y, int w, int ht, bool rep);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, string s);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, StringBuilder s);
  [DllImport("user32.dll")] public static extern int SendMessage(IntPtr h, uint m, int w, int l);
  [DllImport("user32.dll")] public static extern IntPtr SetFocus(IntPtr h);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, IntPtr p);
  [DllImport("kernel32.dll")] public static extern uint GetCurrentThreadId();
  [DllImport("user32.dll")] public static extern bool AttachThreadInput(uint a, uint b, bool f);
  [DllImport("user32.dll")] public static extern uint SendInput(uint n, INPUT[] i, int s);
  public static readonly IntPtr TOPMOST = new IntPtr(-1);
  public const uint WM_SETTEXT=0x000C, WM_GETTEXT=0x000D, WM_GETTEXTLENGTH=0x000E, BM_CLICK=0x00F5;
  public const int INPUT_KEYBOARD=1; public const uint KEYUP=2;
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [StructLayout(LayoutKind.Sequential)] public struct INPUT { public int type; public KEYBDINPUT ki; }
  [StructLayout(LayoutKind.Sequential)] public struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }

  public static uint Pid() {
    foreach (var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) return (uint)pr.Id;
    return 0;
  }
  public static List<string> ListWins() {
    uint t=Pid(); var list=new List<string>();
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      RECT r; GetWindowRect(h,out r);
      list.Add(string.Format("vis={0} '{1}' {2}x{3} @({4},{5}) h={6}", IsWindowVisible(h), sb, r.R-r.L, r.B-r.T, r.L, r.T, h.ToInt64()));
      return true; }, IntPtr.Zero);
    return list;
  }
  public static IntPtr FindTitle(string part) {
    uint t=Pid(); IntPtr found=IntPtr.Zero;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t) return true;
      var sb=new StringBuilder(200); GetWindowText(h,sb,200);
      if(sb.ToString().IndexOf(part, StringComparison.OrdinalIgnoreCase)>=0){ found=h; return false; }
      return true; }, IntPtr.Zero);
    return found;
  }
  public static void Bring(IntPtr h, int w, int ht) {
    ShowWindow(h,9); MoveWindow(h,60,30,w,ht,true);
    SetWindowPos(h, TOPMOST, 60, 30, w, ht, 0x0040); SetForegroundWindow(h);
  }
  public static string GetText(IntPtr h){ int n=SendMessage(h,WM_GETTEXTLENGTH,0,0); var sb=new StringBuilder(n+1); SendMessage(h,WM_GETTEXT,(IntPtr)(n+1),sb); return sb.ToString(); }
  public static bool Login(string matricula) {
    IntPtr login=FindTitle("Login"); if(login==IntPtr.Zero) return false;
    Bring(login,410,431);
    var edits=new List<IntPtr>();
    EnumChildWindows(login,(c,l)=>{ var cl=new StringBuilder(64); GetClassName(c,cl,64);
      if(cl.ToString()=="TEdit") edits.Add(c); return true; }, IntPtr.Zero);
    if(edits.Count<2) return false;
    // Matricula = menor Top
    IntPtr mat=edits[0], sen=edits[1];
    RECT r0,r1; GetWindowRect(mat,out r0); GetWindowRect(sen,out r1);
    if(r1.T < r0.T){ mat=edits[1]; sen=edits[0]; }
    SendMessage(mat, WM_SETTEXT, IntPtr.Zero, matricula);
    SendMessage(sen, WM_SETTEXT, IntPtr.Zero, "");
    Thread.Sleep(200);
    uint tid=GetWindowThreadProcessId(login, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(login); SetFocus(sen); Thread.Sleep(150);
    // F6
    var down=new INPUT{type=INPUT_KEYBOARD, ki=new KEYBDINPUT{wVk=0x75}};
    var up=new INPUT{type=INPUT_KEYBOARD, ki=new KEYBDINPUT{wVk=0x75, dwFlags=KEYUP}};
    SendInput(1,new[]{down},Marshal.SizeOf(typeof(INPUT))); Thread.Sleep(40);
    SendInput(1,new[]{up},Marshal.SizeOf(typeof(INPUT)));
    AttachThreadInput(cur,tid,false);
    return true;
  }
  public static void PressVk(IntPtr h, ushort vk) {
    Bring(h, 1000, 650);
    uint tid=GetWindowThreadProcessId(h, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(h); SetFocus(h); Thread.Sleep(200);
    var down=new INPUT{type=INPUT_KEYBOARD, ki=new KEYBDINPUT{wVk=vk}};
    var up=new INPUT{type=INPUT_KEYBOARD, ki=new KEYBDINPUT{wVk=vk, dwFlags=KEYUP}};
    SendInput(1,new[]{down},Marshal.SizeOf(typeof(INPUT))); Thread.Sleep(40);
    SendInput(1,new[]{up},Marshal.SizeOf(typeof(INPUT)));
    AttachThreadInput(cur,tid,false);
  }
  public static void TypeText(IntPtr h, string text) {
    Bring(h, 1000, 650);
    uint tid=GetWindowThreadProcessId(h, IntPtr.Zero); uint cur=GetCurrentThreadId();
    AttachThreadInput(cur,tid,true); SetForegroundWindow(h); SetFocus(h); Thread.Sleep(150);
    foreach(char ch in text){
      short vk = VkKeyScan(ch);
      byte lo=(byte)(vk & 0xFF); bool shift=(vk & 0x100)!=0;
      if(shift){ var sd=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=0x10}}; SendInput(1,new[]{sd},Marshal.SizeOf(typeof(INPUT))); }
      var d=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=lo}};
      var u=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=lo,dwFlags=KEYUP}};
      SendInput(1,new[]{d},Marshal.SizeOf(typeof(INPUT))); Thread.Sleep(20);
      SendInput(1,new[]{u},Marshal.SizeOf(typeof(INPUT)));
      if(shift){ var su=new INPUT{type=INPUT_KEYBOARD,ki=new KEYBDINPUT{wVk=0x10,dwFlags=KEYUP}}; SendInput(1,new[]{su},Marshal.SizeOf(typeof(INPUT))); }
      Thread.Sleep(15);
    }
    AttachThreadInput(cur,tid,false);
  }
  [DllImport("user32.dll")] public static extern short VkKeyScan(char ch);
  public static int DismissDialogs() {
    uint t=Pid(); int n=0;
    var wins=new List<IntPtr>();
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(64); GetWindowText(h,sb,64);
      string title=sb.ToString();
      if(title=="Warning"||title=="Information"||title=="Confirm"||title=="Error"||title=="Confirmacao"||title.Contains("Confirm")) wins.Add(h);
      return true; }, IntPtr.Zero);
    foreach(var w in wins){
      EnumChildWindows(w,(c,l)=>{ var t2=new StringBuilder(32); GetWindowText(c,t2,32);
        string b=t2.ToString();
        if(b=="OK"||b=="Yes"||b=="Sim"){ SendMessage(c,BM_CLICK,IntPtr.Zero,IntPtr.Zero); n++; }
        return true; }, IntPtr.Zero);
      Thread.Sleep(150);
    }
    return n;
  }
}
"@

switch ($Action) {
  'List' { [PdvGui]::ListWins() }
  'Bring' {
    $h=[PdvGui]::FindTitle('JURUNENSE'); if($h -eq [IntPtr]::Zero){ $h=[PdvGui]::FindTitle('PDV 2030') }
    if($h -eq [IntPtr]::Zero){ 'nao achou principal'; exit 1 }
    [PdvGui]::Bring($h, 1000, 650); "ok h=$($h.ToInt64())"
  }
  'Login' { if([PdvGui]::Login($Text)){'login enviado'} else {'login falhou'} }
  'Key' {
    $h=[PdvGui]::FindTitle('JURUNENSE'); if($h -eq [IntPtr]::Zero){ $h=[PdvGui]::FindTitle('PDV 2030') }
    $map=@{ 'W'=0x57;'S'=0x53;'J'=0x4A;'O'=0x4F;'F5'=0x74;'F10'=0x79;'RETURN'=0x0D;'ESCAPE'=0x1B;'Y'=0x59;'N'=0x4E }
    if($Key -eq 'TYPE'){ [PdvGui]::TypeText($h,$Text); "typed $Text"; break }
    if(-not $map.ContainsKey($Key)){ "tecla desconhecida $Key"; exit 1 }
    $vk = [uint16]$map[$Key]
    [PdvGui]::PressVk($h,$vk); "key $Key"
  }
  'Dismiss' { "dismissed=$([PdvGui]::DismissDialogs())" }
}
