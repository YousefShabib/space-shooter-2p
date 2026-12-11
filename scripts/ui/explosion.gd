extends CPUParticles2D
## One-shot explosion (scenes/fx/explosion.tscn). Frees itself when done.


func _ready() -> void:
	emitting = true
	get_tree().create_timer(lifetime + 0.2).timeout.connect(queue_free)
