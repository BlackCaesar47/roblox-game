# One-time setup for the Roblox laptop. No sign-in anywhere.
# Run in PowerShell:  irm https://raw.githubusercontent.com/BlackCaesar47/roblox-game/refs/heads/main/setup.ps1 | iex
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'

$RepoUrl = 'https://github.com/BlackCaesar47/roblox-game.git'
$Base    = Join-Path $env:USERPROFILE 'NihalGame'
$Tools   = Join-Path $Base 'tools'
$Game    = Join-Path $Base 'game'
$GitZip  = 'https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/MinGit-2.56.1.2-64-bit.zip'
$RojoZip = 'https://github.com/rojo-rbx/rojo/releases/download/v7.7.1/rojo-7.7.1-windows-x86_64.zip'

function Get-Zip($url, $dest) {
    $tmp = Join-Path $env:TEMP ([IO.Path]::GetRandomFileName() + '.zip')
    Invoke-WebRequest -Uri $url -OutFile $tmp -UseBasicParsing
    Expand-Archive -Path $tmp -DestinationPath $dest -Force
    Remove-Item $tmp -Force
}

New-Item -ItemType Directory -Force -Path $Tools | Out-Null

$git = Join-Path $Tools 'git\cmd\git.exe'
if (-not (Test-Path $git)) {
    Write-Host '1/4  Getting Git (small, no install needed)...' -ForegroundColor Cyan
    Get-Zip $GitZip (Join-Path $Tools 'git')
} else { Write-Host '1/4  Git already here' -ForegroundColor DarkGray }

$rojo = Join-Path $Tools 'rojo\rojo.exe'
if (-not (Test-Path $rojo)) {
    Write-Host '2/4  Getting Rojo...' -ForegroundColor Cyan
    Get-Zip $RojoZip (Join-Path $Tools 'rojo')
} else { Write-Host '2/4  Rojo already here' -ForegroundColor DarkGray }

$ErrorActionPreference = 'Continue'   # git/rojo print normal messages that PowerShell would treat as errors
$env:GIT_TERMINAL_PROMPT = '0'
if (-not (Test-Path (Join-Path $Game '.git'))) {
    Write-Host '3/4  Downloading the game code...' -ForegroundColor Cyan
    & $git -c credential.helper= clone --quiet $RepoUrl $Game
} else { Write-Host '3/4  Game code already here' -ForegroundColor DarkGray }

Write-Host '4/4  Putting the Rojo plugin into Roblox Studio...' -ForegroundColor Cyan
& $rojo plugin install

# Desktop shortcut for every next time
$lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Claude Sync.lnk'
$sh = New-Object -ComObject WScript.Shell
$s = $sh.CreateShortcut($lnk)
$s.TargetPath = 'powershell.exe'
$s.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Game\sync.ps1`""
$s.WorkingDirectory = $Game
$s.Save()

Write-Host ''
Write-Host 'Done. A "Claude Sync" icon is on your desktop for next time.' -ForegroundColor Green
Write-Host 'If Roblox Studio is open, close it and open it again (so it sees the Rojo plugin).' -ForegroundColor Yellow
Write-Host 'Starting sync now...' -ForegroundColor Green
& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Game 'sync.ps1')
