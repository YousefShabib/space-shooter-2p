extends Node2D
## Main scene: owns the game loop, enemy spawning, and the screen flow
## (Main Menu -> Playing/HUD -> Pause -> Game Over -> Restart).
## UI screens here are PLACEHOLDERS built in code; Role 1 (UI/UX) will
## replace them with designed Control scenes using the same names.

const PlayerScript := preload("res://scripts/player.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const StarfieldScript := preload("res://scripts/starfield.gd")

const P1_COLOR := Color(0.3, 0.9, 1.0)
const P2_COLOR := Color(1.0, 0.75, 0.25)

var world: Node2D
var spawn_timer: Timer
var elapsed := 0.0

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
		if event.is_action_pressed("ui_accept"):
			start_game()
	elif s == GameState.State.PLAYING:
		if event.is_action_pressed("pause"):
			GameState.change_state(GameState.State.PAUSED)
	elif s == GameState.State.PAUSED:
		if event.is_action_pressed("pause"):
			GameState.change_state(GameState.State.PLAYING)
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
	_spawn_player(1, P1_COLOR, Vector2(size.x * 0.35, size.y - 80))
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
	if GameState.is_match_over():
		end_game()


func end_game() -> void:
	spawn_timer.stop()
	var new_record: bool = GameState.commit_high_score()
	result_label.text = "%s\nP1: %d   P2: %d%s" % [
		GameState.winner_text(), GameState.scores[1], GameState.scores[2],
		"\nNEW HIGH SCORE!" if new_record else ""]
	GameState.change_state(GameState.State.GAME_OVER)


func _clear_world() -> void:
	spawn_timer.stop()
	for c in world.get_children():
		c.queue_free()


# ---------------- Screens (placeholder UI) ----------------
func _on_state_changed(new_state: int) -> void:
	screens["menu"].visible = new_state == GameState.State.MENU
	screens["hud"].visible = new_state in [GameState.State.PLAYING, GameState.State.PAUSED]
	screens["pause"].visible = new_state == GameState.State.PAUSED
	screens["game_over"].visible = new_state == GameState.State.GAME_OVER
	_refresh_hud()


func _refresh_hud() -> void:
	p1_label.text = "P1  Score: %d   Lives: %d" % [GameState.scores[1], GameState.lives[1]]
	p2_label.text = "P2  Score: %d   Lives: %d" % [GameState.scores[2], GameState.lives[2]]
	hs_label.text = "High Score: %d" % GameState.high_score


func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.name = "UI"
	add_child(ui)

	screens["menu"] = _make_screen([
		["SPACE SHOOTER 2P", 64],
		["Press ENTER / SPACE to start", 28],
		["P1: WASD + SPACE      P2: ARROWS + ENTER", 22],
		["ESC: Pause", 22],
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

	screens["pause"] = _make_screen([
		["PAUSED", 64],
		["ESC: Resume      M: Main Menu", 26],
	], Color(0, 0, 0, 0.55))

	var go := _make_screen([
		["GAME OVER", 64],
		["", 30],
		["R: Restart      M: Main Menu", 26],
	], Color(0, 0, 0, 0.55))
	screens["game_over"] = go
	result_label = go.get_node("Center/VBox").get_child(1)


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
