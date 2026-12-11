extends Area2D
## Enemy (scenes/game/enemy.tscn). Flies down the screen with a small
## side-to-side wobble.

const POINTS := 10

var speed := 150.0
var _dead := false
var _t := 0.0
var _wobble := 0.0


func _ready() -> void:
	add_to_group("enemy")
	_wobble = randf_range(0.0, 80.0)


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
	Fx.explode(get_parent(), position, Color(1.0, 0.45, 0.35))
	Audio.play("explosion", 0.12)
	queue_free()
