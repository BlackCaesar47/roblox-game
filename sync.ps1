# Keeps this laptop's copy of the game code in step with what Claude pushes,
# and runs Rojo so Roblox Studio gets it live. Leave this window open. Close it to stop.
$Base  = Join-Path $env:USERPROFILE 'NihalGame'
$Game  = Join-Path $Base 'game'
$git   = Join-Path $Base 'tools\git\cmd\git.exe'
$rojo  = Join-Path $Base 'tools\rojo\rojo.exe'
$env:GIT_TERMINAL_PROMPT = '0'
$Host.UI.RawUI.WindowTitle = 'Claude Sync - leave open'
Set-Location $Game

function G { & $git -c credential.helper= @args 2>&1 }
function Start-Rojo {
    Start-Process -FilePath $rojo -ArgumentList 'serve', 'default.project.json' `
        -WorkingDirectory $Game -WindowStyle Minimized -PassThru
}

G fetch --quiet origin main | Out-Null
G reset --quiet --hard origin/main | Out-Null

# "Call Nish" button on the desktop
$callLnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Call Nish.lnk'
if (-not (Test-Path $callLnk)) {
    $s = (New-Object -ComObject WScript.Shell).CreateShortcut($callLnk)
    $s.TargetPath = 'powershell.exe'
    $s.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Game\call-nish.ps1`""
    $s.WorkingDirectory = $Game
    $s.Save()
}

$rojoProc = Start-Rojo

Write-Host ''
Write-Host '  CLAUDE SYNC IS ON' -ForegroundColor Green
Write-Host '  In Roblox Studio: Plugins tab -> Rojo -> Connect' -ForegroundColor Yellow
Write-Host '  New code from Claude shows up here within a few seconds.' -ForegroundColor Gray
Write-Host '  Need something built? Double-click "Call Nish" on the desktop.' -ForegroundColor Magenta
Write-Host ''

try {
    while ($true) {
        if ($rojoProc.HasExited) {
            Write-Host 'Rojo stopped, restarting it... (then press Connect in Studio again)' -ForegroundColor Yellow
            $rojoProc = Start-Rojo
        }
        G fetch --quiet origin main | Out-Null
        $here  = (G rev-parse HEAD | Select-Object -First 1)
        $there = (G rev-parse origin/main | Select-Object -First 1)
        if ($here -and $there -and $here -ne $there) {
            G reset --quiet --hard origin/main | Out-Null
            $msg = (G log -1 --pretty=%s | Select-Object -First 1)
            Write-Host ("[{0}]  New code: {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg) -ForegroundColor Cyan
        }
        Start-Sleep -Seconds 3
    }
} finally {
    if ($rojoProc -and -not $rojoProc.HasExited) { Stop-Process -Id $rojoProc.Id -Force }
}
