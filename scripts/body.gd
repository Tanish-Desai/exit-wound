class_name ArenaBody
extends CharacterBody2D

const BULLET_SCRIPT = preload("res://scripts/bullet.gd")
const DEATH_ICON = preload("res://scripts/death_icon.gd")
const BODY_ART = preload("res://scripts/body_art.gd")
var body_art: BodyArt = BODY_ART.new()

signal damaged(body: ArenaBody, attacker: ArenaBody)
signal died(body: ArenaBody)

@export var max_health: float = 100.0
@export var player_controlled: bool = false
@export var melee_player_speed: float = 260.0
@export var gunner_player_speed: float = 200.0
var player_speed: float:
	get:
		return gunner_player_speed if has_gun else melee_player_speed
@export_range(0.1, 1.0, 0.05) var dead_swap_speed_multiplier: float = 0.75
var movement_time_scale: float = 1.0
@export var melee_enemy_speed: float = 140.0
@export var gunner_enemy_speed: float = 80.0
var enemy_speed: float:
	get:
		return gunner_enemy_speed if has_gun else melee_enemy_speed
@export_range(0.05, 0.5, 0.01) var damage_flash_seconds: float = 0.12
@export_group("Movement feel")
@export_range(0.01, 1.0, 0.01) var player_acceleration_seconds: float = 0.12
@export_range(0.01, 1.0, 0.01) var player_braking_seconds: float = 0.07
@export_range(0.01, 1.0, 0.01) var player_turn_seconds: float = 0.08
@export_range(0.01, 1.0, 0.01) var enemy_acceleration_seconds: float = 0.25
@export_range(0.01, 1.0, 0.01) var enemy_braking_seconds: float = 0.12
@export_range(0.01, 1.0, 0.01) var enemy_turn_seconds: float = 0.2
@export_group("")
@export var punch_range: float = 68.0
@export var player_damage: float = 34.0
@export var enemy_damage: float = 20.0
@export var enemy_windup: float = 0.42
@export var has_gun: bool = false
@export_flags("Alpha", "Beta", "Gamma") var key_mask: int = 0
@export var gun_damage: float = 25.0
@export var gun_range: float = 500.0
@export var gun_windup: float = 0.75
@export var gun_enemy_cooldown: float = 1.4
@export var gun_player_cooldown: float = 0.35
@export var gun_turn_speed: float = 2.0 # Radians per simulation second.
@export var bullet_speed: float = 650.0
@export_range(0.0, 1000.0, 10.0) var sense_distance: float = 180.0
@export_range(0.0, 1000.0, 10.0) var gun_engage_distance: float = 200.0

@export_group("Boss")
@export var is_boss: bool = false
@export var boss_possession_duration: float = 3.0
@export var boss_turn_speed: float = 2.0 # Radians per simulation second.
@export_range(0.0, 90.0, 1.0) var boss_melee_angle: float = 30.0

@export_group("Boss Dash")
@export var dash_trigger_distance: float = 250.0
@export var dash_telegraph_time: float = 0.8
@export var dash_speed: float = 850.0
@export var dash_duration: float = 0.35
@export var dash_recovery_time: float = 1.0
@export var dash_cooldown: float = 2.5
@export var dash_damage: float = 2.0
@export var dash_hit_radius: float = 25.0
@export var dash_knockback: float = 700.0

enum BossDashState {
	NONE,
	TELEGRAPH,
	DASHING,
	RECOVERY
}

var boss_dash_state: BossDashState = BossDashState.NONE
var boss_dash_timer: float = 0.0
var boss_dash_cooldown_left: float = 0.0
var boss_dash_direction: Vector2 = Vector2.ZERO
var boss_dash_has_hit: bool = false

var aggro: bool = false:
	set(value):
		if value and not aggro:
			alert_elapsed = 0.0
		aggro = value
		if not value:
			alert_elapsed = -1.0
var alert_elapsed: float = -1.0
const ALERT_DURATION: float = 1.1

var health: float = 100.0
var alive: bool = true
# Fatal time belongs to the body, never its occupant. All timers use game delta.
var fatal_left: float = -1.0
var facing: Vector2 = Vector2.RIGHT
var cooldown: float = 0.0
var windup_left: float = 0.0
var flash_left: float = 0.0
var punch_flash: float = 0.0
var shot_flash: float = 0.0
var aim_end: Vector2
var path_left: float = 0.0
var route: PackedVector2Array = PackedVector2Array()
var arena: Node2D

var ejection_velocity: Vector2 = Vector2.ZERO
var ejection_left: float = 0.0
var ejection_duration: float = 0.0

func _ready() -> void:
	health = max_health

func _process(delta: float) -> void:
	if arena == null or not arena.finished:
		body_art.advance(delta, delta / maxf(Engine.time_scale, 0.001), self)
		queue_redraw()
	# Alert presentation uses real time, inherits pause, and ignores slow motion.
	if alert_elapsed >= 0.0:
		alert_elapsed += delta / maxf(Engine.time_scale, 0.001)
		if alert_elapsed >= ALERT_DURATION:
			alert_elapsed = -1.0
		queue_redraw()
	if flash_left > 0.0:
		# Keep the hit readable but brief even during swap slow motion.
		flash_left = maxf(0.0, flash_left - delta / maxf(Engine.time_scale, 0.001))
		queue_redraw()

func damage_tint(base: Color) -> Color:
	return base.lerp(Color("ff4545"), clampf(flash_left / damage_flash_seconds, 0.0, 1.0))

func _physics_process(delta: float) -> void:
	if not alive or arena == null or arena.finished:
		return
	punch_flash = maxf(0.0, punch_flash - delta)
	shot_flash = maxf(0.0, shot_flash - delta)
	cooldown = maxf(0.0, cooldown - delta)
	if fatal_left >= 0.0:
		fatal_left -= delta
		if fatal_left <= 0.0:
			die()
			return
	if player_controlled:
		if ejection_left > 0.0:
			ejection_left = maxf(0.0, ejection_left - delta)
			var strength: float = ejection_left / maxf(ejection_duration, 0.001)
			velocity = ejection_velocity * strength
			move_and_slide()
			queue_redraw()
			return
		facing = global_position.direction_to(get_global_mouse_position())
		update_player_movement(Input.get_vector("move_left", "move_right", "move_up", "move_down"), delta)
		if health > 0.0 and Input.is_action_pressed("punch") and cooldown <= 0.0 and arena.can_player_attack():
			attack()
	else:
		update_enemy(delta)
		apply_enemy_spacing(delta)
	move_and_slide()
	if is_boss and boss_dash_state == BossDashState.DASHING:
		if not boss_dash_has_hit:
			for i in range(get_slide_collision_count()):
				var collision := get_slide_collision(i)
				var target := collision.get_collider() as ArenaBody
				if target == null or not target.alive:
					continue
				if target.player_controlled == player_controlled:
					continue
				target.take_damage(dash_damage, self)
				target.velocity = boss_dash_direction * dash_knockback
				boss_dash_has_hit = true
				break
	if has_gun:
		update_aim_guide()
	queue_redraw()

func update_enemy(delta: float) -> void:
	if is_boss and is_instance_valid(arena.player) and arena.player.alive:
		var desired: Vector2 = global_position.direction_to(arena.player.global_position)
		facing = Vector2.from_angle(rotate_toward(facing.angle(), desired.angle(), boss_turn_speed * delta))
	if update_boss_dash(delta):
		if boss_dash_state == BossDashState.RECOVERY:
			# Recovery stops locomotion, but leaves the boss able to defend itself.
			choose_enemy_velocity(delta)
			velocity = Vector2.ZERO
		return
	var previous_velocity: Vector2 = velocity
	choose_enemy_velocity(delta)
	var desired_velocity: Vector2 = velocity
	velocity = previous_velocity
	if arena.enemy_motion_frozen:
		velocity = Vector2.ZERO
	else:
		velocity = steer_velocity(desired_velocity, delta, enemy_speed, enemy_acceleration_seconds, enemy_braking_seconds, enemy_turn_seconds)

func update_player_movement(direction: Vector2, delta: float) -> void:
	var speed: float = player_speed * dead_swap_speed_multiplier if health <= 0.0 else player_speed
	# The heart moves at 75% of normal-mode speed in real time, even during
	# swap slow motion. Convert velocity back before steering so speed ramps
	# do not multiply momentum or change acceleration/turn responsiveness.
	var frame_scale: float = maxf(Engine.time_scale, 0.001) if health <= 0.0 else 1.0
	velocity *= movement_time_scale
	velocity = steer_velocity(direction.limit_length() * speed, delta / frame_scale, speed, player_acceleration_seconds, player_braking_seconds, player_turn_seconds)
	velocity /= frame_scale
	movement_time_scale = frame_scale

func steer_velocity(desired: Vector2, delta: float, speed: float, acceleration: float, braking: float, turning: float) -> Vector2:
	# All movement uses simulation seconds, so acceleration follows slow motion.
	if desired.is_zero_approx():
		return velocity.move_toward(Vector2.ZERO, speed * delta / maxf(braking, 0.001))
	var current: Vector2 = velocity
	if current.dot(desired) < 0.0:
		# Consume braking time first, then use any remaining time to accelerate
		# in the new direction. Large steps cannot skip the reversal behavior.
		var stop_time: float = current.length() * maxf(braking, 0.001) / maxf(speed, 0.001)
		if delta <= stop_time:
			return current.move_toward(Vector2.ZERO, speed * delta / maxf(braking, 0.001))
		delta -= stop_time
		current = Vector2.ZERO
	var response: float = acceleration
	if not current.is_zero_approx() and current.normalized().dot(desired.normalized()) < 0.99:
		response = turning
	elif desired.length_squared() < current.length_squared():
		response = braking
	return current.move_toward(desired, speed * delta / maxf(response, 0.001)).limit_length(speed)

func choose_enemy_velocity(delta: float) -> void:
	velocity = Vector2.ZERO
	var target: ArenaBody = arena.player
	if not is_instance_valid(target) or not target.alive:
		return
	if not aggro and not is_boss:
		aggro = global_position.distance_to(target.global_position) <= sense_distance and arena.has_clear_strike(self, target)
		if not aggro:
			windup_left = 0.0
			return
	var desired: Vector2 = global_position.direction_to(target.global_position)
	var gun_ready: bool = can_engage_with_gun() if has_gun else false
	if has_gun:
		if gun_ready:
			facing = Vector2.from_angle(rotate_toward(facing.angle(), desired.angle(), gun_turn_speed * delta))
		else:
			windup_left = 0.0
	if arena.enemy_attacks_disabled:
		windup_left = 0.0
	if is_boss and not can_boss_melee(target):
		windup_left = 0.0
	if windup_left > 0.0:
		windup_left -= delta
		if windup_left <= 0.0:
			attack()
		return
	if not has_gun and not is_boss:
		facing = desired
	var in_attack_range: bool = gun_ready if has_gun else global_position.distance_to(target.global_position) < punch_range - 8.0 and arena.has_clear_strike(self, target)
	if is_boss:
		in_attack_range = can_boss_melee(target)
	if not arena.enemy_attacks_disabled and in_attack_range:
		if cooldown <= 0.0:
			windup_left = gun_windup if has_gun else enemy_windup
		return
	if is_boss and global_position.distance_to(target.global_position) <= punch_range * global_scale.x:
		# Turn in place until the player enters the melee cone.
		return
	if arena.enemy_motion_frozen:
		return
	path_left -= delta
	if path_left <= 0.0:
		route = arena.find_route(global_position, target.global_position)
		path_left = 0.3
	while not route.is_empty() and global_position.distance_to(route[0]) < 12.0:
		route.remove_at(0)
	if not route.is_empty():
		velocity = global_position.direction_to(route[0]) * enemy_speed

func apply_enemy_spacing(delta: float) -> void:
	if player_controlled or arena.enemy_motion_frozen or arena.minimum_enemy_distance <= 0.0:
		return
	if is_boss and boss_dash_state == BossDashState.DASHING:
		return
	var gap: float = arena.minimum_enemy_distance
	for other: ArenaBody in arena.bodies:
		if other == self or not other.alive or other.player_controlled:
			continue
		var offset: Vector2 = other.global_position - global_position
		var distance: float = offset.length()
		if distance > gap + enemy_speed * delta * 2.0 or not arena.has_clear_strike(self, other):
			continue
		var toward: Vector2 = offset / distance if distance > 0.001 else Vector2.RIGHT if get_instance_id() < other.get_instance_id() else Vector2.LEFT
		# Share the remaining gap between both agents. Existing crowds separate
		# gradually using collision-safe movement instead of teleporting bodies.
		var allowed: float = maxf(distance - gap, 0.0) / maxf(delta * 2.0, 0.001)
		var closing: float = velocity.dot(toward)
		if closing > allowed:
			velocity -= toward * (closing - allowed)
		if distance < gap:
			velocity -= toward * minf((gap - distance) * 6.0, enemy_speed)
	velocity = velocity.limit_length(enemy_speed)

func can_boss_melee(target: ArenaBody) -> bool:
	var offset: Vector2 = target.global_position - global_position
	return offset.length() <= punch_range * global_scale.x and absf(facing.angle_to(offset)) <= deg_to_rad(boss_melee_angle) and arena.has_clear_strike(self, target)

func update_boss_dash(delta: float) -> bool:
	if not is_boss or player_controlled:
		return false
	var target: ArenaBody = arena.player
	if not is_instance_valid(target) or not target.alive:
		return false
	if arena.enemy_attacks_disabled or arena.enemy_motion_frozen:
		if boss_dash_state != BossDashState.NONE:
			reset_boss_dash()
		return false
	boss_dash_cooldown_left = maxf(0.0, boss_dash_cooldown_left - delta)
	match boss_dash_state:
		BossDashState.NONE:
			boss_dash_has_hit = false
			if boss_dash_cooldown_left <= 0.0 and windup_left <= 0.0:
				var distance := global_position.distance_to(target.global_position)
				if distance > punch_range * global_scale.x and distance <= dash_trigger_distance and arena.has_clear_strike(self, target):
					boss_dash_direction = global_position.direction_to(target.global_position)
					velocity = Vector2.ZERO
					boss_dash_state = BossDashState.TELEGRAPH
					boss_dash_timer = dash_telegraph_time
					queue_redraw()
					return true
			return false
		BossDashState.TELEGRAPH:
			velocity = Vector2.ZERO
			boss_dash_timer -= delta
			if boss_dash_timer <= 0.0:
				boss_dash_state = BossDashState.DASHING
				boss_dash_timer = dash_duration
				boss_dash_has_hit = false
			return true
		BossDashState.DASHING:
			if is_zero_approx(boss_dash_timer):
				boss_dash_state = BossDashState.RECOVERY
				boss_dash_timer = dash_recovery_time
				velocity = Vector2.ZERO
			else:
				# Quadratic ease-out displacement: a quick burst that decelerates
				# to rest, preserving dash_speed * dash_duration total travel.
				var duration: float = maxf(dash_duration, 0.001)
				var step: float = minf(delta, boss_dash_timer)
				var remaining: float = boss_dash_timer / duration
				boss_dash_timer = maxf(0.0, boss_dash_timer - step)
				var next_remaining: float = boss_dash_timer / duration
				velocity = boss_dash_direction * dash_speed * (remaining + next_remaining) * step / maxf(delta, 0.001)
			return true
		BossDashState.RECOVERY:
			velocity = Vector2.ZERO
			boss_dash_timer -= delta
			if boss_dash_timer <= 0.0:
				boss_dash_state = BossDashState.NONE
				boss_dash_cooldown_left = dash_cooldown
			return true
	return false

func reset_boss_dash() -> void:
	boss_dash_state = BossDashState.NONE
	boss_dash_timer = 0.0
	boss_dash_cooldown_left = 0.0
	boss_dash_direction = Vector2.ZERO
	boss_dash_has_hit = false
	velocity = Vector2.ZERO
	queue_redraw()

func start_ejection(direction: Vector2, force: float, duration: float) -> void:
	ejection_velocity = direction.normalized() * force
	ejection_duration = duration
	ejection_left = duration
	facing = direction.normalized()

func attack() -> void:
	if has_gun:
		shoot()
	else:
		punch()

func can_engage_with_gun() -> bool:
	if not aggro or not is_instance_valid(arena.player) or not arena.player.alive:
		return false
	if global_position.distance_to(arena.player.global_position) > minf(gun_engage_distance, gun_range):
		return false
	# Use the actual smoothed camera transform: distance alone cannot guarantee
	# visibility near screen edges, while panning, or at different zoom values.
	var screen_position: Vector2 = get_viewport().get_canvas_transform() * global_position
	return get_viewport_rect().grow(-40.0).has_point(screen_position) and arena.has_clear_strike(self, arena.player)

func gun_trace() -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + facing * gun_range, 3, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(query)

func update_aim_guide() -> void:
	var hit: Dictionary = gun_trace()
	aim_end = hit.get("position", global_position + facing * gun_range)

func shoot() -> void:
	if not alive or not has_gun or cooldown > 0.0 or arena.finished:
		return
	if not player_controlled and (arena.enemy_attacks_disabled or not can_engage_with_gun()):
		return
	cooldown = gun_player_cooldown if player_controlled else gun_enemy_cooldown
	shot_flash = 0.12
	body_art.play_attack(true)
	var bullet = BULLET_SCRIPT.new()
	bullet.shooter = self
	bullet.arena = arena
	bullet.direction = facing.normalized()
	bullet.speed = bullet_speed
	bullet.remaining = gun_range
	bullet.damage = gun_damage
	bullet.player_shot = player_controlled
	arena.add_child(bullet)
	bullet.global_position = global_position
	bullet.add_to_group("bullets")
	queue_redraw()

func punch() -> void:
	if not alive or cooldown > 0.0:
		return
	if not player_controlled and arena.enemy_attacks_disabled:
		return
	cooldown = 0.42 if player_controlled else 0.95
	punch_flash = 0.12
	body_art.play_attack(false)
	var effective_punch_range: float = punch_range * global_scale.x
	var damage: float = player_damage if player_controlled else enemy_damage
	for target: ArenaBody in arena.bodies:
		if target == self or not target.alive or target.player_controlled == player_controlled:
			continue
		var offset: Vector2 = target.global_position - global_position
		if is_boss and not player_controlled and not can_boss_melee(target):
			continue
		if offset.length() <= effective_punch_range and facing.dot(offset.normalized()) > 0.35 and arena.has_clear_strike(self, target):
			target.take_damage(damage, self)
			break

func take_damage(amount: float, attacker: ArenaBody) -> void:
	if not alive:
		return
	# Receiving an attack reveals the threat even outside the sensing radius.
	# Enemy friendly fire is blocked by the attack systems before reaching here.
	if amount > 0.0 and not player_controlled and is_instance_valid(attacker) and attacker != self:
		aggro = true
		path_left = 0.0
	health = maxf(0.0, health - amount)
	if amount > 0.0:
		flash_left = damage_flash_seconds
		body_art.hit_left = 0.16
	damaged.emit(self, attacker)
	if health <= 0.0:
		if player_controlled:
			# Lethal damage grants a last-chance window; self-damage extends it.
			if fatal_left < 0.0:
				fatal_left = arena.normal_window
		else:
			die()
	queue_redraw()

func set_controlled(value: bool) -> void:
	player_controlled = value
	velocity = Vector2.ZERO
	aggro = false
	windup_left = 0.0
	route.clear()
	path_left = 0.0
	cooldown = maxf(cooldown, 0.2)
	queue_redraw()

func die() -> void:
	if not alive:
		return
	alive = false
	health = 0.0
	velocity = Vector2.ZERO
	$CollisionShape2D.set_deferred("disabled", true)
	died.emit(self)
	queue_redraw()

func _draw() -> void:
	draw_visuals(self)

# Control changes immediately; possession cues wait for the parasite's arrival.
func has_player_visuals() -> bool:
	if not player_controlled:
		return false
	if is_instance_valid(arena):
		var effect: SwapParasite = arena.swap_parasite
		if is_instance_valid(effect) and effect.active and effect.destination == self:
			return false
	return true

# The focus overlay redraws only these visuals, never a second physics body.
func draw_visuals(canvas: CanvasItem, outline_only: bool = false) -> void:
	if is_instance_valid(arena) and self == arena.player and health <= 0.0:
		var tint := Color.WHITE if outline_only else Color("70efd0")
		if alive:
			DEATH_ICON.heart(canvas, tint, 1.0 + 0.13 * sin(arena.presentation_clock * TAU * 2.0))
		elif arena.death_elapsed >= arena.death_sequence_seconds or int(arena.death_elapsed * 14.0) % 2 == 1:
			DEATH_ICON.skull(canvas, Color.WHITE if outline_only else Color("f05464"))
		elif int(arena.death_elapsed * 28.0) % 2 == 0:
			DEATH_ICON.heart(canvas, tint)
		return
	if not alive:
		body_art.draw(canvas, self, visual_transform(canvas), outline_only)
		return
	if outline_only:
		draw_outline_visuals(canvas)
		return
	var player_visuals: bool = has_player_visuals()
	var tint := Color("70efd0") if player_visuals else Color("d7dee5")
	if not player_visuals and health < max_health:
		tint = Color("efac70")
	tint = damage_tint(tint)
	body_art.draw(canvas, self, visual_transform(canvas))
	if health < max_health and not player_visuals:
		# Wounds remain readable without recoloring the guard's uniform.
		canvas.draw_arc(Vector2.ZERO, 18.0, 0.3, 1.1, 10, Color("efac70"), 2.0, true)
	if shot_flash > 0.0:
		canvas.draw_circle(facing * 34.0, 5.0, Color("efac70"))
	if has_gun and player_visuals:
		var guide: Vector2 = to_local(aim_end)
		for distance: int in range(38, int(guide.length()), 12):
			canvas.draw_circle(guide.normalized() * distance, 1.5, Color(0.44, 0.94, 0.82, 0.7))
	if player_visuals:
		draw_swap_ring(canvas)
	if windup_left > 0.0:
		canvas.draw_arc(Vector2.ZERO, 27.0, facing.angle() - 0.9, facing.angle() + 0.9, 16, Color("efac70"), 4.0)
		if has_gun:
			canvas.draw_line(Vector2.ZERO, to_local(aim_end), Color(0.94, 0.67, 0.44, 0.45), 1.0)
	if punch_flash > 0.0:
		canvas.draw_arc(Vector2.ZERO, punch_range - 8.0, facing.angle() - 0.8, facing.angle() + 0.8, 16, tint, 4.0)
	if is_boss and boss_dash_state == BossDashState.TELEGRAPH:
		draw_line(
			Vector2.ZERO,
			boss_dash_direction * 300.0,
			Color.RED,
			5.0
		)
	canvas.draw_rect(Rect2(-20, -32, 40, 4), Color("293943"))
	canvas.draw_rect(Rect2(-20, -32, 40 * health / max_health, 4), tint)
	if not player_controlled and alert_elapsed >= 0.0:
		draw_alert(canvas)
	if fatal_left >= 0.0:
		canvas.draw_arc(Vector2.ZERO, 25.0, 0, TAU, 32, Color("efac70"), 2.0)
	var key_count: int = 0
	for key_id: int in range(3):
		if key_mask & (1 << key_id):
			LevelKey.draw_icon(canvas, Vector2(-9, -49 - key_count * 19), key_id, 0.8)
			var font: Font = ThemeDB.fallback_font
			canvas.draw_string(font, Vector2(-5, -57 - key_count * 19), ["α", "β", "γ"][key_id], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, LevelKey.COLORS[key_id])
			key_count += 1

func draw_alert(canvas: CanvasItem) -> void:
	var entry: float = clampf(alert_elapsed / 0.28, 0.0, 1.0)
	var exit: float = clampf((alert_elapsed - 0.85) / 0.25, 0.0, 1.0)
	# An overshooting spring gives the mark a quick bounce into place.
	var bounce: float = 1.0 - exp(-7.0 * entry) * cos(entry * 12.0)
	var height: float = lerpf(-50.0, -42.0, bounce) - exit * exit * 8.0
	var color := Color("efac70", (1.0 - exit) * minf(entry * 3.0, 1.0))
	canvas.draw_line(Vector2(0, height - 9), Vector2(0, height + 1), color, 3.5, true)
	canvas.draw_circle(Vector2(0, height + 7), 2.0, color)

func draw_swap_ring(canvas: CanvasItem) -> void:
	var grey := Color("647078")
	var cyan := Color("70efd0")
	var radius: float = 21.0
	var ready_mix: float = 0.0
	var progress: float = 0.0
	if is_instance_valid(arena):
		ready_mix = arena.swap_ring_ready_mix
		if arena.swap_ring_pulse_left > 0.0:
			var phase: float = 1.0 - arena.swap_ring_pulse_left / arena.SWAP_RING_PULSE
			radius += sin(phase * PI) * 5.0
		if arena.swap_recovery_left > 0.0:
			progress = clampf(1.0 - arena.swap_recovery_left / maxf(arena.swap_recovery_seconds, 0.001), 0.0, 1.0)
	canvas.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 64, grey.lerp(cyan, ready_mix), 2.5, true)
	if progress > 0.0:
		# Canvas Y increases downward: positive angles fill clockwise from noon.
		canvas.draw_arc(Vector2.ZERO, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 64, cyan, 2.5, true)

func draw_outline_visuals(canvas: CanvasItem) -> void:
	body_art.draw(canvas, self, visual_transform(canvas), true)
	if has_player_visuals():
		canvas.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 48, Color.WHITE, 1.0, true)
	canvas.draw_rect(Rect2(-20, -32, 40, 4), Color.BLACK)
	canvas.draw_rect(Rect2(-20, -32, 40, 4), Color.WHITE, false, 1.0)
	canvas.draw_rect(Rect2(-20, -32, 40 * health / max_health, 4), Color.WHITE, false, 1.0)

func visual_transform(canvas: CanvasItem) -> Transform2D:
	return Transform2D.IDENTITY if canvas == self else get_viewport().get_canvas_transform() * global_transform
