extends Node2D

signal restart_requested
signal level_loaded

const LEVELS: Array[String] = ["res://scenes/levels/level_1.tscn", "res://scenes/levels/level_2.tscn", "res://scenes/levels/level_3.tscn", "res://scenes/levels/level_boss.tscn"]
const DEPOT_SCENERY = preload("res://scripts/depot_scenery.gd")
var scenery: DepotScenery
@export var level_scenes: Array[PackedScene] = [preload(LEVELS[0]), preload(LEVELS[1]), preload(LEVELS[2]), preload(LEVELS[3])]
var level_index: int = 0
var advancing: bool = false
var advance_timer: Timer

@export var normal_window: float = 1.1
@export var emergency_window: float = 3.0
@export var normal_range: float = 180.0
@export var emergency_range: float = 240.0
@export_range(0.0, 15.0, 0.5) var swap_recovery_seconds: float = 9.0
@export_range(0.25, 0.99, 0.05) var carrier_possession_health: float = 0.75
@export_range(1.0, 100.0, 1.0) var self_damage_amount: float = 4.0
@export_range(0.05, 1.0, 0.05) var swap_time_scale: float = 0.25
@export_range(0.05, 1.0, 0.05) var slow_transition_seconds: float = 0.3
@export_range(0.0, 160.0, 1.0) var minimum_enemy_distance: float = 64.0
@export_range(0.0, 0.85, 0.05) var swap_dim_strength: float = 0.6
@export_range(0.05, 1.0, 0.05) var clear_fade_seconds: float = 0.22
@export_range(1.0, 8.0, 0.25) var clear_hold_seconds: float = 3.5
@export_range(0.05, 1.0, 0.05) var clear_to_black_seconds: float = 0.35
@export_range(0.05, 1.0, 0.05) var level_reveal_seconds: float = 0.45

var bodies: Array[ArenaBody] = []
var player: ArenaBody
var selected: ArenaBody
var wheel_selection: bool = false
var targeting_slowed: bool = false
var speed_tween: Tween
var swap_left: float = 0.0
var swap_recovery_left: float = 0.0
var swap_ring_ready_mix: float = 1.0
var swap_ring_pulse_left: float = 0.0
var swap_ring_was_ready: bool = true
const SWAP_RING_FADE: float = 0.16
const SWAP_RING_PULSE: float = 0.32
@export var death_sequence_seconds: float = 1.3
var presentation_clock: float = 0.0
var death_elapsed: float = -1.0
var level_bounds := Rect2(40, 136, 1072, 520)
var emergency: bool = false
var finished: bool = false
var level_cleared: bool = false
var enemy_motion_frozen: bool = false
var enemy_attacks_disabled: bool = false
var wall_rects: Array[Rect2] = []
var normal_wall_rects: Array[Rect2] = []
var sealed_wall_rects: Array[Rect2] = []
var swap_blockers: Array[Rect2] = []
var gates: Array[KeyGate] = []
var opened_keys: int = 0
var level_exit: LevelExit
var level_entry_body: PackedScene
var level_entry_health: float = 100.0
var grid := AStarGrid2D.new()
@onready var swap_parasite: SwapParasite = $SwapFocus/Parasite
@export var hp_drain_per_second: float = 2.0

@export_group("Boss Ejection")
@export var heart_body_scene: PackedScene
@export var boss_ejection_force: float = 500.0
@export var boss_ejection_duration: float = 0.35

@export_group("Enemy Spawner")
@export var enemy_scene: PackedScene
@export var spawn_interval: float = 5.0
@export var max_spawned_enemies: int = 4
@export var spawn_radius: float = 400.0

var boss_active: bool = false
var boss_reinforcements_spawned: int = 0
var boss: ArenaBody = null
var spawn_timer: Timer

var boss_possession_left: float = 0.0
var ejected_boss: ArenaBody = null

func _ready() -> void:
	setup_input()
	scenery = DEPOT_SCENERY.new()
	scenery.name = "DepotScenery"
	scenery.arena = self
	add_child(scenery)
	level_loaded.connect(scenery.rebuild)
	Music.start_gameplay()
	advance_timer = Timer.new()
	advance_timer.one_shot = true
	advance_timer.ignore_time_scale = true
	advance_timer.timeout.connect(_advance_level)
	add_child(advance_timer)
	spawn_timer = Timer.new()
	spawn_timer.wait_time = spawn_interval
	spawn_timer.one_shot = false
	spawn_timer.timeout.connect(spawn_enemy)
	add_child(spawn_timer)
	load_level(0)

func load_level(index: int) -> void:
	swap_parasite.cancel()
	advance_timer.stop()
	var survivor: ArenaBody = player
	if is_instance_valid(survivor):
		survivor.get_parent().remove_child(survivor)
	for node_name: String in ["Walls", "SealedWalls", "Gates", "Exit", "Bodies"]:
		var previous: Node = get_node_or_null(node_name)
		if previous != null:
			remove_child(previous)
			previous.queue_free()
	for bullet: Node in get_tree().get_nodes_in_group("bullets"):
		if bullet.get_parent() == self:
			bullet.queue_free()
	var layout: Node2D = level_scenes[index].instantiate()
	level_bounds = layout.get_meta("level_bounds", Rect2(40, 136, 1072, 520))
	for descendant: Node in layout.find_children("*", "", true, false):
		descendant.owner = null
	for child: Node in layout.get_children():
		layout.remove_child(child)
		add_child(child)
	layout.free()
	if is_instance_valid(survivor):
		var spawn: ArenaBody = $Bodies/PlayerBody
		survivor.position = spawn.position
		$Bodies.remove_child(spawn)
		spawn.free()
		$Bodies.add_child(survivor)
		survivor.velocity = Vector2.ZERO
		survivor.windup_left = 0.0
		survivor.cooldown = 0.0
		# Keys and gates belong to the current level, unlike health and weapons.
		survivor.key_mask = 0
	level_index = index
	finished = false
	death_elapsed = -1.0
	presentation_clock = 0.0
	level_cleared = false
	advancing = false
	swap_left = 0.0
	swap_recovery_left = 0.0
	swap_ring_ready_mix = 1.0
	swap_ring_pulse_left = 0.0
	swap_ring_was_ready = true
	selected = null
	wheel_selection = false
	emergency = false
	boss_possession_left = 0.0
	ejected_boss = null
	stop_boss_encounter()
	boss = null
	bodies.clear()
	normal_wall_rects.clear()
	sealed_wall_rects.clear()
	gates.clear()
	opened_keys = 0
	$HUD/Outcome.text = ""
	for child: Node in $Bodies.get_children():
		var body := child as ArenaBody
		bodies.append(body)
		body.arena = self
		if body.is_boss:
			start_boss_encounter(body)
		if not body.damaged.is_connected(_on_body_damaged):
			body.damaged.connect(_on_body_damaged)
			body.died.connect(_on_body_died)
		if body.player_controlled:
			player = body
	for node: Node in $Walls.get_children():
		var collider := node as CollisionShape2D
		var shape := collider.shape as RectangleShape2D
		normal_wall_rects.append(Rect2(collider.global_position - shape.size / 2.0, shape.size))
	var sealed_walls: Node = get_node_or_null("SealedWalls")
	if sealed_walls != null:
		for node: Node in sealed_walls.get_children():
			var collider := node as CollisionShape2D
			var shape := collider.shape as RectangleShape2D
			sealed_wall_rects.append(Rect2(collider.global_position - shape.size / 2.0, shape.size))
	var gate_container: Node = get_node_or_null("Gates")
	if gate_container != null:
		for gate: KeyGate in gate_container.get_children():
			gates.append(gate)
			gate.unlocked.connect(_on_gate_unlocked)
	level_exit = get_node_or_null("Exit") as LevelExit
	# Layout extraction clears ownership. PackedScene only saves owned children,
	# so restore the body's descendants before capturing its retry checkpoint.
	# Otherwise the revived CharacterBody2D has no CollisionShape2D at all.
	for descendant: Node in player.find_children("*", "", true, false):
		descendant.owner = player
	level_entry_body = PackedScene.new()
	level_entry_body.pack(player)
	level_entry_health = player.health
	update_exit_lock()
	rebuild_navigation()
	update_targeting_speed()
	$PlayerCamera.snap_to_player()
	$HUD/Outcome.reveal_level()
	level_loaded.emit()
	queue_redraw()

func restart_level() -> void:
	# Restore the body as it entered this level, rather than its fatal state.
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	targeting_slowed = false
	Engine.time_scale = 1.0
	var checkpoint: PackedScene = level_entry_body
	var entry_health: float = level_entry_health
	var old_player: ArenaBody = player
	player = checkpoint.instantiate() as ArenaBody
	$Bodies.add_child(player)
	player.health = entry_health
	old_player.queue_free()
	load_level(level_index)
	Music.start_gameplay()
	Music.pitch_scale = 1.0

func rebuild_navigation() -> void:
	wall_rects.assign(normal_wall_rects + sealed_wall_rects)
	swap_blockers.assign(sealed_wall_rects)
	for gate: KeyGate in gates:
		if not gate.opened:
			wall_rects.append(gate.world_rect())
			swap_blockers.append(gate.world_rect())
	var first_cell := Vector2i((level_bounds.position / 32.0).floor())
	var end_cell := Vector2i((level_bounds.end / 32.0).ceil())
	grid.region = Rect2i(first_cell, end_cell - first_cell)
	grid.cell_size = Vector2(32, 32)
	grid.offset = Vector2(16, 16)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for x: int in range(first_cell.x, end_cell.x):
		for y: int in range(first_cell.y, end_cell.y):
			var point := Vector2(x * 32 + 16, y * 32 + 16)
			var blocked: bool = not level_bounds.grow(-16.0).has_point(point)
			for wall: Rect2 in wall_rects:
				if wall.grow(16.0).has_point(point):
					blocked = true
			grid.set_point_solid(Vector2i(x, y), blocked)
	for body: ArenaBody in bodies:
		body.route.clear()
		body.path_left = 0.0

func start_boss_encounter(boss_body: ArenaBody) -> void:
	boss = boss_body
	boss_active = true
	boss_reinforcements_spawned = 0
	spawn_timer.start()

func stop_boss_encounter() -> void:
	boss_active = false
	spawn_timer.stop()

func spawn_enemy() -> void:
	if not boss_active or not is_instance_valid(boss):
		return
	if not boss.alive:
		stop_boss_encounter()
		return
	var alive_enemies := 0
	for body in bodies:
		if is_instance_valid(body) and body.alive and not body.is_boss and not body.player_controlled:
			alive_enemies += 1
	if alive_enemies >= max_spawned_enemies:
		return
	# The court has cover and real boundaries now. Choose a clear, connected
	# landing before instantiating; never create reinforcements inside an island
	# or outside the arena when the boss approaches an edge.
	var spawn_position := Vector2.ZERO
	var found_position: bool = false
	var first_angle: float = randf() * TAU
	for attempt: int in range(24):
		var angle: float = first_angle + attempt * TAU / 24.0
		var candidate: Vector2 = boss.global_position + Vector2.from_angle(angle) * spawn_radius
		if not level_bounds.grow(-32.0).has_point(candidate):
			continue
		var blocked: bool = false
		for wall: Rect2 in wall_rects:
			if wall.grow(24.0).has_point(candidate):
				blocked = true
				break
		for body: ArenaBody in bodies:
			if body.alive and candidate.distance_to(body.global_position) < maxf(minimum_enemy_distance, 48.0):
				blocked = true
				break
		if blocked or find_route(boss.global_position, candidate).is_empty():
			continue
		spawn_position = candidate
		found_position = true
		break
	if not found_position:
		return
	var enemy := enemy_scene.instantiate() as ArenaBody
	if enemy == null:
		return
	# Alternate successful arrivals so every pair includes a possessable gunner.
	# Failed landings and the population cap must not advance the sequence.
	enemy.has_gun = boss_reinforcements_spawned % 2 == 1
	$Bodies.add_child(enemy)
	enemy.global_position = spawn_position
	enemy.arena = self
	enemy.damaged.connect(_on_body_damaged)
	enemy.died.connect(_on_body_died)
	bodies.append(enemy)
	boss_reinforcements_spawned += 1

func _on_gate_unlocked(gate: KeyGate) -> void:
	opened_keys |= 1 << gate.key_id
	rebuild_navigation()
	update_exit_lock()
	select_target()
	update_targeting_speed()
	queue_redraw()

func update_exit_lock() -> void:
	if is_instance_valid(level_exit):
		var unlocked: bool = not boss.alive if is_instance_valid(boss) else opened_keys == LevelKey.ALL
		level_exit.set_active(unlocked)

func _physics_process(_delta: float) -> void:
	update_objectives()
	if not finished and is_instance_valid(player) and player.alive and player.health > 0.0:
		player.health = maxf(0.0, player.health - hp_drain_per_second * _delta)
		player.queue_redraw()
		
		if not finished and is_instance_valid(player) and player.is_boss:
			boss_possession_left = maxf(0.0, boss_possession_left - _delta)
			if boss_possession_left <= 0.0:
				eject_from_boss()

		if player.health <= 0.0:
			player.fatal_left = normal_window
			if swap_left <= 0.0:
				swap_left = normal_window
			select_target()
			update_targeting_speed()

func can_player_attack() -> bool:
	return true

func update_objectives() -> void:
	if finished or not is_instance_valid(player) or not player.alive or player.health <= 0.0:
		return
	for gate: KeyGate in gates:
		if gate.can_reach(player) and has_clear_swap_path(player.global_position, gate.global_position, gate):
			gate.try_unlock(player)
	if is_instance_valid(level_exit) and level_exit.active and level_exit.contains_body(player):
		clear_level()

func has_clear_swap_path(start: Vector2, end: Vector2, ignored_gate: KeyGate = null) -> bool:
	# Test only sealed geometry. Ordinary cover deliberately remains permeable.
	for wall: Rect2 in sealed_wall_rects:
		if segment_crosses_rect(start, end, wall):
			return false
	for gate: KeyGate in gates:
		if gate != ignored_gate and not gate.opened and segment_crosses_rect(start, end, gate.world_rect()):
			return false
	return true

func segment_crosses_rect(start: Vector2, end: Vector2, rect: Rect2) -> bool:
	if rect.has_point(start) or rect.has_point(end):
		return true
	var corners := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position])
	for edge: int in range(4):
		if Geometry2D.segment_intersects_segment(start, end, corners[edge], corners[edge + 1]) != null:
			return true
	return false

func _advance_level() -> void:
	if advancing and is_instance_valid(player) and player.alive:
		load_level(level_index + 1)

func setup_input() -> void:
	var keys: Dictionary = {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"punch": [KEY_SPACE], "swap": [KEY_E], "self_damage": [KEY_Q], "restart": [KEY_R],
		"toggle_enemy_motion": [KEY_L], "toggle_enemy_attacks": [KEY_K]
	}
	for action: String in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for key: int in keys[action]:
				var event := InputEventKey.new()
				event.physical_keycode = key
				InputMap.action_add_event(action, event)
	for action: String in ["punch", "swap"]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT if action == "punch" else MOUSE_BUTTON_RIGHT
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("restart"):
		if restart_requested.has_connections():
			restart_requested.emit()
		else:
			if finished and not level_cleared:
				restart_level()
			else:
				get_tree().reload_current_scene()
		return
	if finished:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cycle_target(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cycle_target(-1)
	if event.is_action_pressed("toggle_enemy_motion"):
		enemy_motion_frozen = not enemy_motion_frozen
	if event.is_action_pressed("toggle_enemy_attacks"):
		enemy_attacks_disabled = not enemy_attacks_disabled
		if enemy_attacks_disabled:
			for body: ArenaBody in bodies:
				if not body.player_controlled:
					body.windup_left = 0.0
					body.punch_flash = 0.0
					body.shot_flash = 0.0
	if event.is_action_pressed("self_damage"):
		inflict_self_damage()
	if event.is_action_pressed("swap"):
		select_target()
		swap_to(selected)

func _process(delta: float) -> void:
	# Death presentation uses real time and inherits the arena's pause behavior.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	presentation_clock += real_delta
	if death_elapsed >= 0.0:
		var before: float = death_elapsed
		death_elapsed += real_delta
		if before < death_sequence_seconds and death_elapsed >= death_sequence_seconds:
			$HUD/Outcome.show_game_over()
	if not finished:
		swap_recovery_left = maxf(0.0, swap_recovery_left - delta)
		swap_left = maxf(0.0, swap_left - delta)
		select_target()
	update_swap_ring(delta)
	update_targeting_speed()
	queue_redraw()

func can_activate_swap() -> bool:
	return not finished and is_instance_valid(player) and player.alive and player.fatal_left < 0.0 and swap_left <= 0.0 and swap_recovery_left <= 0.0

func update_swap_ring(delta: float) -> void:
	# Ring fades and the heartbeat use real time; the fill reads the existing
	# simulation-time recovery directly, so pauses and slow motion stay in sync.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	var ready: bool = can_activate_swap()
	swap_ring_pulse_left = maxf(0.0, swap_ring_pulse_left - real_delta)
	if ready and not swap_ring_was_ready:
		swap_ring_pulse_left = SWAP_RING_PULSE
	swap_ring_was_ready = ready
	swap_ring_ready_mix = move_toward(swap_ring_ready_mix, 1.0 if ready else 0.0, real_delta / SWAP_RING_FADE)
	if is_instance_valid(player):
		player.queue_redraw()

func inflict_self_damage() -> bool:
	if not can_activate_swap():
		return false
	player.take_damage(self_damage_amount, null)
	if player.health <= 0.0:
		player.fatal_left = emergency_window
	emergency = true
	swap_left = emergency_window
	select_target()
	update_targeting_speed()
	return true

func _on_body_damaged(body: ArenaBody, attacker: ArenaBody) -> void:
	# Zero HP always grants the body its last-chance escape, even in recovery.
	if body == player and body.health <= 0.0 and body.alive and not finished:
		if swap_left <= 0.0:
			swap_left = body.fatal_left if body.fatal_left >= 0.0 else normal_window
		select_target()
		update_targeting_speed()
		return
	# Nonlethal hits during recovery must not activate any swap presentation.
	if swap_recovery_left > 0.0:
		return
	if body == player and attacker != null and not finished:
		# Enemy hits cannot shorten or downgrade an existing emergency window.
		if swap_left <= 0.0 or not emergency:
			emergency = false
			swap_left = normal_window
		select_target()
		update_targeting_speed()

func is_swap_window_open() -> bool:
	if finished or not is_instance_valid(player) or not player.alive:
		return false
	return player.health <= 0.0 or (swap_left > 0.0 and swap_recovery_left <= 0.0)

func can_swap(target: ArenaBody) -> bool:
	if not is_swap_window_open() or not is_instance_valid(target):
		return false
	if target == player or not target.alive or target.health <= 0.0:
		return false
	if target == ejected_boss:
		return false
	if target.key_mask != 0 and target.health > target.max_health * carrier_possession_health:
		return false
	var reach: float = emergency_range if emergency else normal_range
	return player.global_position.distance_to(target.global_position) <= reach and has_clear_swap_path(player.global_position, target.global_position)

func swap_to(target: ArenaBody) -> bool:
	if not can_swap(target):
		return false
	var old_body: ArenaBody = player
	if target.health >= target.max_health and not target.is_boss:
		target.health = target.max_health * 0.5
	if target.is_boss:
		target.health = clamp(target.health - target.max_health * 0.1, target.max_health * 0.1, target.max_health)
		target.reset_boss_dash()
	old_body.set_controlled(false)
	target.set_controlled(true)
	player = target
	boss_possession_left = target.boss_possession_duration if target.is_boss else 0.0
	if is_instance_valid(ejected_boss) and target != ejected_boss:
		ejected_boss = null
	swap_recovery_left = swap_recovery_seconds
	# A zero-health vacated body expires immediately; positive-health wounds persist.
	if old_body.health <= 0.0:
		old_body.die()
	swap_parasite.start(old_body.global_position, target)
	$PlayerCamera.follow_parasite(swap_parasite)
	swap_left = 0.0
	emergency = false
	selected = null
	wheel_selection = false
	update_targeting_speed()
	return true

func eligible_targets() -> Array[ArenaBody]:
	# Scene order stays stable as bodies move past one another in a crowd.
	var targets: Array[ArenaBody] = []
	for body: ArenaBody in bodies:
		if can_swap(body):
			targets.append(body)
	return targets

func cycle_target(direction: int) -> void:
	var targets: Array[ArenaBody] = eligible_targets()
	if targets.is_empty():
		selected = null
		wheel_selection = false
		return
	select_target()
	var index: int = targets.find(selected)
	selected = targets[posmod(index + direction, targets.size())]
	wheel_selection = true

func select_target() -> void:
	# Scrolling locks the choice: cursor motion and confirmation must not replace it.
	if wheel_selection and can_swap(selected):
		return
	wheel_selection = false
	selected = null
	var nearest: float = INF
	for body: ArenaBody in bodies:
		if not can_swap(body):
			continue
		var distance: float = body.global_position.distance_squared_to(get_global_mouse_position())
		if distance < nearest:
			nearest = distance
			selected = body

func eject_from_boss() -> void:
	if not is_instance_valid(player) or not player.is_boss:
		return

	var boss: ArenaBody = player
	var eject_direction: Vector2 = boss.facing.normalized()
	ejected_boss = boss

	if eject_direction.is_zero_approx():
		eject_direction = Vector2.RIGHT

	# Spawn a separate heart body.
	var heart := heart_body_scene.instantiate() as ArenaBody
	if heart == null:
		push_error("Heart body scene must contain an ArenaBody.")
		return
	
	# Return the boss to enemy control.
	boss.set_controlled(false)

	$Bodies.add_child(heart)
	heart.damaged.connect(_on_body_damaged)
	heart.died.connect(_on_body_died)

	heart.arena = self
	heart.global_position = boss.global_position + eject_direction * 20.0
	heart.health = 0.0
	heart.alive = true
	heart.fatal_left = emergency_window
	heart.set_controlled(true)

	# Transfer player control to the heart.
	player = heart
	bodies.append(heart)

	# Launch the heart away from the boss.
	heart.start_ejection(
		eject_direction,
		boss_ejection_force,
		boss_ejection_duration
	)

	# Activate the emergency swap window.
	boss_possession_left = 0.0
	emergency = true
	swap_left = emergency_window
	swap_recovery_left = 0.0

	selected = null
	wheel_selection = false

	update_targeting_speed()
	queue_redraw()

func update_targeting_speed() -> void:
	var should_slow: bool = not finished and not eligible_targets().is_empty()
	if should_slow == targeting_slowed:
		return
	targeting_slowed = should_slow
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	# Real-time duration keeps entry and exit equally smooth despite changing delta.
	speed_tween = create_tween().set_ignore_time_scale(true)
	speed_tween.tween_property(Engine, "time_scale", swap_time_scale if targeting_slowed else 1.0, slow_transition_seconds).set_trans(Tween.TRANS_LINEAR)

func _exit_tree() -> void:
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	Engine.time_scale = 1.0

func has_clear_strike(source: ArenaBody, target: ArenaBody) -> bool:
	var query := PhysicsRayQueryParameters2D.create(source.global_position, target.global_position, 1)
	return get_world_2d().direct_space_state.intersect_ray(query).is_empty()

func find_route(start: Vector2, finish: Vector2) -> PackedVector2Array:
	var from_cell: Vector2i = nearest_walkable(start)
	var to_cell: Vector2i = nearest_walkable(finish)
	if from_cell.x < 0 or to_cell.x < 0:
		return PackedVector2Array()
	var path: PackedVector2Array = grid.get_point_path(from_cell, to_cell)
	if path.size() > 1:
		path.remove_at(0)
	elif from_cell == to_cell:
		return PackedVector2Array([finish])
	return path

func nearest_walkable(point: Vector2) -> Vector2i:
	var cell := Vector2i((point / 32.0).floor())
	var best := Vector2i(-1, -1)
	var distance: float = INF
	for x: int in range(cell.x - 2, cell.x + 3):
		for y: int in range(cell.y - 2, cell.y + 3):
			var candidate := Vector2i(x, y)
			if not grid.is_in_boundsv(candidate) or grid.is_point_solid(candidate):
				continue
			var candidate_distance: float = point.distance_squared_to(grid.get_point_position(candidate))
			if candidate_distance < distance:
				distance = candidate_distance
				best = candidate
	return best

func _on_body_died(body: ArenaBody) -> void:
	if finished:
		return
	if body == player:
		swap_parasite.cancel()
		finished = true
		death_elapsed = 0.0
		swap_left = 0.0
		selected = null
		wheel_selection = false
		Music.start_game_over()
	elif body.key_mask != 0 and is_instance_valid(player) and player.alive:
		# Even an abandoned carrier's fatal countdown must not destroy a level key.
		player.key_mask |= body.key_mask
		body.key_mask = 0
		player.queue_redraw()
	select_target()
	update_targeting_speed()
	
	if body == boss:
		stop_boss_encounter()
		update_exit_lock()

func clear_level() -> void:
	if finished:
		return
	swap_parasite.cancel()
	finished = true
	level_cleared = true
	advancing = level_index < level_scenes.size() - 1
	swap_left = 0.0
	selected = null
	wheel_selection = false
	emergency = false
	$HUD/Outcome.text = "CLEARED"
	$HUD/Outcome.show_clear(advancing)
	if advancing:
		# Presentation durations use real time, but still stop during an explicit pause.
		advance_timer.start(clear_fade_seconds + clear_hold_seconds + clear_to_black_seconds)
	update_targeting_speed()

func hostile_count() -> int:
	var count: int = 0
	for body: ArenaBody in bodies:
		if body.alive and body != player:
			count += 1
	return count

func _draw() -> void:
	if not is_instance_valid(player) or finished:
		return
	if is_swap_window_open():
		var reach: float = emergency_range if emergency else normal_range
		draw_arc(player.position, reach, 0.0, TAU, 96, Color(0.44, 0.94, 0.82, 0.22), 2.0)
		for body: ArenaBody in bodies:
			if can_swap(body):
				draw_arc(body.position, 30.0, 0.0, TAU, 32, Color("70efd0"), 2.0)
	if is_instance_valid(selected):
		draw_line(player.position, selected.position, Color(0.44, 0.94, 0.82, 0.45), 2.0)
		draw_arc(selected.position, 35.0, 0.0, TAU, 32, Color.WHITE, 3.0)
