# Bipa e captura o texto do MessageDlg enquanto o modal bloqueia.
param([string]$Ean = '7898430447426')
$bipJob = Start-Job -ScriptBlock {
  param($script, $ean)
  powershell -NoProfile -File $script -Ean $ean
} -ArgumentList (Join-Path $PSScriptRoot '_fase1_bip.ps1'), $Ean

Add-Type @"
using System; using System.Text; using System.Runtime.InteropServices;
public class DigMsg3 {
  public delegate bool CB(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, CB cb, IntPtr l);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern int SendMessage(IntPtr h, uint m, int w, StringBuilder s);
  public const uint WM_GETTEXT=0x000D, WM_GETTEXTLENGTH=0x000E;
  public static string GetText(IntPtr h){
    int n=SendMessage(h,(int)WM_GETTEXTLENGTH,0,null);
    if(n<=0) return "";
    var sb=new StringBuilder(n+1); SendMessage(h,(int)WM_GETTEXT,n+1,sb); return sb.ToString();
  }
  public static string FindDlg() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    var all=new StringBuilder();
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      string title=GetText(h);
      if(title=="Warning"||title=="Aviso"||title=="Information"||title=="Error"||title=="Erro"){
        all.AppendLine("WIN["+title+"]");
        EnumChildWindows(h,(c,x)=>{
          var cl=new StringBuilder(64); GetClassName(c,cl,64);
          string tx=GetText(c);
          if(tx.Length>0) all.AppendLine("  "+cl+"='"+tx+"'");
          return true; }, IntPtr.Zero);
      }
      return true; }, IntPtr.Zero);
    return all.ToString();
  }
  public static int ClickOk() {
    uint t=0; foreach(var pr in System.Diagnostics.Process.GetProcessesByName("PDV2030")) t=(uint)pr.Id;
    int n=0;
    EnumWindows((h,l)=>{ uint p=0; GetWindowThreadProcessId(h,out p); if(p!=t||!IsWindowVisible(h)) return true;
      string title=GetText(h);
      if(title=="Warning"||title=="Aviso"||title=="Information"||title=="Error"||title=="Erro"||title=="Confirm"){
        EnumChildWindows(h,(c,x)=>{ string b=GetText(c);
          if(b=="OK"||b=="Yes"||b=="Sim"){ SendMessage(c,(uint)0x00F5,IntPtr.Zero,IntPtr.Zero); n++; }
          return true; }, IntPtr.Zero);
      }
      return true; }, IntPtr.Zero);
    return n;
  }
}
"@

Start-Sleep -Seconds 2
Write-Output "--- dialog ---"
Write-Output ([DigMsg3]::FindDlg())
$clicked = [DigMsg3]::ClickOk()
Write-Output "clicked=$clicked"
Wait-Job $bipJob -Timeout 30 | Out-Null
Receive-Job $bipJob
Remove-Job $bipJob -Force
