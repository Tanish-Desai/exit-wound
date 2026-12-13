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
	for level: int in range(3):
		arena.load_level(level)
		var entry_health: float = arena.player.health
		var entry_gun: bool = arena.player.has_gun
		for retry: int in range(2):
			for body: ArenaBody in arena.bodies:
				body.set_physics_process(false)
			arena.player.die()
			# Let death's deferred collision disable run before pressing restart.
			await process_frame
			main.restart_game()
			for body: ArenaBody in arena.bodies:
				body.set_physics_process(false)
			var player: ArenaBody = arena.player
			var shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if shape == null or shape.disabled or shape.shape == null:
				push_error("Game Over retry lost the player's active collision shape")
				quit(1)
				return
			assert(player.alive and player.health == entry_health and player.has_gun == entry_gun)
			assert(player.collision_layer == 2 and player.collision_mask == 3)
			var wall: Rect2 = arena.normal_wall_rects[0]
			player.position = wall.position + Vector2(90, wall.size.y + 40)
			await physics_frame
			await process_frame
			var hit: KinematicCollision2D = player.move_and_collide(Vector2(0, -100))
			if hit == null or player.position.y < wall.end.y:
				push_error("Retried player passed through a wall in level %d" % (level + 1))
				quit(1)
				return
		print("Level %d: repeated Game Over retries retain collision and stop at walls" % (level + 1))
	main.queue_free()
	await process_frame
	quit()
