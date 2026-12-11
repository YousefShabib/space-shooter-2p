extends Area2D
## Bullet fired by a player. Remembers who shot it so the score goes
## to the right player.

var shooter_id := 1
var color := Color.WHITE
var speed := 750.0


func _ready() -> void:
	add_to_group("bullet")
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(-2, -8), Vector2(2, -8), Vector2(2, 8), Vector2(-2, 8)])
	body.color = color
	add_child(body)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(4, 16)
	shape.shape = rect
	add_child(shape)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	position.y -= speed * delta
	if position.y < -20:
		queue_free()


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy") and area.has_method("destroy"):
		area.destroy(shooter_id)
		queue_free()
