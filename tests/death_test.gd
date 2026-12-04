extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	root.size = Vector2i(1152,768)
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var outcome: Control = arena.get_node("HUD/Outcome")
	outcome.transition_tween.custom_step(1.0)
	arena.player.health = 4
	assert(arena.inflict_self_damage())
	assert(arena.player.health == 0 and arena.player.alive)
	arena._process(0.1)
	arena.player.queue_redraw()
	await capture("heart")
	arena.player.die()
	assert(arena.finished and arena.death_elapsed == 0)
	arena._process(0.5)
	assert(not outcome.game_over)
	await capture("transform")
	arena._process(1.0)
	assert(outcome.game_over)
	outcome.transition_tween.custom_step(1.0)
	root.get_node("Music")._process(3.0)
	assert(is_equal_approx(root.get_node("Music").pitch_scale, 0.45))
	await capture("game-over")
	arena.load_level(0)
	assert(not outcome.game_over and outcome.self_modulate == Color.WHITE)
	arena.queue_free()
	await process_frame
	print("Death: lethal window, heart/skull timing, red outcome, slowed music, and presentation reset passed")
	quit()
func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--screenshots"):
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-" + label + ".png")
