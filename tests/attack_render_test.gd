extends SceneTree
## Run with a real display to exercise attack/hit/death GPU drawing.
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	root.size = Vector2i(1152,768)
	var arena = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	arena.hp_drain_per_second = 0
	arena.get_node("HUD/Outcome").transition_tween.custom_step(1.0)
	for level in range(3):
		arena.load_level(level)
		arena.get_node("HUD/Outcome").transition_tween.custom_step(1.0)
		var player = arena.player
		player.has_gun = false
		var enemy = arena.bodies[1]
		enemy.position = player.position + Vector2(48,0)
		player.facing = Vector2.RIGHT
		for attack in range(4):
			player.cooldown = 0
			player.facing = Vector2.RIGHT
			player.attack()
			for frame in range(24):
				await physics_frame
		if enemy.alive:
			push_error("Punches did not kill the test enemy")
			quit(1)
			return
		print("Punch hit/death rendered: level ", level + 1)
		enemy = arena.bodies[2]
		enemy.position = player.position + Vector2(100,0)
		player.has_gun = true
		for attack in range(4):
			player.cooldown = 0
			player.facing = Vector2.RIGHT
			player.attack()
			for frame in range(24):
				await physics_frame
		if enemy.alive:
			push_error("Gunfire did not kill the test enemy")
			quit(1)
			return
		print("Gun hit/death rendered: level ", level + 1)
		arena.inflict_self_damage()
		for frame in range(20):
			await physics_frame
	arena.queue_free()
	await process_frame
	quit()
