extends SceneTree
## Brief art integration check. -- --screenshots also captures the real renderer.
var capture_screens: bool = false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	capture_screens = OS.get_cmdline_user_args().has("--screenshots")
	root.size = Vector2i(1152, 768)
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var player: ArenaBody = arena.player
	player.facing = Vector2.RIGHT
	player.set_process(false)
	var art: BodyArt = player.body_art
	art.advance(0.1, 0.1, player)
	assert(art.atlas_cell(player).y == 0)
	player.velocity = Vector2(200, 0)
	art.advance(0.1, 0.1, player)
	assert(art.atlas_cell(player).y == 1)
	player.velocity = Vector2.ZERO
	art.play_attack(false)
	art.advance(0.07, 0.07, player)
	assert(art.atlas_cell(player) == Vector2i(2, 2))
	art.advance(0.3, 0.3, player)
	player.has_gun = true
	art.play_attack(true)
	assert(art.atlas_cell(player).y == 5)
	art.advance(0.3, 0.3, player)
	assert(art.atlas_cell(player).y == 3)
	var sim_before: float = art.clock
	var real_before: float = art.organism_clock
	art.advance(0.025, 0.1, player)
	assert(is_equal_approx(art.clock - sim_before, 0.025))
	assert(is_equal_approx(art.organism_clock - real_before, 0.1))
	player.set_process(true)
	paused = true
	var paused_before: float = art.organism_clock
	await process_frame
	await process_frame
	assert(art.organism_clock == paused_before, "Pause must freeze the organism and sprite animation")
	paused = false
	arena.get_node("HUD/Outcome").transition_tween.custom_step(1.0)
	# Capture a real district with its existing wall/gate geometry.
	player.position = Vector2(690, 1090)
	player.health = 88.0
	player.update_aim_guide()
	arena.get_node("PlayerCamera").snap_to_player()
	await capture("depot-gameplay")
	# Verify focus redraw uses the same sprite / organism transforms after rotation.
	var target: ArenaBody = arena.bodies[2]
	target.position = player.position + Vector2(120, -130)
	target.health = 65.0
	target.facing = Vector2.UP
	assert(arena.inflict_self_damage())
	arena.selected = target
	if arena.speed_tween != null:
		arena.speed_tween.custom_step(1.0)
	var camera: Camera2D = arena.get_node("PlayerCamera")
	camera._process(1.0)
	await capture("depot-swap")
	assert(arena.swap_to(target))
	assert(arena.player == target and target.body_art != art)
	arena.swap_parasite.cancel()
	for i: int in range(12):
		target.body_art.advance(1.0/12.0, 1.0/12.0, target)
		target.queue_redraw()
		await capture("depot-motion-%02d" % i)
	arena.load_level(1)
	assert(arena.scenery.arena == arena)
	arena.load_level(2)
	assert(arena.scenery != null and arena.level_bounds.size.x == 2304)
	arena.queue_free()
	await process_frame
	print("Art: atlas states, independent clocks, pause, focus redraw, swap and level rebuild passed")
	quit()

func capture(label: String) -> void:
	if not capture_screens:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-" + label + ".png")
