# Plan for Next Work (Group 7, Space Shooter 2P)

## Where we are now
- **Role 1 (UI/UX):** done. All 14 screens are `.tscn` scenes with a shared Theme
  (Main Menu, Mode Select, 2-Player choice, Lobby, Host, Join, Connection, Disconnected,
  Settings, Controls, HUD, Pause, AI Copilot, Game Over). Original art: ship sprites for
  both players, an enemy drone, bullets, a nebula background, heart and star icons, and
  an app icon. A 32px tile set with an asteroid terrain set, custom data layers
  (`solid`, `damage`, `kind`) and collision. Animations: screen fade-ins, button hover,
  a title pulse (AnimationPlayer), explosions, engine trails, hit flash, screen shake and
  HUD pops. Sound: 6 sound effects, menu and battle music, and volume sliders.
- **Role 2 (GDScript):** the game is fully playable in 1-player and local 2-player modes.
  The game loop, state machine, `p1_`/`p2_` input map, scoring, lives, difficulty ramp,
  and the saved high score and fullscreen setting are done. The player, enemy and bullet
  are now real `.tscn` scenes, and Role 1's screens are integrated through signals.
  `Grid.gd` is the data grid behind enemy waves (6 formations, each wave faster) and the
  asteroid field, a `TileMapLayer` that scrolls through every 3rd wave. Ships take damage
  from the tiles' `damage` custom data, and bullets break tiles (+2 points).
- **Role 3 (Multiplayer)** and **Role 4 (AI/LLM):** not started. Their screens (Lobby,
  Host, Join, Connection, AI Copilot) are ready and waiting for their code.

## Project structure by role
```
project.godot
scenes/
  main.tscn                    Role 2: Main scene (Starfield, World, SpawnTimer, UI)
  game/                        Role 2: player.tscn, enemy.tscn, bullet.tscn, asteroid_field.tscn
  ui/                          Role 1
    ui.tscn                    UI layer holding every screen
    screens/*.tscn             one scene per screen
    theme/space_duo_theme.tres shared colors, button styles, font sizes
  fx/explosion.tscn            Role 1: explosion particles
assets/                        Role 1
  sprites/  icons/  backgrounds/
  tiles/space_tiles.png        tile art (4x4 asteroid terrain + 4 special tiles)
  tiles/space_tileset.tres     TileSet: 32px tiles, terrain set, custom data, physics
  audio/sfx/  audio/music/
scripts/
  autoload/game_state.gd       Role 2: state machine, scores, lives, input map, save/load
  game/                        Role 2: main.gd, player.gd, enemy.gd, bullet.gd, starfield.gd,
                               grid.gd (data grid), wave_spawner.gd, asteroid_field.gd
  ui/                          Role 1: ui.gd (screen switching, HUD), screen.gd (base screen),
                               audio.gd (autoload "Audio"), fx.gd (autoload "Fx"), explosion.gd
```
**How the two sides talk:** every button in a screen sends its node name (for example
`PlayAgain`) to `ui.gd`, which then sends a signal to `main.gd` (`start_requested`,
`restart_requested`, `resume_requested`, `menu_requested`, `quit_requested`). The UI reads
the scores and lives from `GameState`. So Role 1 can restyle or move any screen in the
editor without touching the game code, as long as the button names stay the same.

## Next steps by role

### Role 1: UI/UX Designer
Done, including the Orbitron font (SIL Open Font License, see `assets/fonts/OFL.txt`). Optional polish: more art for any new
enemy types or power-ups that Role 2 adds.

**Asset pipeline (placeholder to final):** to change any art or sound, replace the file
in `assets/` with a new one of the same name. Godot re-imports it and every scene picks
it up. New tiles go in `space_tiles.png` and are set up in `space_tileset.tres`.

### Role 2: GDScript Developer / Integration
1. Gameplay variety: 2 or 3 enemy types (a shooter enemy, a tanky one), power-ups
   (rapid fire, shield, extra life), and a boss wave.
2. Integration: merge the Role 1, 3 and 4 branches into `main`, then test and fix conflicts.
3. Exports: `export_presets.cfg` is set up for Windows (`SpaceDuo.exe`) and macOS
   (`SpaceDuo.zip`, universal, ad-hoc signed). To build, install the Godot 4.3 export
   templates (Editor > Manage Export Templates), then Project > Export.

### Role 3: Multiplayer Engineer
1. Online mode with `ENetMultiplayerPeer`: host, join, and a lobby, using the Host,
   Join and Connection screens that already exist. **Implemented** on UDP port 2456.
2. Host-authoritative simulation: client input RPCs, authoritative collisions and
   scoring, and serialized state snapshots for players, enemies, bullets, asteroid
   fields, wave, lives, scores, and match state. **Implemented** with RPC snapshots.
3. Disconnect handling and synchronized match restart. **Implemented**; two-instance
   execution should be checked in the Godot editor using the README steps.
4. Optional online leaderboard backend is not included.

### Role 4: AI Integration Engineer
1. An in-game text chatbot in the AI Copilot screen, giving tips and comments on the match,
   using `HTTPRequest` through a small proxy so no API key ships in the client.
2. Timeouts, a fallback message when the call fails, and short responses to keep costs down.
3. Bonus: voice (speech-to-text and text-to-speech).

## Integration points already in the code
| Hook | Where | Used by |
|---|---|---|
| `GameState.state_changed` signal | `scripts/autoload/game_state.gd` | Role 1 (screens), Role 4 (chat triggers) |
| `GameState.score_changed` / `lives_changed` | same | Role 1 (HUD), Role 3 (sync) |
| `player_id` + `p1_`/`p2_` prefix | `scripts/game/player.gd` | Role 3 (map a network peer to a player) |
| `ui.gd` signals (`start_requested`, ...) | `scripts/ui/ui.gd` | Role 2 (game loop) |
| Host / Join / Connection screens | `scenes/ui/screens/` | Role 3 |
| AI Copilot screen (`MessageInput`, `InfoLabel`) | `scenes/ui/screens/chat.tscn` | Role 4 |

## Timeline (proposed)
| Week | Goal |
|---|---|
| 1 | Role 2 adds enemy types, power-ups and exports |
| 2 | Role 3 adds online host/join |
| 3 | Role 4 adds the chatbot; Role 2 integrates all branches |
| 4 | Polish, bug fixing, exports, and the final demo |
