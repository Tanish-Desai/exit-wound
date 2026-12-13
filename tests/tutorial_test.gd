extends SceneTree

var checks: int = 0
var failures: int = 0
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

func capture(label: String) -> void:
	if not screenshots:
		return
	if is_instance_valid(arena):
		var outcome: Control = arena.get_node("HUD/Outcome")
		if outcome.transition_tween != null and outcome.transition_tween.is_valid():
			outcome.transition_tween.custom_step(arena.level_reveal_seconds + 0.01)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-tutorial-" + label + ".png")

func stop_bodies() -> void:
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)

func prepare(index: int) -> void:
	arena.enter_lesson(index, true)
	await physics_frame
	await process_frame
	arena.advance_instruction()
	stop_bodies()

func verify_pass(message: String) -> void:
	arena.evaluate_lesson()
	check(arena.lesson_complete and not arena.practice_active, message)

func hit_player() -> void:
	var attacker: ArenaBody = arena.bodies[1]
	attacker.facing = attacker.position.direction_to(arena.player.position)
	attacker.punch()

func fire_at_target() -> void:
	arena.player.facing = arena.player.position.direction_to(arena.target.position)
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
	check(game.menu.tutorial_button.visible and game.menu.tutorial_button.has_focus(), "New players must see and focus Learn to Play on the title menu")
	await capture("menu")
	game.menu.tutorial_button.pressed.emit()
	await game.menu.transition_tween.finished
	arena = game.arena
	arena.set_process(false)
	arena.set_physics_process(false)
	check(arena.has_signal("tutorial_finished") and arena.LESSONS.size() == 16, "Tutorial menu action must load the complete guided arena")
	var hud: Control = arena.tutorial_hud
	check(hud.skip.visible and hud.skip.get_global_rect().end.x <= root.size.x, "Skip must be visible in the viewport corner")
	var starting_hp: float = arena.player.health
	arena._physics_process(10)
	arena._process(10)
	check(arena.player.health == starting_hp and not arena.lesson_complete, "Reading instructions must not drain HP or advance a drill")
	check(not arena.inflict_self_damage(), "Q must be blocked during instruction intermissions")
	await capture("intro")
	await prepare(arena.Lesson.MOVE)
	arena._physics_process(1)
	check(arena.player.health == 98, "Active drills must use the real 2 HP/second health drain")
	arena.player.position = arena.beacon
	verify_pass("Movement must complete only after reaching the beacon")
	await prepare(arena.Lesson.PUNCH)
	arena.player.facing = Vector2.RIGHT
	for punch: int in range(3):
		arena.player.cooldown = 0
		arena.player.punch()
	verify_pass("The fist lesson must be solvable with real punches")
	await prepare(arena.Lesson.HIT_SWAP)
	check(not arena.can_swap(arena.target), "Swap practice must still require a window")
	hit_player()
	check(arena.took_hit and not arena.emergency and arena.swap_left > 0, "A real guard punch must open a normal practice window")
	var old_body: ArenaBody = arena.player
	check(arena.swap_to(arena.target), "Wounded gunner must be possessable after the hit")
	verify_pass("A hit followed by the requested possession must complete the drill")
	check(old_body.health == 80 and not old_body.player_controlled and arena.player.health == 75 and arena.player.has_gun, "Practice must preserve actual body health, occupant exchange and weapon inheritance")
	arena.advance_instruction()
	check(arena.lesson == arena.Lesson.RECOVERY and arena.player.has_gun and arena.swap_recovery_left == 9, "The recovery lesson must keep the actual preceding possession")
	arena.advance_instruction()
	stop_bodies()
	check(not arena.inflict_self_damage(), "Recovery must block Q in the tutorial too")
	arena._process(9.01)
	check(arena.lesson_complete, "Recovery must become ready after nine simulation seconds")
	await prepare(arena.Lesson.GUN)
	await physics_frame
	for shot: int in range(4):
		await fire_at_target()
	verify_pass("Real moving bullets must solve the inherited gun drill")
	await prepare(arena.Lesson.WALL_SWAP)
	check(not arena.has_clear_strike(arena.player, arena.target), "Wall-swap target must be behind physical ordinary cover")
	check(arena.inflict_self_damage() and arena.player.health == 96, "Q must cost exactly four HP")
	check(arena.emergency_range == 240 and arena.can_swap(arena.target), "Extended range must reach the host 220 px through cover")
	check(not arena.inflict_self_damage(), "Q cannot reset an active tutorial window")
	arena.cycle_target(1)
	if arena.selected != arena.target:
		arena.cycle_target(1)
	check(arena.used_wheel and arena.selected == arena.target, "Wheel cycling must reach and lock the through-wall host")
	arena.get_node("PlayerCamera")._process(5)
	arena._process(0)
	await capture("swap")
	check(arena.swap_to(arena.selected), "The wheel-selected host must accept possession")
	verify_pass("Through-wall Q + wheel + possession must complete")
	check(arena.player.health == 50 and arena.player.has_gun, "Healthy non-carriers must enter at 50 percent HP with their weapon")
	await prepare(arena.Lesson.BLOCKERS)
	arena.inflict_self_damage()
	check(arena.eligible_targets().is_empty() and not arena.can_swap(arena.target), "Closed gates and sealed walls must exclude practice hosts")
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = true
	arena._unhandled_input(event)
	arena.player.position = arena.beacon
	verify_pass("Testing the blocked swap and reaching the safe beacon must complete")
	await prepare(arena.Lesson.CARRIER)
	arena.inflict_self_damage()
	check(not arena.can_swap(arena.target), "Full-health key carriers must stay ineligible")
	arena.player.facing = Vector2.RIGHT
	arena.player.punch()
	check(arena.target.health == 66 and arena.can_swap(arena.target), "One punch must unlock the wounded carrier for possession")
	arena.swap_to(arena.target)
	verify_pass("Wounding and possessing the red carrier must complete")
	arena.advance_instruction()
	arena.advance_instruction()
	stop_bodies()
	arena.player.position = arena.gates[0].position - Vector2(30, 0)
	arena.update_objectives()
	verify_pass("The actual possessed carrier's red key must open its gate")
	check(arena.player.key_mask == 0 and arena.opened_keys == 1, "Unlocking must consume the key and keep the gate open")
	await capture("gate")
	arena.advance_instruction()
	arena.advance_instruction()
	stop_bodies()
	arena.player.position = arena.target.position - Vector2(50, 0)
	await physics_frame
	arena.player.facing = Vector2.RIGHT
	for punch: int in range(3):
		arena.player.cooldown = 0
		arena.player.punch()
	verify_pass("Killing the blue carrier must transfer its key")
	check(not arena.player.has_gun, "Killing a gunner must not transfer its gun")
	arena.advance_instruction()
	arena.advance_instruction()
	stop_bodies()
	arena.player.position = arena.gates[1].position - Vector2(30, 0)
	arena.update_objectives()
	verify_pass("The transferred blue key must open the matching gate")
	arena.advance_instruction()
	arena.advance_instruction()
	stop_bodies()
	arena.player.position = arena.target.position - Vector2(50, 0)
	await physics_frame
	arena.player.facing = Vector2.RIGHT
	for punch: int in range(3):
		arena.player.cooldown = 0
		arena.player.punch()
	arena.player.position = arena.gates[2].position - Vector2(30, 0)
	arena.update_objectives()
	verify_pass("The independent yellow key choice must open the last gate")
	check(arena.level_exit.active and not arena.finished, "Opening all gates must activate the exit without clearing the tutorial")
	await prepare(arena.Lesson.LAST_CHANCE)
	check(arena.swap_recovery_left > 0 and not arena.can_activate_swap(), "Last-chance drill must begin during recovery")
	hit_player()
	check(arena.player.health == 0 and arena.can_swap(arena.target), "Lethal damage must override recovery and permit a last-chance swap")
	await capture("heart")
	arena.swap_to(arena.target)
	verify_pass("Escaping the dying body must complete the heart drill")
	await prepare(arena.Lesson.BOSS_DODGE)
	var boss: ArenaBody = arena.target
	boss.update_boss_dash(0.01)
	check(boss.boss_dash_state == ArenaBody.BossDashState.TELEGRAPH, "Boss practice must use the real dash telegraph")
	arena.player.position = Vector2(300, 700)
	boss.update_boss_dash(boss.dash_telegraph_time)
	arena.evaluate_lesson()
	for tick: int in range(20):
		boss._physics_process(0.02)
		arena.evaluate_lesson()
	boss.take_damage(25, arena.player)
	verify_pass("Dodging a full real dash and wounding the boss must complete")
	await prepare(arena.Lesson.BOSS_ESCAPE)
	arena.inflict_self_damage()
	arena.swap_to(arena.target)
	check(arena.possessed_boss and arena.player.health == 130, "Boss possession must apply its real ten-percent HP cost")
	arena._physics_process(3.01)
	stop_bodies()
	check(arena.was_ejected and arena.player.health == 0 and not arena.can_swap(arena.boss), "Timed ejection must create a heart and block immediate boss re-entry")
	check(arena.swap_to(arena.bodies[0]), "An ordinary living host must remain reachable after ejection")
	verify_pass("Escaping from a possessed boss into another host must complete")
	await capture("boss-escape")
	await prepare(arena.Lesson.EXIT)
	arena.player.position = arena.level_exit.position
	arena.update_objectives()
	check(arena.lesson_complete and hud.action.text == "START RUN  >", "Reaching tutorial EXIT must offer a fresh run, not game victory")
	await capture("complete")
	# Retry each independent checkpoint, including the key course and defeat.
	for index: int in range(arena.LESSONS.size()):
		arena.enter_lesson(index, true)
		check(arena.player.alive and not arena.practice_active and not arena.lesson_complete, "Retry must restore a safe instruction checkpoint for lesson %d" % index)
		for body: ArenaBody in arena.bodies:
			for wall: Rect2 in arena.wall_rects:
				check(not wall.grow(15 * body.scale.x).has_point(body.position), "Tutorial checkpoint bodies must not overlap walls")
	await prepare(arena.Lesson.LAST_CHANCE)
	hit_player()
	arena.player._physics_process(2)
	arena._process(0)
	check(arena.lesson_failed and not hud.action.disabled and hud.skip.visible, "Fatal expiry must leave Retry and Skip usable")
	game.restart_game()
	check(not arena.finished and arena.lesson == arena.Lesson.LAST_CHANCE and not arena.practice_active, "R must retry the current tutorial lesson after death")
	var original_content_scale: Vector2i = root.content_scale_size
	root.content_scale_size = Vector2i(640, 768)
	root.size = Vector2i(640, 768)
	await process_frame
	await process_frame
	check(hud.panel.get_global_rect().end.x <= 640 and hud.panel.position.y >= 0, "Tutorial instructions must fit a narrow viewport")
	check(not hud.panel.get_global_rect().intersects(hud.skip.get_global_rect()), "Skip must not overlap the narrow instruction panel")
	await capture("narrow")
	root.size = Vector2i(1152, 768)
	root.content_scale_size = original_content_scale
	await prepare(arena.Lesson.WALL_SWAP)
	arena.inflict_self_damage()
	game.pause_game()
	await game.menu.transition_tween.finished
	var before: float = arena.swap_left
	await create_timer(0.05, true, false, true).timeout
	check(paused and arena.swap_left == before and not game.menu.tutorial_button.visible, "Pause must freeze tutorial windows and hide the title-only tutorial action")
	game.resume_game()
	await game.menu.transition_tween.finished
	hud.skip.pressed.emit()
	await process_frame
	await process_frame
	check(not game.arena.has_signal("tutorial_finished") and game.arena.level_index == 0, "Corner Skip must start the actual first level")
	check(Engine.time_scale == 1 and not paused and game.arena.player.health > 99 and not game.arena.player.has_gun and game.arena.player.key_mask == 0, "Skipping must restore normal speed and start with fresh fists, HP and keys")
	game.start_game(game.TUTORIAL)
	arena = game.arena
	arena.enter_lesson(arena.Lesson.EXIT, true)
	arena.advance_instruction()
	arena.player.position = arena.level_exit.position
	arena.update_objectives()
	arena.tutorial_hud.action.pressed.emit()
	await process_frame
	check(not game.arena.has_signal("tutorial_finished"), "Completing the tutorial must also launch the real run")
	game.queue_free()
	await process_frame
	check(Engine.time_scale == 1 and not paused, "Leaving the tutorial must not leak slow motion or pause")
	print("Tutorial: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
