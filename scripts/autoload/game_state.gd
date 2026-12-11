extends Node
## Global game state (autoload "GameState").
## Owns: state machine, scores/lives for both players, input map, save/load.

enum State { MENU, PLAYING, PAUSED, GAME_OVER }

signal state_changed(new_state: int)
signal score_changed(player_id: int, score: int)
signal lives_changed(player_id: int, lives: int)
signal wave_changed(wave: int)

const SAVE_PATH := "user://save.cfg"
const START_LIVES := 3

## Input map: p1_ / p2_ actions are created at startup so the project
## works without editing Project Settings by hand.
const KEYS := {
	"p1_up": KEY_W, "p1_down": KEY_S, "p1_left": KEY_A, "p1_right": KEY_D, "p1_shoot": KEY_SPACE,
	"p2_up": KEY_UP, "p2_down": KEY_DOWN, "p2_left": KEY_LEFT, "p2_right": KEY_RIGHT, "p2_shoot": KEY_ENTER,
	"pause": KEY_ESCAPE, "restart": KEY_R, "to_menu": KEY_M,
}

var state: int = State.MENU
var scores := {1: 0, 2: 0}
var lives := {1: START_LIVES, 2: START_LIVES}
var high_score := 0
var wave := 0
var player_count := 2
var fullscreen := false
var music_volume := 0.7
var sfx_volume := 0.8


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input_map()
	load_data()
	_apply_fullscreen()


# ---------------- State machine ----------------
func change_state(new_state: int) -> void:
	state = new_state
	get_tree().paused = (new_state == State.PAUSED)
	state_changed.emit(new_state)


# ---------------- Match data ----------------
func reset_match() -> void:
	wave = 0
	for id in [1, 2]:
		scores[id] = 0
		lives[id] = START_LIVES
		score_changed.emit(id, 0)
		lives_changed.emit(id, START_LIVES)


func set_wave(number: int) -> void:
	wave = number
	wave_changed.emit(number)


func add_score(player_id: int, amount: int) -> void:
	scores[player_id] += amount
	score_changed.emit(player_id, scores[player_id])


func lose_life(player_id: int) -> int:
	lives[player_id] = max(lives[player_id] - 1, 0)
	lives_changed.emit(player_id, lives[player_id])
	return lives[player_id]


func is_match_over() -> bool:
	if player_count == 1:
		return lives[1] <= 0
	return lives[1] <= 0 and lives[2] <= 0


func winner_text() -> String:
	if scores[1] > scores[2]:
		return "PLAYER 1 WINS"
	elif scores[2] > scores[1]:
		return "PLAYER 2 WINS"
	return "DRAW"


## Returns true if a new high score was saved.
func commit_high_score() -> bool:
	var best: int = max(scores[1], scores[2])
	if best > high_score:
		high_score = best
		save_data()
		return true
	return false


# ---------------- Save / Load (ConfigFile) ----------------
func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "high_score", high_score)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "music_volume", music_volume)
	cfg.set_value("settings", "sfx_volume", sfx_volume)
	cfg.save(SAVE_PATH)


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		high_score = cfg.get_value("stats", "high_score", 0)
		fullscreen = cfg.get_value("settings", "fullscreen", false)
		music_volume = cfg.get_value("settings", "music_volume", music_volume)
		sfx_volume = cfg.get_value("settings", "sfx_volume", sfx_volume)


# ---------------- Settings ----------------
func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_fullscreen()
	save_data()


func set_volumes(music: float, sfx: float) -> void:
	music_volume = music
	sfx_volume = sfx
	save_data()


func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


# ---------------- Input map ----------------
func _setup_input_map() -> void:
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, ev)
