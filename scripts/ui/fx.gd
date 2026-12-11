extends Node
## Visual feedback (autoload "Fx"), Role 1.
## Explosions, screen shake and hit flashes that the game code can call.

const ExplosionScene := preload("res://scenes/fx/explosion.tscn")


func explode(parent: Node, pos: Vector2, color: Color, big := false) -> void:
	var e: CPUParticles2D = ExplosionScene.instantiate()
	e.position = pos
	e.color = color
	if big:
		e.amount = 48
		e.initial_velocity_max = 320.0
		e.scale_amount_max = 1.6
	parent.add_child(e)


## Shakes the active Camera2D for a short moment.
func shake(strength := 8.0, duration := 0.25) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var tw := cam.create_tween()
	var steps := 6
	for i in steps:
		var fade := 1.0 - float(i) / steps
		tw.tween_property(cam, "offset", Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength * fade, duration / steps)
	tw.tween_property(cam, "offset", Vector2.ZERO, duration / steps)


## Makes a sprite flash bright white and fade back.
func flash(item: CanvasItem, duration := 0.2) -> void:
	item.self_modulate = Color(3, 3, 3)
	item.create_tween().tween_property(item, "self_modulate", Color.WHITE, duration)


## Small "pop" used on HUD numbers when they change.
func pop(control: Control, amount := 1.25) -> void:
	control.pivot_offset = control.size / 2
	control.scale = Vector2.ONE * amount
	control.create_tween().tween_property(control, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
