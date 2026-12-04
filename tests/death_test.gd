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
	arena.player.update_player_movement(Vector2.RIGHT, 1.0)
	assert(is_equal_approx(arena.player.velocity.length(), arena.player.player_speed * 0.75), "Dead-swap speed must be 75% of normal speed")
	var normal_displacement: Vector2 = arena.player.velocity * 0.1
	Engine.time_scale = 0.25
	arena.player.update_player_movement(Vector2.RIGHT, 0.025)
	assert((arena.player.velocity * 0.025).is_equal_approx(normal_displacement), "Heart movement must cover the same real-time distance during slow motion")
	Engine.time_scale = 0.625
	arena.player.update_player_movement(Vector2.RIGHT, 0.0625)
	assert((arena.player.velocity * 0.0625).is_equal_approx(normal_displacement), "Heart speed must stay consistent through the slow-motion ramp")
	Engine.time_scale = 1.0
	arena.player.update_player_movement(Vector2.RIGHT, 0.1)
	assert((arena.player.velocity * 0.1).is_equal_approx(normal_displacement))
	assert(arena.swap_recovery_seconds == 9.0)
	arena.player.velocity = Vector2.ZERO
	var before_move: Vector2 = arena.player.position
	Input.action_press("move_right")
	arena.player._physics_process(1.0 / 60.0)
	Input.action_release("move_right")
	assert(arena.player.position.x > before_move.x, "The zero-HP heart must remain movable")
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
	assert(outcome.GAME_OVER_PHRASES.has(outcome.game_over_phrase))
	var chosen_phrase: String = outcome.game_over_phrase
	outcome._process(0.1)
	assert(outcome.game_over_phrase == chosen_phrase, "The chosen phrase must stay fixed throughout the screen")
	var original_size: Vector2 = outcome.size
	outcome.size = Vector2(640, 768)
	outcome.game_over_phrase = "Second Death"
	assert(outcome.defeat_paragraph().get_line_count() > 1, "Long titles must wrap in a narrower viewport")
	outcome.size = original_size
	outcome.game_over_phrase = chosen_phrase
	outcome.transition_tween.custom_step(1.0)
	root.get_node("Music")._process(3.0)
	assert(is_equal_approx(root.get_node("Music").pitch_scale, 0.45))
	await capture("game-over")
	arena.load_level(0)
	assert(not outcome.game_over and outcome.self_modulate == Color.WHITE)
	assert(outcome.game_over_phrase.is_empty())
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
