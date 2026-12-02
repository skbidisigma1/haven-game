extends AnimatedSprite2D

# Names of the animations in this sprite's SpriteFrames.
@export var idle_animation: StringName = &"go"
# Tick this on the main menu: the logo just idles and never waits for the one-off.

func _ready() -> void:
	# animation_finished only fires for animations with Loop turned off.
	animation_finished.connect(_on_animation_finished)
	animation = idle_animation
	frame = 0

# Plays the one-off animation. Call it from an AnimationPlayer's Call Method track.
func play_go() -> void:
	play(idle_animation)

# When the one-off finishes, go back to idling.
func _on_animation_finished() -> void:
	if animation == idle_animation:
		frame = 2
