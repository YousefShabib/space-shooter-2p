extends CanvasLayer
## UI layer (scenes/ui/ui.tscn), Role 1.
## Switches between the screens and fills the HUD. It never touches the
## game world: it only sends requests to main.gd through signals and
## reads data from GameState.

signal start_requested(player_count: int)
signal restart_requested
signal resume_requested
signal menu_requested
signal quit_requested
signal host_requested
signal join_requested(address: String)

const P1_COLOR := Color(0.3, 0.9, 1.0)

var current_screen := ""
var settings_back := "menu"

@onready var screens := {
	"menu": $Screens/MainMenu,
	"mode": $Screens/ModeSelect,
	"two_players": $Screens/TwoPlayers,
	"lobby": $Screens/Lobby,
	"host": $Screens/Host,
	"join": $Screens/Join,
	"connection": $Screens/Connection,
	"disconnected": $Screens/Disconnected,
	"settings": $Screens/Settings,
	"controls": $Screens/Controls,
	"pause": $Screens/Pause,
	"chat": $Screens/Chat,
	"game_over": $Screens/GameOver,
}
@onready var hud: Control = $Screens/HUD
@onready var ai_copilot: Button = $Screens/HUD/AICopilot
@onready var p1_score: Label = $Screens/HUD/%P1Score
@onready var p2_score: Label = $Screens/HUD/%P2Score
@onready var p1_lives: HBoxContainer = $Screens/HUD/%P1Lives
@onready var p2_lives: HBoxContainer = $Screens/HUD/%P2Lives
@onready var p2_box: Control = $Screens/HUD/%P2Box
@onready var high_score_label: Label = $Screens/HUD/%HighScoreLabel
@onready var wave_banner: Label = $Screens/HUD/%WaveBanner
@onready var result_label: Label = $Screens/GameOver/%ResultLabel
@onready var host_address: Label = $Screens/Host/%HostAddress
@onready var host_status: Label = $Screens/Host/%HostStatus
@onready var ip_input: LineEdit = $Screens/Join/%IpInput
@onready var connection_status: Label = $Screens/Connection/%StatusLabel
@onready var fullscreen_button: CheckButton = $Screens/Settings/%Fullscreen
@onready var music_slider: HSlider = $Screens/Settings/%MusicSlider
@onready var sfx_slider: HSlider = $Screens/Settings/%SfxSlider

## Where each "Back" button goes.
const BACK := {
	"mode": "menu",
	"two_players": "mode",
	"lobby": "two_players",
	"host": "lobby",
	"join": "lobby",
	"controls": "settings",
	"chat": "pause",
}


func _ready() -> void:
	for key in screens:
		screens[key].action.connect(_on_action.bind(key))
	GameState.state_changed.connect(_on_state_changed)
	GameState.score_changed.connect(_on_score_changed)
	GameState.lives_changed.connect(_on_lives_changed)
	GameState.wave_changed.connect(_on_wave_changed)
	fullscreen_button.button_pressed = GameState.fullscreen
	music_slider.value = GameState.music_volume
	sfx_slider.value = GameState.sfx_volume
	music_slider.value_changed.connect(func(_v): _on_volume_changed())
	sfx_slider.value_changed.connect(func(_v): _on_volume_changed())
	ai_copilot.pressed.connect(_open_online_astra)
	refresh_hud()


# ---------------- Button actions ----------------
func _on_action(action: String, screen: String) -> void:
	match action:
		"Play":
			show_screen("mode")
		"Settings":
			settings_back = current_screen
			show_screen("settings")
		"Quit":
			quit_requested.emit()
		"OnePlayer":
			start_requested.emit(1)
		"TwoPlayers":
			show_screen("two_players")
		"Local":
			start_requested.emit(2)
		"Online":
			show_screen("lobby")
		"Host":
			host_requested.emit()
		"Join":
			show_screen("join")
		"Connect":
			join_requested.emit(ip_input.text.strip_edges())
		"BackToJoin":
			show_screen("join")
		"BackToLobby":
			show_screen("lobby")
		"Controls":
			show_screen("controls")
		"Fullscreen":
			GameState.set_fullscreen(fullscreen_button.button_pressed)
		"Resume":
			resume_requested.emit()
		"Copilot":
			show_screen("chat")
		"MainMenu":
			menu_requested.emit()
		"PlayAgain":
			restart_requested.emit()
		"Back":
			if screen == "chat" and Network.is_online:
				if GameState.state == GameState.State.PLAYING:
					show_screen("")
				else:
					show_screen("pause")
			else:
				show_screen(settings_back if screen == "settings" else BACK.get(screen, "menu"))

# ---------------- Screens ----------------
func show_screen(key: String) -> void:
	current_screen = key

	for screen_name in screens:
		screens[screen_name].visible = screen_name == key

	hud.visible = GameState.state in [
		GameState.State.PLAYING,
		GameState.State.PAUSED
	]

	ai_copilot.visible = (
		Network.is_online
		and GameState.state == GameState.State.PLAYING
		and key == ""
	)

func _on_state_changed(new_state: int) -> void:
	if new_state == GameState.State.MENU:
		show_screen("menu")
	elif new_state == GameState.State.PLAYING:
		show_screen("")
	elif new_state == GameState.State.PAUSED:
		show_screen("pause")
	elif new_state == GameState.State.GAME_OVER:
		show_screen("game_over")
	refresh_hud()


func refresh_hud() -> void:
	p1_score.text = str(GameState.scores[1])
	p2_score.text = str(GameState.scores[2])
	_set_hearts(p1_lives, GameState.lives[1])
	_set_hearts(p2_lives, GameState.lives[2])
	p2_box.visible = GameState.player_count == 2
	high_score_label.text = str(GameState.high_score)


func _set_hearts(row: HBoxContainer, lives: int) -> void:
	for i in row.get_child_count():
		var heart := row.get_child(i) as CanvasItem
		heart.modulate.a = 1.0 if i < lives else 0.18


func _on_score_changed(player_id: int, _score: int) -> void:
	refresh_hud()
	if GameState.state == GameState.State.PLAYING:
		Fx.pop(p1_score if player_id == 1 else p2_score)


func _on_lives_changed(player_id: int, _lives: int) -> void:
	refresh_hud()
	if GameState.state == GameState.State.PLAYING:
		Fx.pop(p1_lives if player_id == 1 else p2_lives, 1.4)


## Shows "WAVE n" in the middle of the screen for a moment.
func _on_wave_changed(number: int) -> void:
	if number <= 0:
		wave_banner.modulate.a = 0.0
		return
	wave_banner.text = "WAVE %d" % number
	wave_banner.pivot_offset = wave_banner.size / 2
	wave_banner.scale = Vector2.ONE * 1.3
	var tw := wave_banner.create_tween()
	tw.tween_property(wave_banner, "modulate:a", 1.0, 0.25)
	tw.parallel().tween_property(wave_banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)
	tw.tween_interval(1.0)
	tw.tween_property(wave_banner, "modulate:a", 0.0, 0.5)


func _on_volume_changed() -> void:
	GameState.set_volumes(music_slider.value, sfx_slider.value)
	Audio.apply_volumes()


func set_game_over_result(new_record: bool) -> void:
	var record := "\nNEW HIGH SCORE!" if new_record else ""
	if GameState.player_count == 1:
		result_label.text = "Your score: %d%s" % [GameState.scores[1], record]
	else:
		result_label.text = "%s\nP1: %d   P2: %d%s" % [
			GameState.winner_text(), GameState.scores[1], GameState.scores[2], record]


# ---------------- Online screens (waiting on Role 3) ----------------
func show_host(address: String) -> void:
	host_address.text = "Host IP: " + address
	host_status.text = "Waiting for one player on port 2456..."
	show_screen("host")

func show_host_error(message: String) -> void:
	host_status.text = message

func show_connection_status(message: String) -> void:
	connection_status.text = message
	show_screen("connection")

func _show_host() -> void:
	var address := "No IPv4 address found"
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127."):
			address = ip
			break
	show_host(address)


func _show_join_status() -> void:
	var address := ip_input.text.strip_edges()
	if not address.is_valid_ip_address():
		connection_status.text = "Enter a valid host IP address."
	else:
		connection_status.text = "Connecting to %s..." % address
	show_screen("connection")
func _open_online_astra() -> void:
	if Network.is_online and GameState.state == GameState.State.PLAYING:
		show_screen("chat")


func is_astra_open() -> bool:
	return current_screen == "chat"


func reset_astra_conversations() -> void:
	screens["chat"].reset_conversations()
