extends Node2D

var ending := false

func _ready() -> void:
	var skip: Button = $CanvasLayer/SkipButton
	skip.theme = UIStyle.theme()
	skip.pressed.connect(finish_intro)
	MusicPlayer.play_cutscene()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("skip"):
		get_viewport().set_input_as_handled()
		finish_intro()
# Call from the last key of the intro animation.
func finish_intro() -> void:
	if ending: return
	ending = true
	if SceneTransition.busy: await SceneTransition.finished
	GameState.go_to_level(0)
# Called by the AnimationPlayer at the moment the song should change.
func switch_music() -> void:
	MusicPlayer.play_menu()
