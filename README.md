# The Pleiadian Wars: The Korean Front

An early playable build of a 2005-style Conquest shooter set in an alternate 1957.
It is fiction and describes no real government or people.

## Run it
1. Install [Godot 4.5](https://godotengine.org/download) (standard edition, not .NET).
2. Open `project.godot` in Godot and press F5, or run `godot --path .` in this folder.

## In this build
- Instant Action Conquest on **Kaesong — The Divided Horizon**: 5 command posts, reinforcements, victory and awards
- 16 / 32 / 64 / 128 combatants with AI that captures, fights, drives, flies, repairs and resupplies
- Five factions of seven classes each, and a timed hero for each side
- Tank, walker, hover transport, flying saucer and turret
- Third and first person, keyboard/mouse and gamepad bindings
- Codex separating book canon from game-specific lore

**Not built yet:** multiplayer and dedicated servers, campaigns, Galactic Conquest, other game modes, other maps.
See `documentation/DEVELOPMENT_JOURNAL.md`.

## Controls
WASD move · Shift sprint · Space jump · C crouch · Alt roll · left mouse fire · right mouse zoom ·
R reload · F swap weapon · G grenade · Q ability · E enter/exit · X switch seat · V view ·
H become hero (at a friendly post) · Tab scores · Esc pause.
In a saucer, Space climbs and C descends.

## Test
```bash
godot --headless --path . --import
```
```bash
godot --headless --path . res://tests/tests.tscn
```
```bash
godot --headless --path . res://tests/tests.tscn -- --bench
```

## Adding content
- **Weapons, factions, heroes, vehicle stats:** edit the JSON in the folder of the same name.
- **Maps:** copy `maps/kaesong.json`; give it a new `id`. Object types are the cases in `maps/battle_map.gd`.
- **Mods:** put `weapons.json`, `factions.json`, `heroes.json`, `vehicles.json` or `maps/*.json` in a folder under
  `user://mods/` (or `mods/`). Entries replace base entries with the same key, so supply each entry whole.
