extends SceneTree

# Optic index, number of right-clicks, then drag waypoints in order.
const SOLUTIONS := [
	[[0, 3, Vector2(576, 288)]],
	[[2, 2]],
	[[0, 3, Vector2(928, 304)]],
	[[1, 1, Vector2(1000, 312)]],
	[[0, 3, Vector2(576, 320)], [1, 3, Vector2(176, 312)]],
	[[0, 1, Vector2(648, 496), Vector2(576, 472), Vector2(576, 448)],
		[1, 3, Vector2(792, 432)], [2, 1, Vector2(960, 432)]],
	[[0, 0, Vector2(872, 152)]],
	[[1, 3, Vector2(960, 312)], [2, 3, Vector2(576, 488)]],
	[[0, 3, Vector2(576, 240)], [1, 1, Vector2(576, 408)], [2, 1, Vector2(936, 392)]],
	[[1, 3, Vector2(800, 344)], [2, 0, Vector2(632, 480), Vector2(576, 480), Vector2(576, 488)],
		[3, 3, Vector2(424, 528), Vector2(352, 528), Vector2(352, 480)],
		[4, 1, Vector2(1008, 256), Vector2(1008, 344)]],
]

var failures: Array[String] = []
var game
var state: Node

func _initialize() -> void:
	call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("FAIL: ", message)

func settle() -> void:
	await physics_frame
	await physics_frame
	await process_frame

func mouse_button(at: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func drag(from: Vector2, waypoints: Array) -> void:
	mouse_button(from, MOUSE_BUTTON_LEFT, true)
	for point in waypoints:
		var motion := InputEventMouseMotion.new()
		motion.position = point
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
	mouse_button(waypoints.back(), MOUSE_BUTTON_LEFT, false)

func fire() -> void:
	game.ui.btn_go.pressed.emit()

func wait_for_result() -> void:
	for frame in 480:
		if game.current_state == game.State.RESULT: return
		await physics_frame
	check(false, "Timed out waiting for the shot")

func run() -> void:
	root.size = Vector2i(1152, 648)
	state = root.get_node("GameState")
	state.save_path = "user://campaign-test.cfg"
	state.best_shots = {}
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await settle()
	check(game.levels.size() == SOLUTIONS.size(), "Campaign and solution counts differ")
	for i in mini(game.levels.size(), SOLUTIONS.size()):
		game.load_level(i)
		await settle()
		check(not game.ui.hint_label.visible, "Room %d opened with its hint showing" % (i + 1))
		if i == 0:
			game.ui.hint_button.pressed.emit()
			check(game.ui.hint_label.visible, "Show hint did not reveal the hint")
			game.ui.hint_button.pressed.emit()
			check(not game.ui.hint_label.visible, "Hide hint did not close the hint")
			game.ui.hint_button.pressed.emit()
		for optic in game.active_platforms:
			check(optic.placement_is_clear(optic.global_position, optic.rotation), "Room %d starts with an overlap at %s" % [i + 1, optic.position])
		for move in SOLUTIONS[i]:
			var optic: Platform = game.active_platforms[move[0]]
			if move.size() > 2:
				drag(optic.global_position, move.slice(2))
				await settle()
				check(optic.global_position == move.back(), "Room %d has a blocked drag to %s" % [i + 1, move.back()])
			var turn := -45 if optic.pivot else 45
			var angle := fposmod(optic.rotation_degrees + turn * move[1], 360.0)
			for click in move[1]:
				mouse_button(optic.global_position, MOUSE_BUTTON_RIGHT, true)
				mouse_button(optic.global_position, MOUSE_BUTTON_RIGHT, false)
				await settle()
			check(is_equal_approx(optic.rotation_degrees, angle), "Room %d has a blocked turn at %s" % [i + 1, optic.position])
		fire()
		fire()
		check(game.tries_left == 2, "Repeated fire consumed multiple shots")
		await wait_for_result()
		check(not game.ui.hint_label.visible, "Room %d kept its hint open after clearing" % (i + 1))
		var beam: Dictionary = game.last_laser_data
		check(beam["hit_zombies"].size() == game.active_zombies.size(), "Room %d hit %d of %d zombies" % [i + 1, beam["hit_zombies"].size(), game.active_zombies.size()])
		check(beam["hit_humanoids"].is_empty(), "Room %d hit a researcher" % (i + 1))
		check(beam["segments"].size() <= 256, "Room %d exceeded its beam budget" % (i + 1))
		check(state.best_shots.get(i, 0) == 1, "Room %d victory was not saved" % (i + 1))
		if i == 4:
			var splitter: Platform = game.active_platforms[0]
			splitter.kind = "mirror"
			check(game.laser_gun.cast_laser()["hit_zombies"].size() < game.active_zombies.size(), "A regular mirror emitted a straight branch")
			splitter.kind = "splitter"
		if i == 6:
			check(beam["reactor_hits"].size() == 1, "The reactor did not fire exactly once")
		print("Room %02d: %d / %d zombies" % [i + 1, beam["hit_zombies"].size(), game.active_zombies.size()])

	game.load_level(0)
	await settle()
	var optic: Platform = game.active_platforms[0]
	check(optic.placement_is_clear(Vector2(604, 544), PI / 2), "A mirror couldn't graze the researcher's edge")
	check(not optic.placement_is_clear(Vector2(600, 544), PI / 2), "Placement accepted a researcher overlap beyond the margin")
	game.ui.hint_button.pressed.emit()
	var parked := Vector2(760, 288)
	drag(optic.global_position, [parked])
	check(optic.position == parked and not optic.is_dragging and Platform.active_dragged_platform == null, "Fast drag dropped its movement or got stuck")
	for remaining in [2, 1, 0]:
		fire()
		await wait_for_result()
		check(game.tries_left == remaining, "Wrong retry count")
		game._on_edit_placements_requested()
		if remaining > 0:
			check(game.current_state == game.State.PLANNING and optic.position == parked, "Retry discarded a placement")
			check(game.ui.hint_label.visible, "Retry closed an open hint")
		else:
			check(game.current_state == game.State.RESULT, "Out-of-shots edit was accepted")

	game._on_reset_requested()
	await root.get_node("SceneTransition").finished
	await settle()
	check(game.tries_left == 3, "Restart did not restore shots")
	check(game.ui.hint_label.visible, "Restart closed the current room's hint")
	optic = game.active_platforms[0]
	check(optic.position == game.levels[0]["optics"][0]["pos"], "Restart did not restore the mirror")
	drag(optic.global_position, [Vector2(576, 288)])
	for click in 3:
		mouse_button(optic.global_position, MOUSE_BUTTON_RIGHT, true)
		mouse_button(optic.global_position, MOUSE_BUTTON_RIGHT, false)
	await settle()
	game.laser_gun.max_bounces = 0
	var capped: Dictionary = game.laser_gun.cast_laser()
	check(capped["hit_zombies"].is_empty() and capped["segments"].size() == 1, "Bounce limit invented an outgoing ray")
	game.laser_gun.max_bounces = 16
	fire()
	await settle()
	game._toggle_pause()
	check(paused, "Pause did not stop the shot")
	game._on_reset_requested()
	await root.get_node("SceneTransition").finished
	await create_timer(1.6).timeout
	check(not paused and game.current_state == game.State.PLANNING and game.tries_left == 3, "Old shot leaked into the restarted room")

	game.load_level(6)
	await settle()
	optic = game.active_platforms[0]
	check(not optic.placement_is_clear(Vector2(1088, 528), PI / 2), "Placement accepted a researcher overlap")
	check(not optic.placement_is_clear(Vector2(1000, 464), 0), "Placement accepted a wall overlap")
	check(not optic.placement_is_clear(Vector2(32, 128), PI / 4), "Placement accepted a rotated boundary overlap")
	game.load_level(3)
	await settle()
	optic = game.active_platforms[1]
	check(not optic.placement_is_clear(Vector2(576, 320), 0), "Placement accepted a fixed mirror overlap")

	var saved := ConfigFile.new()
	check(saved.load(state.save_path) == OK, "Progress file missing")
	check(saved.get_value("campaign", "best_shots", {}).size() == game.levels.size(), "Campaign completion did not persist")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(state.save_path))
	game.queue_free()
	root.get_node("MusicPlayer").stop_music()
	await create_timer(0.25).timeout
	if failures.is_empty():
		print("PASS: all campaign rooms cleared using mouse input. Retries, pause, collision, and progress checks passed.")
	else:
		printerr("FAILED: %d checks" % failures.size())
	quit(0 if failures.is_empty() else 1)
