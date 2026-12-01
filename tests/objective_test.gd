extends SceneTree

var failures: int = 0
var checks: int = 0
var arena: Node2D
var capture_screens: bool = false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func fresh_arena(index: int = 0) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
		await process_frame
	arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	if index != 0:
		arena.load_level(index)
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	arena.get_node("HUD/Outcome").transition_tween.custom_step(1.0)
	await physics_frame
	await process_frame

func carrier(key_id: int) -> ArenaBody:
	for body: ArenaBody in arena.bodies:
		if body.key_mask & (1 << key_id):
			return body
	return null

func capture(filename: String) -> void:
	if not capture_screens:
		return
	arena.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-objective-" + filename + ".png")

func release_movement() -> void:
	for action: String in ["move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(action)

func walk_to(goal: Vector2, stop_distance: float = 8.0) -> bool:
	# A human can steer around abandoned bodies. Include their current positions
	# when this test pilot plans a route, without changing gameplay navigation.
	var occupied: Array[Vector2i] = []
	for body: ArenaBody in arena.bodies:
		if body == arena.player or not body.alive:
			continue
		var cell := Vector2i((body.position / 32.0).floor())
		for x: int in range(cell.x - 1, cell.x + 2):
			for y: int in range(cell.y - 1, cell.y + 2):
				var point := Vector2i(x, y)
				if arena.grid.is_in_boundsv(point) and not arena.grid.is_point_solid(point) and arena.grid.get_point_position(point).distance_to(body.position) < 31.0:
					arena.grid.set_point_solid(point, true)
					occupied.append(point)
	var route: PackedVector2Array = arena.find_route(arena.player.position, goal)
	for point: Vector2i in occupied:
		arena.grid.set_point_solid(point, false)
	if route.is_empty():
		return false
	# The combat grid ends at a cell center; walking needs the exact final point.
	route.append(goal)
	arena.player.set_physics_process(true)
	# Exercise real engine movement and collisions, with a small simulation step
	# and faster wall-clock playback to keep this regression quick.
	Engine.time_scale = 4.0
	for frame: int in range(1800):
		release_movement()
		if arena.player.position.distance_to(goal) <= stop_distance or arena.level_cleared:
			arena.player.velocity = Vector2.ZERO
			return true
		while route.size() > 1 and arena.player.position.distance_to(route[0]) < 9.0:
			route.remove_at(0)
		var direction: Vector2 = arena.player.position.direction_to(route[0])
		Input.action_press("move_right" if direction.x > 0.0 else "move_left", absf(direction.x))
		Input.action_press("move_down" if direction.y > 0.0 else "move_up", absf(direction.y))
		await physics_frame
		await process_frame
		arena.update_objectives()
	release_movement()
	print("Walk timed out: level %d, position %s, goal %s, next %s" % [arena.level_index + 1, arena.player.position, goal, route[0]])
	return false

func run() -> void:
	capture_screens = OS.get_cmdline_user_args().has("--screenshots")
	root.size = Vector2i(1152, 768)
	await fresh_arena()
	var alpha: ArenaBody = carrier(0)
	var old: ArenaBody = arena.player
	check(alpha != null and not alpha.has_gun and carrier(1).has_gun, "Key carriers must support both melee and gunner bodies")
	check(not arena.level_exit.active and arena.opened_keys == 0, "Every level must start with all gates and exit locked")
	old.position = arena.level_exit.position
	arena.update_objectives()
	check(not arena.finished, "Reaching the exit before opening all gates must not clear the level")
	old.position = alpha.position + Vector2(0, 65)
	check(arena.inflict_self_damage() and arena.swap_to(alpha), "The player must be able to possess a reachable key carrier")
	check(alpha.key_mask == 1 and old.key_mask == 0, "Possession must retain the key on the carrier body")
	arena._process(arena.emergency_window + 0.01)
	check(arena.inflict_self_damage() and arena.swap_to(old), "The player must be able to leave a key carrier")
	check(alpha.key_mask == 1 and old.key_mask == 0, "Leaving a carrier must leave its key behind")
	alpha.take_damage(100.0, old)
	check(old.key_mask == 1 and alpha.key_mask == 0, "Killing a carrier must transfer its key and marker to the current body")
	var gate: KeyGate = arena.gates[0]
	old.position = gate.position - Vector2(30, 0)
	arena.update_objectives()
	check(gate.opened and old.key_mask == 0 and arena.opened_keys == 1, "Approaching the matching gate must consume the key and permanently unlock it")
	check(not gate.try_unlock(old), "An opened gate must not consume another key")

	await fresh_arena()
	gate = arena.gates[0]
	old = arena.player
	var target: ArenaBody = carrier(1)
	old.position = Vector2(304, 272)
	target.position = Vector2(400, 272)
	await physics_frame
	check(arena.inflict_self_damage(), "Barrier test must open a swap window")
	check(not arena.can_swap(target) and not arena.eligible_targets().has(target), "A closed gate must block even emergency and wheel-targeted swaps")
	check(not arena.swap_to(target), "Direct swap confirmation must reject a closed-gate bypass")
	check(old.test_move(old.transform, Vector2(96, 0)), "A closed gate must physically block movement")
	check(not arena.has_clear_strike(old, target), "A closed gate must block gunfire, punches, and sensing")
	old.position = gate.position - Vector2(30, 0)
	old.key_mask = 2
	arena.update_objectives()
	check(not gate.opened and old.key_mask == 2, "A wrong-color key must not unlock or be consumed")
	old.key_mask = 1
	arena.update_objectives()
	await physics_frame
	check(arena.can_swap(target), "Opening a gate must immediately permit swaps through its passage")
	check(not old.test_move(old.transform, Vector2(40, 0)), "Opening a gate must remove physical collision")
	check(arena.has_clear_strike(old, target), "Opening a gate must allow attacks and sensing through its passage")
	old.position = Vector2(304, 432)
	target.position = Vector2(400, 432)
	check(not arena.can_swap(target), "Sealed wall segments must remain impermeable after a neighboring gate opens")
	arena.selected = target
	arena.wheel_selection = true
	arena.select_target()
	check(arena.selected != target and not arena.wheel_selection, "A selected target crossing behind a sealed wall must become invalid")
	# Normal cover blocks movement/attacks but remains swap-permeable.
	old.position = Vector2(144, 336)
	target.position = Vector2(240, 336)
	await physics_frame
	check(not arena.has_clear_strike(old, target) and arena.can_swap(target), "Ordinary cover must keep its original wall-independent swap behavior")
	arena.selected = target
	arena.wheel_selection = true
	arena.update_targeting_speed()
	arena.get_node("PlayerCamera").zoom_amount = 1.0
	arena.get_node("PlayerCamera").snap_to_player()
	await capture("ordinary-wall-swap")

	await fresh_arena()
	old = arena.player
	alpha = carrier(0)
	old.position = alpha.position + Vector2(0, 65)
	arena.inflict_self_damage()
	arena.swap_to(alpha)
	alpha.health = 4.0
	check(arena.inflict_self_damage(), "A possessed carrier must retain the normal fatal escape mechanic")
	check(arena.swap_to(old) and not alpha.alive and old.key_mask == 1, "Escaping a lethal key body must transfer the key rather than destroy it")
	for body: ArenaBody in arena.bodies:
		if body != arena.player and body.alive:
			body.take_damage(100.0, arena.player)
	check(arena.hostile_count() == 0 and not arena.finished and arena.player.key_mask == LevelKey.ALL, "Killing every carrier must collect all keys without clearing the level")

	# Solve each authored layout in gate order. Before its gate opens, each key
	# must be reachable from the current chamber without crossing a locked gate.
	for index: int in range(3):
		await fresh_arena(index)
		var key_union: int = 0
		for body: ArenaBody in arena.bodies:
			check(key_union & body.key_mask == 0, "Each level key must have exactly one initial carrier")
			key_union |= body.key_mask
		check(key_union == LevelKey.ALL and arena.gates.size() == 3, "Each authored level must contain exactly three colored keys and gates")
		check(arena.find_route(arena.player.position, arena.level_exit.position).is_empty(), "The locked gates must prevent walking directly to the exit")
		for key_id: int in range(3):
			var holder: ArenaBody = carrier(key_id)
			check(not arena.find_route(arena.player.position, holder.position).is_empty(), "The next key must be reachable before its own gate is unlocked")
			arena.player.position = holder.position + Vector2(0, 65)
			if key_id < 2:
				check(arena.inflict_self_damage() and arena.swap_to(holder), "Every level must support opening gates by possessing living carriers")
			else:
				holder.take_damage(100.0, arena.player)
				check(arena.player.key_mask & (1 << key_id) != 0, "Every level must also support taking a carrier's key by killing it")
			gate = arena.gates[key_id]
			var approach := Vector2(-32, 0)
			if index == 2:
				approach = [Vector2(-32, 0), Vector2(0, 32), Vector2(32, 0)][key_id]
			check(not arena.find_route(arena.player.position, gate.position + approach).is_empty(), "The matching gate approach must be reachable from its key carrier")
			arena.player.position = gate.position + approach
			arena.update_objectives()
			check(gate.opened and arena.player.key_mask == 0, "Each gate must open on approach with the inherited key")
			check(not arena.finished, "Opening gates must not finish the level before reaching the exit")
			if key_id < 2:
				arena.player.position = gate.position - approach
		check(arena.level_exit.active and arena.opened_keys == LevelKey.ALL, "The exit must activate only after all three colored gates open")
		check(not arena.find_route(arena.player.position, arena.level_exit.position).is_empty(), "The final gate must connect to a reachable exit")
		var survivor: ArenaBody = arena.player
		var health: float = survivor.health
		var gun: bool = survivor.has_gun
		arena.player.position = arena.level_exit.position
		arena.update_objectives()
		check(arena.level_cleared and arena.finished and arena.hostile_count() > 0, "Exit completion must work while hostile occupants remain alive")
		check(not arena.inflict_self_damage() and not arena.swap_to(arena.bodies[0]), "Clear announcements must freeze further gameplay actions")
		if index < 2:
			arena._advance_level()
			check(arena.player == survivor and survivor.health == health and survivor.has_gun == gun, "Exit progression must preserve the possessed body, health, and weapon")
			check(survivor.key_mask == 0 and arena.opened_keys == 0 and not arena.level_exit.active, "The next level must reset all keys, locks, and exit state")
		else:
			check(not arena.advancing, "The third exit must end in victory without attempting a fourth level")

	# A continuous, no-kill playthrough catches physical corner/choke-point
	# failures that route existence and teleport-based state checks cannot.
	Engine.physics_ticks_per_second = 240
	for index: int in range(3):
		await fresh_arena(index)
		for key_id: int in range(3):
			var holder: ArenaBody = carrier(key_id)
			var context: String = " (level %d, key %d)" % [index + 1, key_id]
			var arrived: bool = await walk_to(holder.position, 100.0)
			check(arrived, "The player must physically reach possession range of every key carrier" + context)
			if not arrived:
				break
			var possessed: bool = arena.inflict_self_damage() and arena.swap_to(holder)
			check(possessed, "A no-kill playthrough must be able to possess each carrier" + context)
			if not possessed:
				break
			var approach := Vector2(-32, 0)
			if index == 2:
				approach = [Vector2(-32, 0), Vector2(0, 32), Vector2(32, 0)][key_id]
			gate = arena.gates[key_id]
			arrived = await walk_to(gate.position + approach, 2.0)
			check(arrived, "The inherited key body must physically reach its gate" + context)
			if not arrived:
				break
			check(gate.opened, "Normal player movement must trigger automatic gate unlocking" + context + " at %s with key mask %d" % [arena.player.position, arena.player.key_mask])
			if not gate.opened:
				break
			check(await walk_to(gate.position - approach), "The player must physically cross each unlocked gate" + context)
		check(await walk_to(arena.level_exit.position), "The player must physically enter the exit after the third gate")
		check(arena.level_cleared and arena.hostile_count() == 4 + index * 2, "Every authored level must be completable without killing a single enemy")
	release_movement()
	Engine.physics_ticks_per_second = 60
	Engine.time_scale = 1.0

	await fresh_arena()
	arena.get_node("PlayerCamera").zoom_amount = 0.9
	arena.get_node("PlayerCamera").snap_to_player()
	await capture("level-one-sealed")
	# Show the same camera after unlocking, for a direct visual fog comparison.
	for gate_to_open: KeyGate in arena.gates:
		arena.player.key_mask = 1 << gate_to_open.key_id
		arena.player.position = gate_to_open.position - Vector2(30, 0)
		gate_to_open.try_unlock(arena.player)
	arena.player.position = Vector2(144, 528)
	await capture("level-one-open")
	await fresh_arena(2)
	arena.get_node("PlayerCamera").zoom_amount = 0.9
	arena.get_node("PlayerCamera").snap_to_player()
	await capture("level-three-sealed")
	arena.queue_free()
	await process_frame
	check(Engine.time_scale == 1.0, "Leaving objective gameplay must restore normal simulation speed")
	print("Keys, gates, and exits: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
