extends Node2D
class_name LaserGun

signal shooting_finished(laser_data: Dictionary)
signal target_struck(target: Node)
@export var max_bounces: int = 16
@export var max_distance: float = 5000.0
# Most beams alive at once. Light reactors split one beam into 7, so this stops runaway chains.
@export var max_beams: int = 64
var is_animating := false
var elapsed := 0.0
# How long the beam takes to grow from the gun to its full length.
var shoot_duration := 0.8
# Total time the beam stays on. Longer than shoot_duration when a sliding mirror is moving.
var total_time := 0.8
# Live: re-trace the beam every physics frame, because something (a slider) is moving.
var live := false
var full_laser_data: Dictionary = {}
var segments: Array[Dictionary] = []
var hit_events: Array[Dictionary] = []
# Reactors the beam reaches, and how far along the beam they are, so each one
# plays its hit animation the moment the drawn laser gets there.
var reactor_events: Array[Dictionary] = []
var travel_length := 1.0
# Everything the beam has touched at any moment of this shot. A sliding mirror
# sweeps the beam around, so a target only needs to be hit once to count.
var struck_zombies: Array[Node] = []
var struck_humans: Array[Node] = []
var struck_reactors: Array[Node] = []
@onready var muzzle: Marker2D = $Muzzle
@onready var gun_sprite: AnimatedSprite2D = get_node_or_null("AnimatedSprite2D")

func clear_laser() -> void:
	is_animating = false
	live = false
	segments.clear()
	hit_events.clear()
	reactor_events.clear()
	# Reactors that were hit go back to idle for the next try.
	for reactor in struck_reactors:
		if is_instance_valid(reactor): reactor.reset_reactor()
	struck_zombies.clear()
	struck_humans.clear()
	struck_reactors.clear()
	_reset_gun_animation()
	queue_redraw()

# duration: how long the beam takes to grow.
# live_time: extra seconds the beam stays on afterwards, re-tracing every frame (0 = not live).
func fire_laser(duration: float = 0.8, live_time: float = 0.0) -> Dictionary:
	struck_zombies.clear()
	struck_humans.clear()
	struck_reactors.clear()
	if gun_sprite and gun_sprite.sprite_frames.has_animation(&"shoot"):
		print("shoot!")
		gun_sprite.play(&"shoot")  # plays once, holds the last frame
	_trace()
	elapsed = 0.0
	shoot_duration = maxf(duration, 0.01)
	total_time = shoot_duration + maxf(live_time, 0.0)
	live = live_time > 0.0
	is_animating = true
	queue_redraw()
	return full_laser_data

# Works out the beam's path from where everything is right now.
func _trace() -> void:
	full_laser_data = cast_laser()
	segments = full_laser_data["segments"]
	hit_events = full_laser_data["hits_sequence"]
	reactor_events = full_laser_data["reactor_hits"]
	travel_length = 1.0
	for segment in segments:
		travel_length = maxf(travel_length, segment["distance"] + segment["from"].distance_to(segment["to"]))

func _physics_process(_delta: float) -> void:
	# Re-trace in the physics step, so it sees mirrors where they moved to this frame.
	if is_animating and live: _trace()

func _process(delta: float) -> void:
	if not is_animating: return
	elapsed += delta
	var distance := minf(elapsed / shoot_duration, 1.0) * travel_length
	for hit in hit_events:
		# Check the node still exists BEFORE putting it in a typed variable.
		if not is_instance_valid(hit["node"]) or distance < hit["distance"]: continue
		var target: Target = hit["node"]
		var list: Array[Node] = struck_zombies if target.target_type == Target.Type.ZOMBIE else struck_humans
		if list.has(target): continue
		list.append(target)
		target.set_hit(true)
		target_struck.emit(target)
	for event in reactor_events:
		if not is_instance_valid(event["node"]) or distance < event["distance"]: continue
		var reactor: Platform = event["node"]
		if struck_reactors.has(reactor): continue
		struck_reactors.append(reactor)
		reactor.play_reactor_hit()
	queue_redraw()
	if elapsed >= total_time:
		is_animating = false
		live = false
		# Report everything that was hit during the whole shot, not just the last frame.
		var result := full_laser_data.duplicate()
		result["hit_zombies"] = struck_zombies.duplicate()
		result["hit_humanoids"] = struck_humans.duplicate()
		full_laser_data = result
		shooting_finished.emit(result)

func _draw() -> void:
	var distance := minf(elapsed / shoot_duration, 1.0) * travel_length if is_animating else travel_length
	for segment in segments:
		var available: float = distance - segment["distance"]
		if available <= 0: continue
		var start: Vector2 = to_local(segment["from"])
		var end: Vector2 = to_local(segment["to"])
		end = start.move_toward(end, available)
		draw_line(start, end, Color(1, 0.35, 0.18, 0.12), 12)
		draw_line(start, end, Color("f1714d"), 4)
		draw_line(start, end, Color("fff2bc"), 1.5)
		draw_circle(end, 3, Color("fff2bc"))

func cast_laser() -> Dictionary:
	var space := get_world_2d().direct_space_state
	var rays: Array[Dictionary] = [{"pos": muzzle.global_position, "dir": Vector2.RIGHT.rotated(global_rotation), "distance": 0.0, "remaining": max_distance, "bounces": 0, "exclude": []}]
	var traced: Array[Dictionary] = []
	var zombies: Array[Node] = []
	var humans: Array[Node] = []
	var hits: Array[Dictionary] = []
	# Each light reactor bursts once per shot. Beams that hit it again are absorbed.
	var fired_reactors: Array[Node] = []
	var reactor_hits: Array[Dictionary] = []
	var beam_count := 1
	var bounce_count := 0
	var iterations := 0
	# Both per-path and global limits keep closed splitter/reactor circuits finite.
	while not rays.is_empty() and iterations < 512:
		var ray: Dictionary = rays.pop_front()
		var point: Vector2 = ray["pos"]
		var direction: Vector2 = ray["dir"]
		var remaining: float = ray["remaining"]
		var distance: float = ray["distance"]
		var excluded: Array[RID] = []
		for rid in ray["exclude"]: excluded.append(rid)
		while remaining > 0.1 and iterations < 512:
			iterations += 1
			var query := PhysicsRayQueryParameters2D.create(point, point + direction * remaining)
			query.collision_mask = 1 | Target.COLLISION_LAYER
			query.collide_with_areas = true
			query.exclude = excluded
			var result := space.intersect_ray(query)
			var end: Vector2 = result["position"] if not result.is_empty() else point + direction * remaining
			var length := point.distance_to(end)
			traced.append({"from": point, "to": end, "distance": distance})
			distance += length
			remaining -= length
			if result.is_empty(): break
			var collider: Node = result["collider"]
			var rid: RID = result["rid"]
			if collider is Target:
				var list: Array[Node] = zombies if collider.target_type == Target.Type.ZOMBIE else humans
				if not list.has(collider):
					list.append(collider)
					hits.append({"node": collider, "distance": distance, "triggered": false})
				else:
					for hit in hits:
						if hit["node"] == collider:
							hit["distance"] = minf(hit["distance"], distance)
							break
				excluded.append(rid)
			elif collider is Platform and collider.kind == "reactor":
				# Light reactor: an octagon. The beam goes into the centre, then one beam
				# leaves through each of the other 7 sides. This beam ends here.
				if ray["bounces"] >= max_bounces or fired_reactors.has(collider): break
				fired_reactors.append(collider)
				# Play the hit animation when the drawn beam touches the reactor's side.
				reactor_hits.append({"node": collider, "distance": distance, "triggered": false})
				var center: Vector2 = collider.global_position
				traced.append({"from": end, "to": center, "distance": distance})
				distance += end.distance_to(center)
				remaining -= end.distance_to(center)
				var rot: float = collider.global_rotation
				# Which side was hit: the one facing the hit point (sides face 0, 45, 90... degrees).
				var hit_side := posmod(roundi(wrapf((end - center).angle() - rot, 0.0, TAU) / (PI / 4.0)), 8)
				for side in 8:
					if side == hit_side or beam_count >= max_beams: continue
					beam_count += 1
					rays.append({"pos": center, "dir": Vector2.RIGHT.rotated(rot + side * PI / 4.0), "distance": distance, "remaining": remaining, "bounces": ray["bounces"] + 1, "exclude": [rid]})
				bounce_count += 1
				break
			elif collider is Platform:
				# Stop at the final optic; never invent an untraced outgoing beam.
				if ray["bounces"] >= max_bounces: break
				var normal := Vector2.UP.rotated(collider.global_rotation)
				var reflected := direction.bounce(normal).normalized()
				if collider.kind == "splitter" and beam_count < max_beams:
					beam_count += 1
					rays.append({"pos": end + direction * 0.1, "dir": direction, "distance": distance + 0.1, "remaining": remaining - 0.1, "bounces": ray["bounces"] + 1, "exclude": [rid]})
				direction = reflected
				ray["bounces"] += 1
				bounce_count += 1
				excluded.clear()
				excluded.append(rid)
			else:
				break
			point = end + direction * 0.1
			distance += 0.1
			remaining -= 0.1
	# A target may be reached by several branches: play its first impact only.
	hits.sort_custom(func(a: Dictionary, b: Dictionary): return a["distance"] < b["distance"])
	return {"segments": traced, "hit_zombies": zombies, "hit_humanoids": humans, "hits_sequence": hits, "reactor_hits": reactor_hits, "bounces": bounce_count}
	
	# Back to the looping idle animation, ready for the next shot.
func _reset_gun_animation() -> void:
	if gun_sprite and gun_sprite.sprite_frames.has_animation(&"idle"):
		gun_sprite.play(&"idle")

func _ready() -> void:
	_reset_gun_animation()
