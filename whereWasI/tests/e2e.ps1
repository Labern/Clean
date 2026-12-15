# End-to-end test on a real Windows desktop (GitHub Actions windows runner).
# Installs the shipped Setup.exe silently, starts WhereWasI, then uses a small
# WinForms window (which has no position memory of its own) as the subject:
# move it, close it, reopen it, and check WhereWasI put it back.
#
# Usage: powershell -File tests/e2e.ps1 -Setup download\WhereWasI-Setup.exe

param([Parameter(Mandatory = $true)][string]$Setup)
$ErrorActionPreference = 'Stop'

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class W {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowW(string c, string t);
  [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr a, int x, int y, int cx, int cy, uint f);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern bool IsZoomed(IntPtr h);
  [DllImport("user32.dll")] public static extern bool PostMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  // Visible top-level windows whose title contains `part` (empty = all titled).
  public static System.Collections.Generic.List<IntPtr> Find(string part) {
    var r = new System.Collections.Generic.List<IntPtr>();
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var sb = new System.Text.StringBuilder(512); GetWindowTextW(h, sb, 512);
      var t = sb.ToString();
      if (t.Length > 0 && (part.Length == 0 || t.Contains(part))) r.Add(h);
      return true; }, IntPtr.Zero);
    return r;
  }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static string Class(IntPtr h) { var sb = new System.Text.StringBuilder(256); GetClassNameW(h, sb, 256); return sb.ToString(); }
  public static uint Pid(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p; }
  public static string Title(IntPtr h) { var sb = new System.Text.StringBuilder(512); GetWindowTextW(h, sb, 512); return sb.ToString(); }
}
"@

$Title = 'WhereWasI Test Subject'
# The subject is a tiny compiled WinForms app (a separate process, normal
# window, no position memory of its own). Launching it through a hidden
# PowerShell does not work: Windows applies the parent's SW_HIDE to the
# first window the child shows, so the window never appears.
$tmp = if ($env:RUNNER_TEMP) { $env:RUNNER_TEMP } else { $env:TEMP }
$subjectExe = Join-Path $tmp 'WwiSubject.exe'
if (-not (Test-Path $subjectExe)) {
  Add-Type -OutputAssembly $subjectExe -OutputType WindowsApplication `
    -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System.Windows.Forms;
public static class Subject {
  public static void Main() {
    var f = new Form();
    f.Text = "$Title";
    f.StartPosition = FormStartPosition.WindowsDefaultLocation;
    f.Width = 500; f.Height = 380;
    Application.Run(f);
  }
}
"@
}

$failures = @()
function Check($name, $ok, $detail) {
  if ($ok) { Write-Host "PASS  $name  $detail" }
  else { Write-Host "FAIL  $name  $detail"; $script:failures += $name }
}

function Open-Subject {
  $sp = Start-Process $subjectExe -PassThru
  for ($i = 0; $i -lt 100; $i++) {
    $h = [W]::FindWindowW([NullString]::Value, $Title)  # $null would arrive as ""
    if ($h -ne [IntPtr]::Zero) { return $h }
    Start-Sleep -Milliseconds 150
  }
  $sp.Refresh()
  Write-Host "diag: interactive=$([Environment]::UserInteractive) session=$((Get-Process -Id $PID).SessionId) subjectExited=$($sp.HasExited) exit=$(if ($sp.HasExited) { $sp.ExitCode })"
  Get-Process | Where-Object { $_.MainWindowTitle } | ForEach-Object { Write-Host "diag window: $($_.ProcessName) '$($_.MainWindowTitle)'" }
  throw "subject window never appeared"
}

function Close-Subject($h) {
  [W]::PostMessageW($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null  # WM_CLOSE
  for ($i = 0; $i -lt 50 -and [W]::IsWindow($h); $i++) { Start-Sleep -Milliseconds 100 }
}

function Rect($h) { $r = New-Object W+RECT; [W]::GetWindowRect($h, [ref]$r) | Out-Null; return $r }
function Fmt($r) { "[$($r.L),$($r.T) $($r.R - $r.L)x$($r.B - $r.T)]" }
function Near($a, $x, $y, $w, $hgt) {
  [math]::Abs($a.L - $x) -le 4 -and [math]::Abs($a.T - $y) -le 4 -and
  [math]::Abs(($a.R - $a.L) - $w) -le 4 -and [math]::Abs(($a.B - $a.T) - $hgt) -le 4
}

# --- install exactly what testers download
$data = Join-Path $env:LOCALAPPDATA 'WhereWasI'
New-Item -ItemType Directory -Force $data | Out-Null
Set-Content (Join-Path $data 'welcomed') 'ci'   # skip the first-run dialog
$p = Start-Process $Setup -ArgumentList '/S' -PassThru -Wait
Check 'installer exits 0' ($p.ExitCode -eq 0) "exit=$($p.ExitCode)"
$exe = Join-Path $env:LOCALAPPDATA 'Programs\WhereWasI\WhereWasI.exe'
Check 'exe installed' (Test-Path $exe) $exe
$run = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).WhereWasI
Check 'start-with-Windows set' ([bool]$run) "$run"

# Baseline: where does the subject open with nobody restoring it?
$h = Open-Subject; Start-Sleep -Seconds 1
$base = Rect $h; Write-Host "baseline (no WhereWasI): $(Fmt $base)"
Close-Subject $h

# --- start WhereWasI
$app = Start-Process $exe -PassThru
Start-Sleep -Seconds 3
Check 'WhereWasI is running' (-not $app.HasExited) ''

# 1. moved + resized window comes back
$h = Open-Subject; Start-Sleep -Seconds 2
[W]::SetWindowPos($h, [IntPtr]::Zero, 230, 170, 640, 480, 0x0014) | Out-Null  # NOZORDER|NOACTIVATE
Start-Sleep -Seconds 2
Write-Host "moved to: $(Fmt (Rect $h))"
Close-Subject $h; Start-Sleep -Seconds 1
$h = Open-Subject
$sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.ElapsedMilliseconds -lt 4000 -and -not (Near (Rect $h) 230 170 640 480)) { Start-Sleep -Milliseconds 20 }
Write-Host "time from window found to back in place: $($sw.ElapsedMilliseconds) ms"
Start-Sleep -Seconds 3
$r = Rect $h
Check 'position + size restored' (Near $r 230 170 640 480) "got $(Fmt $r), want [230,170 640x480]"

# 2. maximised comes back maximised
[W]::ShowWindow($h, 3) | Out-Null; Start-Sleep -Seconds 2
Close-Subject $h; Start-Sleep -Seconds 1
$h = Open-Subject; Start-Sleep -Seconds 4
Check 'maximised restored' ([W]::IsZoomed($h)) "zoomed=$([W]::IsZoomed($h))"
[W]::ShowWindow($h, 1) | Out-Null; Start-Sleep -Seconds 1
$r = Rect $h
Check 'un-maximise returns to saved size' (Near $r 230 170 640 480) "got $(Fmt $r)"

# 3. a different spot overrides the old one
[W]::SetWindowPos($h, [IntPtr]::Zero, 60, 90, 720, 520, 0x0014) | Out-Null
Start-Sleep -Seconds 2
Close-Subject $h; Start-Sleep -Seconds 1
$h = Open-Subject; Start-Sleep -Seconds 4
$r = Rect $h
Check 'latest position wins' (Near $r 60 90 720 520) "got $(Fmt $r)"
Close-Subject $h

# 4. survives a WhereWasI restart (positions saved to disk)
Start-Sleep -Seconds 3
Stop-Process -Id $app.Id -Force; Start-Sleep -Seconds 1
$app = Start-Process $exe -PassThru; Start-Sleep -Seconds 3
$h = Open-Subject; Start-Sleep -Seconds 4
$r = Rect $h
Check 'remembered across app restart' (Near $r 60 90 720 520) "got $(Fmt $r)"
Close-Subject $h

# --- 5. contents come back: real browsers, fully closed and reopened
# Each browser gets a throwaway profile. Open a page, close the browser with
# its X (WM_CLOSE), open it again with no address, and check the page is back.
$Page = 'https://example.com/'
$Want = 'Example Domain'

function Wait-Title($part, $sec) {
  $sw = [Diagnostics.Stopwatch]::StartNew()
  while ($sw.Elapsed.TotalSeconds -lt $sec) {
    $f = [W]::Find($part); if ($f.Count) { return $f[0] }
    Start-Sleep -Milliseconds 200
  }
  return [IntPtr]::Zero
}
function Show-Windows($label) {
  Write-Host "diag ($label) windows:"
  foreach ($x in [W]::Find('')) { Write-Host "    $x '$([W]::Title($x))' $([W]::Class($x)) pid=$([W]::Pid($x))" }
}
function Close-Browser($h, $procName) {
  [W]::PostMessageW($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
  for ($i = 0; $i -lt 100 -and [W]::IsWindow($h); $i++) { Start-Sleep -Milliseconds 100 }
  for ($i = 0; $i -lt 100 -and (Get-Process $procName -ErrorAction SilentlyContinue); $i++) { Start-Sleep -Milliseconds 200 }
  Start-Sleep -Seconds 2
}
function Test-Browser($name, $exePath, $procName, $argsFirst, $argsAgain) {
  if (-not (Test-Path $exePath)) { Write-Host "SKIP  $name not installed ($exePath)"; return }
  Get-Process $procName -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 1
  Start-Process $exePath -ArgumentList $argsFirst | Out-Null
  $h = Wait-Title $Want 40
  if ($h -eq [IntPtr]::Zero) { Show-Windows $name; Check "$name opens the test page" $false ''; return }
  Write-Host "$name showing: '$([W]::Title($h))'"
  Start-Sleep -Seconds 3   # let it save its session
  Close-Browser $h $procName
  Check "$name closed" (([W]::Find($Want)).Count -eq 0) ''
  Start-Process $exePath -ArgumentList $argsAgain | Out-Null
  $h = Wait-Title $Want 25
  if ($h -eq [IntPtr]::Zero) { Show-Windows "$name after reopen" }
  Check "$name reopens with the page it had" ($h -ne [IntPtr]::Zero) $(if ($h -ne [IntPtr]::Zero) { "'$([W]::Title($h))'" } else { 'page did not come back' })
  Start-Sleep -Seconds 4   # WhereWasI waits 1.5 s before closing a leftover blank window
  $blank = @([W]::Find('New Tab')) + @([W]::Find('New tab'))
  Check "$name has no leftover blank window" ($blank.Count -eq 0) "$($blank.Count) blank"
  Check "$name page still open" (([W]::Find($Want)).Count -gt 0) ''
  Show-Windows "$name final"
  foreach ($x in [W]::Find('')) { if ([W]::Title($x) -match 'Chrome|Edge|Firefox') { [W]::PostMessageW($x, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null } }
  Start-Sleep -Seconds 3
  Get-Process $procName -ErrorAction SilentlyContinue | Stop-Process -Force
}

$cr = '--no-first-run', '--no-default-browser-check', '--disable-search-engine-choice-screen', '--hide-crash-restore-bubble'
$cd = Join-Path $tmp 'chrome-prof'
Test-Browser 'Chrome' "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" 'chrome' `
  (@("--user-data-dir=$cd") + $cr + $Page) (@("--user-data-dir=$cd") + $cr)
$ed = Join-Path $tmp 'edge-prof'
Test-Browser 'Edge' "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" 'msedge' `
  (@("--user-data-dir=$ed") + $cr + $Page) (@("--user-data-dir=$ed") + $cr)

# Firefox: a fresh named profile in the normal place (where WhereWasI looks).
$ff = "$env:ProgramFiles\Mozilla Firefox\firefox.exe"
if (Test-Path $ff) {
  Start-Process $ff -ArgumentList '-CreateProfile', 'wwi' -Wait
  $pd = Get-ChildItem "$env:APPDATA\Mozilla\Firefox\Profiles" -Directory | Where-Object Name -like '*.wwi' | Select-Object -First 1
  # Quiet first run, so the test page is the only tab.
  @('user_pref("browser.aboutwelcome.enabled", false);',
    'user_pref("browser.startup.homepage_override.mstone", "ignore");',
    'user_pref("browser.shell.checkDefaultBrowser", false);',
    'user_pref("datareporting.policy.dataSubmissionPolicyBypassNotification", true);',
    'user_pref("toolkit.telemetry.reportingpolicy.firstRun", false);',
    'user_pref("trailhead.firstrun.didSeeAboutWelcome", true);') | Set-Content (Join-Path $pd.FullName 'user.js')
  Test-Browser 'Firefox' $ff 'firefox' @('-P', 'wwi', '-no-remote', $Page) @('-P', 'wwi', '-no-remote')
  Write-Host "Firefox user.js:"; Get-Content (Join-Path $pd.FullName 'user.js')
} else { Write-Host "SKIP  Firefox not installed" }

# File Explorer: close a folder window, open File Explorer again, same folder.
$fold = Join-Path $tmp 'WwiFolderTest'; New-Item -ItemType Directory -Force $fold | Out-Null
Start-Process explorer.exe -ArgumentList "`"$fold`""
$h = Wait-Title 'WwiFolderTest' 20
if ($h -eq [IntPtr]::Zero) { Show-Windows 'explorer'; Check 'Explorer opens the test folder' $false '' }
else {
  Start-Sleep -Seconds 3
  [W]::PostMessageW($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
  for ($i = 0; $i -lt 50 -and [W]::IsWindow($h); $i++) { Start-Sleep -Milliseconds 100 }
  Start-Sleep -Seconds 2
  Start-Process explorer.exe
  $h = Wait-Title 'WwiFolderTest' 15
  if ($h -eq [IntPtr]::Zero) { Show-Windows 'explorer after reopen' }
  Check 'File Explorer reopens on the folder it had' ($h -ne [IntPtr]::Zero) ''
  if ($h -ne [IntPtr]::Zero) { [W]::PostMessageW($h, 0x0010, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null }
}

# 6. pause stops restoring is UI-only; skipped. Quit cleanly.
Stop-Process -Id $app.Id -Force -ErrorAction SilentlyContinue

Write-Host "`n----- log.txt -----"
Get-Content (Join-Path $data 'log.txt') -ErrorAction SilentlyContinue
Write-Host "`n----- positions.json -----"
Get-Content (Join-Path $data 'positions.json') -ErrorAction SilentlyContinue

if ($failures.Count) { Write-Host "`nFAILED: $($failures -join ', ')"; exit 1 }
Write-Host "`nALL PASSED"
