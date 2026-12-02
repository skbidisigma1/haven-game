extends AnimatedSprite2D

# Names of the animations in this sprite's SpriteFrames.
@export var idle_animation: StringName = &"idle"
@export var special_animation: StringName = &"intro"
# Tick this on the main menu: the logo just idles and never waits for the one-off.
@export var idle_on_start: bool = false

func _ready() -> void:
	# animation_finished only fires for animations with Loop turned off.
	animation_finished.connect(_on_animation_finished)
	if idle_on_start:
		# Main menu: straight into the idle loop.
		play(idle_animation)
	else:
		# Cutscene: hold the first frame of the one-off until play_special() is called.
		stop()
		animation = special_animation
		frame = 0

# Plays the one-off animation. Call it from an AnimationPlayer's Call Method track.
func play_special() -> void:
	play(special_animation)

# When the one-off finishes, go back to idling.
func _on_animation_finished() -> void:
	if animation == special_animation:
		play(idle_animation)
