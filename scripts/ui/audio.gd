extends Node
## Audio manager (autoload "Audio"), Role 1.
## Plays sound effects on the "SFX" bus and loops music on the "Music" bus.
## The music follows the game state: menu theme in menus, battle theme in play.

const SFX := {
	"shoot": preload("res://assets/audio/sfx/shoot.wav"),
	"explosion": preload("res://assets/audio/sfx/explosion.wav"),
	"player_hit": preload("res://assets/audio/sfx/player_hit.wav"),
	"game_over": preload("res://assets/audio/sfx/game_over.wav"),
	"ui_click": preload("res://assets/audio/sfx/ui_click.wav"),
	"ui_hover": preload("res://assets/audio/sfx/ui_hover.wav"),
}
const MUSIC := {
	"menu": preload("res://assets/audio/music/menu_theme.wav"),
	"battle": preload("res://assets/audio/music/battle_theme.wav"),
}
const SFX_VOICES := 10

var _music: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _current_music := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.finished.connect(func(): _music.play())  # loop
	add_child(_music)
	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_voices.append(p)
	apply_volumes()
	GameState.state_changed.connect(_on_state_changed)


## Plays a sound effect. `pitch_jitter` adds a small random pitch change
## so repeated sounds (like shooting) do not sound identical.
func play(sfx_name: String, pitch_jitter := 0.0) -> void:
	for p in _voices:
		if not p.playing:
			p.stream = SFX[sfx_name]
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.play()
			return


func play_music(track: String) -> void:
	if track == _current_music and _music.playing:
		return
	_current_music = track
	_music.stream = MUSIC[track]
	_music.play()


func stop_music() -> void:
	_current_music = ""
	_music.stop()


func apply_volumes() -> void:
	_set_bus("Music", GameState.music_volume)
	_set_bus("SFX", GameState.sfx_volume)


func _set_bus(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx >= 0:
		AudioServer.set_bus_volume_db(idx, linear_to_db(max(linear, 0.0001)))
		AudioServer.set_bus_mute(idx, linear <= 0.0)


func _on_state_changed(state: int) -> void:
	if state == GameState.State.MENU:
		play_music("menu")
	elif state == GameState.State.PLAYING:
		play_music("battle")
	elif state == GameState.State.GAME_OVER:
		stop_music()
		play("game_over")
