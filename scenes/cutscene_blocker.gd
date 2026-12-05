extends Node

# The last child gets input first, so it can stop everything before the game sees it.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("skip"):
		get_parent().finish()
	get_viewport().set_input_as_handled()
