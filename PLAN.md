# Plan for Next Work (Group 7, Space Shooter 2P)

## Where we are now
- **Role 2 (GDScript):** playable local 2-player build with placeholder graphics.
  The game loop, state machine, input map, scoring, lives, difficulty ramp, and high-score
  save are all done.
- **Role 1 (UI/UX):** the full screen flow is done (Main Menu, Mode Select, 2-Player choice,
  Lobby, Host, Join, Connection, Settings, Controls, HUD, Pause, AI Copilot, Game Over).
  The final art, fonts, animations and sound are still missing.
- **Integration (Role 2):** Role 1's screens are merged into `main`. 1-player mode is wired into
  the game state, the fullscreen setting is saved, and returning to the menu clears the match.
- **Role 3 (Multiplayer)** and **Role 4 (AI/LLM):** these will plug into the structure below.

## Next steps by role

### Role 2: GDScript Developer / Integration (owner of this repo)
1. Split the code-built nodes into real `.tscn` scenes (`player.tscn`, `enemy.tscn`,
   `bullet.tscn`, and one scene per UI screen), so Role 1 can edit them in the editor.
2. Add gameplay variety: 2 or 3 enemy types (a shooter enemy, a tanky one), power-ups
   (rapid fire, shield, extra life), and a boss wave.
3. Add a Settings save (volume, fullscreen) to the same `ConfigFile` as the high score.
4. Add simple hit feedback hooks (signals) that Role 1 can attach sounds and particles to.
5. Integration: merge the Role 1, 3 and 4 branches into `main`, then test and fix conflicts.
6. Exports: set up `export_presets.cfg` for Windows, macOS and Web, and build the release.

### Role 1: UI/UX Designer
1. Replace the placeholder screens (Main Menu, HUD, Pause, Game Over) with themed Control scenes.
2. Add the missing screens: Lobby (for online play) and Settings.
3. Final art: ship sprites for P1 and P2, enemies, bullets, background, a font, and a Theme resource.
4. Animations (Tween, AnimationPlayer), sound effects, and music.

### Role 3: Multiplayer Engineer
1. Online mode with `ENetMultiplayerPeer`: host, join, and a lobby.
2. Sync the players and enemies with `MultiplayerSpawner` and `MultiplayerSynchronizer`
   (the host is authoritative over enemies and scores).
3. Disconnect handling and testing with two instances on the same machine.
4. Optional: an online leaderboard backend.

### Role 4: AI Integration Engineer
1. An in-game text chatbot (an "AI co-pilot" that gives tips and comments on the match),
   using `HTTPRequest` through a small proxy so no API key ships in the client.
2. Timeouts, a fallback message when the call fails, and short responses to keep costs down.
3. Bonus: voice (speech-to-text and text-to-speech).

## Integration points already in the code
| Hook | Where | Used by |
|---|---|---|
| `GameState.state_changed` signal | `scripts/autoload/game_state.gd` | Role 1 (screens), Role 4 (chat triggers) |
| `GameState.score_changed` / `lives_changed` | same | Role 1 (HUD), Role 3 (sync) |
| `player_id` + `p1_`/`p2_` prefix | `scripts/player.gd` | Role 3 (map a network peer to a player) |
| `screens` dictionary | `scripts/main.gd` | Role 1 (replace with designed scenes) |

## Timeline (proposed)
| Week | Goal |
|---|---|
| 1 | Role 1 delivers art and themed screens; Role 2 converts the code-built nodes to `.tscn` scenes |
| 2 | Role 3 adds online host/join; Role 2 adds enemy types and power-ups |
| 3 | Role 4 adds the chatbot; Role 2 integrates all branches |
| 4 | Polish, bug fixing, exports, and the final demo |
