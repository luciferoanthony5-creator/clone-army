# Brings the Roblox Studio window to the front. Studio ignores simulated input and stops
# rendering captures while another window covers it.
Add-Type @'
using System; using System.Runtime.InteropServices;
public class StudioWin { [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c); [DllImport("user32.dll")] public static extern bool IsIconic(IntPtr h); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e); }
'@
# FOCUS_PID picks one window when several Studios are open (a multiplayer test).
$p = Get-Process RobloxStudioBeta -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 -and $(if ($env:FOCUS_PID) { $_.Id -eq [int]$env:FOCUS_PID } else { $_.MainWindowTitle -like "*Clone Army*" }) } | Select-Object -First 1
if ($p) {
	if ([StudioWin]::IsIconic($p.MainWindowHandle)) { [StudioWin]::ShowWindow($p.MainWindowHandle, 9) | Out-Null }
	[StudioWin]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero)
	[StudioWin]::SetForegroundWindow($p.MainWindowHandle) | Out-Null
	[StudioWin]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
	Start-Sleep -Milliseconds 400
}
