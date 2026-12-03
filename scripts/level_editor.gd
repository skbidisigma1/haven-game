extends Node2D

# DEV TOOL, not part of the game: nothing in the menus leads here.
# Open scenes/level_editor.tscn and press F6 (Run Current Scene).
# Build a level with the mouse, press T to play it in the real game,
# and C to copy its levels.gd text to the clipboard.

const LEVEL_DATA = preload("res://scripts/levels.gd")
const PLATFORM = preload("res://scenes/platform.tscn")
const ZOMBIE = preload("res://scenes/zombie.tscn")
const HUMAN = preload("res://scenes/humanoid.tscn")
const WALL = preload("res://scenes/obstacle_wall.tscn")
const GRID := 8.0
const ARENA := Rect2(16, 104, 1120, 504)
# Walls grow and shrink by this much (matches the wall art's repeating section).
const WALL_STEP := 24.0
const WALL_MIN := 48.0

# Keys 1-9 pick these.
const TOOLS := [
	{"name": "1 Mirror", "type": "optic", "kind": "mirror"},
	{"name": "2 Splitter", "type": "optic", "kind": "splitter"},
	{"name": "3 Pivot", "type": "optic", "kind": "mirror", "pivot": true},
	{"name": "4 Pivot split", "type": "optic", "kind": "splitter", "pivot": true},
	{"name": "5 Reactor", "type": "optic", "kind": "reactor"},
	{"name": "6 Slider", "type": "optic", "kind": "mirror", "slider": true},
	{"name": "7 Wall", "type": "wall"},
	{"name": "8 Zombie", "type": "zombie"},
	{"name": "9 Researcher", "type": "human"},
]
const HELP := "Click empty space: place   Drag: move   Drag yellow dot: slider end   R / right-click: turn (Shift = back)   F: fixed   X / Del: delete   Wheel or [ ]: wall length / slide time   L: laser   T: test   C: copy code"

# Everything in the level. Each entry is a Dictionary with "type" and "pos", plus:
# optics: kind, rot, fixed, pivot (and slide_to, slide_time for sliders); walls: size.
# "node" is the real game object showing it.
var entries: Array[Dictionary] = []
var solution: Array = []          # kept from a loaded level so copying doesn't lose it
var tool_index := 0
var hovered: Dictionary = {}
var dragging: Dictionary = {}
var dragging_handle := false
var drag_offset := Vector2.ZERO
var level_index := -1             # which levels.gd level is loaded (-1 = a new one)
var preview_on := true
var _laser_queued := false

@onready var laser_gun: LaserGun = $LaserGun
@onready var level_container: Node2D = $LevelContainer
var overlay: Node2D
var name_edit: LineEdit
var hint_edit: LineEdit
var level_label: Label
var status_label: Label
var tool_buttons: Array[Button] = []

func _ready() -> void:
	laser_gun.position = GameManager.GUN_POSITION
	laser_gun.rotation_degrees = GameManager.GUN_ROTATION_DEGREES
	# Handles and highlights are drawn on a node above everything else.
	overlay = Node2D.new()
	overlay.z_index = 50
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	_build_ui()
	GameState.test_level = {}
	if not GameState.editor_level.is_empty():
		# Back from a test: carry on with the same level.
		level_index = GameState.editor_level_index
		_load_dict(GameState.editor_level)
	else:
		_new_level()
	_select_tool(0)
	print(HELP)

# ---------- UI (a dev tool, so it's simply built here) ----------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := UIStyle.root(layer)
	var bar := ColorRect.new()
	bar.color = UIStyle.INK
	root.add_child(bar)
	UIStyle.place(bar, 0, 0, 1152, 100)
	var title := UIStyle.label(root, "LEVEL EDITOR", 18, UIStyle.GOLD)
	UIStyle.place(title, 16, 10, 150, 28)
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Level name"
	root.add_child(name_edit)
	UIStyle.place(name_edit, 170, 8, 280, 34)
	hint_edit = LineEdit.new()
	hint_edit.placeholder_text = "Hint shown under the name"
	root.add_child(hint_edit)
	UIStyle.place(hint_edit, 170, 48, 560, 34)
	for edit in [name_edit, hint_edit]:
		edit.text_submitted.connect(func(_t: String): edit.release_focus())
	var prev := UIStyle.button(root, "<", func(): _load_level(level_index - 1), Vector2(34, 34))
	UIStyle.place(prev, 462, 8, 34, 34)
	level_label = UIStyle.label(root, "", 14, UIStyle.MUTED)
	UIStyle.place(level_label, 502, 14, 190, 24)
	var next := UIStyle.button(root, ">", func(): _load_level(level_index + 1), Vector2(34, 34))
	UIStyle.place(next, 696, 8, 34, 34)
	var new_button := UIStyle.button(root, "New", _new_level, Vector2(70, 34))
	UIStyle.place(new_button, 744, 8, 70, 34)
	var test_button := UIStyle.button(root, "Test  (T)", _test_level, Vector2(120, 34))
	UIStyle.place(test_button, 824, 8, 120, 34)
	test_button.add_theme_color_override("font_color", UIStyle.MINT)
	var copy_button := UIStyle.button(root, "Copy code  (C)", _copy_code, Vector2(180, 34))
	UIStyle.place(copy_button, 954, 8, 182, 34)
	status_label = UIStyle.label(root, "", 13, UIStyle.MINT)
	UIStyle.place(status_label, 744, 52, 400, 28)
	var help := UIStyle.label(root, HELP, 10, UIStyle.MUTED)
	UIStyle.place(help, 16, 84, 1130, 14)
	for i in TOOLS.size():
		var button := UIStyle.button(root, TOOLS[i]["name"], _select_tool.bind(i), Vector2(118, 30))
		button.toggle_mode = true
		button.add_theme_font_size_override("font_size", 13)
		UIStyle.place(button, 16 + i * 125, 614, 118, 30)
		tool_buttons.append(button)

func _select_tool(index: int) -> void:
	tool_index = clampi(index, 0, TOOLS.size() - 1)
	for i in tool_buttons.size():
		tool_buttons[i].set_pressed_no_signal(i == tool_index)
	_status("Placing: %s" % TOOLS[tool_index]["name"].substr(2))

func _status(text: String) -> void:
	status_label.text = text

func _update_level_label() -> void:
	var count := LEVEL_DATA.all().size()
	level_label.text = "New level" if level_index < 0 else "levels.gd #%d of %d" % [level_index + 1, count]

# ---------- Levels in and out ----------

func _new_level() -> void:
	_clear_entries()
	level_index = -1
	solution = []
	name_edit.text = "New level"
	hint_edit.text = ""
	_update_level_label()
	_refresh_laser()

func _load_level(index: int) -> void:
	var levels := LEVEL_DATA.all()
	if levels.is_empty(): return
	level_index = wrapi(index, 0, levels.size())
	_load_dict(levels[level_index])
	_status("Loaded \"%s\" from levels.gd" % name_edit.text)

func _load_dict(data: Dictionary) -> void:
	_clear_entries()
	name_edit.text = data.get("name", "")
	hint_edit.text = data.get("hint", "")
	solution = data.get("solution", []).duplicate(true)
	for info in data.get("optics", []):
		var e := {"type": "optic", "pos": info["pos"], "rot": float(info["rot"]), "kind": info["kind"],
			"fixed": info.get("fixed", false), "pivot": info.get("pivot", false)}
		if info.has("slide_to"):
			e["slide_to"] = info["slide_to"]
			e["slide_time"] = info.get("slide_time", 2.0)
		entries.append(e)
	for info in data.get("walls", []):
		entries.append({"type": "wall", "pos": info["pos"], "size": info["size"]})
	for i in data.get("zombies", []).size():
		entries.append({"type": "zombie", "pos": data["zombies"][i], "style": Target.style_in(data, "zombie_styles", i)})
	for i in data.get("humans", []).size():
		entries.append({"type": "human", "pos": data["humans"][i], "style": Target.style_in(data, "human_styles", i)})
	for e in entries: _spawn(e)
	_update_level_label()

# The level as the game reads it (same shape as a levels.gd entry).
func _level_dict() -> Dictionary:
	var data := {"name": name_edit.text, "hint": hint_edit.text, "optics": [], "solution": solution,
		"zombies": [], "humans": [], "walls": [], "zombie_styles": [], "human_styles": []}
	for e in entries:
		match e["type"]:
			"optic":
				var info := {"pos": e["pos"], "rot": e["rot"], "kind": e["kind"], "fixed": e["fixed"], "pivot": e["pivot"]}
				if e.has("slide_to"):
					info["slide_to"] = e["slide_to"]
					info["slide_time"] = e["slide_time"]
				data["optics"].append(info)
			"wall":
				data["walls"].append({"pos": e["pos"], "size": e["size"]})
			"zombie":
				data["zombies"].append(e["pos"])
				data["zombie_styles"].append(e.get("style", 0))
			"human":
				data["humans"].append(e["pos"])
				data["human_styles"].append(e.get("style", 0))
	return data

func _test_level() -> void:
	if SceneTransition.busy: return
	GameState.editor_level = _level_dict()
	GameState.editor_level_index = level_index
	GameState.test_level = GameState.editor_level
	GameState.story_mode = false
	SceneTransition.change_scene(GameState.GAME_SCENE)

func _copy_code() -> void:
	var code := _level_code()
	DisplayServer.clipboard_set(code)
	print("\n# ---- Level Editor: paste into all() in levels.gd ----\n" + code + "\n")
	if level_index >= 0:
		_status("Copied! Replace level #%d in levels.gd with it." % (level_index + 1))
	else:
		_status("Copied! Paste it into the list in all() in levels.gd.")

# The levels.gd text for this level, using the helper functions at the top of levels.gd.
func _level_code() -> String:
	var optics := PackedStringArray()
	var walls := PackedStringArray()
	var zombies := PackedStringArray()
	var humans := PackedStringArray()
	var zombie_styles := PackedStringArray()
	var human_styles := PackedStringArray()
	for e in entries:
		match e["type"]:
			"optic": optics.append(_optic_code(e))
			"wall": walls.append("wall(%s, %s, %s, %s)" % [_n(e["pos"].x), _n(e["pos"].y), _n(e["size"].x), _n(e["size"].y)])
			"zombie": zombies.append(_vec(e["pos"])); zombie_styles.append(str(e.get("style", 0)))
			"human": humans.append(_vec(e["pos"])); human_styles.append(str(e.get("style", 0)))
	var solved := PackedStringArray()
	for info in solution: solved.append(_optic_code(info))
	var t := "\t\t"
	var lines := PackedStringArray([
		t + "{",
		t + "\t\"name\": \"%s\", \"hint\": \"%s\"," % [name_edit.text.c_escape(), hint_edit.text.c_escape()],
		t + "\t\"optics\": [" + ", ".join(optics) + "],",
		t + "\t\"solution\": [" + ", ".join(solved) + "],",
		t + "\t\"zombies\": [" + ", ".join(zombies) + "],",
		t + "\t\"humans\": [" + ", ".join(humans) + "], \"walls\": [" + ", ".join(walls) + "],",
		t + "\t\"zombie_styles\": [" + ", ".join(zombie_styles) + "], \"human_styles\": [" + ", ".join(human_styles) + "],",
		t + "},",
	])
	return "\n".join(lines)

func _optic_code(e: Dictionary) -> String:
	var x := _n(e["pos"].x)
	var y := _n(e["pos"].y)
	var r := _n(e["rot"])
	var kind: String = e["kind"]
	if e.has("slide_to"):
		var code := "slider(%s, %s, %s, %s, %s, %s" % [x, y, r, _n(e["slide_to"].x), _n(e["slide_to"].y), _n(e["slide_time"])]
		if kind != "mirror": code += ", \"%s\"" % kind
		return code + ")"
	if kind == "reactor":
		if e.get("pivot", false): return "reactor(%s, %s, false, true)" % [x, y]
		if e.get("fixed", false): return "reactor(%s, %s, true)" % [x, y]
		return "reactor(%s, %s)" % [x, y]
	if e.get("pivot", false):
		if kind == "mirror": return "pivot(%s, %s, %s)" % [x, y, r]
		return "pivot(%s, %s, %s, \"%s\")" % [x, y, r, kind]
	if e.get("fixed", false): return "optic(%s, %s, %s, \"%s\", true)" % [x, y, r, kind]
	if kind != "mirror": return "optic(%s, %s, %s, \"%s\")" % [x, y, r, kind]
	return "optic(%s, %s, %s)" % [x, y, r]

# Whole numbers without ".0".
func _n(value: float) -> String:
	if is_equal_approx(value, roundf(value)): return str(int(roundf(value)))
	return str(snappedf(value, 0.01))

func _vec(p: Vector2) -> String:
	return "Vector2(%s, %s)" % [_n(p.x), _n(p.y)]

# ---------- Game objects ----------

# (Re)builds the real game object for an entry, the same way main.gd does.
func _spawn(e: Dictionary) -> void:
	_remove_node(e)
	var node: Node2D
	match e["type"]:
		"optic":
			var optic: Platform = PLATFORM.instantiate()
			optic.position = e["pos"]
			optic.rotation_degrees = e["rot"]
			optic.kind = e["kind"]
			optic.fixed = e["fixed"]
			optic.pivot = e["pivot"]
			if e.has("slide_to"):
				optic.pivot = true
				optic.slide_to = e["slide_to"]
				optic.slide_time = e["slide_time"]
			optic.can_interact = false      # the editor moves it, not the player controls
			node = optic
		"wall":
			var wall: ObstacleWall = WALL.instantiate()
			wall.position = e["pos"]
			wall.wall_size = e["size"]
			node = wall
		"zombie":
			node = ZOMBIE.instantiate()
			node.position = e["pos"]
		"human":
			node = HUMAN.instantiate()
			node.position = e["pos"]
	if node is Target:
		node.style = e.get("style", 0)
	level_container.add_child(node)
	e["node"] = node
	_refresh_laser()
	overlay.queue_redraw()

func _remove_node(e: Dictionary) -> void:
	var node = e.get("node")
	if node and is_instance_valid(node):
		level_container.remove_child(node)
		node.queue_free()
	e.erase("node")

func _clear_entries() -> void:
	for e in entries: _remove_node(e)
	entries.clear()
	hovered = {}
	dragging = {}

func _add_entry(pos: Vector2) -> Dictionary:
	var tool: Dictionary = TOOLS[tool_index]
	var e := {"type": tool["type"], "pos": pos}
	match tool["type"]:
		"optic":
			e["kind"] = tool["kind"]
			e["rot"] = 0.0 if tool["kind"] == "reactor" else 45.0
			e["fixed"] = false
			e["pivot"] = tool.get("pivot", false)
			if tool.get("slider", false):
				e["pivot"] = true
				var end := _snap(pos + Vector2(160, 0))
				if end == pos: end = _snap(pos - Vector2(160, 0))
				e["slide_to"] = end
				e["slide_time"] = 2.0
		"wall":
			e["size"] = Vector2(24, 192)
	entries.append(e)
	_spawn(e)
	return e

# Fires the real laser in live mode, so it re-traces every frame as things move.
func _refresh_laser() -> void:
	if _laser_queued: return
	_laser_queued = true
	# Give new objects a couple of physics steps to join the physics world.
	await get_tree().physics_frame
	await get_tree().physics_frame
	_laser_queued = false
	laser_gun.clear_laser()
	for e in entries:
		var node = e.get("node")
		if node is Target: node.set_hit(false)
	if preview_on: laser_gun.fire_laser(0.01, 1000000.0)

# ---------- Mouse and keys ----------

func _snap(p: Vector2) -> Vector2:
	return p.snapped(Vector2(GRID, GRID)).clamp(ARENA.position, ARENA.end)

func _entry_at(point: Vector2) -> Dictionary:
	for i in range(entries.size() - 1, -1, -1):
		var e := entries[i]
		var node = e.get("node")
		if not is_instance_valid(node): continue
		if _bounds(e).has_point(point):
			if e["type"] != "optic" or node._is_under(point): return e
	return {}

func _handle_at(point: Vector2) -> Dictionary:
	for e in entries:
		if e.has("slide_to") and point.distance_to(e["slide_to"]) < 12.0: return e
	return {}

func _bounds(e: Dictionary) -> Rect2:
	var node = e.get("node")
	match e["type"]:
		"optic":
			var size: Vector2 = node._housing_size() if is_instance_valid(node) else Vector2(64, 64)
			var side := maxf(size.x, size.y)
			return Rect2(e["pos"] - Vector2(side, side) / 2.0, Vector2(side, side)).grow(4)
		"wall":
			var size: Vector2 = node.wall_size if is_instance_valid(node) else e["size"]
			return Rect2(e["pos"] - size / 2.0, size).grow(4)
	return Rect2(e["pos"] - Vector2(24, 24), Vector2(48, 48))

func _unhandled_input(event: InputEvent) -> void:
	var mouse := get_global_mouse_position()
	if event is InputEventMouseMotion:
		if dragging.is_empty(): _update_hover(mouse)
		else: _drag_to(mouse)
		return
	if event is InputEventMouseButton:
		if event.pressed:
			get_viewport().gui_release_focus()   # stop typing in the name/hint boxes
			match event.button_index:
				MOUSE_BUTTON_LEFT: _left_press(mouse)
				MOUSE_BUTTON_RIGHT: _rotate_hovered(-1 if event.shift_pressed else 1)
				MOUSE_BUTTON_WHEEL_UP: _adjust_hovered(1)
				MOUSE_BUTTON_WHEEL_DOWN: _adjust_hovered(-1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			dragging = {}
			dragging_handle = false
			_update_hover(mouse)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if _key(event): get_viewport().set_input_as_handled()

func _key(event: InputEventKey) -> bool:
	if event.keycode >= KEY_1 and event.keycode <= KEY_9:
		_select_tool(event.keycode - KEY_1)
		return true
	match event.keycode:
		KEY_R: _rotate_hovered(-1 if event.shift_pressed else 1)
		KEY_F: _toggle_fixed()
		KEY_X, KEY_DELETE, KEY_BACKSPACE: _delete_hovered()
		KEY_BRACKETRIGHT: _adjust_hovered(1)
		KEY_BRACKETLEFT: _adjust_hovered(-1)
		KEY_T: _test_level()
		KEY_C: _copy_code()
		KEY_V: _next_style_hovered()
		KEY_L:
			preview_on = not preview_on
			_status("Laser preview " + ("on" if preview_on else "off"))
			_refresh_laser()
		_: return false
	return true

func _next_style_hovered() -> void:
	if hovered.is_empty() or not hovered["node"] is Target: return
	hovered["style"] = (hovered.get("style", 0) + 1) % hovered["node"].style_count()
	_status("Look %d" % (hovered["style"] + 1))
	_spawn(hovered)

func _update_hover(mouse: Vector2) -> void:
	var under := _handle_at(mouse)
	if under.is_empty(): under = _entry_at(mouse)
	if under != hovered:
		hovered = under
		overlay.queue_redraw()

func _left_press(mouse: Vector2) -> void:
	if not ARENA.has_point(mouse): return
	var handle := _handle_at(mouse)
	if not handle.is_empty():
		dragging = handle
		dragging_handle = true
		return
	var e := _entry_at(mouse)
	if e.is_empty(): e = _add_entry(_snap(mouse))   # empty space: place the current tool
	dragging = e
	dragging_handle = false
	drag_offset = e["pos"] - mouse
	hovered = e

func _drag_to(mouse: Vector2) -> void:
	if dragging_handle:
		# Slider end: straight across or straight up/down from the start.
		var start: Vector2 = dragging["pos"]
		var end := _snap(mouse)
		if absf(end.x - start.x) >= absf(end.y - start.y): end.y = start.y
		else: end.x = start.x
		if end == start or end == dragging["slide_to"]: return
		dragging["slide_to"] = end
	else:
		var pos := _snap(mouse + drag_offset)
		if pos == dragging["pos"]: return
		# A slider's track moves with it.
		if dragging.has("slide_to"): dragging["slide_to"] = _snap(dragging["slide_to"] + pos - dragging["pos"])
		dragging["pos"] = pos
	_spawn(dragging)

func _rotate_hovered(direction: int) -> void:
	if hovered.is_empty(): return
	match hovered["type"]:
		"optic":
			hovered["rot"] = fposmod(hovered["rot"] + 45.0 * direction, 360.0)
		"wall":
			hovered["size"] = Vector2(hovered["size"].y, hovered["size"].x)   # swap across/upright
		_:
			return
	_spawn(hovered)

func _toggle_fixed() -> void:
	if hovered.is_empty() or hovered["type"] != "optic": return
	if hovered["pivot"]:
		_status("Pivots and sliders already stay put.")
		return
	hovered["fixed"] = not hovered["fixed"]
	_status("Fixed" if hovered["fixed"] else "Movable")
	_spawn(hovered)

func _delete_hovered() -> void:
	if hovered.is_empty(): return
	_remove_node(hovered)
	entries.erase(hovered)
	hovered = {}
	dragging = {}
	_refresh_laser()
	overlay.queue_redraw()

# Wheel / [ ]: walls get longer or shorter, sliders slower or faster.
func _adjust_hovered(step: int) -> void:
	if hovered.is_empty(): return
	if hovered["type"] == "wall":
		var size: Vector2 = hovered["size"]
		if size.y >= size.x: size.y = maxf(WALL_MIN, size.y + WALL_STEP * step)
		else: size.x = maxf(WALL_MIN, size.x + WALL_STEP * step)
		hovered["size"] = size
		_status("Wall length %s" % _n(maxf(size.x, size.y)))
	elif hovered.has("slide_time"):
		hovered["slide_time"] = maxf(0.5, hovered["slide_time"] + 0.5 * step)
		_status("Slide time %ss" % _n(hovered["slide_time"]))
	else:
		return
	_spawn(hovered)

# ---------- Overlay: slider ends and the highlight ----------

func _draw_overlay() -> void:
	var font := ThemeDB.fallback_font
	for e in entries:
		if e.has("slide_to"):
			var gold := Color(1, 0.85, 0.4)
			overlay.draw_line(e["pos"], e["slide_to"], Color(gold, 0.7), 2)
			overlay.draw_circle(e["slide_to"], 7, gold)
			overlay.draw_string(font, e["slide_to"] + Vector2(10, -8), "%ss" % _n(e["slide_time"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, gold)
		if e["type"] == "optic" and e["fixed"] and not e["pivot"]:
			overlay.draw_string(font, e["pos"] + Vector2(-16, -26), "fixed", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UIStyle.GOLD)
	if not hovered.is_empty():
		overlay.draw_rect(_bounds(hovered), UIStyle.MINT, false, 2)
