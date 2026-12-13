extends SceneTree
## Render the end of short, stationary, and reversing swaps at uncapped rates.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.load_level(2)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var effect: SwapParasite = arena.swap_parasite
	effect.set_process(false)
	var target: ArenaBody = arena.bodies[1]
	var start := Vector2(2300, 1400)
	arena.player.position = start
	arena.get_node("PlayerCamera").snap_to_player()
	for distance: float in [0.0, 0.1, 5.0, 180.0, 240.0]:
		target.position = start + Vector2(distance, 0)
		effect.start(start, target)
		effect.launch()
		# Simulate 1000 Hz, including moving targets and collapsing entry samples.
		for step: int in range(355):
			if distance == 180.0:
				target.position.y = start.y + sin(step * 0.03) * 25.0
			effect._process(0.001)
			assert(effect.trail.size() <= 48)
			if step % 8 == 0:
				await process_frame
				await RenderingServer.frame_post_draw
		assert(not effect.active)
	arena.queue_free()
	await process_frame
	print("Swap rendering: level 3, stationary/short/moving targets, 1000 Hz and collapsing entry passed")
	quit()
