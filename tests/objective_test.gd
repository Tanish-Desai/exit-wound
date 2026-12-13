extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	for index: int in range(3):
		arena.load_level(index)
		for body: ArenaBody in arena.bodies:
			body.set_physics_process(false)
			for wall: Rect2 in arena.wall_rects:
				assert(not wall.grow(15).has_point(body.position), "Spawn overlaps wall")
		var start: Vector2 = arena.player.position
		for key_id: int in range(3):
			var holder: ArenaBody
			for body: ArenaBody in arena.bodies:
				if body.key_mask == 1 << key_id:
					holder = body
			assert(holder != null)
			assert(not arena.find_route(start, holder.position).is_empty(), "Key unreachable before its gate")
			arena.player.position = holder.position + Vector2(0, 50)
			arena.swap_left = 1.0
			assert(not arena.can_swap(holder), "Healthy carrier must resist possession")
			holder.health = 75
			assert(arena.can_swap(holder), "Wounded carrier must be possessable")
			arena.swap_left = 0
			holder.health = 100
			var gate: KeyGate = arena.gates[key_id]
			var approach: Vector2
			var found := false
			var choices: Array = [Vector2(-32,0), Vector2(32,0)] if gate.gate_size.y > gate.gate_size.x else [Vector2(0,-32), Vector2(0,32)]
			for offset: Vector2 in choices:
				if not arena.find_route(holder.position, gate.position + offset).is_empty():
					approach = offset
					found = true
					break
			assert(found, "Gate unreachable from carrier")
			arena.player.position = gate.position + approach
			arena.player.key_mask = 1 << key_id
			assert(gate.try_unlock(arena.player))
			start = gate.position - approach
		assert(not arena.find_route(start, arena.level_exit.position).is_empty(), "Exit unreachable")
		arena.swap_recovery_left = 6
		assert(not arena.inflict_self_damage(), "Recovery must block Q chains")
		arena.swap_recovery_left = 0
		print("Level %d loaded: %s, %d enemies; key/gate routes valid" % [index+1, arena.level_bounds.size, arena.hostile_count()])
	# Key ownership and fatal escapes still work with the new balance rules.
	arena.load_level(0)
	var minimap: Control = arena.get_node("HUD/Minimap")
	assert(minimap.explored.is_empty(), "Level change must reset exploration")
	var spawn: Vector2 = arena.player.position
	arena.player.position = Vector2(544, 352)
	minimap.reveal_near_player()
	assert(not minimap.explored.is_empty())
	assert(not minimap.explored.has(minimap.cell_at(Vector2(688, 352))), "Closed Alpha must conceal the office")
	var explored_cell: Vector2i = minimap.cell_at(arena.player.position)
	arena.player.position = Vector2(784, 352)
	minimap.reveal_near_player()
	assert(minimap.explored.has(explored_cell), "Exploration must survive a change of position or body")
	arena.player.position = spawn
	arena.set_physics_process(false)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var old: ArenaBody = arena.player
	var carrier: ArenaBody
	for body: ArenaBody in arena.bodies:
		if body.key_mask == 1:
			carrier = body
	carrier.position = old.position + Vector2(60, 0)
	carrier.health = 75
	arena.inflict_self_damage()
	assert(arena.swap_to(carrier))
	assert(carrier.key_mask == 1 and old.key_mask == 0)
	assert(not arena.inflict_self_damage())
	carrier.take_damage(1.0, old)
	assert(arena.swap_left == 0.0, "Hits during recovery must not open a swap window")
	assert(not arena.targeting_slowed)
	var camera: Camera2D = arena.get_node("PlayerCamera")
	assert(is_equal_approx(camera.desired_zoom(), camera.held_swap_zoom), "Recovery hits must preserve the parasite close-up")
	assert(not arena.can_swap(old))
	carrier.take_damage(100.0, old)
	assert(carrier.health == 0.0 and carrier.fatal_left > 0.0)
	assert(arena.swap_recovery_left > 0.0 and arena.is_swap_window_open(), "Zero HP must override recovery")
	assert(is_equal_approx(camera.desired_zoom(), camera.held_swap_zoom), "Fatal windows must not interrupt the short parasite close-up")
	arena.swap_left = 0.0
	assert(arena.is_swap_window_open(), "The living zero-HP body must retain its fatal escape regardless of the normal window")
	assert(arena.can_swap(old))
	assert(arena.swap_to(old))
	assert(old.key_mask == 1, "Fatal carrier escape must preserve its key")
	arena.queue_free()
	await process_frame
	quit()
