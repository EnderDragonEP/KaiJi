<#
Starts a built Kaiji.exe on data of its own, says whether its window came up, and closes it.

  .claude\skills\release\scripts\try_exe.ps1 <Kaiji.exe> <data folder> [-Shot <picture.png>] [-Updates]

The data folder stands in for %APPDATA%, where Kaiji keeps kaiji.db and config.json (in a Kaiji
folder of its own), so the Kaiji data of whoever runs this is not touched, and a Kaiji that is
open stays open. A new folder starts past the first-run setup and without the check for updates.
A folder that an earlier run left is opened as it is: start the last release's exe on a folder
and then the new one on the same folder, to see the new version open what the last one wrote.

-Shot saves a picture of the window, and only of it, whatever else is on the screen.
-Updates leaves the check for updates on in a new folder: three seconds after it starts, Kaiji
asks GitHub for the latest release, and says so at the top of the window if that one is newer.
#>
param(
    [Parameter(Mandatory)][string]$Exe,
    [Parameter(Mandatory)][string]$Data,
    [string]$Shot,
    [switch]$Updates,
    [int]$Wait = 60,       # seconds the window may take to come up: a first start is slow
    [int]$Settle = 6       # seconds after that, for the page to be drawn and GitHub to answer
)
$ErrorActionPreference = 'Stop'

$exePath = (Resolve-Path $Exe).Path
$folder = Join-Path $Data 'Kaiji'
New-Item -ItemType Directory -Force $folder | Out-Null
$config = Join-Path $folder 'config.json'
if (-not (Test-Path $config)) {
    # written without a byte order mark: Kaiji reads a config.json that has one as no settings
    [IO.File]::WriteAllText($config, '{"welcomed": true, "check_updates": ' + "$([bool]$Updates)".ToLower() + '}')
}

$saved = $env:APPDATA
$env:APPDATA = (Resolve-Path $Data).Path
try { $kaiji = Start-Process $exePath -PassThru } finally { $env:APPDATA = $saved }
try {
    $until = (Get-Date).AddSeconds($Wait)
    do {
        Start-Sleep -Milliseconds 500
        $kaiji.Refresh()
    } until ($kaiji.HasExited -or $kaiji.MainWindowHandle -ne [IntPtr]::Zero -or (Get-Date) -gt $until)
    if ($kaiji.HasExited) { throw "Kaiji closed by itself, with exit code $($kaiji.ExitCode)" }
    if ($kaiji.MainWindowHandle -eq [IntPtr]::Zero) { throw "Kaiji showed no window in $Wait seconds" }
    Start-Sleep -Seconds $Settle
    $kaiji.Refresh()
    if ($kaiji.HasExited) { throw "Kaiji closed by itself, with exit code $($kaiji.ExitCode)" }
    $title = $kaiji.MainWindowTitle

    if ($Shot) {
        Add-Type -AssemblyName System.Drawing
        Add-Type -Namespace Kaiji -Name Window -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
[DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr window, out Rect rect);
[DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr window, IntPtr device, uint flags);
'@
        $rect = New-Object Kaiji.Window+Rect
        if (-not [Kaiji.Window]::GetWindowRect($kaiji.MainWindowHandle, [ref]$rect)) { throw "Kaiji's window could not be measured" }
        $bitmap = New-Object System.Drawing.Bitmap ($rect.Right - $rect.Left), ($rect.Bottom - $rect.Top)
        $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
        # the window draws itself into the picture (2: what it shows on screen, not only what GDI
        # drew), so nothing that lies over it on the screen is in it
        $device = $graphics.GetHdc()
        $drawn = [Kaiji.Window]::PrintWindow($kaiji.MainWindowHandle, $device, 2)
        $graphics.ReleaseHdc($device)
        if (-not $drawn) { throw "Kaiji's window could not be pictured" }
        $bitmap.Save($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Shot))
        $graphics.Dispose(); $bitmap.Dispose()
    }

    [void]$kaiji.CloseMainWindow()
    if (-not $kaiji.WaitForExit(10000)) { throw "Kaiji (window: '$title') did not close when asked to" }
} finally {
    # whatever went wrong, the Kaiji started here is not left open
    if (-not $kaiji.HasExited) { $kaiji.Kill(); $kaiji.WaitForExit() }
}

# Kaiji's own window, and a database it opened: an error box has another title or no database
$opened = Test-Path (Join-Path $folder 'kaiji.db')
"window:   '$title'"
"database: $(if ($opened) { 'opened' } else { 'none' })"
"exit:     $($kaiji.ExitCode)"
if ($title -notlike 'Kaiji*' -or -not $opened -or $kaiji.ExitCode -ne 0) { throw "Kaiji did not start as it should" }
"Kaiji started and closed as it should"
