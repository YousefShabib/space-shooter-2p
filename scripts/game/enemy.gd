extends Area2D
## Enemy that flies down the screen with a small side-to-side wobble.

const POINTS := 10

var speed := 150.0
var _dead := false
var _t := 0.0
var _wobble := 0.0


func _ready() -> void:
	add_to_group("enemy")
	_wobble = randf_range(0.0, 80.0)
	var body := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 6:
		pts.append(Vector2.from_angle(TAU * i / 6.0) * 18.0)
	body.polygon = pts
	body.color = Color(1.0, 0.3, 0.35)
	add_child(body)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 17
	shape.shape = circle
	add_child(shape)


func _process(delta: float) -> void:
	_t += delta
	position.y += speed * delta
	position.x += sin(_t * 3.0) * _wobble * delta
	rotation += delta
	if position.y > get_viewport_rect().size.y + 40:
		queue_free()


func destroy(by_player: int) -> void:
	if _dead:
		return
	_dead = true
	GameState.add_score(by_player, POINTS)
	queue_free()
