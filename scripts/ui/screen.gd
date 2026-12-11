class_name Screen
extends Control
## Base script for every UI screen in scenes/ui/screens/ (Role 1).
## - Every button emits `action` with its node name, so a designer can restyle
##   or move buttons freely without touching code.
## - Buttons grow a little and play a sound on hover, and click on press.
## - The screen fades in when shown, and plays its "appear" animation if it has one.

signal action(action_name: String)

@onready var _content: Control = get_node_or_null("Center/VBox")
@onready var _anim: AnimationPlayer = get_node_or_null("AnimationPlayer")


func _ready() -> void:
	for node in find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		button.pressed.connect(func():
			Audio.play("ui_click")
			action.emit(button.name))
		button.mouse_entered.connect(_hover.bind(button, true))
		button.mouse_exited.connect(_hover.bind(button, false))
		button.focus_entered.connect(_hover.bind(button, true))
		button.focus_exited.connect(_hover.bind(button, false))
		button.resized.connect(func(): button.pivot_offset = button.size / 2)
	visibility_changed.connect(_on_visibility_changed)


func _hover(button: BaseButton, on: bool) -> void:
	if on and is_visible_in_tree():
		Audio.play("ui_hover")
	button.create_tween().tween_property(button, "scale", Vector2.ONE * (1.06 if on else 1.0), 0.08)


func _on_visibility_changed() -> void:
	if not visible:
		return
	modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	if _content:
		_content.pivot_offset = _content.size / 2
		_content.scale = Vector2.ONE * 0.94
		tw.tween_property(_content, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _anim and _anim.has_animation("appear"):
		_anim.play("appear")
