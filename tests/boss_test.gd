extends SceneTree

var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func run() -> void:
	var arena: Node2D = load("res://scenes/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	arena.set_physics_process(false)
	arena.load_level(3)
	for body: ArenaBody in arena.bodies:
		body.set_physics_process(false)
	var boss: ArenaBody = arena.boss
	var player: ArenaBody = arena.player
	boss.position = Vector2(800, 600)
	player.position = boss.position + Vector2(100, 0)
	await physics_frame
	check(not arena.level_exit.active, "Boss exit starts locked")
	player.position = arena.level_exit.position
	arena.update_objectives()
	check(not arena.finished, "Exit cannot clear the level while the boss lives")
	player.position = boss.position + Vector2(100, 0)
	boss.facing = Vector2.UP
	boss.update_enemy(0.1)
	check(is_equal_approx(boss.facing.angle(), -PI / 2.0 + 0.2), "Boss rotates gradually instead of snapping")
	check(boss.windup_left == 0.0, "Boss cannot start melee outside its facing cone")
	for frame: int in range(18):
		boss.update_enemy(0.1)
	check(player.health == player.max_health - boss.enemy_damage, "Boss turns and lands a close-range melee attack")

	# Test the hit itself, including revalidation after the telegraph starts.
	boss.facing = Vector2.RIGHT
	player.position = boss.position + Vector2.from_angle(deg_to_rad(31.0)) * 100.0
	boss.cooldown = 0.0
	var health_before: float = player.health
	boss.punch()
	check(player.health == health_before, "Boss melee cannot hit outside 30 degrees")
	player.position = boss.position + Vector2.from_angle(deg_to_rad(29.0)) * 100.0
	boss.cooldown = 0.0
	boss.punch()
	check(player.health == health_before - boss.enemy_damage, "Boss melee hits inside 30 degrees at its scaled reach")
	boss.windup_left = 0.2
	player.position = boss.position + Vector2(300, 0)
	boss.choose_enemy_velocity(0.3)
	check(boss.windup_left == 0.0, "Leaving melee range cancels the pending strike")

	player.health = player.max_health
	player.position = boss.position + Vector2(100, 0)
	boss.cooldown = 0.0
	boss.boss_dash_state = ArenaBody.BossDashState.RECOVERY
	boss.boss_dash_timer = 1.0
	boss.update_enemy(0.01)
	boss.update_enemy(boss.enemy_windup + 0.01)
	check(player.health == player.max_health - boss.enemy_damage and boss.velocity == Vector2.ZERO, "Boss can melee during stationary dash recovery")
	arena.enemy_attacks_disabled = true
	boss.cooldown = 0.0
	boss.update_enemy(1.0)
	check(boss.windup_left == 0.0 and boss.boss_dash_state == ArenaBody.BossDashState.NONE, "K disables boss melee and dashes")
	arena.enemy_attacks_disabled = false
	arena.enemy_motion_frozen = true
	boss.cooldown = 0.0
	boss.update_enemy(0.01)
	boss.update_enemy(boss.enemy_windup + 0.01)
	check(player.health == player.max_health - boss.enemy_damage * 2.0 and boss.velocity == Vector2.ZERO, "L freezes movement while preserving melee")
	arena.enemy_motion_frozen = false

	player.position = boss.position + Vector2(220, 0)
	boss.cooldown = 0.0
	boss.windup_left = 0.0
	boss.reset_boss_dash()
	boss.update_enemy(0.01)
	check(boss.boss_dash_state == ArenaBody.BossDashState.TELEGRAPH, "Boss still telegraphs dashes at medium range")
	var locked_direction: Vector2 = boss.boss_dash_direction
	player.position = boss.position + Vector2(0, 220)
	boss.update_enemy(boss.dash_telegraph_time)
	check(boss.boss_dash_direction == locked_direction and boss.facing.y > 0.0, "Boss keeps turning while the telegraphed dash direction stays fixed")
	var previous_speed: float = INF
	var travel: float = 0.0
	for frame: int in range(7):
		boss.update_boss_dash(0.05)
		var speed: float = boss.velocity.length()
		check(speed < previous_speed, "Dash decelerates throughout its motion")
		previous_speed = speed
		travel += speed * 0.05
	check(is_equal_approx(travel, boss.dash_speed * boss.dash_duration), "Easing preserves the dash's total distance")
	boss.update_boss_dash(0.05)
	check(boss.boss_dash_state == ArenaBody.BossDashState.RECOVERY and boss.velocity == Vector2.ZERO, "Dash eases into stationary recovery")

	# Exercise the real CharacterBody2D collision loop for a brief live dash.
	player.health = player.max_health
	player.position = boss.position + Vector2(100, 0)
	arena.swap_recovery_left = 9.0
	arena.swap_left = 0.0
	arena.update_targeting_speed()
	if arena.speed_tween != null and arena.speed_tween.is_valid():
		arena.speed_tween.custom_step(1.0)
	boss.boss_dash_state = ArenaBody.BossDashState.DASHING
	boss.boss_dash_timer = boss.dash_duration
	boss.boss_dash_direction = Vector2.RIGHT
	boss.boss_dash_has_hit = false
	boss.windup_left = 0.0
	await physics_frame
	boss.set_physics_process(true)
	for frame: int in range(30):
		await physics_frame
	boss.set_physics_process(false)
	check(player.health == player.max_health - boss.dash_damage, "Live eased dash collides with the player and damages only once")
	check(boss.boss_dash_state == ArenaBody.BossDashState.RECOVERY, "Live dash enters recovery")

	arena.spawn_enemy()
	check(arena.hostile_count() > 1, "Exit check includes surviving summoned enemies")
	var first_reinforcement: ArenaBody = arena.bodies.back()
	first_reinforcement.set_physics_process(false)
	arena.spawn_enemy()
	var shooter: ArenaBody = arena.bodies.back()
	shooter.set_physics_process(false)
	check(shooter != first_reinforcement and not first_reinforcement.has_gun and shooter.has_gun, "Boss reinforcements alternate melee and shooters")
	player.health = player.max_health
	player.position = Vector2(460, 768)
	shooter.position = Vector2(300, 768)
	shooter.facing = Vector2.RIGHT
	shooter.aggro = true
	arena.get_node("PlayerCamera").snap_to_player()
	await physics_frame
	shooter.shoot()
	for bullet: Node in get_nodes_in_group("bullets"):
		bullet.set_physics_process(false)
		bullet._physics_process(0.5)
	await process_frame
	check(player.health == player.max_health - shooter.gun_damage, "A spawned shooter fires damaging bullets")
	boss.take_damage(boss.max_health, player)
	check(arena.level_exit.active and not arena.boss_active and arena.spawn_timer.is_stopped(), "Boss death unlocks exit and stops reinforcements immediately")
	check(not arena.finished, "Killing the boss still requires reaching the exit")
	player.health = player.max_health
	player.position = arena.level_exit.position
	arena.update_objectives()
	check(arena.level_cleared and not arena.advancing and arena.hostile_count() > 0, "Boss exit completes the run with summons alive")
	arena.load_level(3)
	check(not arena.level_exit.active and arena.boss_active, "Reloading the boss encounter resets its exit lock")
	arena.spawn_enemy()
	check(not arena.bodies.back().has_gun, "Reloading restarts the reinforcement sequence with melee")
	arena.load_level(0)
	check(arena.boss == null and not arena.boss_active and not arena.level_exit.active, "Ordinary levels reset boss state and keep their gate objective")
	arena.queue_free()
	await process_frame
	print("Boss checks: %d, failures: %d" % [checks, failures])
	quit(1 if failures > 0 else 0)
