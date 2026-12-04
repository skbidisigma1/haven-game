extends Camera2D

# How far the screen jumps right now, in pixels. Fades to 0.
var strength := 0.0
# How fast the shake calms down (pixels per second).
@export var fade_speed: float = 30.0

func _ready() -> void:
	add_to_group("camera")

# Anyone can call this. A bigger shake overrides a smaller one.
func shake(amount: float = 6.0) -> void:
	strength = maxf(strength, amount)

func _process(delta: float) -> void:
	if strength > 0.0:
		# round() keeps the pixel art crisp instead of blurry half-pixels
		offset = (Vector2(randf_range(-1, 1), randf_range(-1, 1)) * strength).round()
		strength = move_toward(strength, 0.0, fade_speed * delta)
	else:
		offset = Vector2.ZERO
