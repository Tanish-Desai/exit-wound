extends SceneTree

var failures: int = 0
var checks: int = 0
var arena: Node2D

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func fresh_arena(combat_layout: bool = true) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
		await process_frame
	arena = load("res://scenes/arena.tscn").instantiate()
	# Keep combat/steering regressions independent of the new locked-room layouts.
	if combat_layout:
		arena.normal_range = 230.0
		arena.emergency_range = 430.0
		arena.swap_recovery_seconds = 0.0
		arena.level_scenes = arena.level_scenes.duplicate()
		arena.level_scenes[0] = load("res://tests/fixtures/combat_layout.tscn")
	root.add_child(arena)
	arena.set_process(false)
	# Unit checks advance their clocks explicitly; passive drain must not run
	# between assertions that inspect exact damage and body-owned health.
	arena.set_physics_process(false)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	await physics_frame

func press_key(key: int) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	arena._unhandled_input(event)

func settle_speed() -> void:
	if arena.speed_tween != null and arena.speed_tween.is_valid():
		arena.speed_tween.custom_step(1.0)

func scroll(button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = true
	arena._unhandled_input(event)

func resolve_bullets() -> void:
	for bullet: Node in get_nodes_in_group("bullets"):
		bullet.set_physics_process(false)
	await physics_frame
	await process_frame
	for bullet: Node in get_nodes_in_group("bullets"):
		if not bullet.is_queued_for_deletion():
			bullet._physics_process(1.0)
	await process_frame

func run() -> void:
	await fresh_arena()
	var old: ArenaBody = arena.player
	var target: ArenaBody = arena.bodies[1]
	old.position = Vector2(200, 300)
	target.position = Vector2(250, 300)
	old.facing = Vector2.RIGHT
	await physics_frame
	old.punch()
	check(target.health == 66.0, "Player punch should damage and taint an enemy")
	check(not arena.can_swap(target), "Taint alone must not open a swap window")
	old.take_damage(20.0, target)
	check(arena.can_swap(target), "Enemy damage should open the normal window")
	check(not arena.inflict_self_damage() and old.health == 80.0 and not arena.emergency, "Normal swap windows must also block self-damage and emergency upgrades")
	var healthy_gunner: ArenaBody = arena.bodies[2]
	healthy_gunner.position = Vector2(350, 300)
	check(arena.can_swap(healthy_gunner), "Healthy gunners must be eligible during ordinary swap windows")
	arena.bodies[3].position = Vector2(300, 350)
	check(arena.can_swap(arena.bodies[3]), "Healthy melee enemies must be eligible during ordinary swap windows")
	arena._process(arena.normal_window + 0.01)
	check(not arena.can_swap(target), "Expired windows must reject swaps")
	check(not arena.can_swap(healthy_gunner), "Healthy gunners must still require an open swap window")
	old.position = Vector2(784, 464)
	target.position = Vector2(784, 528)
	old.facing = Vector2.DOWN
	old.cooldown = 0.0
	await physics_frame
	old.punch()
	check(target.health == 66.0, "Punches must not penetrate walls even inside melee range")
	check(not arena.find_route(Vector2(416, 352), Vector2(544, 352)).is_empty(), "Enemies should find a route around the central pillar")
	check(not arena.find_route(Vector2(192, 384), Vector2(55, 384)).is_empty(), "Navigation should handle a player standing near the boundary")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.position = Vector2(416, 352)
	target.position = Vector2(544, 352)
	target.health = 66.0
	old.facing = Vector2.RIGHT
	await physics_frame
	check(not arena.has_clear_strike(old, target), "Test arrangement must have a wall between bodies")
	old.take_damage(20.0, target)
	check(arena.swap_to(target), "Swaps should work through walls")
	check(arena.player == target and target.player_controlled and not old.player_controlled, "Occupants should exchange control")
	check(old.health == 80.0 and target.health == 66.0, "Health must stay with each body")
	check(old.position == Vector2(416, 352) and target.position == Vector2(544, 352), "Bodies must not teleport")
	check(not arena.swap_to(old), "A successful swap must consume the window")
	check(arena.inflict_self_damage() and arena.swap_to(old), "An emergency window should also accept a tainted body")
	check(old.health == 80.0, "Tainted emergency targets must retain their health without the healthy-body penalty")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.position = Vector2(192, 384)
	target.position = Vector2(540, 384)
	check(arena.inflict_self_damage(), "Self-damage should open an emergency window")
	check(old.health == 96.0 and old.fatal_left < 0.0, "Nonlethal self-damage should cost 4 HP without a fatal countdown")
	check(not arena.inflict_self_damage() and old.health == 96.0, "Self-damage must be blocked during a swap window without costing HP")
	arena._process(arena.emergency_window + 0.01)
	check(arena.inflict_self_damage() and old.health == 92.0, "Self-damage should be available again after the window expires")
	old.take_damage(0.5, target)
	check(arena.emergency and arena.swap_left == arena.emergency_window, "Enemy hits must preserve the emergency window")
	check(arena.can_swap(target), "Emergency swaps should reach healthy targets beyond ordinary range")
	target.position = Vector2(1000, 384)
	check(not arena.can_swap(target), "Emergency swaps must still respect range")
	target.position = Vector2(540, 384)
	check(arena.swap_to(target), "Emergency swap should succeed")
	check(target.health == 50.0, "A healthy emergency target should enter at 50 percent health")
	check(target.fatal_left < 0.0 and old.fatal_left < 0.0, "Nonlethal self-damage should not create a fatal countdown in either body")
	old._physics_process(arena.emergency_window + 0.01)
	check(old.alive and target.alive and not arena.finished, "A nonlethally wounded abandoned body must remain alive")

	await fresh_arena()
	old = arena.player
	check(arena.inflict_self_damage(), "A fresh run should permit self-damage")
	old._physics_process(arena.emergency_window + 0.01)
	check(old.alive and not arena.finished, "Nonlethal self-damage should not force an escape")
	arena._process(arena.emergency_window + 0.01)
	old.health = 4.0
	check(arena.inflict_self_damage() and old.health == 0.0 and old.fatal_left == arena.emergency_window, "Lethal self-damage should grant the extended last-chance window")
	check(not arena.inflict_self_damage(), "Self-damage must not refresh a fatal countdown")
	old._physics_process(arena.emergency_window + 0.01)
	check(arena.finished and not old.alive, "Failing to escape lethal self-damage should end the run")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.position = Vector2(200, 300)
	target.position = Vector2(250, 300)
	await physics_frame
	press_key(KEY_L)
	press_key(KEY_K)
	check(arena.enemy_motion_frozen and arena.enemy_attacks_disabled, "L and K must independently activate dev toggles")
	var original_position: Vector2 = target.position
	target._physics_process(1.0 / 60.0)
	check(target.position == original_position, "L must freeze enemy movement")
	target.facing = Vector2.LEFT
	target.punch()
	check(old.health == 100.0 and target.windup_left == 0.0, "K must block enemy punches and windups")
	Input.action_press("move_down")
	old._physics_process(1.0 / 60.0)
	Input.action_release("move_down")
	check(old.position.y > 300.0, "Player movement must remain active while dev toggles are enabled")
	old.facing = old.position.direction_to(target.position)
	old.punch()
	check(target.health == 66.0, "Player punches must remain active while dev toggles are enabled")
	press_key(KEY_K)
	target.update_enemy(0.01)
	check(target.windup_left > 0.0, "Frozen enemies must still be able to start attacks when K is off")
	press_key(KEY_K)
	check(target.windup_left == 0.0, "K must cancel an attack already winding up")
	press_key(KEY_L)
	target.position = Vector2(350, 300)
	target.update_enemy(0.01)
	check(target.velocity.length() > 0.0, "Enemies must still move when only attacks are disabled")
	press_key(KEY_L)
	check(arena.inflict_self_damage() and arena.swap_to(target), "Swapping must remain available with both dev toggles active")
	check(arena.player == target and arena.enemy_motion_frozen and arena.enemy_attacks_disabled, "Dev toggles must persist across body swaps")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	target.position = old.position + Vector2(50, 0)
	target.health = 66.0
	old.take_damage(100.0, target)
	check(old.alive and old.fatal_left > 0.0, "Lethal enemy hits should grant a last-chance window")
	check(arena.swap_to(target) and not old.alive, "Escaping a zero-health body should kill that body immediately")
	for body: ArenaBody in arena.bodies:
		if body != arena.player and body.alive:
			body.take_damage(100.0, arena.player)
	check(not arena.finished and arena.player.alive and arena.hostile_count() == 0, "Eliminating every hostile must leave the exit objective active")
	check(arena.inflict_self_damage(), "Empty rooms must still permit body actions until the exit is reached")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	var other: ArenaBody = arena.bodies[2]
	old.position = Vector2(416, 352)
	target.position = Vector2(544, 352)
	other.position = Vector2(544, 390)
	target.health = 66.0
	other.health = 66.0
	await physics_frame
	old.take_damage(20.0, target)
	check(Engine.time_scale == 1.0, "Slow motion must not snap on entry")
	arena.speed_tween.custom_step(arena.slow_transition_seconds * 0.5)
	check(is_equal_approx(Engine.time_scale, 0.625), "Entry ramp should have a linear midpoint")
	settle_speed()
	check(is_equal_approx(Engine.time_scale, 0.25), "An eligible swap window should slow simulation")
	check(arena.eligible_targets().has(target), "Wheel targets must include bodies hidden behind walls")
	arena.selected = target
	arena.wheel_selection = true
	scroll(MOUSE_BUTTON_WHEEL_DOWN)
	check(arena.selected == other, "Wheel down should choose the next eligible body")
	scroll(MOUSE_BUTTON_WHEEL_DOWN)
	check(arena.selected == target, "Wheel selection should wrap and skip ineligible bodies")
	scroll(MOUSE_BUTTON_WHEEL_UP)
	check(arena.selected == other, "Wheel up should cycle in reverse")
	arena.select_target()
	check(arena.selected == other, "Automatic cursor selection must preserve a wheel choice")
	press_key(KEY_E)
	check(arena.player == other, "Confirmation must swap into the wheel-selected body")
	check(is_equal_approx(Engine.time_scale, 0.25), "Slow motion must not snap on exit")
	arena.speed_tween.custom_step(arena.slow_transition_seconds * 0.5)
	check(is_equal_approx(Engine.time_scale, 0.625), "Exit ramp should have a linear midpoint")
	settle_speed()
	check(Engine.time_scale == 1.0 and not arena.wheel_selection, "Swapping must restore speed and clear the selection lock")
	arena.inflict_self_damage()
	arena._process(arena.emergency_window + 0.01)
	settle_speed()
	check(Engine.time_scale == 1.0 and arena.selected == null, "Window expiry should restore speed and clear selection")
	arena.inflict_self_damage()
	arena.selected = target
	arena.wheel_selection = true
	target.position = Vector2(2000, 2000)
	arena.select_target()
	check(arena.selected != target, "Out-of-range selected bodies must be replaced")
	for body: ArenaBody in arena.bodies:
		if body != arena.player:
			body.position = Vector2(2000, 2000)
	arena.update_targeting_speed()
	settle_speed()
	check(Engine.time_scale == 1.0, "Having no eligible targets must restore normal speed")
	target.position = arena.player.position + Vector2(50, 0)
	arena.update_targeting_speed()
	settle_speed()
	check(Engine.time_scale == arena.swap_time_scale, "Reentering range should restore targeting slow motion")

	await fresh_arena()
	old = arena.player
	var gunner: ArenaBody = arena.bodies[2]
	var blocker: ArenaBody = arena.bodies[1]
	check(not old.has_gun and gunner.has_gun and arena.bodies[4].has_gun, "Starting body should have fists and two enemies should carry guns")
	old.position = Vector2(400, 300)
	gunner.position = Vector2(200, 300)
	gunner.facing = Vector2.RIGHT
	blocker.position = Vector2(960, 600)
	await physics_frame
	old.position = Vector2(200, 500)
	gunner.aggro = true
	gunner.windup_left = 0.5
	gunner.update_enemy(0.1)
	check(is_equal_approx(gunner.facing.angle(), 0.2), "Gunner aim should track at limited angular speed during windup")
	gunner.update_enemy(0.1)
	check(is_equal_approx(gunner.facing.angle(), 0.4), "Gunner aim must continue turning during windup")
	old.position = Vector2(400, 300)
	gunner.facing = Vector2.RIGHT
	gunner.windup_left = 0.0
	await physics_frame
	gunner.attack()
	check(old.health == 100.0, "Shots must travel before inflicting damage")
	var projectile: Node2D = get_nodes_in_group("bullets")[0]
	projectile.set_physics_process(false)
	var start: Vector2 = projectile.position
	projectile._physics_process(0.1 * 0.25)
	check(is_equal_approx(projectile.position.distance_to(start), gunner.bullet_speed * 0.025), "Bullet displacement must follow scaled simulation delta")
	check(projectile.direction == Vector2.RIGHT, "Bullet must retain the firing direction")
	await resolve_bullets()
	check(old.health == 75.0 and arena.swap_left > 0.0, "Enemy gunfire should damage the player and open a swap window")
	gunner.attack()
	await resolve_bullets()
	check(old.health == 75.0, "Gun cooldown should prevent repeated shots")
	gunner.cooldown = 0.0
	press_key(KEY_K)
	gunner.attack()
	await resolve_bullets()
	check(old.health == 75.0 and gunner.cooldown == 0.0, "K must disable enemy gunfire")
	press_key(KEY_K)
	blocker.position = Vector2(300, 300)
	await physics_frame
	gunner.attack()
	await resolve_bullets()
	check(old.health == 75.0 and blocker.health == 100.0, "Friendly bodies must block bullets without friendly fire")
	blocker.position = Vector2(960, 600)
	gunner.position = Vector2(416, 352)
	old.position = Vector2(544, 352)
	gunner.cooldown = 0.0
	await physics_frame
	gunner.update_aim_guide()
	check(gunner.aim_end.x < old.position.x, "Aim guide must stop at the intervening wall")
	gunner.attack()
	await resolve_bullets()
	check(old.health == 75.0, "Walls must stop bullets even though swaps ignore them")
	gunner.position = Vector2(200, 300)
	old.position = Vector2(750, 300)
	gunner.cooldown = 0.0
	await physics_frame
	gunner.attack()
	await resolve_bullets()
	check(old.health == 75.0, "Gunfire must respect weapon range")
	old.position = Vector2(400, 300)
	gunner.cooldown = 0.0
	press_key(KEY_L)
	await physics_frame
	gunner.update_enemy(0.01)
	check(gunner.windup_left == gunner.gun_windup, "Frozen gunners should still telegraph attacks")
	press_key(KEY_K)
	check(gunner.windup_left == 0.0, "K should cancel a pending gunshot")
	arena._process(arena.normal_window + 0.01)
	check(arena.inflict_self_damage() and arena.swap_to(gunner), "Player should be able to possess a healthy gunner during an emergency window")
	check(arena.player.has_gun and not old.has_gun, "Weapons must stay with bodies when occupants swap")
	gunner.cooldown = 0.0
	gunner.facing = Vector2.RIGHT
	gunner.attack()
	await resolve_bullets()
	check(old.health == 46.0, "An inherited gun must fire for the player even with enemy attacks disabled")
	await fresh_arena()
	old = arena.player
	gunner = arena.bodies[2]
	gunner.position = old.position + Vector2(100, 0)
	old.take_damage(20.0, gunner)
	check(not arena.emergency and arena.swap_to(gunner), "A normal damage window should allow swapping into a full-health gunner")
	check(arena.player == gunner and gunner.health == 50.0, "A full-health gunner must enter player control at 50 percent health")
	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	target.position = old.position + Vector2(100, 0)
	check(not arena.can_swap(target), "Healthy melee enemies must still require an open window")
	old.take_damage(20.0, target)
	check(not arena.emergency and arena.swap_to(target), "A normal window must allow swapping into a healthy melee enemy")
	check(arena.player == target and target.health == 50.0 and old.health == 80.0, "Healthy melee possession must cost half the target health and retain old body health")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.position = Vector2(300, 330)
	target.position = Vector2(300, 300)
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	check(old.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING and target.platform_floor_layers == 0, "Top-down bodies must not inherit moving-platform velocity")
	await physics_frame
	await process_frame
	old.set_physics_process(true)
	target.set_physics_process(true)
	Engine.time_scale = 0.25
	Input.action_press("move_right")
	for frame: int in range(20):
		await physics_frame
		await process_frame
	Input.action_release("move_right")
	check(old.position.x > 305.0, "Player must move during slow-motion contact regression")
	check(target.position.distance_to(Vector2(300, 300)) < 0.5, "An enemy touching the player must not be carried along with player movement")
	await fresh_arena()
	check(Engine.time_scale == 1.0, "Scene exit/restart must not leak slow motion")
	check(not arena.finished and arena.hostile_count() == 4 and arena.player.health == 100.0, "A new scene should reset encounter state")
	check(not arena.enemy_motion_frozen and not arena.enemy_attacks_disabled, "Restart should reset both dev toggles")
	# Move one enemy into sensing distance before exercising combat.
	arena.bodies[1].position = arena.player.position + Vector2(100, 0)
	# Exercise actual engine movement, collisions, telegraphs, damage, and defeat.
	arena.set_process(true)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(true)
	Engine.time_scale = 4.0
	await create_timer(12.0).timeout
	Engine.time_scale = 1.0
	check(arena.player.health < 100.0, "Live enemies must navigate to and punch a stationary player")
	check(arena.finished and not arena.player.alive, "Live enemy combat must eventually cause player defeat")

	await fresh_arena(false)
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	var survivor: ArenaBody = arena.player
	survivor.health = 73.0
	survivor.has_gun = true
	for level: int in range(3):
		check(arena.level_index == level and arena.hostile_count() == 12 + level * 4, "Each level should increase the hostile count")
		for body: ArenaBody in arena.bodies:
			for wall: Rect2 in arena.wall_rects:
				check(not wall.grow(15.0).has_point(body.position), "Level spawn must not overlap a wall")
		for gate: KeyGate in arena.gates:
			survivor.key_mask |= 1 << gate.key_id
			survivor.position = gate.position - Vector2(30, 0)
			gate.try_unlock(survivor)
		for body: ArenaBody in arena.bodies:
			check(not arena.find_route(body.position, arena.level_exit.position).is_empty(), "Every spawn must connect to the exit after opening the gates")
		survivor.position = arena.level_exit.position
		arena.update_objectives()
		check(arena.finished and arena.hostile_count() > 0 and "CLEARED" in arena.get_node("HUD/Outcome").text, "Reaching the exit must clear each level with enemies alive")
		if level < 2:
			check(arena.advancing, "Nonfinal levels should schedule automatic progression")
			await create_timer(arena.clear_fade_seconds + arena.clear_hold_seconds + arena.clear_to_black_seconds + 0.1, true, false, true).timeout
			check(not arena.finished and arena.player == survivor and survivor.health == 73.0 and survivor.has_gun, "Auto progression must preserve the surviving body, health, and weapon")
		else:
			check(arena.advancing and arena.level_cleared and arena.get_node("HUD/Outcome").text == "CLEARED", "Third objective clear must advance to the existing boss encounter")

	await fresh_arena()
	old = arena.bodies[1]
	target = arena.bodies[2]
	old.position = Vector2(700, 350)
	target.position = Vector2(740, 350)
	old.velocity = Vector2.RIGHT * old.enemy_speed
	old.apply_enemy_spacing(1.0 / 60.0)
	check(old.velocity.x < 0.0, "Crowded enemies should move away from one another")
	arena.minimum_enemy_distance = 32.0
	old.velocity = Vector2.RIGHT * old.enemy_speed
	old.apply_enemy_spacing(1.0 / 60.0)
	check(old.velocity.x > 0.0, "Inspector spacing setting should control the desired gap")
	arena.minimum_enemy_distance = 64.0
	arena.enemy_motion_frozen = true
	old.velocity = Vector2.ZERO
	old.apply_enemy_spacing(1.0 / 60.0)
	check(old.velocity == Vector2.ZERO, "Enemy spacing must respect the L freeze toggle")
	arena.enemy_motion_frozen = false
	old.player_controlled = true
	old.velocity = Vector2.RIGHT * old.player_speed
	old.apply_enemy_spacing(1.0 / 60.0)
	check(old.velocity == Vector2.RIGHT * old.player_speed, "Spacing must never constrain player movement")
	old.player_controlled = false
	# Exercise separation using actual collision-safe movement, including in slow motion.
	arena.enemy_attacks_disabled = true
	old.set_physics_process(true)
	target.set_physics_process(true)
	Engine.time_scale = 0.25
	for frame: int in range(180):
		await physics_frame
		await process_frame
	check(old.position.distance_to(target.position) >= 62.0, "A moving crowd should separate toward the configured gap during slow motion")
	Engine.time_scale = 1.0

	await fresh_arena()
	var camera: Camera2D = arena.get_node("PlayerCamera")
	camera.set_process(false)
	check(camera.position == arena.player.position, "Camera should start centered on the player")
	arena.player.position.x += 100.0
	var origin: Vector2 = camera.position
	camera._process(0.1)
	check(camera.position.x > origin.x and camera.position.x < arena.player.position.x, "Camera must follow lazily without snapping")
	var one_step: Vector2 = camera.position
	camera.position = origin
	camera._process(0.05)
	camera._process(0.05)
	check(camera.position.distance_to(one_step) < 0.01, "Follow should be frame-rate independent")
	camera.position = origin
	Engine.time_scale = 0.25
	camera._process(0.025)
	check(camera.position.distance_to(one_step) < 0.01, "Camera should retain responsiveness in slow motion")
	Engine.time_scale = 1.0
	camera.zoom_amount = 2.0
	camera._process(4.0)
	check(camera.zoom.is_equal_approx(Vector2(2.0, 2.0)), "Exported zoom should update the camera")
	camera.follow_strength = 1.0
	camera.position = origin
	camera._process(0.1)
	check(camera.position.distance_to(origin) < one_step.distance_to(origin), "Lower follow strength should give more lag")
	arena.inflict_self_damage()
	check(arena.swap_to(arena.bodies[1]), "Camera regression should swap to another body")
	var before: float = camera.position.distance_to(arena.player.position)
	camera._process(0.1)
	check(camera.position.distance_to(arena.player.position) < before, "Camera must retarget the newly possessed body")

	await fresh_arena()
	camera = arena.get_node("PlayerCamera")
	camera.set_process(false)
	for body: ArenaBody in arena.bodies:
		if body != arena.player:
			body.update_enemy(0.1)
			check(not body.aggro and body.velocity == Vector2.ZERO, "Enemies should start idle outside their sensing radius")
	target = arena.bodies[1]
	target.position = Vector2(416, 352)
	arena.player.position = Vector2(544, 352)
	await physics_frame
	await process_frame
	target.update_enemy(0.1)
	check(not target.aggro, "Walls must prevent nearby enemies sensing the player")
	arena.player.position = Vector2(416, 500)
	await physics_frame
	await process_frame
	target.update_enemy(0.1)
	check(target.aggro, "An enemy should become alert inside sensing distance with clear sight")
	arena.player.position = Vector2(1000, 500)
	target.update_enemy(0.1)
	check(target.aggro and target.velocity.length() > 0.0, "An alerted enemy should continue pursuing beyond initial sensing range")
	target.has_gun = true
	arena.player.position = Vector2(416, 500)
	camera.snap_to_player()
	await physics_frame
	await process_frame
	check(target.can_engage_with_gun(), "Visible nearby alerted gunners should be allowed to aim")
	camera.position = Vector2(100, 100)
	camera.force_update_scroll()
	var aim_before: Vector2 = target.facing
	target.windup_left = 0.5
	target.update_enemy(0.1)
	check(target.facing == aim_before and target.windup_left == 0.0, "Offscreen gunners must stop tracking and cancel pending shots")
	target.cooldown = 0.0
	var count_before: int = get_nodes_in_group("bullets").size()
	target.shoot()
	check(get_nodes_in_group("bullets").size() == count_before, "Offscreen gunners must reject shots even when inside firing distance")
	camera.snap_to_player()
	arena.player.position = target.position + Vector2(0, target.gun_engage_distance + 50.0)
	check(not target.can_engage_with_gun(), "Gunners must respect their separate firing threshold")
	arena.player.position = Vector2(192, 384)
	camera.snap_to_player()
	check(arena.inflict_self_damage(), "Camera framing test should open a swap window")
	var base_zoom: float = camera.zoom.x
	camera._process(0.1)
	check(camera.zoom.x < base_zoom and camera.zoom.x > camera.desired_zoom(), "Swap zoom should ease outward rather than snap")
	camera._process(5.0)
	var radius: float = arena.emergency_range
	var canvas: Transform2D = camera.get_viewport().get_canvas_transform()
	var view: Rect2 = camera.get_viewport_rect()
	for axis: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		check(view.has_point(canvas * (arena.player.position + axis * radius)), "The full emergency swap radius should fit in the camera")
	var wide_zoom: float = camera.zoom.x
	arena._process(arena.emergency_window + 0.01)
	camera._process(0.1)
	check(camera.zoom.x > wide_zoom and camera.zoom.x < base_zoom, "Ending swap mode must smoothly restore normal zoom")
	camera._process(5.0)
	check(is_equal_approx(camera.zoom.x, base_zoom), "Normal camera zoom must be restored after swap mode")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.position = Vector2(200, 576)
	old.has_gun = true
	old.facing = Vector2.RIGHT
	target.position = Vector2(550, 576)
	target.has_gun = true
	await physics_frame
	await process_frame
	target.update_enemy(0.1)
	check(not target.aggro, "Distant enemies should remain idle before an attack")
	target.take_damage(0.0, old)
	check(not target.aggro, "Zero-damage events must not trigger awareness")
	old.shoot()
	await resolve_bullets()
	check(target.health == 75.0 and target.aggro, "A player bullet must alert its victim beyond sensing range")
	target.update_enemy(0.1)
	check(target.velocity.length() > 0.0, "Damaged enemies must start pursuing the player")
	check(target.windup_left == 0.0 and not target.can_engage_with_gun(), "Damage alerts must not bypass gunner firing range or visibility restrictions")

	await fresh_arena()
	old = arena.player
	old.update_player_movement(Vector2.RIGHT, 1.0 / 60.0)
	check(old.velocity.x > 0.0 and old.velocity.x < old.player_speed, "Player input must start moving immediately without snapping to full speed")
	old.velocity = Vector2.ZERO
	old.update_player_movement(Vector2.RIGHT, old.player_acceleration_seconds)
	check(is_equal_approx(old.velocity.x, old.player_speed), "Player should reach full speed in the exported acceleration time")
	old.update_player_movement(Vector2.ZERO, old.player_braking_seconds * 0.5)
	check(is_equal_approx(old.velocity.x, old.player_speed * 0.5), "Player release should brake rather than stop instantly")
	old.update_player_movement(Vector2.ZERO, old.player_braking_seconds * 0.5)
	check(old.velocity.is_zero_approx(), "Braking should finish without perpetual sliding")
	old.velocity = Vector2.RIGHT * old.player_speed
	old.update_player_movement(Vector2.LEFT, old.player_braking_seconds * 0.5)
	check(old.velocity.x > 0.0 and old.velocity.x < old.player_speed, "Reversals should brake existing momentum first")
	old.update_player_movement(Vector2.LEFT, old.player_braking_seconds * 0.5 + old.player_acceleration_seconds)
	check(is_equal_approx(old.velocity.x, -old.player_speed), "Reversals must accelerate fully in the new direction")
	old.velocity = Vector2.RIGHT * old.player_speed
	old.update_player_movement(Vector2.DOWN, old.player_turn_seconds)
	check(old.velocity.y > 0.0 and old.velocity.length() <= old.player_speed, "Turning should respond promptly without boosting speed")
	old.velocity = Vector2.ZERO
	old.update_player_movement(Vector2.ONE.normalized(), old.player_acceleration_seconds)
	check(is_equal_approx(old.velocity.length(), old.player_speed), "Diagonal input must not increase maximum speed")
	old.velocity = Vector2.ZERO
	for frame: int in range(3):
		old.update_player_movement(Vector2.RIGHT, 1.0 / 60.0)
	var sixty_fps: Vector2 = old.velocity
	old.velocity = Vector2.ZERO
	for frame: int in range(6):
		old.update_player_movement(Vector2.RIGHT, 1.0 / 120.0)
	check(old.velocity.is_equal_approx(sixty_fps), "Acceleration should be consistent across physics tick rates")
	old.velocity = Vector2.ZERO
	old.update_player_movement(Vector2.RIGHT, 0.01 * 0.25)
	check(old.velocity.x < sixty_fps.x, "Slow motion should scale acceleration with simulation delta")
	old.set_controlled(false)
	check(old.velocity == Vector2.ZERO, "Control changes must clear the previous occupant's movement input")
	old.set_controlled(true)
	target = arena.bodies[1]
	target.aggro = true
	target.update_enemy(0.01)
	check(target.velocity.length() > 0.0 and target.velocity.length() < target.enemy_speed, "Enemy steering should accelerate smoothly")
	target.velocity = Vector2.RIGHT * target.enemy_speed
	target.windup_left = 0.5
	target.update_enemy(0.01)
	check(target.velocity.x > 0.0 and target.velocity.x < target.enemy_speed, "Enemy attacks should brake movement smoothly")
	arena.enemy_motion_frozen = true
	target.update_enemy(0.01)
	check(target.velocity.is_zero_approx(), "The dev freeze must stop enemies immediately despite momentum")

	await fresh_arena()
	old = arena.player
	target = arena.bodies[1]
	old.take_damage(4.0, null)
	target.take_damage(4.0, old)
	check(old.damage_tint(Color.WHITE).is_equal_approx(Color("ff4545")) and target.damage_tint(Color.WHITE).is_equal_approx(Color("ff4545")), "Damage must flash both player and enemy red")
	old._process(old.damage_flash_seconds * 0.5)
	check(old.damage_tint(Color.WHITE).is_equal_approx(Color.WHITE.lerp(Color("ff4545"), 0.5)), "Hit flash must fade quickly back to normal")
	Engine.time_scale = 0.25
	old._process(old.damage_flash_seconds * 0.5 * 0.25)
	check(old.flash_left == 0.0 and old.damage_tint(Color.WHITE) == Color.WHITE, "Hit flashes must finish in real time during slow motion")
	Engine.time_scale = 1.0

	print("Core prototype: %d checks, %d failures" % [checks, failures])
	arena.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
