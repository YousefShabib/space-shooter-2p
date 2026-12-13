extends TileMapLayer
## Asteroid field (scenes/game/asteroid_field.tscn), Role 2.
## A Grid holds the field (the source of truth) and this TileMapLayer draws
## it with Role 1's TileSet. The field scrolls down the screen. Ships that
## touch a tile take damage from its "damage" custom data, and bullets break
## tiles, which updates the grid and repaints the rock edges.

const EMPTY := 0
const ROCK := 1
const SATELLITE := 2
const TERRAIN_SET := 0
const ASTEROID_TERRAIN := 0
const SATELLITE_TILE := Vector2i(3, 4)

@export var speed := 60.0

var grid: Grid
var network_id := 0


## Fills the grid with a few random asteroid clusters and a couple of
## satellites, then paints it.
func build(cols: int, rows: int) -> void:
	grid = Grid.new(cols, rows, Vector2(tile_set.tile_size), Vector2.ZERO, EMPTY)
	for i in randi_range(3, 5):
		var center := Vector2(randf_range(2, cols - 3), randf_range(2, rows - 3))
		var radius := randf_range(1.3, 2.7)
		for y in rows:
			for x in cols:
				if Vector2(x, y).distance_to(center) <= radius and randf() < 0.9:
					grid.set_cell(Vector2i(x, y), ROCK)
	for i in 2:
		var cell := Vector2i(randi_range(1, cols - 2), randi_range(1, rows - 2))
		if grid.is_empty(cell):
			grid.set_cell(cell, SATELLITE)
	paint()


## Redraws the whole TileMapLayer from the grid.
func paint() -> void:
	clear()
	set_cells_terrain_connect(grid.cells_with(ROCK), TERRAIN_SET, ASTEROID_TERRAIN)
	for cell in grid.cells_with(SATELLITE):
		set_cell(cell, 0, SATELLITE_TILE)


func _process(delta: float) -> void:
	position.y += speed * delta
	if position.y > get_viewport_rect().size.y + 40:
		queue_free()


## Damage of the tile behind a physics body RID (from body_shape_entered).
func damage_for_body(body_rid: RID) -> int:
	var data := get_cell_tile_data(get_coords_for_body_rid(body_rid))
	return data.get_custom_data("damage") if data else 0


## Breaks the tile behind a physics body RID. Returns true if a tile broke.
func break_body(body_rid: RID) -> bool:
	return break_cell(get_coords_for_body_rid(body_rid))


func break_cell(cell: Vector2i) -> bool:
	if grid == null or grid.is_empty(cell):
		return false
	grid.set_cell(cell, EMPTY)
	Fx.explode(get_parent(), to_global(map_to_local(cell)), Color(0.75, 0.65, 0.55))
	# Physics bodies cannot be removed during a collision callback, so the
	# tile map is updated at the end of the frame.
	_redraw_after_break.call_deferred(cell)
	return true


func _redraw_after_break(cell: Vector2i) -> void:
	erase_cell(cell)
	var rocks: Array[Vector2i] = []
	for n in grid.neighbours(cell):
		if grid.get_cell(n) == ROCK:
			rocks.append(n)
	if not rocks.is_empty():
		set_cells_terrain_connect(rocks, TERRAIN_SET, ASTEROID_TERRAIN)
