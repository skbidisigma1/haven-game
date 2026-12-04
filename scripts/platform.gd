extends StaticBody2D
class_name Platform

signal platform_moved
static var active_dragged_platform: Platform
var kind: String = "mirror"
var fixed: bool = false
# A pivot is small, stays where the level puts it, and can only be turned (8 directions).
var pivot: bool = false
var can_interact: bool = true
var is_dragging := false
var is_hovered := false
var blocked := false
var drag_offset := Vector2.ZERO
var footprint := RectangleShape2D.new()
var target_footprint := RectangleShape2D.new()
var placement_area: Area2D
# Sliding pivot: when slide_time > 0, this pivot glides from where the level put it
# to slide_to (in level coordinates) while the laser is firing.
var slide_to := Vector2.ZERO
var slide_time := 0.0
var slide_start := Vector2.ZERO
var slide_tween: Tween
# Covers the whole slide path, so the player can't park a mirror in the slider's way.
var track_area: Area2D
const GRID: float = 8.0
const ARENA := Rect2(18, 106, 1116, 500)

# Size of the housing used for placement and grabbing (the beam uses the CollisionShape2Ds).
@export var mirror_length: float = 104.0
@export var pivot_length: float = 56.0
# Light reactors have a square housing this wide (for grabbing and placement).
@export var reactor_size: float = 64.0
const HOUSING_THICKNESS := 20.0

# Art and shapes are set up in platform.tscn in the 2D view.
@onready var mirror_sprite: Node2D = get_node_or_null("MirrorSprite")
@onready var splitter_sprite: Node2D = get_node_or_null("SplitterSprite")
@onready var pivot_sprite: Node2D = get_node_or_null("PivotSprite")
@onready var pivot_splitter_sprite: Node2D = get_node_or_null("PivotSplitterSprite")
# Art behind a pivot (a mount or bracket). Only shown on pivots, and it never turns.
@onready var pivot_base: Node2D = get_node_or_null("PivotBase")
# Track art behind a SLIDING pivot, used instead of PivotBase: a NinePatchRect that the
# script stretches along the whole slide. It stays still while the mirror glides along it.
@onready var slider_base: NinePatchRect = get_node_or_null("SliderBase")
# How far the track sticks out past each end of the slide, in pixels.
@export var track_overhang: float = 16.0
# Light reactor art: an octagon with flat sides facing up, down, left, right and the diagonals.
@onready var reactor_sprite: Node2D = get_node_or_null("ReactorSprite")
# If ReactorSprite is an AnimatedSprite2D: it loops this while waiting...
@export var reactor_idle_animation: StringName = &"idle"
# ...and plays this once when the beam hits it (turn Loop OFF for it), then holds the last frame.
@export var reactor_hit_animation: StringName = &"hit"
# The octagon the beam hits (a CollisionPolygon2D, or a CollisionShape2D with a circle).
@onready var reactor_shape: Node2D = get_node_or_null("ReactorShape")
@onready var splitter_grab: CollisionPolygon2D = get_node_or_null("SplitterGrab")
@onready var fixed_marker: Node2D = get_node_or_null("FixedMarker")
# The beam surfaces: the normal long one, and the short one used by pivots.
@onready var mirror_shape: CollisionShape2D = get_node_or_null("CollisionShape2D")
@onready var pivot_shape: CollisionShape2D = get_node_or_null("PivotShape")
# A Line2D styled in the editor. The script only moves its two ends:
# straight up from the platform to the ceiling, always vertical.
@onready var rope: Line2D = get_node_or_null("Rope")
# The arena's ceiling (top edge of the play area), in game coordinates.
@export var ceiling_y: float = 104.0

func _ready() -> void:
	add_to_group("reflectors")
	footprint.size = _housing_size()
	target_footprint.size = footprint.size - Vector2(GRID, GRID)
	# Beam geometry is a thin optical surface; placement uses its full housing.
	placement_area = Area2D.new()
	placement_area.collision_layer = 2
	placement_area.collision_mask = 0
	placement_area.input_pickable = false
	var shape := CollisionShape2D.new()
	shape.shape = footprint
	placement_area.add_child(shape)
	add_child(placement_area)
	input_pickable = false
	# The grab triangle is only for the mouse. It must never block the laser.
	if splitter_grab: splitter_grab.disabled = true
	# Only one beam surface is active: the reactor's octagon, the short pivot line, or the long line.
	var is_reactor := kind == "reactor"
	if mirror_shape: mirror_shape.disabled = pivot or is_reactor
	if pivot_shape: pivot_shape.disabled = not pivot or is_reactor
	if reactor_shape: reactor_shape.set("disabled", not is_reactor)
	if is_reactor: reset_reactor()
	if is_slider(): _make_track()
	_update_look()

func is_slider() -> bool:
	return slide_time > 0.0

# Sliders only go straight across or straight up and down.
func is_vertical_slider() -> bool:
	return absf(slide_to.y - position.y) > absf(slide_to.x - position.x)

# Lays the track art along the slide path, plus an invisible placement blocker over it.
func _make_track() -> void:
	slide_start = position
	# Keep the slide on one axis, even if the level data is a little off.
	if is_vertical_slider(): slide_to.x = position.x
	else: slide_to.y = position.y
	var from: Vector2 = global_position
	var to: Vector2 = get_parent().to_global(slide_to)
	# Deferred: the level is still busy adding its children right now.
	_lay_track_art.call_deferred()
	var track_shape := RectangleShape2D.new()
	# Wide enough for the mirror at any angle, and long enough to cover both ends.
	track_shape.size = Vector2(from.distance_to(to) + pivot_length, pivot_length)
	track_area = Area2D.new()
	track_area.collision_layer = 2
	track_area.collision_mask = 0
	track_area.input_pickable = false
	track_area.top_level = true     # stays put while the mirror slides
	var shape := CollisionShape2D.new()
	shape.shape = track_shape
	track_area.add_child(shape)
	add_child(track_area)
	track_area.global_position = (from + to) / 2.0
	track_area.global_rotation = (to - from).angle()

# SliderBase is a NinePatchRect drawn as a HORIZONTAL track. It runs from one end of the
# slide to the other (plus track_overhang at each end). Vertical tracks are the same art turned 90°.
# It's moved out of the mirror so it stays still while the mirror slides. It goes into the
# main scene just before the LaserGun, so it's drawn above the background but under the
# laser, walls, zombies and every optic.
func _lay_track_art() -> void:
	if not slider_base or not is_inside_tree(): return
	var level := get_parent()
	# As thick as the art itself, so nothing in the middle of the image gets cropped.
	var thickness: float = slider_base.size.y
	if slider_base.region_rect.has_area(): thickness = slider_base.region_rect.size.y
	elif slider_base.texture: thickness = slider_base.texture.get_height()
	var center: Vector2 = level.to_global((slide_start + slide_to) / 2.0)
	var main := level.get_parent()
	var gun: Node = main.get_node_or_null("LaserGun") if main else null
	if gun:
		slider_base.reparent(main, false)
		main.move_child(slider_base, gun.get_index())   # just before the laser = drawn under it
	else:
		slider_base.reparent(level, false)
		level.move_child(slider_base, 0)
	slider_base.size = Vector2(slide_start.distance_to(slide_to) + track_overhang * 2.0, thickness)
	slider_base.pivot_offset = slider_base.size / 2.0
	slider_base.global_position = center - slider_base.size / 2.0
	slider_base.rotation_degrees = 90.0 if is_vertical_slider() else 0.0

# Glide to the end of the track. Runs in the physics step so the laser sees every position.
func start_slide() -> void:
	if not is_slider(): return
	if slide_tween: slide_tween.kill()
	slide_tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slide_tween.tween_property(self, "position", slide_to, slide_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

# Snap back to the start for the next try.
func return_to_start() -> void:
	if not is_slider(): return
	if slide_tween: slide_tween.kill()
	position = slide_start
	_update_look()

# Called by the laser at the moment the drawn beam reaches this reactor.
# "hit" has Loop off, so it stops on its last frame and stays there.
func play_reactor_hit() -> void:
	_play_reactor(reactor_hit_animation)

# Back to the idle loop. The laser calls this when the beam is cleared for another try.
func reset_reactor() -> void:
	_play_reactor(reactor_idle_animation)

func _play_reactor(animation_name: StringName) -> void:
	var sprite := reactor_sprite as AnimatedSprite2D
	if sprite and sprite.sprite_frames and sprite.sprite_frames.has_animation(animation_name):
		sprite.play(animation_name)

func _exit_tree() -> void:
	if active_dragged_platform == self: active_dragged_platform = null
	# The track art was moved out of this mirror, so it has to be cleaned up by hand.
	if slider_base and is_instance_valid(slider_base) and slider_base.get_parent() != self:
		slider_base.queue_free()

# The housing used for placement and grabbing: a square for reactors, a bar for mirrors.
func _housing_size() -> Vector2:
	if kind == "reactor":
		return Vector2(reactor_size, reactor_size)
	return Vector2(pivot_length if pivot else mirror_length, HOUSING_THICKNESS)

func stop_drag() -> void:
	var was_dragging := is_dragging
	is_dragging = false
	blocked = false
	if active_dragged_platform == self: active_dragged_platform = null
	_update_look()
	# Only click when the player actually let go of this piece
	# (pressing GO also calls stop_drag on every mirror).
	if was_dragging:
		get_tree().call_group("place_sound", "play")

func placement_is_clear(at: Vector2, angle: float) -> bool:
	var xform := Transform2D(angle, at)
	var half := _housing_size() / 2.0
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		if not ARENA.has_point(xform * corner): return false
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = footprint
	query.transform = xform
	var ignore: Array[RID] = [get_rid(), placement_area.get_rid()]
	if track_area: ignore.append(track_area.get_rid())
	query.exclude = ignore
	query.collide_with_areas = true
	var space := get_world_2d().direct_space_state
	query.collision_mask = 1 | 2
	if not space.intersect_shape(query, 1).is_empty(): return false
	# Give the housing half a tile of clearance on each side around characters.
	query.collision_mask = Target.COLLISION_LAYER
	query.shape = target_footprint
	return space.intersect_shape(query, 1).is_empty()

func rotate_platform(angle: float) -> void:
	if fixed or not can_interact: return
	var proposed := snappedf(rotation_degrees + angle, 45.0)
	blocked = not placement_is_clear(global_position, deg_to_rad(proposed))
	if not blocked:
		rotation_degrees = fposmod(proposed, 360.0)
		platform_moved.emit()
	_update_look()

func _physics_process(_delta: float) -> void:
	var hovered := _is_under(get_global_mouse_position())
	if hovered != is_hovered:
		is_hovered = hovered
		_update_look()
	if not can_interact or fixed or pivot:
		if is_dragging: stop_drag()
		return
	if not is_dragging: return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		stop_drag()
		return

func _move_to(pointer: Vector2) -> void:
	var wanted := (pointer + drag_offset).snapped(Vector2(GRID, GRID))
	var start := global_position
	var steps := maxi(1, ceili(start.distance_to(wanted) / GRID))
	blocked = false
	for step in range(1, steps + 1):
		var candidate := start.lerp(wanted, float(step) / steps).snapped(Vector2(GRID, GRID))
		if not placement_is_clear(candidate, rotation):
			blocked = true
			break
		global_position = candidate
	if global_position != start: platform_moved.emit()
	_update_look()

func _unhandled_input(event: InputEvent) -> void:
	if fixed or not can_interact: return
	var pointer := get_global_mouse_position()
	if event is InputEventMouse:
		pointer = get_canvas_transform().affine_inverse() * event.position
	var under_pointer := _is_under(pointer)
	if is_dragging and event is InputEventMouseMotion:
		_move_to(pointer)
		get_viewport().set_input_as_handled()
		return
	if is_dragging and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_move_to(pointer)
		stop_drag()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and under_pointer:
		if pivot:
			# Pivots can't be dragged: left-click turns them one way, right-click the other.
			if event.button_index == MOUSE_BUTTON_LEFT:
				rotate_platform(45)
				get_tree().call_group("rotate_sound", "play")
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				rotate_platform(-45)
				get_tree().call_group("rotate_sound", "play")
		elif event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and event.double_click):
			stop_drag()
			rotate_platform(45)
			get_tree().call_group("rotate_sound", "play")
		elif event.button_index == MOUSE_BUTTON_LEFT and active_dragged_platform == null:
			active_dragged_platform = self
			is_dragging = true
			drag_offset = global_position - pointer
			get_tree().call_group("pickup_sound", "play")
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and (under_pointer or is_dragging):
		rotate_platform(-45 if event.shift_pressed else 45)
		get_viewport().set_input_as_handled()

# True if the point is over the part you can grab.
# Full-size splitters use the SplitterGrab triangle. Everything else uses a box sized to the platform.
func _is_under(global_point: Vector2) -> bool:
	if kind == "splitter" and not pivot and splitter_grab:
		return Geometry2D.is_point_in_polygon(splitter_grab.to_local(global_point), splitter_grab.polygon)
	var half := _housing_size() / 2.0 + Vector2(4, 4)
	return Rect2(-half, half * 2.0).has_point(to_local(global_point))

# Stretches the rope from the ceiling down to the middle of the platform.
# Rounded to whole pixels so a pixel-art rope stays crisp.
func _update_rope() -> void:
	if not rope: return
	var x := roundf(global_position.x)
	var top := Vector2(x, ceiling_y)
	var bottom := Vector2(x, roundf(global_position.y))
	# Points are worked out on screen, then converted into the rotated platform's
	# own space, so the rope stays straight up and down whatever the rotation.
	rope.points = PackedVector2Array([rope.to_local(top), rope.to_local(bottom)])

# Shows the right sprite and tints it. Draws nothing itself.
func _update_look() -> void:
	var is_splitter := kind == "splitter"
	var is_reactor := kind == "reactor"
	var is_line := not is_reactor
	if mirror_sprite: mirror_sprite.visible = is_line and not pivot and not is_splitter
	if splitter_sprite: splitter_sprite.visible = is_line and not pivot and is_splitter
	if pivot_sprite: pivot_sprite.visible = is_line and pivot and (not is_splitter or pivot_splitter_sprite == null)
	if pivot_splitter_sprite: pivot_splitter_sprite.visible = is_line and pivot and is_splitter
	if reactor_sprite: reactor_sprite.visible = is_reactor
	if fixed_marker: fixed_marker.visible = fixed
	# Sliders use their own base art; plain pivots use PivotBase.
	# Cancel out the platform's rotation so the base always stays upright.
	if pivot_base:
		pivot_base.visible = pivot and not (is_slider() and slider_base != null)
		pivot_base.global_rotation = 0.0
	if slider_base: slider_base.visible = is_slider()
	# Pivots sit on their base instead of hanging from a rope.
		# Pivots sit on their base, and reactors stand on their own, so neither hangs from a rope.
	if rope: rope.visible = not pivot and kind != "reactor"
	_update_rope()
	if blocked:
		modulate = Color("ed8a71")             # red-orange: can't turn/place here
	elif fixed:
		modulate = Color(0.7, 0.7, 0.7)         # dimmer: locked, can't be moved
	elif is_hovered:
		modulate = Color(1.3, 1.3, 1.3)         # brighter: under the mouse
	else:
		modulate = Color.WHITE
