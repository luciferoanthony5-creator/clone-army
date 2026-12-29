# Publishes the open place to live players with Studio's Publish to Roblox shortcut (Alt+P).
# Stop Play and save_place first. Studio's own log says whether it worked: the place's updateTime
# in Open Cloud does not change on a publish. -CheckOnly prints the last publish and presses nothing.
param([switch]$CheckOnly)
# The log says "Publish succeeded" after a plain save too: only publishType=1 is a release, 2 is a save.
function Get-LastPublish {
  Get-ChildItem "$env:LOCALAPPDATA\Roblox\logs" -Filter *Studio* | Where-Object LastWriteTime -gt (Get-Date).AddDays(-2) | ForEach-Object {
    $release = $false
    Select-String -Path $_.FullName -Pattern 'publishType=\d', 'Publish succeeded for placeId 109896577977666' | ForEach-Object {
      if ($_.Line -match 'publishType=(\d)') { $release = $Matches[1] -eq '1' }
      elseif ($release) { $_.Line.Split(',')[0]; $release = $false }
    }
  } | Sort-Object | Select-Object -Last 1
}
if ($CheckOnly) { "last publish: $(Get-LastPublish)"; exit 0 }
$before = Get-LastPublish
& "$PSScriptRoot\focus-studio.ps1"
Add-Type @'
using System; using System.Runtime.InteropServices;
public class W2 { [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p); }
'@
function Test-Studio { $q=0; [W2]::GetWindowThreadProcessId([W2]::GetForegroundWindow(),[ref]$q) | Out-Null; $w=Get-Process -Id $q; $w.ProcessName -eq 'RobloxStudioBeta' -and $w.MainWindowTitle -like '*Clone Army*' }
if (-not (Test-Studio)) { "This game's Studio is not in front; nothing pressed"; exit 1 }
[StudioWin]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [StudioWin]::keybd_event(0x50,0,0,[UIntPtr]::Zero); [StudioWin]::keybd_event(0x50,0,2,[UIntPtr]::Zero); [StudioWin]::keybd_event(0x12,0,2,[UIntPtr]::Zero)
foreach ($i in 1..20) {
  Start-Sleep -Seconds 2
  $after = Get-LastPublish
  if ($after -ne $before) { "published: $after"; exit 0 }
}
"No publish in Studio's log after 40 seconds"; exit 1
