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
@onready var p1_label: Label = $Screens/HUD/%P1Label
@onready var p2_label: Label = $Screens/HUD/%P2Label
@onready var high_score_label: Label = $Screens/HUD/%HighScoreLabel
@onready var result_label: Label = $Screens/GameOver/%ResultLabel
@onready var host_address: Label = $Screens/Host/%HostAddress
@onready var ip_input: LineEdit = $Screens/Join/%IpInput
@onready var connection_status: Label = $Screens/Connection/%StatusLabel
@onready var fullscreen_button: CheckButton = $Screens/Settings/%Fullscreen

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
	GameState.score_changed.connect(func(_id, _s): refresh_hud())
	GameState.lives_changed.connect(func(_id, _l): refresh_hud())
	fullscreen_button.button_pressed = GameState.fullscreen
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
			_show_host()
		"Join":
			show_screen("join")
		"Connect":
			_show_join_status()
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
			show_screen(settings_back if screen == "settings" else BACK.get(screen, "menu"))


# ---------------- Screens ----------------
func show_screen(key: String) -> void:
	current_screen = key
	for name in screens:
		screens[name].visible = name == key
	hud.visible = GameState.state in [GameState.State.PLAYING, GameState.State.PAUSED]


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
	p1_label.text = "P1  Score: %d   Lives: %d" % [GameState.scores[1], GameState.lives[1]]
	p2_label.text = "P2  Score: %d   Lives: %d" % [GameState.scores[2], GameState.lives[2]]
	p2_label.visible = GameState.player_count == 2
	high_score_label.text = "High Score: %d" % GameState.high_score


func set_game_over_result(new_record: bool) -> void:
	var record := "\nNEW HIGH SCORE!" if new_record else ""
	if GameState.player_count == 1:
		result_label.text = "Your score: %d%s" % [GameState.scores[1], record]
	else:
		result_label.text = "%s\nP1: %d   P2: %d%s" % [
			GameState.winner_text(), GameState.scores[1], GameState.scores[2], record]


# ---------------- Online screens (waiting on Role 3) ----------------
func _show_host() -> void:
	var address := "No IPv4 address found"
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127."):
			address = ip
			break
	host_address.text = "Host IP: " + address
	show_screen("host")


func _show_join_status() -> void:
	var address := ip_input.text.strip_edges()
	if not address.is_valid_ip_address():
		connection_status.text = "Enter a valid host IP address."
	else:
		connection_status.text = "Online connection is pending implementation."
	show_screen("connection")
