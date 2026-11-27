class_name ArenaBody
extends CharacterBody2D

signal damaged(body: ArenaBody, attacker: ArenaBody)
signal died(body: ArenaBody)

@export var max_health: float = 100.0
@export var player_controlled: bool = false
@export var player_speed: float = 230.0
@export var enemy_speed: float = 110.0
@export var punch_range: float = 68.0
@export var player_damage: float = 34.0
@export var enemy_damage: float = 20.0
@export var enemy_windup: float = 0.42

var health: float = 100.0
var alive: bool = true
# Fatal time belongs to the body, never its occupant. All timers use game delta.
var fatal_left: float = -1.0
var facing: Vector2 = Vector2.RIGHT
var cooldown: float = 0.0
var windup_left: float = 0.0
var flash_left: float = 0.0
var punch_flash: float = 0.0
var path_left: float = 0.0
var route: PackedVector2Array = PackedVector2Array()
var arena: Node2D

func _ready() -> void:
	health = max_health

func _physics_process(delta: float) -> void:
	if not alive or arena == null or arena.finished:
		return
	flash_left = maxf(0.0, flash_left - delta)
	punch_flash = maxf(0.0, punch_flash - delta)
	cooldown = maxf(0.0, cooldown - delta)
	if fatal_left >= 0.0:
		fatal_left -= delta
		if fatal_left <= 0.0:
			die()
			return
	if player_controlled:
		facing = global_position.direction_to(get_global_mouse_position())
		velocity = Input.get_vector("move_left", "move_right", "move_up", "move_down") * player_speed
		if Input.is_action_pressed("punch") and cooldown <= 0.0:
			punch()
	else:
		update_enemy(delta)
	move_and_slide()
	queue_redraw()

func update_enemy(delta: float) -> void:
	velocity = Vector2.ZERO
	var target: ArenaBody = arena.player
	if not is_instance_valid(target) or not target.alive:
		return
	if arena.enemy_attacks_disabled:
		windup_left = 0.0
	if windup_left > 0.0:
		windup_left -= delta
		if windup_left <= 0.0:
			punch()
		return
	facing = global_position.direction_to(target.global_position)
	if not arena.enemy_attacks_disabled and global_position.distance_to(target.global_position) < punch_range - 8.0 and arena.has_clear_strike(self, target):
		if cooldown <= 0.0:
			windup_left = enemy_windup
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

func punch() -> void:
	if not alive or cooldown > 0.0:
		return
	if not player_controlled and arena.enemy_attacks_disabled:
		return
	cooldown = 0.42 if player_controlled else 0.95
	punch_flash = 0.12
	var damage: float = player_damage if player_controlled else enemy_damage
	for target: ArenaBody in arena.bodies:
		if target == self or not target.alive or target.player_controlled == player_controlled:
			continue
		var offset: Vector2 = target.global_position - global_position
		if offset.length() <= punch_range and facing.dot(offset.normalized()) > 0.35 and arena.has_clear_strike(self, target):
			target.take_damage(damage, self)
			break

func take_damage(amount: float, attacker: ArenaBody) -> void:
	if not alive:
		return
	health = maxf(0.0, health - amount)
	flash_left = 0.16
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
	if not alive:
		draw_line(Vector2(-8, -8), Vector2(8, 8), Color("43505a"), 3.0)
		draw_line(Vector2(8, -8), Vector2(-8, 8), Color("43505a"), 3.0)
		return
	var tint := Color("70efd0") if player_controlled else Color("d7dee5")
	if not player_controlled and health < max_health:
		tint = Color("efac70")
	if flash_left > 0.0:
		tint = Color.WHITE
	draw_circle(Vector2.ZERO, 15.0, tint)
	draw_line(facing * 9.0, facing * 23.0, Color("14232b"), 5.0)
	if player_controlled:
		draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 32, tint, 2.0)
	if windup_left > 0.0:
		draw_arc(Vector2.ZERO, 27.0, facing.angle() - 0.9, facing.angle() + 0.9, 16, Color("efac70"), 4.0)
	if punch_flash > 0.0:
		draw_arc(Vector2.ZERO, punch_range - 8.0, facing.angle() - 0.8, facing.angle() + 0.8, 16, tint, 4.0)
	draw_rect(Rect2(-20, -32, 40, 4), Color("293943"))
	draw_rect(Rect2(-20, -32, 40 * health / max_health, 4), tint)
	if fatal_left >= 0.0:
		draw_arc(Vector2.ZERO, 25.0, 0, TAU, 32, Color("efac70"), 2.0)
