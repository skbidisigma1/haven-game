extends Area2D
class_name Target

enum Type { ZOMBIE, HUMANOID }
const COLLISION_LAYER := 4
@export var target_type: Type = Type.ZOMBIE
# Zombies use ONE AnimatedSprite2D with three animations:
# "crack" (before firing), "out" (climbing out, plays once), then "zombie" (loops).
@export var crack_animation: StringName = &"crack"
@export var out_animation: StringName = &"out"
@export var zombie_animation: StringName = &"zombie"
# Which look this target uses. 0 = the normal animations, 1 = the ones ending in "2", and so on.
@export var style: int = 0
# Mirrors the target left-right. Purely for looks.
@export var flipped: bool = false
var is_hit := false
var popped_out := false

# Art is set up in zombie.tscn / humanoid.tscn in the 2D view.
@onready var sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")
@onready var hit_marker: Node2D = get_node_or_null("HitMarker")
# Whatever animation the sprite was set to in the editor (used by researchers).
@onready var idle_animation: StringName = sprite.animation if sprite else &"default"

# Flips it straight away (used by the level maker).
func set_flipped(new_flipped: bool) -> void:
	flipped = new_flipped
	if sprite: sprite.flip_h = flipped

# Whether target number i in a level's list is flipped. Levels without flips aren't.
static func flip_in(data: Dictionary, key: String, i: int) -> bool:
	var flips: Array = data.get(key, [])
	return bool(flips[i]) if i < flips.size() else false

func _ready() -> void:
	collision_layer = COLLISION_LAYER
	if sprite: sprite.flip_h = flipped
	add_to_group("targets")
	add_to_group("zombies" if target_type == Type.ZOMBIE else "humanoids")
	# Only make a default hitbox if none was set in the editor.
	if $CollisionShape2D.shape == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(40, 40)
		$CollisionShape2D.shape = shape
	if target_type == Type.ZOMBIE:
		hide_in_crack()
	else:
		popped_out = true
		_play(_normal_animation())
		_update_look()

# Plays this style's "out" once, then switches to this style's "zombie".
func pop_out() -> void:
	if popped_out: return
	popped_out = true
	_update_look()
	var out := _styled(out_animation)
	if _has_animation(out):
		sprite.play(out)
		await create_tween().tween_interval(_animation_length(out)).finished
		if not popped_out: return  # sent back into the crack meanwhile
	elif sprite and sprite.sprite_frames:
		push_warning("Zombie has no \"%s\" animation. Its animations are: %s" % [out, sprite.sprite_frames.get_animation_names()])
	_play(_normal_animation())

func reveal_duration() -> float:
	var out := _styled(out_animation)
	return _animation_length(out) if _has_animation(out) else 0.0

# The animation this target should show when it isn't hit.
func _normal_animation() -> StringName:
	if target_type == Type.HUMANOID: return _styled(idle_animation)
	return _styled(zombie_animation if popped_out else crack_animation)
	
# How long one run of an animation takes, in seconds.
func _animation_length(anim: StringName) -> float:
	var frames := sprite.sprite_frames
	var fps := frames.get_animation_speed(anim) * absf(sprite.speed_scale)
	if fps <= 0.0: return 0.0
	var total := 0.0
	for i in frames.get_frame_count(anim):
		total += frames.get_frame_duration(anim, i)
	return total / fps

# Back to just the crack (used when the player edits placements again).
func hide_in_crack() -> void:
	if target_type != Type.ZOMBIE: return
	popped_out = false
	_play(_normal_animation())
	_update_look()

func set_hit(hit: bool) -> void:
	is_hit = hit
	_update_look()

func _play(anim: StringName) -> void:
	if not _has_animation(anim): return
	sprite.play(anim)
	# Looping animations start at a random point, so identical targets don't move in step.
	# One-off animations (like "out") still start from the beginning.
	if sprite.sprite_frames.get_animation_loop(anim):
		var count := sprite.sprite_frames.get_frame_count(anim)
		sprite.set_frame_and_progress(randi() % count, randf())

func _has_animation(anim: StringName) -> bool:
	return sprite != null and sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim)

# Picks the animation and tint. Draws nothing itself.
func _update_look() -> void:
	if sprite:
		if is_hit:
			# Zombies fade to a ghostly teal, researchers flush red.
			sprite.modulate = Color(0.44, 0.88, 0.8, 0.28) if target_type == Type.ZOMBIE else Color("ef8c73")
		else:
			sprite.modulate = Color.WHITE
		# Optional "hit" animation; otherwise go back to the normal one.
		if is_hit and _has_animation(&"hit"):
			sprite.play(&"hit")
		elif not is_hit and sprite.animation == &"hit":
			_play(_normal_animation())
	if hit_marker:
		hit_marker.visible = is_hit
		
# This style's version of an animation: "zombie" becomes "zombie2" for style 1.
# Falls back to the normal one if this style doesn't have its own.
func _styled(anim: StringName) -> StringName:
	if style > 0:
		var own := StringName(str(anim) + str(style + 1))
		if _has_animation(own): return own
	return anim

# How many looks this target has (1 = just the normal one).
func style_count() -> int:
	var base := zombie_animation if target_type == Type.ZOMBIE else idle_animation
	var count := 1
	while _has_animation(StringName(str(base) + str(count + 1))):
		count += 1
	return count

# Changes the look straight away (used by the editors).
func set_style(new_style: int) -> void:
	style = new_style
	_play(_normal_animation())

# The style of target number i in a level's list. Levels without styles are all style 0.
static func style_in(data: Dictionary, key: String, i: int) -> int:
	var styles: Array = data.get(key, [])
	return int(styles[i]) if i < styles.size() else 0
