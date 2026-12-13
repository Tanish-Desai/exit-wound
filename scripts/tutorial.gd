extends "res://scripts/arena.gd"
## Isolated practice using the real Arena/Body rules. Instruction intermissions
## freeze simulation; active drills use normal simulation time, costs and ranges.

signal tutorial_finished

const BODY: PackedScene = preload("res://scenes/body.tscn")
enum Lesson { MOVE, PUNCH, HIT_SWAP, RECOVERY, GUN, WALL_SWAP, BLOCKERS, CARRIER,
	RED_GATE, KILL_CARRIER, BLUE_GATE, YELLOW_GATE, LAST_CHANCE, BOSS_DODGE, BOSS_ESCAPE, EXIT }
const LESSONS: Array[Dictionary] = [
	{
		"title": "01 / Someone else's shoes",
		"explanation": "You are the cyan occupant inside a body. WASD / arrows move; the mouse aims. Bodies lose 2 HP each second, so keep finding new hosts. Esc pauses and opens Controls.",
		"task": "Walk to the cyan floor beacon. Watch your HP fall while you move.",
		"success": "Your ring is cyan when Q is ready. This is a practice space; each new drill restores its starting bodies."
	},
	{
		"title": "02 / Fists first",
		"explanation": "Aim at the marked guard, get close and hold LMB / Space to punch. Orange wounds mean a body is tainted. Direct attacks can kill. This sparring guard waits for you.",
		"task": "Defeat the marked guard with your fists.",
		"success": "A punch deals 34 HP. Three punches defeat a 100-HP guard. Weapons belong to bodies, so killing a gunner won't give you their gun."
	},
	{
		"title": "03 / Take a hit, find a host",
		"explanation": "Let the nearby guard punch you. A hit opens a 1.1-second, 180-px swap window. Aim at the wounded gunner and press RMB / E. Mint rings are eligible; white marks your selection.",
		"task": "Take one punch, then swap into the marked wounded gunner.",
		"success": "You kept the gunner's 75 HP and gun. The enemy now occupies your wounded old body. Health, weapons and keys stay with bodies, not occupants."
	},
	{
		"title": "04 / Let the ring recharge",
		"explanation": "One window allows one swap. Each swap starts 9 simulation seconds of recovery: Q, swaps and hit-triggered windows are blocked while you have HP. Cyan fills clockwise; the ring pulses when ready.",
		"task": "Wait for the ring to turn cyan again. Watch this body's HP drain.",
		"success": "Ready again. Recovery, bullets and swap/fatal timers all follow simulation time. Esc pauses them. Grey means activation is unavailable."
	},
	{
		"title": "05 / Borrowed firepower",
		"explanation": "A gunner body moves slower but has unlimited ammo. Aim with the dotted guide; hold LMB / Space to shoot. Shots stop at the first wall/body or 500 px. Enemy aim turns slowly: sidestep its windup and moving bullets.",
		"task": "Defeat the marked gunner with your gun. Keep moving to dodge.",
		"success": "Your gun fires 25-HP bullets. Enemies spot you in sensing range with clear sight; ! means alerted. Alerted enemies pursue, and damaging a distant enemy also alerts it."
	},
	{
		"title": "06 / Through the wall",
		"explanation": "Q costs 4 HP for a 3-second, 240-px window. Ordinary cover blocks walking and bullets, but swaps pass through. Scroll to cycle targets; your wheel choice stays locked. A full-health non-carrier enters at 50% HP.",
		"task": "Press Q, scroll to the healthy gunner behind the grey wall, then RMB / E.",
		"success": "You crossed ordinary cover and inherited its gun at 50 HP. With eligible targets, time slows to 25%, the screen dims and the camera widens. Q cannot be repeated inside an open window."
	},
	{
		"title": "07 / Some walls say no",
		"explanation": "Violet sealed walls and closed colored gates block swaps as well as sight, bullets and movement. Cloudy grain hides the other side. Targets behind them are excluded, even when within Q range.",
		"task": "Press Q then RMB / E to test the blocked host. Then walk to the beacon.",
		"success": "No legal host means no slow motion. Let the window expire or move to an eligible target. Sealed barriers need a route around or a matching gate key."
	},
	{
		"title": "08 / Borrow the red key",
		"explanation": "Colored key symbols belong to carriers' bodies. Carriers must be at 75% HP or less to possess, in every window. Punch the red carrier once, release attack, then Q and swap into it.",
		"task": "Wound and possess the red key carrier. Don't kill it in this drill.",
		"success": "You now occupy the red carrier and can use its key. Swapping away would leave that key on this body. A wounded target keeps its existing HP."
	},
	{
		"title": "09 / Open the red gate",
		"explanation": "Walk close to a matching gate while carrying its key. It opens automatically, consumes that key and stays open for this level. The three upper-left icons show carried or already-used keys.",
		"task": "Walk to the red / Alpha gate and open it.",
		"success": "The fog parts and the passage stays open. Keys and gates reset in a new level; your surviving body, health and weapon carry over."
	},
	{
		"title": "10 / Or take the key by force",
		"explanation": "There is another way: kill a carrier to transfer its keys to your current body, wherever it dies. Its weapon stays on its body. This blue gunner is passive so you can compare both methods.",
		"task": "Walk through the red gate and defeat the blue carrier. Keep your current body.",
		"success": "The blue key transferred to you. Possession and killing both solve locks, but possession displaces an occupant into your old body. These hosts are people caught in your escape."
	},
	{
		"title": "11 / Open the blue gate",
		"explanation": "Carry the blue / Beta key to its matching gate. Check the bottom-right minimap: the cyan dot is you, colored squares are discovered gates, rings are open gates, and EXIT is always marked.",
		"task": "Walk to the blue / Beta gate and open it.",
		"success": "Exploration stays remembered across swaps. Sealed barriers hide unexplored terrain until you reach it. A new level or restart clears exploration."
	},
	{
		"title": "12 / Your choice, yellow key",
		"explanation": "Use either method on the yellow carrier: kill it for the key, or wound it to 75% or less and possess it during a window. If your ring is grey, wait for recovery before Q.",
		"task": "Get the yellow / Gamma key and open the yellow gate.",
		"success": "All three gates are open. Killing every enemy does not clear a level: you must enter EXIT. Two final survival drills come before your practice exit."
	},
	{
		"title": "13 / One last heartbeat",
		"explanation": "This body has 4 HP and is recovering. Let the guard land a lethal punch. Zero HP always permits a last-chance swap, even during recovery. As a heart, move at 75% normal speed in real time; attacks are blocked.",
		"task": "Take the punch, then RMB / E into the marked gunner before the heart expires.",
		"success": "You escaped; your zero-HP old body died. A lethal hit gives 1.1 simulation seconds; lethal Q gives 3. Q cannot reset a fatal countdown. If it expires, R retries this drill."
	},
	{
		"title": "14 / Read the boss",
		"explanation": "After three districts comes the boss. Its dash locks a direction during the warning: sidestep, then attack during recovery. Its melee also needs you in its facing cone. Reinforcements arrive in the real fight; this practice boss has less HP.",
		"task": "Dodge one complete dash without being hit, and shoot the boss at least once.",
		"success": "Use cover and keep moving. In the real fight, killing the boss stops reinforcements and unlocks EXIT; remaining guards do not have to die."
	},
	{
		"title": "15 / Even the boss is borrowed",
		"explanation": "Q and possess this wounded boss. Possession costs it 10% max HP and lasts only 3 simulation seconds. It then ejects you as a heart. You cannot jump straight back into the same boss; choose another host.",
		"task": "Possess the boss, wait for ejection, then swap into another living body.",
		"success": "You survived the forced ejection. Reinforcement bodies can be escape routes as well as threats. The normal 240-px emergency range still applies."
	},
	{
		"title": "16 / Find your exit",
		"explanation": "Enter EXIT after opening all three gates; after the boss, enter its unlocked exit to win. The real run preserves your host, HP and weapon between levels. R restarts an active run; after Game Over, R retries that level's entry body.",
		"task": "Walk into the marked EXIT. Esc pauses; L / K are optional dev toggles for enemy movement / attacks.",
		"success": "Training complete. You know the controls, hosts, weapons, keys, recovery and last-chance escapes. START RUN begins level 1 with full HP and fists."
	},
]

var lesson: int = Lesson.MOVE
var practice_active: bool = false
var lesson_complete: bool = false
var lesson_failed: bool = false
var leaving: bool = false
var target: ArenaBody
var previous_host: ArenaBody
var beacon := Vector2.ZERO
var has_beacon: bool = false
var used_wheel: bool = false
var took_hit: bool = false
var tested_barrier: bool = false
var possessed_boss: bool = false
var was_ejected: bool = false
var dodged_dash: bool = false
var boss_was_dashing: bool = false
@onready var tutorial_hud: Control = $HUD/Tutorial

func _ready() -> void:
	super._ready()
	tutorial_hud.action_requested.connect(advance_instruction)
	tutorial_hud.retry_requested.connect(retry_lesson)
	tutorial_hud.skip_requested.connect(finish_tutorial)
	enter_lesson(Lesson.MOVE)

func enter_lesson(index: int, retrying: bool = false) -> void:
	practice_active = false
	lesson = index
	lesson_complete = false
	lesson_failed = false
	used_wheel = false
	took_hit = false
	tested_barrier = false
	possessed_boss = false
	was_ejected = false
	dodged_dash = false
	boss_was_dashing = false
	has_beacon = false
	# Keep the actual swap and key consequences across these consecutive drills.
	var continues_previous: bool = not retrying and index in [Lesson.RECOVERY, Lesson.RED_GATE, Lesson.KILL_CARRIER, Lesson.BLUE_GATE, Lesson.YELLOW_GATE]
	if not continues_previous:
		player = null
		load_level(0)
		target = null
		previous_host = null
		enemy_motion_frozen = true
		enemy_attacks_disabled = true
		player.position = Vector2(280, 320)
		player.health = player.max_health
		player.has_gun = false
		match lesson:
			Lesson.MOVE:
				set_beacon(Vector2(320, 220))
			Lesson.PUNCH:
				target = add_host(Vector2(340, 320))
			Lesson.HIT_SWAP:
				add_host(Vector2(330, 320))
				target = add_host(Vector2(280, 190), true, 75)
				enemy_attacks_disabled = false
			Lesson.RECOVERY:
				player.has_gun = true
				player.health = 75
				swap_recovery_left = swap_recovery_seconds
			Lesson.GUN:
				player.position = Vector2(280, 240)
				player.has_gun = true
				target = add_host(Vector2(500, 240), true)
				enemy_attacks_disabled = false
			Lesson.WALL_SWAP:
				player.position = Vector2(300, 384)
				add_host(Vector2(300, 260))
				target = add_host(Vector2(520, 384), true)
			Lesson.BLOCKERS:
				player.position = Vector2(640, 384)
				target = add_host(Vector2(800, 384), true)
				add_host(Vector2(800, 240))
				set_beacon(Vector2(640, 240))
			Lesson.CARRIER:
				player.position = Vector2(500, 384)
				target = add_host(Vector2(560, 384), false, 100, 1)
			Lesson.RED_GATE:
				player.position = Vector2(560, 384)
				player.health = 66
				player.key_mask = 1
			Lesson.KILL_CARRIER:
				open_practice_gates(1)
				player.position = Vector2(760, 384)
			Lesson.BLUE_GATE:
				open_practice_gates(1)
				player.position = Vector2(880, 384)
				player.key_mask = 2
			Lesson.YELLOW_GATE:
				open_practice_gates(3)
				player.position = Vector2(1056, 384)
			Lesson.LAST_CHANCE:
				player.health = 4
				swap_recovery_left = swap_recovery_seconds
				add_host(Vector2(330, 320))
				target = add_host(Vector2(280, 190), true)
				enemy_attacks_disabled = false
			Lesson.BOSS_DODGE, Lesson.BOSS_ESCAPE:
				player.position = Vector2(300, 580)
				player.has_gun = true
				target = add_host(Vector2(500, 580))
				target.is_boss = true
				target.scale = Vector2.ONE * 2
				target.max_health = 200
				target.health = 200 if lesson == Lesson.BOSS_DODGE else 150
				boss = target
				if lesson == Lesson.BOSS_DODGE:
					enemy_motion_frozen = false
					enemy_attacks_disabled = false
				else:
					add_host(Vector2(600, 520), true)
			Lesson.EXIT:
				open_practice_gates(LevelKey.ALL)
				player.position = Vector2(1360, 384)
				player.has_gun = true
				set_beacon(level_exit.position)
	if lesson == Lesson.KILL_CARRIER:
		target = add_host(Vector2(880, 384), true, 100, 2)
	elif lesson == Lesson.YELLOW_GATE:
		target = add_host(Vector2(1160, 384), false, 100, 4)
	elif lesson in [Lesson.RED_GATE, Lesson.BLUE_GATE]:
		set_beacon(gates[0 if lesson == Lesson.RED_GATE else 1].position - Vector2(30, 0))
	set_bodies_active(false)
	$PlayerCamera.snap_to_player()
	tutorial_hud.show_lesson(lesson, LESSONS.size(), LESSONS[lesson])
	queue_redraw()

func add_host(point: Vector2, gun: bool = false, hp: float = 100, keys: int = 0) -> ArenaBody:
	var body := BODY.instantiate() as ArenaBody
	body.position = point
	body.has_gun = gun
	body.key_mask = keys
	body.arena = self
	$Bodies.add_child(body)
	body.health = hp
	body.damaged.connect(_on_body_damaged)
	body.died.connect(_on_body_died)
	bodies.append(body)
	return body

func open_practice_gates(mask: int) -> void:
	# Retry checkpoints restore only gates already taught, never a future lock.
	for gate: KeyGate in gates:
		if mask & (1 << gate.key_id):
			player.key_mask |= 1 << gate.key_id
			player.position = gate.position - Vector2(30, 0)
			gate.try_unlock(player)

func set_beacon(point: Vector2) -> void:
	beacon = point
	has_beacon = true

func set_bodies_active(active: bool) -> void:
	for body: ArenaBody in bodies:
		body.set_physics_process(active and body.alive)
		body.velocity = Vector2.ZERO
	for bullet: Node in get_tree().get_nodes_in_group("bullets"):
		if bullet.get_parent() == self:
			bullet.set_physics_process(active)

func advance_instruction() -> void:
	if leaving:
		return
	if lesson_failed:
		retry_lesson()
	elif lesson_complete:
		if lesson == Lesson.EXIT:
			finish_tutorial()
		else:
			enter_lesson(lesson + 1)
	elif not practice_active:
		practice_active = true
		set_bodies_active(true)
		tutorial_hud.show_started()

func retry_lesson() -> void:
	if leaving:
		return
	Music.start_gameplay()
	Music.pitch_scale = 1.0
	enter_lesson(lesson, true)

func finish_tutorial() -> void:
	if leaving:
		return
	leaving = true
	practice_active = false
	set_bodies_active(false)
	swap_parasite.cancel()
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	Engine.time_scale = 1.0
	if tutorial_finished.has_connections():
		tutorial_finished.emit()
	else:
		# F6 on the tutorial scene also supports its Skip / Start Run buttons.
		get_tree().change_scene_to_file.call_deferred("res://scenes/arena.tscn")

func can_player_attack() -> bool:
	return practice_active and not tutorial_hud.pointer_over_controls()

func can_activate_swap() -> bool:
	return practice_active and super.can_activate_swap()

func can_swap(body: ArenaBody) -> bool:
	return practice_active and super.can_swap(body)

func cycle_target(direction: int) -> void:
	super.cycle_target(direction)
	if practice_active and wheel_selection:
		used_wheel = true

func swap_to(body: ArenaBody) -> bool:
	var old_host: ArenaBody = player
	if not super.swap_to(body):
		return false
	previous_host = old_host
	if lesson == Lesson.BOSS_ESCAPE and body == boss:
		possessed_boss = true
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not practice_active and not event.is_action_pressed("restart"):
		return
	if lesson == Lesson.BLOCKERS and event.is_action_pressed("swap") and is_swap_window_open() and not has_clear_swap_path(player.position, target.position):
		tested_barrier = true
	super._unhandled_input(event)

func eject_from_boss() -> void:
	super.eject_from_boss()
	was_ejected = true

func _on_body_damaged(body: ArenaBody, attacker: ArenaBody) -> void:
	super._on_body_damaged(body, attacker)
	if body == player and attacker != null and lesson in [Lesson.HIT_SWAP, Lesson.LAST_CHANCE]:
		took_hit = true
		# One real telegraphed hit per attempt; let the player focus on escaping.
		enemy_attacks_disabled = true

func _physics_process(delta: float) -> void:
	if practice_active:
		super._physics_process(delta)
		evaluate_lesson()

func _process(delta: float) -> void:
	# Instructions are safe to read. Only active drills advance simulation timers.
	super._process(delta if practice_active or finished else 0.0)
	if practice_active:
		evaluate_lesson()
		update_feedback()
	if finished and not lesson_failed:
		practice_active = false
		lesson_failed = true
		set_bodies_active(false)
		tutorial_hud.show_failure()

func evaluate_lesson() -> void:
	if not practice_active or finished or not player.alive:
		return
	var passed: bool = false
	match lesson:
		Lesson.MOVE:
			passed = player.position.distance_to(beacon) < 28
		Lesson.PUNCH, Lesson.GUN:
			passed = not target.alive
		Lesson.HIT_SWAP:
			passed = took_hit and player == target
		Lesson.RECOVERY:
			passed = can_activate_swap()
		Lesson.WALL_SWAP:
			passed = used_wheel and player == target
		Lesson.BLOCKERS:
			passed = tested_barrier and player.position.distance_to(beacon) < 28
		Lesson.CARRIER:
			passed = player == target and player.key_mask & 1 != 0
		Lesson.RED_GATE:
			passed = opened_keys & 1 != 0
		Lesson.KILL_CARRIER:
			passed = not target.alive and player.key_mask & 2 != 0
		Lesson.BLUE_GATE:
			passed = opened_keys & 2 != 0
		Lesson.YELLOW_GATE:
			passed = opened_keys == LevelKey.ALL
		Lesson.LAST_CHANCE:
			passed = took_hit and player == target and is_instance_valid(previous_host) and not previous_host.alive
		Lesson.BOSS_DODGE:
			if target.boss_dash_state == ArenaBody.BossDashState.DASHING:
				boss_was_dashing = true
			if boss_was_dashing and target.boss_dash_state == ArenaBody.BossDashState.RECOVERY:
				dodged_dash = dodged_dash or not target.boss_dash_has_hit
				boss_was_dashing = false
			passed = dodged_dash and target.health < target.max_health
		Lesson.BOSS_ESCAPE:
			passed = possessed_boss and was_ejected and player != boss and player.health > 0
		Lesson.EXIT:
			passed = level_exit.active and level_exit.contains_body(player)
	if passed:
		complete_lesson()

func complete_lesson() -> void:
	practice_active = false
	lesson_complete = true
	set_bodies_active(false)
	swap_left = 0.0
	selected = null
	wheel_selection = false
	emergency = false
	update_targeting_speed()
	tutorial_hud.show_success(LESSONS[lesson].success, lesson == Lesson.EXIT)
	queue_redraw()

func clear_level() -> void:
	# The tutorial has its own completion card and never shows run victory.
	if lesson == Lesson.EXIT and practice_active:
		complete_lesson()

func update_feedback() -> void:
	var status: String = "HP %d / %d" % [ceili(player.health), int(player.max_health)]
	if player.health <= 0:
		status += "   |   HEART: %.1fs to escape! RMB / E" % maxf(player.fatal_left, 0)
	elif player.is_boss:
		status += "   |   EJECTION IN %.1fs" % boss_possession_left
	elif swap_recovery_left > 0:
		status += "   |   RECOVERY %.1fs" % swap_recovery_left
	elif is_swap_window_open():
		status += "   |   WINDOW %.1fs / %d px" % [swap_left, int(emergency_range if emergency else normal_range)]
	else:
		status += "   |   Q READY"
	if is_instance_valid(target) and target != player and target.alive:
		status += "   |   HOST %d%% HP" % ceili(target.health / target.max_health * 100)
	if lesson in [Lesson.CARRIER, Lesson.WALL_SWAP] and not target.alive:
		status = "That host died. Use RETRY LESSON / R to try possession again."
	elif lesson == Lesson.WALL_SWAP and player == target and not used_wheel:
		status = "Try again and use the mouse wheel to select the host before swapping. R retries."
	elif lesson == Lesson.BLOCKERS and tested_barrier:
		status = "Blocked as expected. Now walk to the cyan beacon."
	elif lesson == Lesson.BOSS_DODGE and not target.alive and not dodged_dash:
		status = "Boss defeated before a dash was dodged. R retries this drill."
	tutorial_hud.feedback.text = status

func _draw() -> void:
	super._draw()
	if lesson_complete or lesson_failed:
		return
	if has_beacon:
		draw_arc(beacon, 26, 0, TAU, 48, Color("70efd0"), 2, true)
		draw_line(beacon - Vector2(10, 0), beacon + Vector2(10, 0), Color("70efd0"), 2)
		draw_line(beacon - Vector2(0, 10), beacon + Vector2(0, 10), Color("70efd0"), 2)
	if is_instance_valid(target) and target.alive and target != player and has_clear_swap_path(player.position, target.position):
		draw_arc(target.position, 40, -PI * 0.8, -PI * 0.2, 24, Color("70efd0"), 3, true)
		draw_line(target.position + Vector2(0, -50), target.position + Vector2(0, -64), Color("70efd0"), 2)
