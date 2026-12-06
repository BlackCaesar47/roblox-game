# Keeps this laptop's copy of the game code in step with what Claude pushes,
# and runs Rojo so Roblox Studio gets it live. Leave this window open. Close it to stop.
$Base  = Join-Path $env:USERPROFILE 'NihalGame'
$Game  = Join-Path $Base 'game'
$git   = Join-Path $Base 'tools\git\cmd\git.exe'
$rojo  = Join-Path $Base 'tools\rojo\rojo.exe'
$Log   = Join-Path $Base 'rojo-log.txt'
$Err   = Join-Path $Base 'rojo-errors.txt'
$env:GIT_TERMINAL_PROMPT = '0'
$Host.UI.RawUI.WindowTitle = 'Claude Sync - leave open'
Set-Location $Game

function G { & $git -c credential.helper= @args 2>&1 }

# Old Rojo copies keep running after this window is closed and block the new one. Stop them.
Get-Process -Name rojo -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1

function Start-Rojo {
    Start-Process -FilePath $rojo -ArgumentList 'serve', 'default.project.json' `
        -WorkingDirectory $Game -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput $Log -RedirectStandardError $Err
}

G fetch --quiet origin main | Out-Null
G reset --quiet --hard origin/main | Out-Null
$rojoProc = Start-Rojo

Write-Host ''
Write-Host '  CLAUDE SYNC IS ON' -ForegroundColor Green
Write-Host '  In Roblox Studio: Plugins tab -> Rojo -> Connect' -ForegroundColor Yellow
Write-Host '  New code from Claude shows up here within a few seconds.' -ForegroundColor Gray
Write-Host ''

try {
    while ($true) {
        if ($rojoProc.HasExited) {
            Write-Host 'Rojo stopped. Its last message:' -ForegroundColor Red
            foreach ($f in $Err, $Log) { if (Test-Path $f) { Get-Content $f -Tail 6 | ForEach-Object { Write-Host "    $_" -ForegroundColor Red } } }
            Write-Host 'Take a photo of this window and send it to Claude. Trying again in 10 seconds...' -ForegroundColor Yellow
            Start-Sleep -Seconds 10
            Get-Process -Name rojo -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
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
