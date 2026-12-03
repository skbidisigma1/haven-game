extends Node2D

var ending := false

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip"):
		get_viewport().set_input_as_handled()
		finish_intro()

# Call from the last key of the intro animation.
func finish_intro() -> void:
	if ending: return
	ending = true
	GameState.go_to_level(0)
