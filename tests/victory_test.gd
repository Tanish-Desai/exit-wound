extends SceneTree
## Brief final-clear presentation check; pass -- --screenshots on a display.

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	if not OS.get_cmdline_user_args().has("--screenshots"):
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-" + label + ".png")

func run() -> void:
	root.size = Vector2i(1152, 768)
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	var outcome: Control = arena.get_node("HUD/Outcome")
	for index: int in range(3):
		arena.load_level(index)
		arena.clear_level()
		assert(arena.advancing and not outcome.victory, "Intermediate levels retain CLEARED")
	arena.load_level(3)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	assert(not outcome.victory)
	arena.boss.take_damage(arena.boss.max_health, arena.player)
	assert(not outcome.victory, "Boss death still requires reaching the exit")
	arena.player.position = arena.level_exit.position
	arena.update_objectives()
	assert(outcome.victory and arena.level_cleared and not arena.advancing)
	assert(arena.player.alive and arena.player.health > 0, "Victory heart is presentation, not a dead host")
	outcome.transition_tween.custom_step(1.0)
	outcome.set_process(false)
	outcome.victory_clock = 0.16
	var peak: float = outcome.victory_heartbeat()
	outcome.queue_redraw()
	await capture("victory-heart")
	outcome.victory_clock = 0.8
	assert(peak > outcome.victory_heartbeat() + 0.5, "Heart contracts between double beats")
	Engine.time_scale = 0.25
	var before: float = outcome.victory_clock
	outcome._process(0.025)
	assert(is_equal_approx(outcome.victory_clock - before, 0.1), "Heartbeat uses real time in slow motion")
	Engine.time_scale = 1.0
	outcome.set_process(true)
	paused = true
	before = outcome.victory_clock
	await process_frame
	await process_frame
	assert(outcome.victory_clock == before, "Pause freezes the victory heartbeat")
	paused = false
	root.size = Vector2i(640, 768)
	await capture("victory-heart-narrow")
	arena.load_level(0)
	assert(not outcome.victory and outcome.victory_clock == 0.0, "A new level resets victory presentation")
	arena.queue_free()
	await process_frame
	print("Victory: final exit, intermediate clears, living host, heartbeat, real time, pause and reset passed")
	quit()
