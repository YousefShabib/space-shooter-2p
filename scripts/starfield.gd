extends Node2D
## Simple scrolling star background (placeholder until Role 1 art).

var _stars: Array = []


func _ready() -> void:
	var size := get_viewport_rect().size
	for i in 140:
		_stars.append({
			"pos": Vector2(randf() * size.x, randf() * size.y),
			"speed": randf_range(30.0, 160.0),
			"r": randf_range(0.8, 2.2),
		})


func _process(delta: float) -> void:
	var size := get_viewport_rect().size
	for s in _stars:
		var p: Vector2 = s["pos"]
		p.y += s["speed"] * delta
		if p.y > size.y:
			p = Vector2(randf() * size.x, 0.0)
		s["pos"] = p
	queue_redraw()


func _draw() -> void:
	for s in _stars:
		draw_circle(s["pos"], s["r"], Color(1, 1, 1, 0.7))
