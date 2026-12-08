extends Area2D
## Player ship. The same script serves both players; the input prefix
## ("p1_" / "p2_") decides which keys control it.

signal died(player_id: int)

const BulletScript := preload("res://scripts/bullet.gd")

@export var speed := 420.0
@export var fire_cooldown := 0.22
@export var invuln_time := 2.0

var player_id := 1
var prefix := "p1_"
var color := Color(0.3, 0.9, 1.0)
var _cooldown := 0.0
var _invuln := 0.0


func setup(id: int, ship_color: Color) -> void:
	player_id = id
	prefix = "p%d_" % id
	color = ship_color


func _ready() -> void:
	add_to_group("player")
	# Placeholder art (Role 1 will replace with a Sprite2D).
	var body := Polygon2D.new()
	body.polygon = PackedVector2Array([Vector2(0, -22), Vector2(16, 18), Vector2(0, 10), Vector2(-16, 18)])
	body.color = color
	add_child(body)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 14
	shape.shape = circle
	add_child(shape)
	area_entered.connect(_on_area_entered)


func _process(delta: float) -> void:
	# Core verb 1: move
	var dir := Input.get_vector(prefix + "left", prefix + "right", prefix + "up", prefix + "down")
	position += dir * speed * delta
	var screen := get_viewport_rect().size
	position = position.clamp(Vector2(20, 20), screen - Vector2(20, 20))

	# Core verb 2: shoot
	_cooldown -= delta
	if Input.is_action_pressed(prefix + "shoot") and _cooldown <= 0.0:
		_shoot()
		_cooldown = fire_cooldown

	# Blink while invulnerable
	if _invuln > 0.0:
		_invuln -= delta
		modulate.a = 0.35 if int(_invuln * 10) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0


func _shoot() -> void:
	var bullet: Area2D = BulletScript.new()
	bullet.shooter_id = player_id
	bullet.color = color
	bullet.position = position + Vector2(0, -26)
	get_parent().add_child(bullet)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy"):
		area.queue_free()
		take_hit()


func take_hit() -> void:
	if _invuln > 0.0:
		return
	var remaining: int = GameState.lose_life(player_id)
	if remaining <= 0:
		died.emit(player_id)
		queue_free()
	else:
		_invuln = invuln_time
