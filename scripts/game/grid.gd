class_name Grid
extends RefCounted
## Data grid (Role 2): the single source of truth for anything laid out in
## cells. The game reads and writes the grid, and the visuals (enemy
## formations, the asteroid TileMapLayer) are built from it.

var cols: int
var rows: int
var cell_size: Vector2
var origin: Vector2
var empty_value: Variant
var _cells: Array = []


func _init(p_cols: int, p_rows: int, p_cell_size: Vector2, p_origin := Vector2.ZERO, p_empty: Variant = 0) -> void:
	cols = p_cols
	rows = p_rows
	cell_size = p_cell_size
	origin = p_origin
	empty_value = p_empty
	clear()


## Builds a grid from text rows, e.g. ["X..X", ".XX."]. Each character is
## turned into a value with `legend` (characters not in it become empty).
static func from_pattern(pattern: PackedStringArray, legend: Dictionary, p_cell_size: Vector2, p_origin := Vector2.ZERO, p_empty: Variant = 0) -> Grid:
	var width := 0
	for line in pattern:
		width = max(width, line.length())
	var g := Grid.new(width, pattern.size(), p_cell_size, p_origin, p_empty)
	for y in pattern.size():
		for x in pattern[y].length():
			var ch := pattern[y][x]
			if legend.has(ch):
				g.set_cell(Vector2i(x, y), legend[ch])
	return g


func clear() -> void:
	_cells.resize(cols * rows)
	_cells.fill(empty_value)


func in_bounds(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < cols and cell.y < rows


func get_cell(cell: Vector2i) -> Variant:
	if not in_bounds(cell):
		return empty_value
	return _cells[cell.y * cols + cell.x]


func set_cell(cell: Vector2i, value: Variant) -> void:
	if in_bounds(cell):
		_cells[cell.y * cols + cell.x] = value


func is_empty(cell: Vector2i) -> bool:
	return get_cell(cell) == empty_value


## All cells holding `value`.
func cells_with(value: Variant) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i in _cells.size():
		if _cells[i] == value:
			out.append(Vector2i(i % cols, floori(float(i) / float(cols))))
	return out


func count(value: Variant) -> int:
	return _cells.count(value)


## The 4 direct neighbours of a cell that are inside the grid.
func neighbours(cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		if in_bounds(cell + d):
			out.append(cell + d)
	return out


## World position of the centre of a cell.
func cell_to_world(cell: Vector2i) -> Vector2:
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * cell_size


func world_to_cell(pos: Vector2) -> Vector2i:
	return Vector2i(((pos - origin) / cell_size).floor())
