extends Node
## Wave spawner (Role 2). Each wave is a formation drawn as text; the
## pattern is loaded into a Grid, and the grid stays the source of truth
## for which enemies of the wave are still alive. When the grid is empty
## the wave is cleared and the next, faster one starts.

signal wave_started(number: int)

const EnemyScene := preload("res://scenes/game/enemy.tscn")

const EMPTY := 0
const ENEMY := 1
const CELL := Vector2(80, 64)
const BREAK_TIME := 2.0

## X = enemy, . = empty. Add a new formation by adding a new pattern.
const FORMATIONS := [
	["..XXXX..", ".X....X."],
	["X.X..X.X", ".X.XX.X.", "X.X..X.X"],
	["...XX...", "..XXXX..", ".XXXXXX."],
	["X......X", ".X....X.", "..X..X..", "...XX..."],
	["XXXXXXXX", "........", "XXXXXXXX"],
	["XX.XX.XX", "XX.XX.XX", ".X.XX.X."],
]

var wave := 0
var grid: Grid
var world: Node2D
var _active := false
var _break := 0.0


func start(world_node: Node2D) -> void:
	world = world_node
	wave = 0
	grid = null
	_active = true
	_break = 1.0


func stop() -> void:
	_active = false
	grid = null


func _process(delta: float) -> void:
	if not _active:
		return
	if _break > 0.0:
		_break -= delta
		if _break <= 0.0:
			spawn_next_wave()
	elif grid == null or grid.count(ENEMY) == 0:
		_break = BREAK_TIME


func spawn_next_wave() -> void:
	wave += 1
	var pattern := PackedStringArray(FORMATIONS[(wave - 1) % FORMATIONS.size()])
	var width := world.get_viewport_rect().size.x
	var cols := pattern[0].length()
	var origin := Vector2((width - cols * CELL.x) / 2.0, -pattern.size() * CELL.y - 20.0)
	grid = Grid.from_pattern(pattern, {"X": ENEMY}, CELL, origin, EMPTY)
	var speed: float = min(70.0 + wave * 10.0, 230.0)
	for cell in grid.cells_with(ENEMY):
		var e := EnemyScene.instantiate()
		e.position = grid.cell_to_world(cell)
		e.speed = speed
		e.wobble = 40.0
		e.tree_exited.connect(_on_enemy_gone.bind(cell, grid))
		world.add_child(e)
	wave_started.emit(wave)


func _on_enemy_gone(cell: Vector2i, from_grid: Grid) -> void:
	# Enemies from an older wave (or a cleared world) do not touch the current grid.
	if from_grid == grid:
		grid.set_cell(cell, EMPTY)
