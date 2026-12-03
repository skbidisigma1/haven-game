extends Node2D
class_name Decoration
# Background art: no hitbox, so the laser goes straight through it.
# Each animation in the sprite's SpriteFrames is one skin.

@export var skin: StringName = &""
@export var flipped: bool = false

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

func _ready() -> void:
	# No skin set (or one that doesn't exist any more): use whatever the sprite shows.
	if skin == &"" or not sprite.sprite_frames.has_animation(skin):
		skin = sprite.animation
	sprite.flip_h = flipped
	_play_skin()

# Plays the skin, starting looping ones at a random point so copies don't move in step.
func _play_skin() -> void:
	sprite.play(skin)
	var count := sprite.sprite_frames.get_frame_count(skin)
	if sprite.sprite_frames.get_animation_loop(skin) and count > 1:
		sprite.set_frame_and_progress(randi() % count, randf())

# Next skin (step -1 = previous), wrapping around.
func next_skin(step: int = 1) -> void:
	var names := sprite.sprite_frames.get_animation_names()
	var i := names.find(str(skin))
	skin = StringName(names[posmod(i + step, names.size())])
	_play_skin()

func set_flipped(new_flipped: bool) -> void:
	flipped = new_flipped
	sprite.flip_h = flipped

# True if this point (in global coordinates) is on the picture. Used instead of a hitbox.
func contains(point: Vector2) -> bool:
	var texture := sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null: return false
	var size := texture.get_size()
	var local := sprite.to_local(point) - sprite.offset
	if sprite.centered: local += size / 2.0
	return Rect2(Vector2.ZERO, size).has_point(local)
