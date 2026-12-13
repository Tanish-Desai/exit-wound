extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.start_game()
	var arena: Node2D = main.arena
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.player.health = 73.0
	arena.player.has_gun = true
	arena.load_level(2)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var enemy: ArenaBody = arena.bodies[1]
	enemy.aggro = true
	assert(enemy.alert_elapsed == 0.0)
	enemy._process(0.2)
	assert(is_equal_approx(enemy.alert_elapsed, 0.2))
	enemy.aggro = true
	assert(is_equal_approx(enemy.alert_elapsed, 0.2), "Repeated alert must not restart the cue")
	Engine.time_scale = 0.25
	enemy._process(0.25)
	assert(enemy.alert_elapsed < 0.0, "Cue expires in real time")
	enemy.aggro = false
	enemy.take_damage(1.0, arena.player)
	assert(enemy.aggro and enemy.alert_elapsed == 0.0, "Attack damage triggers the alert cue")
	enemy.set_controlled(true)
	assert(enemy.alert_elapsed < 0.0, "Possession clears the alert cue")
	Engine.time_scale = 1.0
	arena.player.die()
	assert(arena.finished)
	main.restart_game()
	assert(main.arena == arena and arena.level_index == 2, "Game Over retry stays on the current level")
	assert(arena.player.alive and arena.player.health == 73.0 and arena.player.has_gun, "Retry restores entry health and weapon")
	assert(not arena.finished and arena.opened_keys == 0 and arena.swap_recovery_left == 0.0)
	assert(arena.hostile_count() == 20 and not arena.level_exit.active)
	assert(Engine.time_scale == 1.0 and not root.get_node("Music").game_over_mix)
	main.restart_game()
	assert(main.arena.level_index == 0, "Restart during play still starts a new run")
	main.queue_free()
	await process_frame
	print("Retry and alert checks passed")
	quit()
