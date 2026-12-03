class_name LevelCode
extends RefCounted
# Turns a level into a short text code players can share, and back again.
# A code is "ZB1:" + base64(compressed(JSON)). "ZB1" is the format version, so old
# codes can still be read if the format changes later.

const MAX_STYLE := 9
const PREFIX := "ZB1:"
const ARENA := Rect2(16, 104, 1120, 504)
const KINDS := ["mirror", "splitter", "reactor"]
# Codes come from other players, so nothing in one is trusted: these limit what it can ask for.
const MAX_PIECES := 64
const MAX_BYTES := 65536

# Level Dictionary -> code. Lists of numbers instead of named keys keep codes short.
static func encode(level: Dictionary) -> String:
	var optics := []
	for o in level["optics"]:
		var row := [o["kind"], roundi(o["pos"].x), roundi(o["pos"].y), roundi(o["rot"]), o["fixed"], o["pivot"]]
		if o.has("slide_to"):
			row.append_array([roundi(o["slide_to"].x), roundi(o["slide_to"].y), o["slide_time"]])
		optics.append(row)
	var walls := []
	for w in level["walls"]:
		walls.append([roundi(w["pos"].x), roundi(w["pos"].y), roundi(w["size"].x), roundi(w["size"].y)])
	var decor := []
	for d in level.get("decor", []):
		decor.append([roundi(d["pos"].x), roundi(d["pos"].y), str(d["skin"]), d["flipped"]])
	var plain := {
		"n": level["name"], "h": level["hint"], "o": optics, "w": walls,
		"z": _points_out(level["zombies"]), "r": _points_out(level["humans"]),
		"zs": level.get("zombie_styles", []), "rs": level.get("human_styles", []),
		"zf": level.get("zombie_flips", []), "rf": level.get("human_flips", []),
		"d": decor,
		"b": level.get("background", 0),
	}
	# JSON can't hold Vector2, which is why everything above was turned into plain numbers.
	var bytes := JSON.stringify(plain).to_utf8_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
	return PREFIX + Marshalls.raw_to_base64(bytes)

# Code -> level Dictionary. Returns {} if the code is broken or asks for anything silly.
static func decode(code: String) -> Dictionary:
	code = code.strip_edges()
	if not code.begins_with(PREFIX): return {}
	var bytes := Marshalls.base64_to_raw(code.trim_prefix(PREFIX))
	if bytes.is_empty(): return {}
	# The size cap stops a tiny code from unpacking into something huge.
	var text := bytes.decompress_dynamic(MAX_BYTES, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()
	var plain = JSON.parse_string(text)
	if not plain is Dictionary: return {}
	for key in ["o", "w", "z", "r", "zs", "rs", "zf", "rf", "d"]:
		var list = plain.get(key, [])
		if not (list is Array and list.size() <= MAX_PIECES): return {}
	var level := {
		"name": str(plain.get("n", "")).left(40), "hint": str(plain.get("h", "")).left(160),
		"optics": [], "walls": [], "zombies": [], "humans": [], "solution": [], "decor": []
	}
	# JSON numbers always come back as float, so that's what each value is checked against.
	for row in plain.get("o", []):
		if not (row is Array and row.size() in [6, 9]): return {}
		if not (row[0] in KINDS and row[3] is float and row[4] is bool and row[5] is bool): return {}
		var pos = _point(row[1], row[2])
		if pos == null: return {}
		var optic := {"pos": pos, "rot": snappedf(row[3], 45.0), "kind": row[0], "fixed": row[4], "pivot": row[5]}
		if row.size() == 9:
			var to = _point(row[6], row[7])
			if to == null or not row[8] is float: return {}
			optic["pivot"] = true
			optic["slide_to"] = to
			optic["slide_time"] = clampf(row[8], 0.5, 10.0)
		level["optics"].append(optic)
	for row in plain.get("w", []):
		if not (row is Array and row.size() == 4 and row[2] is float and row[3] is float): return {}
		var pos = _point(row[0], row[1])
		if pos == null: return {}
		level["walls"].append({"pos": pos, "size": Vector2(clampf(row[2], 8, 1120), clampf(row[3], 8, 504))})
	for key in ["z", "r"]:
		for row in plain.get(key, []):
			if not (row is Array and row.size() == 2): return {}
			var pos = _point(row[0], row[1])
			if pos == null: return {}
			level["zombies" if key == "z" else "humans"].append(pos)
	for key in ["zs", "rs"]:
		var styles := []
		for s in plain.get(key, []):
			if not s is float: return {}
			styles.append(clampi(int(s), 0, MAX_STYLE))
		level["zombie_styles" if key == "zs" else "human_styles"] = styles
	for key in ["zf", "rf"]:
		var flips := []
		for f in plain.get(key, []):
			if not f is bool: return {}
			flips.append(f)
		level["zombie_flips" if key == "zf" else "human_flips"] = flips
	for row in plain.get("d", []):
		if not (row is Array and row.size() == 4 and row[2] is String and row[3] is bool): return {}
		var pos = _point(row[0], row[1])
		if pos == null: return {}
		level["decor"].append({"pos": pos, "skin": StringName(row[2].left(32)), "flipped": row[3]})
	# Old codes have no "b": they get background 0, the default.
	var bg = plain.get("b", 0)
	level["background"] = clampi(int(bg), 0, 99) if bg is float else 0
	return level

static func _points_out(points: Array) -> Array:
	var out := []
	for p in points:
		out.append([roundi(p.x), roundi(p.y)])
	return out

# A position from a code, or null if it isn't two numbers inside the arena.
static func _point(x, y) -> Variant:
	if not (x is float and y is float): return null
	var p := Vector2(x, y)
	if ARENA.has_point(p):
		return p
	return null
