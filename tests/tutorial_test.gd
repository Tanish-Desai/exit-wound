extends SceneTree

var failures: int = 0
var checks: int = 0
var game: Node
var arena: Node2D
var screenshots: bool = false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func quiet() -> void:
	arena.set_process(false)
	arena.set_physics_process(false)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)

func capture(label: String) -> void:
	if not screenshots:
		return
	arena.get_node("HUD/Outcome").transition_tween.custom_step(1)
	arena.get_node("PlayerCamera").snap_to_player()
	arena.get_node("BarrierFog/Clouds")._process(0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-tutorial-" + label + ".png")

func shoot(target: ArenaBody) -> void:
	arena.player.facing = arena.player.position.direction_to(target.position)
	arena.player.cooldown = 0
	arena.player.shoot()
	for bullet: Node2D in get_nodes_in_group("bullets"):
		bullet.set_physics_process(false)
		for tick: int in range(100):
			if bullet.is_queued_for_deletion():
				break
			bullet._physics_process(0.01)
	await process_frame

func run() -> void:
	screenshots = OS.get_cmdline_user_args().has("--screenshots")
	root.size = Vector2i(1152, 768)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await game.menu.transition_tween.finished
	game.menu.tutorial_button.pressed.emit()
	await game.menu.transition_tween.finished
	arena = game.arena
	check(arena.player.is_physics_processing() and not paused, "Training must be immediately playable without any start/continue button")
	quiet()
	var hud: Control = arena.tutorial_hud
	check(hud.find_children("*", "Button", true, false).size() == 1 and hud.skip.visible, "Skip must be the tutorial's only button")
	check(hud.tip.body.text.length() < 140, "The initial tip must be concise")
	var walls_id: int = arena.get_node("Walls").get_instance_id()
	var first_player: ArenaBody = arena.player
	var start: Vector2 = first_player.position
	Input.action_press("move_right")
	first_player._physics_process(0.1)
	Input.action_release("move_right")
	check(first_player.position.x > start.x, "Real movement must work immediately on entering training")
	var hp: float = first_player.health
	arena._physics_process(1)
	check(first_player.health == hp - 2, "Normal health drain must remain active while tips are visible")
	check(not is_instance_valid(arena.boss) and not arena.boss_active and arena.spawn_timer.is_stopped(), "The tutorial must have no boss or reinforcements")
	await capture("continuous-start")

	var gunner: ArenaBody = arena.get_node("Bodies/FirstGunner")
	first_player.position = Vector2(500, 448)
	await physics_frame
	check(arena.find_route(first_player.position, gunner.position).is_empty(), "The first counter must require an actual swap, not a skippable walking detour")
	check(not arena.has_clear_strike(first_player, gunner) and arena.has_clear_swap_path(first_player.position, gunner.position), "The counter must block attacks but allow swaps")
	check(arena.inflict_self_damage() and first_player.health == hp - 6, "Q must open a real window at the normal four-HP cost")
	check(not arena.inflict_self_damage(), "An active window must block repeated Q")
	arena.cycle_target(1)
	for attempt: int in range(4):
		if arena.selected == gunner:
			break
		arena.cycle_target(1)
	check(arena.selected == gunner and arena.wheel_selection, "Wheel selection must find and lock a host across the counter")
	check(arena.swap_to(gunner), "Player must be able to cross the counter by possession")
	check(arena.player == gunner and gunner.health == 75 and gunner.has_gun and not first_player.player_controlled, "Swapping must exchange occupants and retain the wounded body's weapon/health")
	arena.swap_parasite.cancel()
	arena.update_tip()
	check(not arena.inflict_self_damage() and arena.swap_recovery_left == 9, "Recovery remains the real nine-second restriction")
	check(arena.get_node("Walls").get_instance_id() == walls_id, "Learning a mechanic must never reload the level")
	await capture("continuous-counter")
	arena._process(9.01)
	check(arena.can_activate_swap(), "Recovery must expire on simulation time during continuous play")

	var red: ArenaBody = arena.get_node("Bodies/RedCarrier")
	gunner.position = red.position - Vector2(120, 0)
	await physics_frame
	arena.inflict_self_damage()
	check(not arena.can_swap(red), "Full-health carriers remain ineligible")
	await shoot(red)
	check(red.health == 75 and arena.can_swap(red), "A real bullet must wound the carrier enough for possession")
	check(arena.swap_to(red) and red.key_mask == 1, "Possession must grant use of the carrier's body key")
	arena.swap_parasite.cancel()
	red.position = arena.gates[0].position - Vector2(30, 0)
	arena.update_objectives()
	check(arena.opened_keys == 1 and red.key_mask == 0, "Matching gates must consume their keys and stay open")
	var minimap: Control = arena.get_node("HUD/Minimap")
	check(minimap.size == Vector2(196, 144), "The tutorial must use the smaller minimap")
	minimap.reveal_near_player()
	var explored: int = minimap.explored.size()
	arena.update_tip()
	check(arena.player == red and arena.opened_keys == 1 and minimap.explored.size() == explored, "Tip changes must preserve the body, gate state and exploration")
	await capture("continuous-red")

	# Death is safe and local, with no scripted reset of level or other bodies.
	red.key_mask = 2
	var corpse_position: Vector2 = red.position
	var blue: ArenaBody = arena.get_node("Bodies/BlueCarrier")
	var blue_hp: float = blue.health
	red.take_damage(1000, null)
	check(red.health == 0 and red.fatal_left > 0, "Lethal damage must first grant the actual heart countdown")
	arena._process(0)
	await capture("continuous-heart")
	red._physics_process(2)
	await physics_frame
	check(red.alive and red.health == red.max_health and red.fatal_left < 0 and arena.revives == 1, "Fatal expiry must automatically revive the same body")
	check(arena.player == red and red.position == corpse_position and red.key_mask == 2, "Auto-revive must preserve identity, location, weapon and carried keys")
	check(not red.get_node("CollisionShape2D").disabled and not arena.finished, "Revived bodies must regain collision without Game Over")
	check(arena.opened_keys == 1 and minimap.explored.size() >= explored and blue.health == blue_hp and arena.get_node("Walls").get_instance_id() == walls_id, "Revives must leave gates, exploration, other bodies and the map untouched")
	check(not arena.get_node("HUD/Outcome").game_over and root.get_node("Music").playing, "Reviving must not enter defeat presentation or slow down music")

	# The alternate key method, followed by yellow, uses that same persistent map.
	red.key_mask = 0
	red.position = blue.position - Vector2(50, 0)
	await physics_frame
	red.facing = Vector2.RIGHT
	for punch: int in range(3):
		red.cooldown = 0
		red.punch()
	check(not blue.alive and red.key_mask == 2 and not red.has_gun, "Killing a carrier must transfer keys but not its gun")
	red.position = arena.gates[1].position - Vector2(30, 0)
	arena.update_objectives()
	var yellow: ArenaBody = arena.get_node("Bodies/YellowCarrier")
	yellow.take_damage(1000, red)
	red.position = arena.gates[2].position - Vector2(30, 0)
	arena.update_objectives()
	check(arena.opened_keys == 7 and arena.level_exit.active and not arena.leaving, "Opening all three gates must unlock the tutorial exit without a boss")
	check(not arena.find_route(red.position, arena.level_exit.position).is_empty(), "The opened key route must lead to the exit")

	red.position = arena.HEART_PAD
	red.velocity = Vector2.ZERO
	arena._physics_process(0.81)
	check(arena.heart_pad_used and red.health == 0 and arena.is_swap_window_open(), "Standing on the heart pad must start a real last-chance escape, including during recovery")
	var heart_host: ArenaBody = arena.get_node("Bodies/HeartHost")
	check(arena.swap_to(heart_host), "A living host must be within reach of the heart practice pad")
	check(not red.alive and arena.player == heart_host, "A successful heart escape must leave the old body dead")
	arena.swap_parasite.cancel()
	heart_host.position = arena.HEART_PAD
	arena._physics_process(1)
	check(heart_host.health > 0, "The heart pad must not repeatedly kill passing or revived players")
	arena.player.position = Vector2(2530, 448)
	arena.update_tip()
	await capture("continuous-exit")

	var old_scale: Vector2i = root.content_scale_size
	root.content_scale_size = Vector2i(640, 768)
	root.size = Vector2i(640, 768)
	await process_frame
	await process_frame
	check(hud.tip.panel.get_global_rect().end.x <= 640 and hud.notice.panel.position.y > 240, "Compact tips must fit narrow screens and leave the player visible")
	check(not hud.tip.panel.get_global_rect().intersects(hud.skip.get_global_rect()), "Corner Skip must stay clear of tip boxes")
	await capture("continuous-narrow")
	root.content_scale_size = old_scale
	root.size = Vector2i(1152, 768)
	game.pause_game()
	await game.menu.transition_tween.finished
	var notice_time: float = arena.notice_left
	await create_timer(0.05, true, false, true).timeout
	check(paused and arena.notice_left == notice_time, "Pause must freeze both gameplay and tip presentation")
	game.resume_game()
	await game.menu.transition_tween.finished
	arena.player.position = arena.level_exit.position
	arena.update_objectives()
	await process_frame
	check(not game.arena.has_signal("tutorial_finished") and game.arena.player.health > 99 and not game.arena.player.has_gun, "Walking into the tutorial exit must start a fresh real run automatically")

	game.start_game(game.TUTORIAL)
	arena = game.arena
	quiet()
	arena.player.position = Vector2(500, 448)
	arena.inflict_self_damage()
	arena.tutorial_hud.skip.pressed.emit()
	await process_frame
	check(not game.arena.has_signal("tutorial_finished") and Engine.time_scale == 1 and not paused, "Skip must work during slow motion and restore a fresh run")
	game.start_game(game.TUTORIAL)
	arena = game.arena
	game.restart_game()
	check(arena.player.position == Vector2(128, 448) and arena.opened_keys == 0 and arena.player.health == 100, "Explicit restart must restart the whole tutorial rather than a drill")
	# Brief live-engine encounter: real input, enemy steering, windup, hit and revive.
	Input.action_press("move_right")
	for frame: int in range(48):
		await physics_frame
	Input.action_release("move_right")
	await create_timer(0.9, true, false, true).timeout
	check(arena.player.position.x > 250 and arena.seen.has("hit"), "Live movement must meet a real guard whose punch opens the taught window")
	var live_host: ArenaBody = arena.player
	live_host.take_damage(1000, null)
	live_host.fatal_left = 0.02
	await create_timer(0.3, true, false, true).timeout
	check(arena.player == live_host and live_host.alive and live_host.health > 90 and arena.revives == 1, "Automatic revival must work during actual engine physics and slow motion")
	game.queue_free()
	await process_frame
	check(Engine.time_scale == 1 and not paused, "Exiting training must not leak simulation speed or pause")
	print("Continuous tutorial: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
