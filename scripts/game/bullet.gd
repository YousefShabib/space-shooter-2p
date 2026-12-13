extends Area2D
## Bullet (scenes/game/bullet.tscn). Remembers who shot it so the score
## goes to the right player.

var shooter_id := 1
var network_id := 0
var color := Color.WHITE
var speed := 750.0
const ASTEROID_POINTS := 2

@onready var body: Sprite2D = $Body


func _ready() -> void:
	add_to_group("bullet")
	body.modulate = color
	area_entered.connect(_on_area_entered)
	body_shape_entered.connect(_on_body_shape_entered)


func _process(delta: float) -> void:
	position.y -= speed * delta
	if position.y < -20:
		queue_free()


## Bullets break asteroid tiles for a few points.
func _on_body_shape_entered(body_rid: RID, collider: Node2D, _body_shape: int, _local_shape: int) -> void:
	if collider.has_method("break_body") and collider.break_body(body_rid):
		GameState.add_score(shooter_id, ASTEROID_POINTS)
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy") and area.has_method("destroy"):
		area.destroy(shooter_id)
		queue_free()
