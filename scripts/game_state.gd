extends Node

signal mute_changed(muted: bool)

const INTRO_SCENE = "res://scenes/EmployeeOrientation.tscn"
const MENU_SCENE = "res://scenes/main_menu.tscn"
const MAKER_SCENE = "res://scenes/level_maker.tscn"
const LEVELS = preload("res://scripts/levels.gd")
const SAVE_PATH = "user://progress.cfg"
# The pre-level cutscene and the gameplay scene.
const CUTSCENE_SCENE = "res://scenes/StartingCutscene.tscn"
const GAME_SCENE = "res://main.tscn"
var current_level_index: int = 0
var best_shots: Dictionary = {}
var muted: bool = false
var save_path: String = SAVE_PATH
# True when playing through from the Play button: every level gets its cutscene first.
# False when a level was picked from Level Select: levels lead straight into each other.
var story_mode: bool = false
# Level editor (dev tool). While test_level has a level in it, main.tscn plays that
# instead of a levels.gd level, and Next / Level Select go back to the editor.
const EDITOR_SCENE = "res://scenes/level_editor.tscn"
var test_level: Dictionary = {}
# Which editor a test goes back to (the level maker sets this to itself).
var test_return_scene: String = EDITOR_SCENE
# What the editor had open, so it comes back after a test.
var editor_level: Dictionary = {}
var editor_level_index: int = -1
const SETTINGS_PATH := "user://settings.cfg"
# The last level never gets played: its cutscene leads into the corrupted ending instead.
const END_LEVEL := 10  # level 11
const END_SCENE := "res://scenes/end_cutscene.tscn"

# Sets a bus's volume from 0.0 (silent) to 1.0 (full) and remembers it.
func set_volume(bus: String, value: float, save := true) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i == -1: return  # no bus with that name
	AudioServer.set_bus_volume_db(i, linear_to_db(value))
	AudioServer.set_bus_mute(i, value <= 0.0)
	if save: _save_setting("volume", bus, value)

func _save_setting(section: String, key: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # keep the settings already saved
	cfg.set_value(section, key, value)
	cfg.save(SETTINGS_PATH)

# Puts back the settings saved last time the game was played.
func load_volumes() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK: return
	if cfg.has_section("volume"):
		for bus in cfg.get_section_keys("volume"):
			set_volume(bus, cfg.get_value("volume", bus), false)

func _ready() -> void:
	load_volumes()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var save := ConfigFile.new()
	if save.load(save_path) == OK:
		#best_shots = save.get_value("campaign", "best_shots", {})
		muted = save.get_value("audio", "muted", false)
	AudioServer.set_bus_mute(0, muted)

# Goes to the given level: through its cutscene in story mode, straight in otherwise.
func go_to_level(index: int) -> void:
	current_level_index = index
	get_tree().paused = false
	if story_mode:
		SceneTransition.change_scene(CUTSCENE_SCENE)
	else:
		SceneTransition.change_scene(GAME_SCENE)

# Called by the cutscene when it ends: start the level it was introducing.
func cutscene_finished() -> void:
	get_tree().paused = false
	if current_level_index == END_LEVEL:
		SceneTransition.change_scene(END_SCENE)
	else:
		SceneTransition.change_scene(GAME_SCENE)

func complete_level(index: int, shots: int) -> void:
	best_shots[index] = mini(shots, int(best_shots.get(index, 3)))
	save_progress()

func cleared_count() -> int:
	var count := 0
	for i in LEVELS.all().size():
		if best_shots.has(i): count += 1
	return count

func save_progress() -> void:
	var save := ConfigFile.new()
	save.set_value("campaign", "best_shots", best_shots)
	save.set_value("audio", "muted", muted)
	var error := save.save(save_path)
	if error != OK:
		push_warning("Couldn't save progress (%s)." % error_string(error))

func toggle_mute() -> void:
	muted = not muted
	mute_changed.emit(muted)
	AudioServer.set_bus_mute(0, muted)
	save_progress()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		toggle_mute()
		get_viewport().set_input_as_handled()
