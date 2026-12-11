class_name Screen
extends Control
## Base script for every UI screen in scenes/ui/screens/ (Role 1).
## Every button inside the screen emits `action` with its node name, so a
## designer can restyle or move buttons freely without touching code.

signal action(action_name: String)


func _ready() -> void:
	for node in find_children("*", "BaseButton", true, false):
		var button := node as BaseButton
		button.pressed.connect(func(): action.emit(button.name))
