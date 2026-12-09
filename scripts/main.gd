extends Node2D
## Main scene: owns the game loop, enemy spawning, and the screen flow
## (Main Menu -> Playing/HUD -> Pause -> Game Over -> Restart).
## The UI follows the Space Duo layout.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const StarfieldScript := preload("res://scripts/starfield.gd")

const P1_COLOR := Color(0.3, 0.9, 1.0)
const P2_COLOR := Color(1.0, 0.75, 0.25)

var world: Node2D
var spawn_timer: Timer
var elapsed := 0.0
var player_count := 2
var current_screen := ""
var settings_back := "menu"
var ip_input: LineEdit
var connection_status: Label
var host_address: Label

# UI
var ui: CanvasLayer
var screens := {}
var p1_label: Label
var p2_label: Label
var hs_label: Label
var result_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	randomize()
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.07))

	var stars: Node2D = StarfieldScript.new()
	stars.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(stars)

	world = Node2D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)

	spawn_timer = Timer.new()
	spawn_timer.process_mode = Node.PROCESS_MODE_PAUSABLE
	spawn_timer.timeout.connect(_spawn_enemy)
	add_child(spawn_timer)

	_build_ui()
	GameState.state_changed.connect(_on_state_changed)
	GameState.score_changed.connect(func(_id, _s): _refresh_hud())
	GameState.lives_changed.connect(func(_id, _l): _refresh_hud())
	GameState.change_state(GameState.State.MENU)


func _process(delta: float) -> void:
	if GameState.state == GameState.State.PLAYING:
		elapsed += delta
		# Difficulty ramps up over time.
		spawn_timer.wait_time = max(0.25, 1.1 - elapsed * 0.012)


func _unhandled_input(event: InputEvent) -> void:
	var s: int = GameState.state
	if s == GameState.State.MENU:
		if event.is_action_pressed("ui_accept") and current_screen == "menu":
			_show_screen("mode")
	elif s == GameState.State.PLAYING:
		if event.is_action_pressed("pause"):
			GameState.change_state(GameState.State.PAUSED)
	elif s == GameState.State.PAUSED:
		if event.is_action_pressed("pause"):
			if current_screen == "pause":
				_resume()
			else:
				_show_screen("pause")
		elif event.is_action_pressed("to_menu"):
			_clear_world()
			GameState.change_state(GameState.State.MENU)
	elif s == GameState.State.GAME_OVER:
		if event.is_action_pressed("restart"):
			start_game()
		elif event.is_action_pressed("to_menu"):
			GameState.change_state(GameState.State.MENU)


# ---------------- Game loop ----------------
func start_game() -> void:
	_clear_world()
	GameState.reset_match()
	elapsed = 0.0
	var size := get_viewport_rect().size
	var first_x := 0.5 if player_count == 1 else 0.35
	_spawn_player(1, P1_COLOR, Vector2(size.x * first_x, size.y - 80))
	if player_count == 2:
		_spawn_player(2, P2_COLOR, Vector2(size.x * 0.65, size.y - 80))
	spawn_timer.start(1.1)
	GameState.change_state(GameState.State.PLAYING)


func _spawn_player(id: int, col: Color, pos: Vector2) -> void:
	var p: Area2D = PlayerScript.new()
	p.setup(id, col)
	p.position = pos
	p.died.connect(_on_player_died)
	world.add_child(p)


func _spawn_enemy() -> void:
	var e: Area2D = EnemyScript.new()
	var w := get_viewport_rect().size.x
	e.position = Vector2(randf_range(40.0, w - 40.0), -30.0)
	e.speed = randf_range(120.0, 200.0) + elapsed * 2.0
	world.add_child(e)


func _on_player_died(_id: int) -> void:
	if (player_count == 1 and GameState.lives[1] == 0) or GameState.is_match_over():
		end_game()


func end_game() -> void:
	spawn_timer.stop()
	var new_record: bool = GameState.commit_high_score()
	result_label.text = "%s\nP1: %d   P2: %d%s" % [
		GameState.winner_text(), GameState.scores[1], GameState.scores[2],
		"\nNEW HIGH SCORE!" if new_record else ""]
	if player_count == 1:
		result_label.text = "Your score: %d%s" % [GameState.scores[1], "\nNEW HIGH SCORE!" if new_record else ""]
	GameState.change_state(GameState.State.GAME_OVER)


func _clear_world() -> void:
	spawn_timer.stop()
	for c in world.get_children():
		c.queue_free()


# ---------------- Screens ----------------
func _on_state_changed(new_state: int) -> void:
	match new_state:
		GameState.State.MENU:
			_show_screen("menu")
		GameState.State.PLAYING:
			_show_screen("")
		GameState.State.PAUSED:
			_show_screen("pause")
		GameState.State.GAME_OVER:
			_show_screen("game_over")
	_refresh_hud()


func _show_screen(key: String) -> void:
	current_screen = key
	for name in screens:
		screens[name].visible = name == key
	screens["hud"].visible = GameState.state in [GameState.State.PLAYING, GameState.State.PAUSED]


func _start_local(count: int) -> void:
	player_count = count
	start_game()


func _resume() -> void:
	GameState.change_state(GameState.State.PLAYING)


func _return_to_menu() -> void:
	_clear_world()
	GameState.change_state(GameState.State.MENU)


func _open_settings() -> void:
	settings_back = current_screen
	_show_screen("settings")


func _show_host() -> void:
	var address := "No IPv4 address found"
	for ip in IP.get_local_addresses():
		if ip.is_valid_ip_address() and not ip.contains(":") and not ip.begins_with("127."):
			address = ip
			break
	host_address.text = "Host IP: " + address
	_show_screen("host")


func _show_join_status() -> void:
	var address := ip_input.text.strip_edges()
	if not address.is_valid_ip_address():
		connection_status.text = "Enter a valid host IP address."
	else:
		connection_status.text = "Online connection is pending implementation."
	_show_screen("connection")


func _refresh_hud() -> void:
	p1_label.text = "P1  Score: %d   Lives: %d" % [GameState.scores[1], GameState.lives[1]]
	p2_label.text = "P2  Score: %d   Lives: %d" % [GameState.scores[2], GameState.lives[2]]
	p2_label.visible = player_count == 2
	hs_label.text = "High Score: %d" % GameState.high_score


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)

	_add_page("menu", "SPACE DUO", [
		["Play", func(): _show_screen("mode")],
		["Settings", _open_settings],
		["Quit", func(): get_tree().quit()],
	])
	_add_page("mode", "SELECT MODE", [
		["1 Player", func(): _start_local(1)],
		["2 Players", func(): _show_screen("two_players")],
		["Back", func(): _show_screen("menu")],
	])
	_add_page("two_players", "2 PLAYERS", [
		["Local · Same Device", func(): _start_local(2)],
		["Online · Two Devices", func(): _show_screen("lobby")],
		["Back", func(): _show_screen("mode")],
	])
	_add_page("lobby", "MULTIPLAYER LOBBY", [
		["Host", _show_host],
		["Join", func(): _show_screen("join")],
		["Back", func(): _show_screen("two_players")],
	])
	var host := _add_page("host", "HOST ROOM", [["Back", func(): _show_screen("lobby")]])
	host_address = _label("", 24, P1_COLOR)
	host.add_child(host_address)
	host.move_child(host_address, 1)
	var host_status := _label("Online hosting is pending implementation.", 20, Color.WHITE)
	host.add_child(host_status)
	host.move_child(host_status, 2)

	var join := _add_page("join", "JOIN ROOM", [
		["Connect", _show_join_status],
		["Back", func(): _show_screen("lobby")],
	])
	ip_input = LineEdit.new()
	ip_input.placeholder_text = "Host IP address"
	join.add_child(ip_input)
	join.move_child(ip_input, 1)
	var connection := _add_page("connection", "CONNECTION", [
		["Back to Join", func(): _show_screen("join")],
		["Back to Lobby", func(): _show_screen("lobby")],
	])
	connection_status = _label("", 20, Color.WHITE)
	connection.add_child(connection_status)
	connection.move_child(connection_status, 1)
	_add_page("disconnected", "CONNECTION LOST", [["Back to Menu", _return_to_menu]])

	var settings := _add_page("settings", "SETTINGS", [
		["Controls", func(): _show_screen("controls")],
		["Back", func(): _show_screen(settings_back)],
	])
	var fullscreen := CheckButton.new()
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	fullscreen.toggled.connect(func(enabled):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	)
	settings.add_child(fullscreen)
	settings.move_child(fullscreen, 1)
	_add_page("controls", "CONTROLS", [["Back", func(): _show_screen("settings")]], [
		["P1: WASD to move · Space to shoot", 20],
		["P2: Arrow keys to move · Enter to shoot", 20],
		["Esc: Pause", 20],
	])

	# HUD
	var hud := Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud)
	screens["hud"] = hud
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	hud.add_child(margin)
	var bar := HBoxContainer.new()
	margin.add_child(bar)
	p1_label = _label("", 24, P1_COLOR)
	bar.add_child(p1_label)
	hs_label = _label("", 20, Color(0.8, 0.8, 0.8))
	hs_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hs_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(hs_label)
	p2_label = _label("", 24, P2_COLOR)
	bar.add_child(p2_label)

	_add_page("pause", "PAUSED", [
		["Resume", _resume],
		["AI Copilot", func(): _show_screen("chat")],
		["Settings", _open_settings],
		["Main Menu", _return_to_menu],
	])
	var game_over := _add_page("game_over", "GAME OVER", [
		["Play Again", start_game],
		["Main Menu", _return_to_menu],
	], [["", 26]])
	result_label = game_over.get_child(1)

	var chat := _add_page("chat", "AI COPILOT", [
		["Back to Pause", func(): _show_screen("pause")],
	], [["Copilot service is pending integration.", 20]])
	var message := LineEdit.new()
	message.placeholder_text = "Type a message…"
	chat.add_child(message)
	chat.move_child(message, 2)


func _add_page(key: String, title: String, actions: Array, details: Array = []) -> VBoxContainer:
	var page := _make_screen([[title, 54]] + details, Color("#10182bf5"))
	screens[key] = page
	var content := page.get_node("Center/VBox") as VBoxContainer
	content.custom_minimum_size.x = 320
	for action in actions:
		var button := Button.new()
		button.text = action[0]
		button.custom_minimum_size.y = 48
		button.add_theme_font_size_override("font_size", 21)
		button.add_theme_stylebox_override("normal", _button_style("#293653"))
		button.add_theme_stylebox_override("hover", _button_style("#6545ae"))
		button.add_theme_stylebox_override("pressed", _button_style("#51328d"))
		button.pressed.connect(action[1])
		content.add_child(button)
	return content


func _button_style(hex: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(hex)
	style.set_corner_radius_all(5)
	return style


func _make_screen(lines: Array, bg := Color(0, 0, 0, 0)) -> Control:
	var root := ColorRect.new()
	root.color = bg
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)
	for line in lines:
		var l := _label(line[0], line[1], Color.WHITE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(l)
	root.visible = false
	return root


func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
