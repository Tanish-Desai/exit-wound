extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	arena.level_scenes = arena.level_scenes.duplicate()
	arena.level_scenes[0] = load("res://tests/fixtures/combat_layout.tscn")
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var effect: SwapParasite = arena.swap_parasite
	var camera: Camera2D = arena.get_node("PlayerCamera")
	effect.set_process(false)
	camera.set_process(false)
	var old: ArenaBody = arena.player
	var target: ArenaBody = arena.bodies[1]
	target.position = old.position + Vector2(160, 0)
	target.health = 60.0
	target.key_mask = 0
	assert(arena.inflict_self_damage())
	if arena.speed_tween != null:
		arena.speed_tween.kill()
	Engine.time_scale = 0.25
	camera._process(0.1)
	var wide_zoom: Vector2 = camera.zoom
	var before: Vector2 = camera.global_position
	assert(arena.swap_to(target))
	if arena.speed_tween != null:
		arena.speed_tween.kill()
	assert(arena.player == target and not old.player_controlled, "Possession must commit immediately")
	assert(target.health == 60.0 and arena.swap_recovery_left == arena.swap_recovery_seconds, "Presentation must preserve swap costs and recovery")
	assert(effect.active and effect.focus_position == old.global_position)
	assert(not target.has_player_visuals(), "Destination must keep enemy visuals during the zoom lead-in")
	assert(camera.global_position == before, "Starting parasite follow must not snap the camera")
	assert(camera.desired_zoom() > wide_zoom.x, "Swap must request a closer camera view")
	effect._process(0.035)
	assert(effect.elapsed == 0.0 and effect.focus_position == old.global_position, "Parasite must wait for the camera before leaving")
	camera._process(0.025)
	assert(effect.waiting_for_camera and camera.zoom.x > wide_zoom.x, "Camera must zoom in before launching")
	camera.set_process(true)
	paused = true
	var paused_zoom: Vector2 = camera.zoom
	await process_frame
	await process_frame
	assert(camera.zoom == paused_zoom and effect.elapsed == 0.0, "Pause must freeze the zoom lead-in")
	paused = false
	camera.set_process(false)
	camera._process(0.03)
	assert(not effect.waiting_for_camera and effect.elapsed == 0.0, "Finishing zoom must launch without skipping extraction")
	assert(is_equal_approx(camera.zoom.x, camera.held_swap_zoom), "Zoom must reach the close framing before launch")
	effect._process(0.035)
	assert(is_equal_approx(effect.elapsed, 0.14), "Travel timing must use real seconds during slow motion")
	camera._process(0.025)
	assert(is_equal_approx(camera.zoom.x, camera.held_swap_zoom), "Close framing must hold throughout flight")
	assert(camera.global_position.x > before.x and camera.global_position.x < target.global_position.x, "Camera must follow the travelling parasite")
	var recovery: float = arena.swap_recovery_left
	target.position += Vector2(0, 24)
	effect._process(0.04625)
	assert(effect.focus_position.distance_to(target.global_position) < 10.0, "Entry must follow a moving destination")
	assert(not target.has_player_visuals(), "Cyan possession visuals must wait until entry finishes")
	assert(arena.swap_recovery_left == recovery, "Effect must not advance simulation timers")
	# Exercise actual scene-tree pause rather than manually invoking processing.
	effect.set_process(true)
	paused = true
	var elapsed_before_pause: float = effect.elapsed
	await process_frame
	await process_frame
	assert(effect.elapsed == elapsed_before_pause, "Pause must freeze the parasite")
	paused = false
	effect.set_process(false)
	effect._process(0.01)
	assert(not effect.active and camera.parasite == null, "Completion must release camera follow")
	assert(target.has_player_visuals(), "Completing entry must reveal the cyan player visuals")
	assert(camera.desired_zoom() == camera.zoom_amount, "Completion must restore normal zoom intent")
	Engine.time_scale = 1.0
	effect.start(old.global_position, target)
	camera.follow_parasite(effect)
	target.alive = false
	effect._process(0.01)
	assert(not effect.active and camera.parasite == null, "Destination death must cancel transit")
	target.alive = true
	effect.start(old.global_position, target)
	camera.follow_parasite(effect)
	arena.load_level(0)
	assert(not effect.active and camera.parasite == null, "Level load must clear transit and camera focus")
	assert(camera.global_position == arena.player.global_position, "Level load must still snap to the survivor")
	arena.queue_free()
	await process_frame
	assert(Engine.time_scale == 1.0)
	print("Swap effect: atomic possession, real-time travel, moving target, camera, pause, death and level cleanup passed")
	quit()
