extends Node2D
## Main scene (scenes/main.tscn), Role 2.
## Owns the game loop: spawning players and enemies, difficulty, and the
## keyboard shortcuts for pause/restart/menu. All screens live in the UI
## scene (Role 1), which talks to this script only through signals.

const PlayerScene := preload("res://scenes/game/player.tscn")
const EnemyScene := preload("res://scenes/game/enemy.tscn")

const P1_COLOR := Color(0.3, 0.9, 1.0)
const P2_COLOR := Color(1.0, 0.75, 0.25)

var elapsed := 0.0

@onready var world: Node2D = $World
@onready var spawn_timer: Timer = $SpawnTimer
@onready var ui: CanvasLayer = $UI


func _ready() -> void:
	randomize()
	RenderingServer.set_default_clear_color(Color(0.02, 0.02, 0.07))
	spawn_timer.timeout.connect(_spawn_enemy)

	ui.start_requested.connect(_start_local)
	ui.restart_requested.connect(start_game)
	ui.resume_requested.connect(_resume)
	ui.menu_requested.connect(_return_to_menu)
	ui.quit_requested.connect(func(): get_tree().quit())

	GameState.change_state(GameState.State.MENU)


func _process(delta: float) -> void:
	if GameState.state == GameState.State.PLAYING:
		elapsed += delta
		# Difficulty ramps up over time.
		spawn_timer.wait_time = max(0.25, 1.1 - elapsed * 0.012)


func _unhandled_input(event: InputEvent) -> void:
	var s: int = GameState.state
	if s == GameState.State.MENU:
		if event.is_action_pressed("ui_accept") and ui.current_screen == "menu":
			ui.show_screen("mode")
	elif s == GameState.State.PLAYING:
		if event.is_action_pressed("pause"):
			GameState.change_state(GameState.State.PAUSED)
	elif s == GameState.State.PAUSED:
		if event.is_action_pressed("pause"):
			if ui.current_screen == "pause":
				_resume()
			else:
				ui.show_screen("pause")
		elif event.is_action_pressed("to_menu"):
			_return_to_menu()
	elif s == GameState.State.GAME_OVER:
		if event.is_action_pressed("restart"):
			start_game()
		elif event.is_action_pressed("to_menu"):
			_return_to_menu()


# ---------------- Game loop ----------------
func _start_local(count: int) -> void:
	GameState.player_count = count
	start_game()


func start_game() -> void:
	_clear_world()
	GameState.reset_match()
	elapsed = 0.0
	var size := get_viewport_rect().size
	if GameState.player_count == 1:
		_spawn_player(1, P1_COLOR, Vector2(size.x * 0.5, size.y - 80))
	else:
		_spawn_player(1, P1_COLOR, Vector2(size.x * 0.35, size.y - 80))
		_spawn_player(2, P2_COLOR, Vector2(size.x * 0.65, size.y - 80))
	spawn_timer.start(1.1)
	GameState.change_state(GameState.State.PLAYING)


func _spawn_player(id: int, col: Color, pos: Vector2) -> void:
	var p := PlayerScene.instantiate()
	p.setup(id, col)
	p.position = pos
	p.died.connect(_on_player_died)
	world.add_child(p)


func _spawn_enemy() -> void:
	var e := EnemyScene.instantiate()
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
	ui.set_game_over_result(new_record)
	GameState.change_state(GameState.State.GAME_OVER)


func _resume() -> void:
	GameState.change_state(GameState.State.PLAYING)


func _return_to_menu() -> void:
	_clear_world()
	GameState.change_state(GameState.State.MENU)


func _clear_world() -> void:
	spawn_timer.stop()
	for c in world.get_children():
		c.queue_free()
