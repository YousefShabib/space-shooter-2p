extends Area2D
## Player ship (scenes/game/player.tscn). The same scene serves both players;
## the input prefix ("p1_" / "p2_") decides which keys control it.

signal died(player_id: int)

const BulletScene := preload("res://scenes/game/bullet.tscn")

@export var speed := 420.0
@export var fire_cooldown := 0.22
@export var invuln_time := 2.0
## Ship art for player 1 and player 2 (set in player.tscn).
@export var ship_textures: Array[Texture2D] = []

var player_id := 1
var network_id := 0
var prefix := "p1_"
var color := Color(0.3, 0.9, 1.0)
var _cooldown := 0.0
var _invuln := 0.0
var _network_direction := Vector2.ZERO
var _network_shoot := false
var _network_input_age := 10.0

@onready var body: Sprite2D = $Body
@onready var engine: CPUParticles2D = $Engine


func setup(id: int, ship_color: Color) -> void:
	player_id = id
	prefix = "p%d_" % id
	color = ship_color


func _ready() -> void:
	add_to_group("player")
	if ship_textures.size() >= player_id:
		body.texture = ship_textures[player_id - 1]
	engine.color = color
	area_entered.connect(_on_area_entered)
	body_shape_entered.connect(_on_body_shape_entered)


func _process(delta: float) -> void:

	if Network.is_online and not Network.is_host:

		if player_id == Network.local_player_id and GameState.state == GameState.State.PLAYING:

			var client_dir := Vector2.ZERO
			var client_shoot := false

			if not _is_astra_open():

				client_dir = Input.get_vector(
					"p1_left", "p1_right",
					"p1_up", "p1_down"
				) + Input.get_vector(
					"p2_left", "p2_right",
					"p2_up", "p2_down"
				)

				client_shoot = (
					Input.is_action_pressed("p1_shoot")
					or Input.is_action_pressed("p2_shoot")
				)

			Network.submit_player_input.rpc_id(
				1,
				client_dir.limit_length(1.0),
				client_shoot
			)

		return

	if Network.is_online and Network.is_host and player_id == 2:

		_process_authoritative_input(
			delta,
			_network_direction,
			_network_shoot
		)

		return

	var dir := Vector2.ZERO
	var shooting := false

	if not _is_astra_open():

		dir = Input.get_vector(
			prefix + "left",
			prefix + "right",
			prefix + "up",
			prefix + "down"
		)

		shooting = Input.is_action_pressed(prefix + "shoot")

	position += dir * speed * delta

	var screen := get_viewport_rect().size

	position = position.clamp(
		Vector2(20, 20),
		screen - Vector2(20, 20)
	)

	_cooldown -= delta

	if shooting and _cooldown <= 0.0:

		_shoot()

		_cooldown = fire_cooldown

	_update_invulnerability(delta)


func _process_authoritative_input(delta: float, dir: Vector2, shooting: bool) -> void:
	_network_input_age += delta
	if _network_input_age > 0.3:
		dir = Vector2.ZERO
		shooting = false
	position += dir * speed * delta
	var screen := get_viewport_rect().size
	position = position.clamp(Vector2(20, 20), screen - Vector2(20, 20))
	_cooldown -= delta
	if shooting and _cooldown <= 0.0:
		_shoot()
		_cooldown = fire_cooldown
	_update_invulnerability(delta)


func set_network_input(dir: Vector2, shooting: bool) -> void:
	_network_direction = dir.limit_length(1.0)
	_network_shoot = shooting
	_network_input_age = 0.0


func _update_invulnerability(delta: float) -> void:
	if _invuln > 0.0:
		_invuln -= delta
		modulate.a = 0.35 if int(_invuln * 10) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0


func _shoot() -> void:
	var bullet := BulletScene.instantiate()
	bullet.shooter_id = player_id
	bullet.color = color
	bullet.position = position + Vector2(0, -26)
	get_parent().add_child(bullet)
	Audio.play("shoot", 0.08)


func _on_area_entered(area: Area2D) -> void:
	if area.is_in_group("enemy"):
		area.queue_free()
		take_hit()


## Flying into a tile of the asteroid field: take its damage and smash it.
func _on_body_shape_entered(body_rid: RID, collider: Node2D, _body_shape: int, _local_shape: int) -> void:
	if collider.has_method("damage_for_body") and collider.damage_for_body(body_rid) > 0:
		collider.break_body(body_rid)
		take_hit()


func take_hit() -> void:
	if _invuln > 0.0:
		return
	var remaining: int = GameState.lose_life(player_id)
	Audio.play("player_hit")
	Fx.shake(10.0)
	if remaining <= 0:
		Fx.explode(get_parent(), position, color, true)
		Audio.play("explosion")
		died.emit(player_id)
		queue_free()
	else:
		Fx.flash(body)
		_invuln = invuln_time
func _is_astra_open() -> bool:
	var main_scene := get_tree().current_scene

	if main_scene == null:
		return false

	var ui := main_scene.get_node_or_null("UI")

	if ui == null:
		return false

	if not ui.has_method("is_astra_open"):
		return false

	return ui.is_astra_open()
