extends Control

const PLATFORM = preload("res://scenes/platform.tscn")
const ZOMBIE = preload("res://scenes/zombie.tscn")
const HUMAN = preload("res://scenes/humanoid.tscn")
const WALL = preload("res://scenes/obstacle_wall.tscn")
const GRID := 8.0
# Pieces can only be dropped inside this (in board coordinates, same as real levels).
const ARENA := Rect2(16, 104, 1120, 504)
# How close (in pixels) a click must be to a tray marker to pick that piece up.
const GRAB_RADIUS := 40.0
# How close a click must be to a slider's end handle to grab it.
const HANDLE_RADIUS := 12.0
# Colour of the slider lines, handles and times.
const HANDLE_COLOR := Color("9fe3d6")
# How far a slider's end stays from the arena's edge, so the pivot fits there.
const SLIDER_MARGIN := 32.0
# Mouse wheel over a wall changes its length by this much, but never below WALL_MIN.
const WALL_STEP := 24.0
const WALL_MIN := 48.0
const DECOR = preload("res://scenes/Decoration.tscn")

# The tray strip along the bottom: pieces are spread evenly between these, on this line.
const TRAY_LEFT := 16.0
const TRAY_RIGHT := 1136.0
const TRAY_Y := 601.0
var background := 0
@onready var arena := $Board/Arena

# The arena, gun and placed pieces. Drawn higher up the screen to make room for the tray,
# but everything inside keeps normal level coordinates.
@onready var board: Node2D = $Board
@onready var level_container: Node2D = $Board/LevelContainer
@onready var laser_gun: LaserGun = $Board/LaserGun
@onready var handles: Node2D = $Board/Handles
@onready var tray: Node2D = $Tray
@onready var name_edit: LineEdit = $TopBar/NameEdit
@onready var hint_edit: LineEdit = $TopBar/HintEdit
@onready var share_button: Button = $TopBar/ShareButton
@onready var help_panel: Control = $HelpPanel
@onready var share_panel: PanelContainer = $SharePanel
@onready var share_code: LineEdit = $SharePanel/Fields/Code
@onready var share_notice: Label = $SharePanel/Fields/Notice

# The see-through copy following the mouse while dragging, which tool it is,
# and the settings (rotation, fixed...) it had if it was picked up off the board.
var held: Node2D = null
var held_tool := ""
var held_info := {}
var held_start := Vector2.INF
# The slider whose end handle is being dragged, and where the end is right now.
var handle_slider: Platform = null
var handle_end := Vector2.ZERO
var preview_dirty := false

func _ready() -> void:
	theme = UIStyle.theme()
	MusicPlayer.play_build()
	# Same gun spot as the real game, so levels line up exactly.
	laser_gun.position = GameManager.GUN_POSITION
	laser_gun.rotation_degrees = GameManager.GUN_ROTATION_DEGREES
	$TopBar/BackButton.pressed.connect(_back)
	$TopBar/TestButton.pressed.connect(_test)
	$TopBar/HelpButton.pressed.connect(_toggle_help)
	share_button.pressed.connect(_share)
	$SharePanel/Fields/Actions/Copy.pressed.connect(_copy_code)
	$SharePanel/Fields/Actions/Save.visible = OS.has_feature("web")
	$SharePanel/Fields/Actions/Save.pressed.connect(_save_code)
	$SharePanel/Fields/Actions/Close.pressed.connect(share_panel.hide)
	help_panel.hide()
	# Handles is a plain Node2D: whatever _draw_handles draws, it draws.
	handles.draw.connect(_draw_handles)
	_space_tray()
	# Put the real object on each tray marker, at the marker's scale.
	for marker in tray.get_children():
		var piece := _make(String(marker.name), marker.position, false, 16.0)
		piece.scale = marker.scale
		_add(piece, tray)
		_ghost(piece)
		var label := UIStyle.label(self, String(marker.name).capitalize(), 14, UIStyle.MUTED)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UIStyle.place(label, marker.position.x - 56.0, 628, 112, 18)
	# Load an imported level or restore the draft after a test.
	if not GameState.test_level.is_empty():
		_load_level(GameState.test_level)
		GameState.test_level = {}
	_refresh_laser()

func _back() -> void:
	SceneTransition.change_scene("res://scenes/main_menu.tscn")

func _toggle_help() -> void:
	help_panel.visible = not help_panel.visible

func _input(event: InputEvent) -> void:
	if help_panel.visible and event is InputEventMouseButton and event.pressed and event.button_index <= MOUSE_BUTTON_MIDDLE:
		help_panel.hide()
		get_viewport().set_input_as_handled()

# Plays this level in the real game. Next / Level Select there come back here.
func _test() -> void:
	GameState.test_level = _level_data()
	GameState.test_return_scene = scene_file_path
	GameState.story_mode = false
	SceneTransition.change_scene(GameState.GAME_SCENE)

# Keeps the code selectable when the browser blocks clipboard access.
func _share() -> void:
	var level := _level_data()
	share_notice.visible = level["zombies"].is_empty()
	share_code.text = LevelCode.encode(level)
	share_panel.show()
	if not OS.has_feature("web"): DisplayServer.clipboard_set(share_code.text)
	_select_code()

func _copy_code() -> void:
	DisplayServer.clipboard_set(share_code.text)
	_select_code()

func _select_code() -> void:
	share_code.grab_focus()
	share_code.select_all()

func _save_code() -> void:
	JavaScriptBridge.download_buffer(share_code.text.to_utf8_buffer(), "z-beam-level.txt", "text/plain")

# Splits the tray into equal slots, one per marker, and puts each marker in the middle of its slot.
func _space_tray() -> void:
	var markers := tray.get_children()
	var slot := (TRAY_RIGHT - TRAY_LEFT) / markers.size()
	for i in markers.size():
		markers[i].position = Vector2(TRAY_LEFT + slot * (i + 0.5), TRAY_Y)

# ---------------------------------------------------------------- mouse and keys

# Mouse clicks that don't land on a button, text box or the help panel come here.
func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouse: return
	# The mouse in level coordinates (the board is drawn higher up the screen).
	var spot: Vector2 = event.position - board.position
	if event is InputEventMouseButton and event.pressed:
		# Clicking the board takes the typing cursor out of the name/hint boxes,
		# so R and F work again.
		get_viewport().gui_release_focus()
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_press(event.position, spot)
			MOUSE_BUTTON_RIGHT:
				var piece := _piece_at(event.position)
				if piece:
					_rotate(piece, -1 if event.shift_pressed else 1)
					aget_tree().call_group("rotate_sound", "play")
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var grow := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
				# Wheel over a slider's handle: slower or faster.
				var slider := _handle_at(spot)
				if slider:
					slider.slide_time = clampf(slider.slide_time + 0.5 * grow, 0.5, 10.0)
					handles.queue_redraw()
				else:
					# Wheel over a wall: longer or shorter. Over a zombie or researcher: next skin.
					var piece := _piece_at(event.position)
					if piece is ObstacleWall:
						_resize_wall(piece, grow)
					elif piece is Target:
						_next_style(piece, grow)
					elif piece is Decoration:
						piece.next_skin(grow)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_release(spot)
	elif event is InputEventMouseMotion:
		if held:
			held.position = event.position
		if handle_slider:
			handle_end = _slide_end(handle_slider.position, spot)
			handles.queue_redraw()

# Keys act on whatever piece is under the mouse. (Keys typed into the name or hint
# box never get here: the text box uses them up first.)
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo: return
	if event.keycode == KEY_B:
		_set_background(background + 1)
		return
	var piece := _piece_at(get_global_mouse_position())
	if piece == null: return
	match event.keycode:
		KEY_R:
			_rotate(piece, -1 if event.shift_pressed else 1)
		KEY_F:
			_toggle_fixed(piece)
		KEY_X, KEY_DELETE, KEY_BACKSPACE:
			piece.queue_free()
			_refresh_laser()

# Picks the background (wrapping around) and shows it.
func _set_background(n: int) -> void:
	background = posmod(n, arena.BACKGROUNDS.size())
	arena.background = background

	# Swaps a zombie or researcher to its next look (step -1 = previous), wrapping around.
func _next_style(piece: Node2D, step: int = 1) -> void:
	if piece is Target:
		piece.set_style(posmod(piece.style + step, piece.style_count()))

# Left button down: grab a slider handle, a tray piece, or a placed piece (in that order).
func _press(screen: Vector2, spot: Vector2) -> void:
	handle_slider = _handle_at(spot)
	if handle_slider:
		handle_end = handle_slider.slide_to
		return
	held_info = {}
	held_start = Vector2.INF
	var tool := _tray_tool_at(screen)
	if tool == "":
		var piece := _piece_at(screen)
		if piece == null: return
		# Picked up off the board: remember how it was set up, then take it away.
		tool = piece.get_meta("tool")
		held_info = _settings(piece)
		held_start = piece.position
		piece.queue_free()
		_refresh_laser()
	held_tool = tool
	held = _make(tool, screen, true)
	_apply(held, held_info, screen, true)
	held.modulate.a = 0.6
	_add(held, self)
	get_tree().call_group("pickup_sound", "play")

# Left button up: finish moving a slider's end, or drop the held piece.
func _release(spot: Vector2) -> void:
	if handle_slider:
		_rebuild_slider(handle_slider, handle_end)
		handle_slider = null
		_refresh_laser()
	elif held:
		var at := spot.snapped(Vector2(GRID, GRID))
		held.queue_free()
		held = null
		# Dropping outside the board deletes a piece. A bad drop inside puts it back.
		var piece := _make(held_tool, at)
		_apply(piece, held_info, at)
		if _fits(piece, at):
			_add(piece, level_container)
			get_tree().call_group("place_sound", "play")
		else:
			piece.free()
			if held_start != Vector2.INF and ARENA.has_point(at):
				var original := _make(held_tool, held_start)
				_apply(original, held_info, held_start)
				_add(original, level_container)
		_refresh_laser()

# ---------------------------------------------------------------- editing pieces

func _rotate(piece: Node2D, direction: int) -> void:
	# Right-click (or R) flips characters and decorations.
	if piece is Target or piece is Decoration:
		piece.set_flipped(not piece.flipped)
		return
	if piece is Platform:
		var old_rotation: float = piece.rotation_degrees
		piece.rotation_degrees = fposmod(old_rotation + 45.0 * direction, 360.0)
		# Turning it would poke it out of the arena: turn it back.
		if not _fits(piece, piece.position):
			piece.rotation_degrees = old_rotation
		# Straightens the rope and the pivot's base again after turning.
		piece._update_look()
	elif piece is ObstacleWall:
		# Walls flip between lying flat and standing up. Their shape is built once,
		# so make a new wall with the sides swapped.
		var old_size: Vector2 = piece.wall_size
		var wall := _make("wall", piece.position)
		_apply(wall, {"size": Vector2(old_size.y, old_size.x)}, piece.position)
		if _fits(wall, piece.position):
			piece.queue_free()
			_add(wall, level_container)
		else:
			wall.free()
	_refresh_laser()
# Makes a wall one step longer (grow = 1) or shorter (grow = -1). Only the long side
# changes: the short side is the wall's thickness.
func _resize_wall(wall: ObstacleWall, grow: int) -> void:
	var new_size: Vector2 = wall.wall_size
	if new_size.y >= new_size.x:
		new_size.y = maxf(new_size.y + WALL_STEP * grow, WALL_MIN)
	else:
		new_size.x = maxf(new_size.x + WALL_STEP * grow, WALL_MIN)
	# A wall's shape is built once, so make a new wall at the new size.
	var resized := _make("wall", wall.position)
	_apply(resized, {"size": new_size}, wall.position)
	# Too long to fit in the arena: leave it as it was.
	if _fits(resized, wall.position):
		wall.queue_free()
		_add(resized, level_container)
		_refresh_laser()
	else:
		resized.free()
		
func _toggle_fixed(piece: Node2D) -> void:
	if piece is Platform:
		piece.fixed = not piece.fixed
		# Shows or hides the fixed marker and dims it.
		piece._update_look()

# A slider's track is laid once, so a new end means a new slider.
func _rebuild_slider(old: Platform, end: Vector2) -> void:
	var info := _settings(old)
	info["slide"] = end - old.position
	var slider := _make("slider", old.position)
	_apply(slider, info, old.position)
	old.queue_free()
	_add(slider, level_container)

# How a placed piece is set up, so a moved or rebuilt copy can be set up the same way.
func _settings(piece: Node2D) -> Dictionary:
	if piece is Platform:
		var info := {"rot": piece.rotation_degrees, "fixed": piece.fixed, "kind": piece.kind, "pivot": piece.pivot}
		if piece.is_slider():
			# Where it slides to, measured from the piece, so it moves with it.
			info["slide"] = piece.slide_to - piece.position
			info["slide_time"] = piece.slide_time
		return info
	if piece is ObstacleWall:
		return {"size": piece.wall_size}
	if piece is Target:
		return {"style": piece.style, "flipped": piece.flipped}
	if piece is Decoration:
		return {"skin": piece.skin, "flipped": piece.flipped}
	return {}

# The opposite of _settings. Call before add_child (pieces set themselves up in _ready).
func _apply(node: Node2D, info: Dictionary, at: Vector2, preview := false) -> void:
	if info.is_empty(): return
	if node is Platform:
		node.rotation_degrees = info["rot"]
		node.fixed = info["fixed"]
		node.kind = info["kind"]
		node.pivot = info["pivot"]
		if info.has("slide") and not preview:
			node.slide_to = _slide_end(at, at + info["slide"])
			node.slide_time = info["slide_time"]
	elif node is ObstacleWall:
		node.wall_size = info["size"]
	elif node is Target:
		node.style = info.get("style", 0)
		node.flipped = info.get("flipped", false)
	elif node is Decoration:
		node.skin = info.get("skin", &"")
		node.flipped = info.get("flipped", false)

# Where a slide from "start" towards "wanted" ends: on the grid, straight across or
# straight up/down (whichever is closer), and inside the arena.
func _slide_end(start: Vector2, wanted: Vector2) -> Vector2:
	var end := wanted.snapped(Vector2(GRID, GRID))
	# Give the pivot room at the end of its track.
	if absf(end.x - start.x) >= absf(end.y - start.y):
		return Vector2(clampf(end.x, ARENA.position.x + SLIDER_MARGIN, ARENA.end.x - SLIDER_MARGIN), start.y)
	return Vector2(start.x, clampf(end.y, ARENA.position.y + SLIDER_MARGIN, ARENA.end.y - SLIDER_MARGIN))

# True if the whole piece is inside the arena at "at", not just its middle. A piece
# poking into the arena's edge would start beams inside the edge, and the laser
# can't see a wall it starts inside, so the beam would slip out of the arena.
func _fits(piece: Node2D, at: Vector2) -> bool:
	var half := Vector2.ZERO
	if piece is Platform:
		half = piece._housing_size() / 2.0
	elif piece is ObstacleWall:
		half = piece.wall_size / 2.0
	var xform := Transform2D(piece.rotation, at)
	for corner in [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)]:
		if not ARENA.has_point(xform * corner):
			return false
	return true

# Tray pieces are only for show: take every part of them off all physics layers,
# so the laser can never hit them.
func _ghost(node: Node) -> void:
	if node is CollisionObject2D:
		node.collision_layer = 0
		node.collision_mask = 0
	for child in node.get_children():
		_ghost(child)

# ---------------------------------------------------------------- finding things

# Which tray piece is under the mouse ("" if none).
func _tray_tool_at(point: Vector2) -> String:
	for marker in tray.get_children():
		if point.distance_to(marker.position) < GRAB_RADIUS:
			return String(marker.name)
	return ""

# The placed piece under the mouse, or null. Asks physics which shapes are at that point,
# then climbs up from the shape to the piece it belongs to.
func _piece_at(point: Vector2) -> Node2D:
	var query := PhysicsPointQueryParameters2D.new()
	query.position = point
	query.collide_with_areas = true
	for hit in get_world_2d().direct_space_state.intersect_point(query, 32):
		var node: Node = hit["collider"]
		while node and node.get_parent() != level_container:
			node = node.get_parent()
		if node and not node.is_queued_for_deletion():
			return node
		# Background pieces have no hitbox, so check them by their picture (topmost first).
	for i in range(level_container.get_child_count() - 1, -1, -1):
		var node := level_container.get_child(i)
		if node is Decoration and not node.is_queued_for_deletion() and node.contains(point):
			return node
	return null

# The slider whose end handle is at this spot (level coordinates), or null.
func _handle_at(spot: Vector2) -> Platform:
	for piece in level_container.get_children():
		if piece is Platform and piece.is_slider() and not piece.is_queued_for_deletion():
			if spot.distance_to(piece.slide_to) < HANDLE_RADIUS:
				return piece
	return null

# ---------------------------------------------------------------- drawing

# Each slider gets a line to where it ends, a handle to drag, and its slide time.
func _draw_handles() -> void:
	var font := ThemeDB.fallback_font
	for piece in level_container.get_children():
		if not (piece is Platform and piece.is_slider()) or piece.is_queued_for_deletion():
			continue
		var end: Vector2 = handle_end if piece == handle_slider else piece.slide_to
		handles.draw_line(piece.position, end, HANDLE_COLOR, 2.0)
		handles.draw_circle(end, 7.0, HANDLE_COLOR)
		handles.draw_string(font, end + Vector2(12, 5), "%.1fs" % piece.slide_time, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, HANDLE_COLOR)

# Restarts the live beam so hits from before a change are cleared.
func _refresh_laser() -> void:
	if preview_dirty: return
	preview_dirty = true
	# Wait two physics steps so the physics engine has caught up with pieces just added or removed.
	await get_tree().physics_frame
	await get_tree().physics_frame
	preview_dirty = false
	laser_gun.clear_laser()
	for piece in level_container.get_children():
		if piece is Target:
			piece.set_hit(false)
	# Pieces stand still in the editor, so the preview only needs one trace per edit.
	laser_gun.fire_laser(0.01)
	handles.queue_redraw()

# ---------------------------------------------------------------- level data

# Everything placed, in the same format as a level in levels.gd.
func _level_data() -> Dictionary:
	var level_name := name_edit.text.strip_edges()
	var data := {
		"name": level_name if level_name != "" else "Untitled level",
		"hint": hint_edit.text.strip_edges(),
		"optics": [], "walls": [], "zombies": [], "humans": [], "solution": [], "zombie_styles": [], "human_styles": [], "zombie_flips": [], "human_flips": [], "decor": [], "background": background
	}
	for piece in level_container.get_children():
		# A piece picked up this frame is still listed until it's actually removed.
		if piece.is_queued_for_deletion():
			continue
		if piece is Platform:
			var optic := {"pos": piece.position, "rot": piece.rotation_degrees, "kind": piece.kind, "fixed": piece.fixed, "pivot": piece.pivot}
			if piece.is_slider():
				optic["slide_to"] = piece.slide_to
				optic["slide_time"] = piece.slide_time
			data["optics"].append(optic)
		elif piece is ObstacleWall:
			data["walls"].append({"pos": piece.position, "size": piece.wall_size})
		elif piece is Target:
			var zombie: bool = piece.target_type == Target.Type.ZOMBIE
			data["zombies" if zombie else "humans"].append(piece.position)
			data["zombie_styles" if zombie else "human_styles"].append(piece.style)
			data["zombie_flips" if zombie else "human_flips"].append(piece.flipped)
		elif piece is Decoration:
			data["decor"].append({"pos": piece.position, "skin": piece.skin, "flipped": piece.flipped})
	return data

# Builds the pieces from a level Dictionary (the opposite of _level_data).
func _load_level(data: Dictionary) -> void:
	name_edit.text = data["name"]
	hint_edit.text = data["hint"]
	for info in data["optics"]:
		var optic := _make(_optic_tool(info), info["pos"]) as Platform
		optic.rotation_degrees = info["rot"]
		optic.fixed = info["fixed"]
		optic.kind = info["kind"]
		optic.pivot = info["pivot"]
		if info.has("slide_to"):
			optic.slide_to = info["slide_to"]
			optic.slide_time = info["slide_time"]
		_add(optic, level_container)
	for info in data["walls"]:
		var wall := _make("wall", info["pos"]) as ObstacleWall
		wall.wall_size = info["size"]
		_add(wall, level_container)
	for i in data["zombies"].size():
		var zombie := _make("zombie", data["zombies"][i])
		zombie.style = Target.style_in(data, "zombie_styles", i)
		zombie.flipped = Target.flip_in(data, "zombie_flips", i)
		_add(zombie, level_container)
	for i in data["humans"].size():
		var researcher := _make("researcher", data["humans"][i])
		researcher.style = Target.style_in(data, "human_styles", i)
		researcher.flipped = Target.flip_in(data, "human_flips", i)
		_add(researcher, level_container)
	for info in data.get("decor", []):
		var decor := _make("decor", info["pos"])
		decor.skin = info["skin"]
		decor.flipped = info["flipped"]
		_add(decor, level_container)
	_set_background(data.get("background", 0))

# Which tray tool an optic from a level Dictionary is.
func _optic_tool(info: Dictionary) -> String:
	if info.has("slide_to"): return "slider"
	if info["kind"] == "reactor": return "reactor"
	if info.get("pivot", false): return "pivot_splitter" if info["kind"] == "splitter" else "pivot"
	return info["kind"]

# ---------------------------------------------------------------- making pieces

# Builds the real game object for a tool. "preview" is the copy that follows the mouse.
func _make(tool: String, at: Vector2, preview := false, track_length := 128.0) -> Node2D:
	var node: Node2D
	match tool:
		"zombie":
			node = ZOMBIE.instantiate()
		"researcher":
			node = HUMAN.instantiate()
		"decor":
			node = DECOR.instantiate()
		"wall":
			var wall: ObstacleWall = WALL.instantiate()
			wall.wall_size = Vector2(72, 24)
			node = wall
		_:
			# Everything else is an optic (the Platform scene) with different settings.
			var optic: Platform = PLATFORM.instantiate()
			optic.kind = "mirror"
			match tool:
				"splitter":
					optic.kind = "splitter"
				"pivot":
					optic.pivot = true
				"pivot_splitter":
					optic.kind = "splitter"
					optic.pivot = true
				"reactor":
					optic.kind = "reactor"
				"slider":
					optic.pivot = true
					# The copy under the mouse leaves out the track: it's built once
					# and wouldn't follow the mouse.
					if not preview:
						var step := -track_length if at.x + track_length > ARENA.end.x - SLIDER_MARGIN else track_length
						optic.slide_to = _slide_end(at, at + Vector2(step, 0))
						optic.slide_time = 2.0
			# The player's drag controls stay off. The level maker moves things itself.
			optic.can_interact = false
			node = optic
	# Set everything before add_child: pieces set themselves up in _ready().
	node.position = at
	# Remember which tool made this, so picking it up again knows what it is.
	node.set_meta("tool", tool)
	return node

# Adds a piece to the scene.
func _add(node: Node2D, parent: Node) -> void:
	var on_board := parent == level_container
	if node is Platform and on_board:
		# Ropes hang from the arena's top edge, which is drawn higher up in the level maker.
		node.ceiling_y = ARENA.position.y + board.position.y
	parent.add_child(node)
	if node is Platform and not on_board:
		# Tray pieces and the copy under the mouse don't hang from anything.
		# Hide the rope, and clear the platform's link to it so it never turns it back on.
		var rope: Line2D = node.rope
		if rope:
			rope.visible = false
			node.rope = null
	if node is Target and node.target_type == Target.Type.ZOMBIE:
		# Skip climbing out: show it standing in its idle loop straight away.
		node.popped_out = true
		node._play(node._normal_animation())
	# Background pieces draw behind everything else on the board.
	if node is Decoration and on_board:
		parent.move_child(node, 0)
