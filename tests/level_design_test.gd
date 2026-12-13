extends SceneTree
## Short topology / possession regression for the authored campaign.

var failures: int = 0
var checks: int = 0
var arena: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func freeze_bodies() -> void:
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)

func carrier(key: int) -> ArenaBody:
	for body: ArenaBody in arena.bodies:
		if body.key_mask == 1 << key:
			return body
	return null

func route_length(start: Vector2, path: PackedVector2Array) -> float:
	var length: float = 0.0
	for point: Vector2 in path:
		length += start.distance_to(point)
		start = point
	return length

func open_gate_from_near_side(key: int, start: Vector2) -> Vector2:
	var gate: KeyGate = arena.gates[key]
	var axis: Vector2 = Vector2.RIGHT if gate.gate_size.y > gate.gate_size.x else Vector2.DOWN
	var approach: Vector2 = Vector2.INF
	var best_length: float = INF
	for sign: float in [-1.0, 1.0]:
		var candidate: Vector2 = gate.position + axis * sign * 32.0
		var path: PackedVector2Array = arena.find_route(start, candidate)
		if not path.is_empty() and route_length(start, path) < best_length:
			approach = candidate
			best_length = route_length(start, path)
	check(approach != Vector2.INF, "A gate must have a reachable near approach")
	if approach == Vector2.INF:
		return start
	arena.player.position = approach
	arena.player.key_mask = 1 << key
	check(gate.try_unlock(arena.player), "Walking to a gate with its key opens it")
	return gate.position * 2.0 - approach

func check_progression(index: int, order: Array[int]) -> void:
	arena.load_level(index)
	freeze_bodies()
	var cursor: Vector2 = arena.player.position
	for key: int in order:
		var holder: ArenaBody = carrier(key)
		check(not arena.find_route(cursor, holder.position).is_empty(), "Carrier is reachable before opening its gate")
		# Killing preserves a walking-only completion route; no living bridge is required.
		holder.take_damage(holder.max_health, arena.player)
		check(arena.player.key_mask & (1 << key) != 0, "A killed carrier transfers its key")
		cursor = open_gate_from_near_side(key, holder.position)
	check(arena.level_exit.active, "All gates activate the exit")
	check(not arena.finished, "Opening all gates does not automatically clear the map")
	check(not arena.find_route(cursor, arena.level_exit.position).is_empty(), "Exit remains reachable with the carriers dead")
	for body: ArenaBody in arena.bodies:
		check(not arena.find_route(cursor, body.position).is_empty(), "Every body can be reached on foot after unlocking")
	arena.player.position = arena.level_exit.position
	arena.update_objectives()
	check(arena.level_cleared and arena.hostile_count() > 0, "The exit clears with surviving guards")

func run() -> void:
	arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	for index: int in range(3):
		arena.load_level(index)
		freeze_bodies()
		var guns: int = 0
		for body: ArenaBody in arena.bodies:
			if body != arena.player:
				guns += int(body.has_gun)
			check(arena.level_bounds.grow(-16).has_point(body.position), "Body is inside the map")
			for wall: Rect2 in arena.wall_rects:
				check(not wall.grow(16).has_point(body.position), "Body has wall clearance")
			for other: ArenaBody in arena.bodies:
				if body != other and body != arena.player and other != arena.player:
					check(body.position.distance_to(other.position) >= arena.minimum_enemy_distance, "Initial guard spacing is respected")
		check(arena.hostile_count() == [12, 16, 20][index], "Enemy count rises across the campaign")
		check(guns == [4, 7, 10][index], "Gunner count rises across the campaign")
		check(not arena.find_route(arena.player.position, carrier(0).position).is_empty(), "Red is accessible at arrival")
		check(arena.find_route(arena.player.position, carrier(2).position).is_empty(), "The last carrier cannot be reached at arrival")
		check(arena.find_route(arena.player.position, arena.level_exit.position).is_empty(), "The exit route starts physically sealed")
		var blue_reachable: bool = not arena.find_route(arena.player.position, carrier(1).position).is_empty()
		check(blue_reachable == (index == 1), "Only Switchyard offers both initial key wings")
		print("Layout %d: %d guards, %d gunners; arrival and locked topology checked" % [index + 1, arena.hostile_count(), guns])
	check_progression(0, [0, 1, 2])
	check_progression(1, [0, 1, 2])
	check_progression(1, [1, 0, 2])
	check_progression(2, [0, 1, 2])
	# Signature ordinary-wall flanks are in normal swap range, block attacks,
	# have a longer walking alternative, and preserve the real recovery rules.
	var starts: Array[Vector2] = [Vector2(784, 352), Vector2(400, 864), Vector2(752, 352)]
	var target_names: Array[String] = ["CounterGunner", "FreightGunner", "SecurityGunner"]
	for index: int in range(3):
		arena.load_level(index)
		freeze_bodies()
		var old: ArenaBody = arena.player
		old.position = starts[index]
		var target: ArenaBody = arena.get_node("Bodies/" + target_names[index])
		await physics_frame
		check(old.position.distance_to(target.position) <= arena.normal_range, "Signature flank fits the normal swap range")
		check(arena.has_clear_swap_path(old.position, target.position), "Ordinary partition permits the signature swap")
		check(not arena.has_clear_strike(old, target), "Signature partition blocks sight and attacks")
		var path: PackedVector2Array = arena.find_route(old.position, target.position)
		check(not path.is_empty() and route_length(old.position, path) > 280, "Signature swap also has a walkable detour")
		check(arena.inflict_self_damage() and arena.can_swap(target), "Signature target is eligible during Q")
		check(arena.swap_to(target), "The actual occupant exchange succeeds")
		check(target.player_controlled and not old.player_controlled and target.has_gun, "The new host inherits its gun")
		check(not arena.inflict_self_damage() and not arena.can_swap(old), "The landing cannot bypass recovery")
		check(not arena.find_route(target.position, old.position).is_empty(), "The abandoned body remains reachable")
	# A short walking route through the final return pocket, even with no hosts.
	arena.load_level(2)
	freeze_bodies()
	var gamma: KeyGate = arena.gates[2]
	check(not arena.has_clear_swap_path(Vector2(224, 1408), Vector2(320, 1168)), "Arrival cannot swap through the return pocket shell")
	arena.player.position = Vector2(672, 1056)
	arena.player.key_mask = 4
	check(gamma.try_unlock(arena.player), "Gamma opens from inside the vault")
	var escape: PackedVector2Array = arena.find_route(arena.player.position, arena.level_exit.position)
	check(not escape.is_empty() and route_length(arena.player.position, escape) < 700, "Gamma opens a short, walkable escape")
	# Reinforcements must remain clear and connected even near court edges.
	arena.load_level(3)
	freeze_bodies()
	arena.spawn_timer.stop()
	check(arena.level_bounds.size == Vector2(1536, 1024), "Boss physical and metadata bounds match")
	for corner: Vector2 in [Vector2(96, 96), Vector2(1440, 928), Vector2(768, 512)]:
		arena.boss.position = corner
		var previous: int = arena.bodies.size()
		arena.spawn_enemy()
		check(arena.bodies.size() == previous + 1, "A clear reinforcement landing is found near court edges")
		if arena.bodies.size() == previous:
			continue
		var reinforcement: ArenaBody = arena.bodies.back()
		reinforcement.set_physics_process(false)
		check(arena.level_bounds.grow(-16).has_point(reinforcement.position), "Reinforcement is inside the court")
		for wall: Rect2 in arena.wall_rects:
			check(not wall.grow(16).has_point(reinforcement.position), "Reinforcement clears court cover")
		check(not arena.find_route(corner, reinforcement.position).is_empty(), "Reinforcement is reachable from the boss")
	arena.queue_free()
	await process_frame
	print("Level design checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
