# "Call Nish" button: asks what Nihal needs, then buzzes Nish's phone (ntfy, no account needed).
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Windows.Forms
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$Topic = 'nihal-roblox-ickpfiie3f'

$msg = [Microsoft.VisualBasic.Interaction]::InputBox(
    "What do you want Claude to build or fix next?`n`nWrite all of it in one go (e.g. add a shop, make the sword do more damage, the door doesn't open).",
    'Call Nish', '')
if ([string]::IsNullOrWhiteSpace($msg)) { exit }

try {
    $body = [Text.Encoding]::UTF8.GetBytes($msg)
    Invoke-RestMethod -Method Post -Uri "https://ntfy.sh/$Topic" -Body $body `
        -Headers @{ Title = 'Nihal needs Claude (Roblox)'; Tags = 'video_game'; Priority = 'high' } | Out-Null
    [System.Windows.Forms.MessageBox]::Show("Sent to Nish. New code will show up in the Claude Sync window when it's ready.", 'Call Nish') | Out-Null
} catch {
    [System.Windows.Forms.MessageBox]::Show("Couldn't send (internet?). Text or call Nish instead.`n`n$($_.Exception.Message)", 'Call Nish') | Out-Null
}
