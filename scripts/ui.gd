extends CanvasLayer
class_name GameUI

signal go_pressed
signal reset_requested
signal edit_placements_requested
signal next_level_requested
signal replay_requested
signal level_select_requested
signal pause_requested

var root: Control
var level_label: Label
var hint_label: Label
var hint_button: Button
var hint_level_index := -2
var tries_label: Label
var status_label: Label
var btn_go: Button
var btn_reset: Button
var btn_menu: Button
var overlay: Control
var result_panel: PanelContainer
var dimmer: ColorRect
var modal := false
var paused := false
var return_label := "Level select"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = UIStyle.root(self)
	var bar := ColorRect.new()
	bar.color = UIStyle.INK
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bar)
	UIStyle.place(bar, 0, 0, 1152, 96)
	level_label = UIStyle.label(root, "", 23)
	UIStyle.place(level_label, 24, 10, 680, 32)
	hint_button = UIStyle.button(root, "Show hint", func(): _show_hint(not hint_label.visible))
	UIStyle.place(hint_button, 24, 42, 120, 44)
	hint_label = UIStyle.label(root, "", 14, UIStyle.MUTED)
	UIStyle.place(hint_label, 156, 42, 560, 44)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.hide()
	tries_label = UIStyle.label(root, "", 16, UIStyle.GOLD)
	tries_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.place(tries_label, 744, 10, 156, 28)
	btn_go = UIStyle.button(root, "Fire / Space", func(): go_pressed.emit())
	UIStyle.place(btn_go, 744, 42, 156, 44)
	btn_go.add_theme_color_override("font_color", UIStyle.MINT)
	btn_reset = UIStyle.button(root, "Reset", func(): reset_requested.emit(), Vector2(90, 36))
	UIStyle.place(btn_reset, 910, 42, 100, 44)
	btn_reset.tooltip_text = "Restore starting positions and all three shots."
	btn_menu = UIStyle.button(root, "Pause", func(): pause_requested.emit(), Vector2(90, 36))
	UIStyle.place(btn_menu, 1020, 42, 100, 44)
	status_label = UIStyle.label(root, "", 14, UIStyle.MINT)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UIStyle.place(status_label, 910, 10, 210, 28)
	var controls := UIStyle.label(root, "DRAG to place   /   R or right-click to turn   /   Shift+R to turn back   /   Esc pause   /   M sound", 13, UIStyle.MUTED)
	UIStyle.place(controls, 24, 626, 1100, 20)

func set_level(index: int, data: Dictionary) -> void:
	level_label.text = "%02d  /  %s" % [index + 1, data["name"]] if index >= 0 else data["name"]
	var keep_hint := hint_label.visible and hint_level_index == index
	hint_level_index = index
	hint_label.text = data["hint"]
	hint_button.visible = not hint_label.text.strip_edges().is_empty()
	_show_hint(keep_hint and hint_button.visible)

func _show_hint(show: bool) -> void:
	hint_label.visible = show
	hint_button.text = "Hide hint" if show else "Show hint"
	# Releasing focus lets Space fire after a mouse click on the hint button.
	hint_button.release_focus()

func update_tries(left: int, total: int = 3) -> void:
	tries_label.text = "%d / %d shots left" % [left, total]
	tries_label.modulate = Color("ed9870") if left <= 1 else Color.WHITE

func update_targets(hit: int, total: int) -> void:
	status_label.text = "%d / %d zombies hit" % [hit, total]

func set_go_enabled(enabled: bool) -> void:
	btn_go.disabled = not enabled
	btn_reset.disabled = not enabled

func hide_menus() -> void:
	if is_instance_valid(overlay):
		root.remove_child(overlay)
		overlay.queue_free()
	overlay = null
	modal = false

func _dialog(kicker: String, title: String, message: String) -> VBoxContainer:
	hide_menus()
	modal = true
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(overlay)
	dimmer = ColorRect.new()
	dimmer.color = Color(0.01, 0.03, 0.05, 0.8)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(dimmer)
	result_panel = PanelContainer.new()
	overlay.add_child(result_panel)
	UIStyle.place(result_panel, 288, 152, 576, 344)
	var col := UIStyle.column(result_panel, 12)
	if not kicker.is_empty(): UIStyle.label(col, kicker, 14, UIStyle.GOLD)
	UIStyle.label(col, title, 32)
	var text := UIStyle.label(col, message, 18, UIStyle.MUTED)
	text.custom_minimum_size = Vector2(540, 110)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overlay.modulate.a = 0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.2)
	return col

func show_victory(has_next: bool, campaign_complete: bool, shots: int, targets: int) -> void:
	_show_hint(false)
	var title := "All levels complete" if campaign_complete else "Level complete"
	var message := "Zombie hit. No researchers hit." if targets == 1 else "All %d zombies hit. No researchers hit." % targets
	if campaign_complete: message += " Every room is clear."
	var col := _dialog("CLEARED IN %d SHOT%s" % [shots, "" if shots == 1 else "S"], title, message)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var next := UIStyle.button(row, "Next level" if has_next else return_label, func(): next_level_requested.emit(), Vector2(270, 44))
	UIStyle.button(row, "Replay level", func(): replay_requested.emit(), Vector2(260, 44))
	if has_next:
		UIStyle.button(col, return_label, func(): level_select_requested.emit())
	next.grab_focus()

func show_failure(reason: String, left: int) -> void:
	var col := _dialog("SHOT SPENT  /  %d LEFT" % left, "Shot missed" if left > 0 else "Out of shots", reason)
	_add_retry_buttons(col, left)
	_add_inspect_button()

func show_test_shot(left: int) -> void:
	var col := _dialog("", "Test shot", "This room has no zombies. Return to the editor to add targets, or keep testing the beam.")
	_add_retry_buttons(col, left)
	_add_inspect_button()

func _add_retry_buttons(col: VBoxContainer, left: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var focus: Button
	if left > 0:
		focus = UIStyle.button(row, "Adjust mirrors", func(): edit_placements_requested.emit(), Vector2(270, 44))
	var restart := UIStyle.button(row, "Start over", func(): reset_requested.emit(), Vector2(260, 44))
	if not focus: focus = restart
	UIStyle.button(col, return_label, func(): level_select_requested.emit())
	focus.grab_focus()

func _add_inspect_button() -> void:
	var inspect := Button.new()
	inspect.text = "View beam"
	inspect.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	overlay.add_child(inspect)
	UIStyle.place(inspect, 968, 96, 156, 42)
	inspect.pressed.connect(func():
		result_panel.visible = not result_panel.visible
		dimmer.visible = result_panel.visible
		inspect.text = "View beam" if result_panel.visible else "Show result")

func show_pause() -> void:
	paused = true
	var col := _dialog("", "Paused", "Resume or restart the room.")
	var resume := UIStyle.button(col, "Resume", func(): pause_requested.emit())
	UIStyle.button(col, "Restart level", func(): reset_requested.emit())
	UIStyle.button(col, return_label, func(): level_select_requested.emit())
	resume.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo): return
	if event.keycode == KEY_ESCAPE and (not modal or paused):
		pause_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_SPACE and not modal and not btn_go.disabled:
		go_pressed.emit()
		get_viewport().set_input_as_handled()
