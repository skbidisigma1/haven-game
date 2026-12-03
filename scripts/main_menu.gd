extends Control

# The menu's nodes, placed in the editor. Every one has a unique name (the % in the
# Scene dock), so the script finds them wherever they are in the scene.
@onready var play_button: Button = %PlayButton
@onready var levels_button: Button = %LevelsButton
@onready var sound_button: Button = %SoundButton
@onready var level_maker_button: Button = %LevelMakerButton
@onready var load_button: Button = %LoadButton
# The "paste a code" panel.
@onready var load_panel: Control = %LoadPanel
@onready var code_box: LineEdit = %CodeBox
@onready var code_error: Label = %CodeError

var browser_window: JavaScriptObject
var paste_callback: JavaScriptObject

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UIStyle.theme()
	$Van.set_physics_process(false)
	$Van.set_process(false)
	create_tween().set_loops().tween_property($Van, "position:x", 1300.0, 10.0).from(-148.0)
	# Back from playing a shared level: the normal levels are what Play means again.
	GameState.test_level = {}
	var cleared := GameState.cleared_count()
	var has_progress := cleared > 0 and cleared < GameState.LEVELS.all().size()
	play_button.text = "CONTINUE" if has_progress else "START"
	play_button.pressed.connect(_play)
	levels_button.pressed.connect(_levels)
	sound_button.pressed.connect(GameState.toggle_mute)
	level_maker_button.pressed.connect(_level_maker)
	load_button.pressed.connect(_open_load)
	%PlayCodeButton.pressed.connect(_play_code)
	%EditCodeButton.pressed.connect(_play_code.bind(true))
	%CancelButton.pressed.connect(load_panel.hide)
	# Pressing Enter in the code box plays it too.
	code_box.text_submitted.connect(func(_text: String): _play_code())
	if OS.has_feature("web"):
		browser_window = JavaScriptBridge.get_interface("window")
		paste_callback = JavaScriptBridge.create_callback(_paste_code)
		browser_window.addEventListener("paste", paste_callback)
	load_panel.hide()
	_on_mute_changed(GameState.muted)
	GameState.mute_changed.connect(_on_mute_changed)
	MusicPlayer.play_menu()
	play_button.grab_focus()

func _exit_tree() -> void:
	if browser_window:
		browser_window.removeEventListener("paste", paste_callback)

func _paste_code(args: Array) -> void:
	if not load_panel.visible or not code_box.has_focus(): return
	# Use the browser's paste event so the field also works inside an embedded game.
	var event: JavaScriptObject = args[0]
	code_box.text = str(event.clipboardData.getData("text")).strip_edges()
	code_box.caret_column = code_box.text.length()
	event.preventDefault()

func _play() -> void:
	# Start at the first level not yet beaten.
	var index := 0
	for i in GameState.LEVELS.all().size():
		if not GameState.best_shots.has(i):
			index = i
			break
	# Playing through from here: every level gets its cutscene first.
	GameState.story_mode = true
	# A fresh start gets the intro first (E skips it). Continuing goes straight to the level.
	if index == 0:
		SceneTransition.change_scene(GameState.INTRO_SCENE)
		return
	GameState.go_to_level(index)

func _levels() -> void:
	# Levels picked from Level Select skip the cutscenes.
	GameState.story_mode = false
	SceneTransition.change_scene("res://scenes/level_select.tscn")

func _level_maker() -> void:
	SceneTransition.change_scene(GameState.MAKER_SCENE)

# Shows the code panel. If a level code is already on the clipboard, it's filled in.
func _open_load() -> void:
	code_error.text = ""
	var clipboard := DisplayServer.clipboard_get().strip_edges()
	code_box.text = clipboard if clipboard.begins_with(LevelCode.PREFIX) else ""
	load_panel.show()
	code_box.grab_focus()

# Both choices use the same share code format.
func _play_code(edit := false) -> void:
	var level := LevelCode.decode(code_box.text)
	if level.is_empty():
		code_error.text = "That code didn't work. Check the whole code was copied."
		return
	GameState.test_level = level
	GameState.test_return_scene = scene_file_path
	GameState.story_mode = false
	SceneTransition.change_scene(GameState.MAKER_SCENE if edit else GameState.GAME_SCENE)

func _on_mute_changed(muted: bool) -> void:
	sound_button.text = "SOUND OFF" if muted else "SOUND ON"
