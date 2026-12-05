extends Node

# Which level shows behind the glitch. Level 11 is index 10.
const END_LEVEL := GameState.END_LEVEL
var ending := false

func _ready() -> void:
	$Main/UI.hide()                   # no buttons, no top bar
	$Main/Arena.show_frame = false    # no border or grid dots
	MusicPlayer.stop_music()

# _enter_tree runs BEFORE the Game child's _ready, so the game loads the right level.
func _enter_tree() -> void:
	GameState.current_level_index = END_LEVEL

# Called by the AnimationPlayer's last key, or by E.
func finish() -> void:
	if ending: return
	ending = true
	SceneTransition.change_scene(GameState.MENU_SCENE)
