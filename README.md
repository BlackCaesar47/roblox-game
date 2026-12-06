# Nihal's Roblox game

Claude writes the code here. The laptop pulls it into Roblox Studio by itself.

## First time on the laptop
1. Press the Windows key, type `powershell`, open it.
2. Paste this line and press Enter:

```
irm https://raw.githubusercontent.com/BlackCaesar47/roblox-game/refs/heads/main/setup.ps1 | iex
```

3. Open Roblox Studio (close and reopen it if it was already open). Open a Baseplate.
4. Plugins tab -> Rojo -> Connect.
5. Press Play. A glowing spinning cube with "Version 1" means it works.

## Every time after
Double-click "Claude Sync" on the desktop, then Plugins -> Rojo -> Connect in Studio.

## Need Claude?
Double-click "Call Nish" on the desktop, type what you want, press OK. Nish's phone buzzes with it.

## What lives where
- `src/server` -> ServerScriptService.Server
- `src/client` -> StarterPlayer.StarterPlayerScripts.Client
- `src/shared` -> ReplicatedStorage.Shared

Build the map (parts, terrain) in Studio as usual; Rojo only touches those three folders.
Code edits made inside Studio in those folders get overwritten by the next update.
