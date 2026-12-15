# Dig for Ancient Anime Girls

Start with [the gameplay flow](docs/GAMEPLAY-FLOW.md). The game currently supports one active dig or fight across the server. Player collections and coins last for the session.

## Open the project

Use Roblox Studio with the Rojo plugin and Rojo 7.7.1 (pinned in rokit.toml). Run commands from the directory containing this README.

Open **Dig-for-Ancient-Anime-Girls-Working.rbxlx** locally. Reuse the open Studio session. On a fresh clone only, bootstrap the missing file from the tracked map and model snapshots before opening it.

```powershell
$place = 'Dig-for-Ancient-Anime-Girls-Working.rbxlx'
if (-not (Test-Path -LiteralPath $place)) { rojo build default.project.json -o $place }
```

Start the live server or reuse the same verified profile.

```powershell
rojo serve live.project.json --address 127.0.0.1 --port 34874
```

Connect the plugin in Edit mode to **127.0.0.1:34874**. Expect **Dig for Ancient Anime Girls - live scripts**. Review the preview for unexpected deletions. Keep Script Sync off for these scripts.

## Checks

```powershell
rojo --version
rojo build default.project.json -o (Join-Path $env:TEMP 'Dig-check.rbxlx')
rojo sourcemap live.project.json -o (Join-Path $env:TEMP 'Dig-map.json')
git diff --check
```

The standalone build checks mapping and snapshots. Use Studio Script Analysis for Luau diagnostics and the [manual checks](docs/GAMEPLAY-FLOW.md#manual-checks) for runtime behavior. Studio uses 63 HP for Stone. Set StudioHealthMultipliers.Moss to 1 in PrototypeConfig for 105 HP.

## What travels with Git

The live profile syncs src only. Studio owns Workspace, lighting and ServerScriptService.Server.ExpeditionFinds. Save local changes to the same place. Export the two root map models to assets/maps and the collectible folder to assets/models when changing them. Keep lighting settings in default.project.json aligned. A clone reproduces these snapshots, not subsequent local Studio edits. Slash audio references Roblox asset 96667910 and depends on runtime access.
