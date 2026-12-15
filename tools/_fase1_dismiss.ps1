Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class DismissAll {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  public static int Run() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    int n=0;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      var sb=new StringBuilder(64); GetWindowText(h,sb,64); string title=sb.ToString();
      if(title=="Informação"||title=="Information"||title=="Warning"||title=="Error"||title=="Confirm"||title.IndexOf("Confirm")>=0){
        EnumChildWindows(h,(c,x)=>{ var t2=new StringBuilder(32); GetWindowText(c,t2,32);
          string b=t2.ToString();
          if(b=="OK"||b=="Yes"||b=="Sim"){ SendMessage(c,0x00F5,IntPtr.Zero,IntPtr.Zero); n++; }
          return true; }, IntPtr.Zero);
      }
      return true; }, IntPtr.Zero);
    return n;
  }
}
"@
1..6 | ForEach-Object { $r=[DismissAll]::Run(); if($r -gt 0){"dismissed=$r"}; Start-Sleep -Milliseconds 400 }
