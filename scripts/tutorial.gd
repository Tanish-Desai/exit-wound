extends "res://scripts/arena.gd"
## One persistent, playable level. Tips observe play; they never gate it.
## Only fallen player bodies and required practice hosts auto-revive.

signal tutorial_finished

const HEART_PAD := Vector2(2352, 448)
const FONT: Font = preload("res://assets/fonts/Inter-Variable.ttf")
var leaving: bool = false
var heart_pad_used: bool = false
var heart_pad_time: float = 0.0
var revives: int = 0
var notice_left: float = 0.0
var notice_priority: int = -1
var notice_key: String = ""
var seen: Dictionary = {}
var host_revive_left: float = 0.0
@onready var tutorial_hud: Control = $HUD/Tutorial

func _ready() -> void:
	super._ready()
	$Bodies/FirstGunner.health = 75.0
	tutorial_hud.skip_requested.connect(finish_tutorial)
	update_tip()

func _physics_process(delta: float) -> void:
	if leaving:
		return
	super._physics_process(delta)
	if not player.alive or finished:
		return
	if not heart_pad_used and player.health > 0:
		if player.position.distance_to(HEART_PAD) < 42 and player.velocity.length() < 20:
			heart_pad_time += delta
			if heart_pad_time >= 0.8:
				heart_pad_used = true
				player.take_damage(player.health, null)
		else:
			heart_pad_time = 0
	# If every host in an early practice area was killed, restore one nearby.
	# This never rebuilds the map or alters gates, keys, corpses elsewhere or HP.
	host_revive_left = maxf(0, host_revive_left - delta)
	if host_revive_left <= 0:
		host_revive_left = 3
		ensure_practice_host()

func _process(delta: float) -> void:
	super._process(delta)
	# Tip display time is real time, and inherits the arena's pause behavior.
	notice_left = maxf(0, notice_left - delta / maxf(Engine.time_scale, 0.001))
	if notice_key in ["hit", "q"] and not is_swap_window_open():
		notice_left = 0
	if notice_key == "recovery" and can_activate_swap():
		notice_left = 0
	if notice_left <= 0:
		notice_priority = -1
		tutorial_hud.hide_notice()
	if not leaving:
		update_tip()
		if is_instance_valid(player) and player.health > 0 and player.health < 35:
			offer_notice("health", "Bodies lose 2 HP each second.\nSwap to a fresh host before this one runs out.", 7, 65)

func update_tip() -> void:
	if not is_instance_valid(player):
		return
	var x: float = player.position.x
	if player.health <= 0:
		tutorial_hud.show_tip("LAST CHANCE", "Aim at a living host. RMB / E to escape.\nMove as a heart; you can't attack.")
	elif is_swap_window_open():
		tutorial_hud.show_tip("CHOOSE A HOST", "Aim at a mint ring or scroll to choose.\nRMB / E confirms. Swaps cross grey walls.")
	elif x < 240:
		tutorial_hud.show_tip("MOVE", "WASD / arrows to move. Mouse to aim.\nFollow the arrows. Esc pauses.")
	elif x < 440:
		tutorial_hud.show_tip("FISTS", "Hold LMB / Space to punch.\nGet close and aim at the guard.")
	elif x < 560:
		tutorial_hud.show_tip("BORROW A BODY", "Q: 4 HP for a 3-second, 240-px window.\nAim through the counter, then RMB / E.")
	elif x < 800:
		tutorial_hud.show_tip("THROUGH COVER", "Swaps cross grey walls; bullets don't.\nScroll to choose a host. RMB / E confirms.")
	elif x < 1020:
		tutorial_hud.show_tip("RED KEY", "Wound a key carrier to 75% HP or less.\nQ, then RMB / E to borrow its body and key.")
	elif x < 1160:
		tutorial_hud.show_tip("RED GATE", "Bring the red key close to open this gate.\nSealed walls and shut gates block swaps.")
	elif x < 1380:
		if player.has_gun:
			tutorial_hud.show_tip("GUNS", "Hold LMB / Space to shoot. Ammo is unlimited.\nSidestep enemy aim and moving bullets.")
		else:
			tutorial_hud.show_tip("GUNS", "Swap into a gunner to use its gun.\nKilling a gunner won't give you the weapon.")
	elif x < 1700:
		tutorial_hud.show_tip("BLUE KEY", "Defeat the blue carrier to take its key.\nOr wound it and swap. Both open the gate.")
	elif x < 2190:
		tutorial_hud.show_tip("YELLOW KEY", "Get the yellow key and open the last gate.\nThe minimap remembers where you've been.")
	elif x < 2420 and not heart_pad_used:
		tutorial_hud.show_tip("TRY A LAST CHANCE", "Stand on the cyan pad to become a heart.\nMiss the escape? You auto-revive here.")
	elif x < 2480:
		tutorial_hud.show_tip("KEEP GOING", "Bodies lose 2 HP each second. Find fresh hosts.\nIn training, death revives you without losing progress.")
	else:
		tutorial_hud.show_tip("EXIT", "Enter EXIT to begin your run. Guards can live.\nReal levels carry over your host, HP and weapon.")
	if swap_recovery_left > 0 and player.health > 0:
		offer_notice("recovery", "Grey ring: wait for the cyan fill (9 seconds).\nQ and swaps are blocked until it's ready.", 7, 30)

func offer_notice(key: String, message: String, seconds: float = 6, priority: int = 20, repeat: bool = false) -> void:
	if (seen.has(key) and not repeat) or (notice_left > 0 and priority < notice_priority):
		return
	seen[key] = true
	notice_left = seconds
	notice_priority = priority
	notice_key = key
	tutorial_hud.show_notice(message, key.replace("_", " ").to_upper())

func inflict_self_damage() -> bool:
	if not super.inflict_self_damage():
		if player.health > 0 and (swap_recovery_left > 0 or swap_left > 0):
			offer_notice("q_blocked", "Q needs a ready cyan ring.\nWait for recovery or the current window to end.", 5, 35)
		return false
	offer_notice("q", "Mint rings are eligible. White is selected.\nTime slows only while a host is in range.", 6, 40)
	return true

func swap_to(body: ArenaBody) -> bool:
	var escaped_heart: bool = is_instance_valid(player) and player.health <= 0
	var healthy: bool = is_instance_valid(body) and body.health >= body.max_health
	if not super.swap_to(body):
		return false
	if escaped_heart:
		notice_left = 0
		notice_priority = -1
		offer_notice("escaped", "You escaped. Your old body is gone.\nKeep moving toward EXIT.", 5, 60, true)
	elif healthy:
		offer_notice("healthy", "A full-health host starts at half HP.\nIts weapon and keys stay with its body.", 6, 60)
	else:
		offer_notice("swap", "You keep this body's wounds, weapon and keys.\nThe enemy now controls your old body.", 6, 60)
	return true

func _on_body_damaged(body: ArenaBody, attacker: ArenaBody) -> void:
	super._on_body_damaged(body, attacker)
	if body == player:
		if body.health <= 0:
			offer_notice("heart", "Zero HP still lets you swap, even in recovery.\nEscape before the beating heart expires.", 5, 100, true)
		elif attacker != null and is_swap_window_open():
			offer_notice("hit", "Hit! RMB / E to swap within 180 px.\nYou have 1.1 seconds; slow motion gives you time.", 6, 50)
	elif body.key_mask != 0 and body.health > 0:
		offer_notice("carrier", "Wounded carrier: swap in to use its key.\nOr defeat it to transfer the key to your body.", 6, 35)

func _on_body_died(body: ArenaBody) -> void:
	if body == player and not leaving:
		# Revive this exact host in place. Its equipment, keys, map and opened
		# gates are untouched. No Game Over, level reload or camera snap.
		revive_body(body)
		revives += 1
		swap_left = 0
		swap_recovery_left = 0
		emergency = false
		selected = null
		wheel_selection = false
		for other: ArenaBody in bodies:
			if other != player:
				other.cooldown = maxf(other.cooldown, 3)
				other.windup_left = 0
		for bullet: Node in get_tree().get_nodes_in_group("bullets"):
			if bullet.get_parent() == self:
				bullet.queue_free()
		update_targeting_speed()
		offer_notice("revive", "Revived. Same body, keys and progress.\nTry escaping before the heart fades next time.", 7, 110, true)
		return
	var had_key: bool = body.key_mask != 0
	super._on_body_died(body)
	if had_key:
		offer_notice("key_kill", "Key collected. Walk to the matching gate.\nIt opens automatically and stays open.", 6, 40)

func revive_body(body: ArenaBody) -> void:
	body.alive = true
	body.health = body.max_health
	body.fatal_left = -1
	body.velocity = Vector2.ZERO
	body.windup_left = 0
	body.aggro = false
	body.cooldown = 0.6
	body.get_node("CollisionShape2D").set_deferred("disabled", false)
	body.queue_redraw()

func ensure_practice_host() -> void:
	var host: ArenaBody
	if player.position.x < 800 and not player.has_gun:
		host = get_node("Bodies/FirstGunner") as ArenaBody
	elif player.position.distance_to(HEART_PAD) < 240:
		host = get_node("Bodies/HeartHost") as ArenaBody
	if is_instance_valid(host) and not host.alive and host.position.distance_to(player.position) > 40:
		revive_body(host)
		host.health = 75

func _on_gate_unlocked(gate: KeyGate) -> void:
	super._on_gate_unlocked(gate)
	offer_notice("gate", "The key is used; this gate stays open.\nCloudy fog hides rooms behind sealed barriers.", 6, 35)

func can_player_attack() -> bool:
	return not leaving and not tutorial_hud.pointer_over_controls()

func restart_tutorial() -> void:
	# R explicitly restarts the whole tutorial, just like restarting a level.
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	targeting_slowed = false
	Engine.time_scale = 1
	player = null
	heart_pad_used = false
	heart_pad_time = 0
	seen.clear()
	notice_left = 0
	revives = 0
	load_level(0)
	$Bodies/FirstGunner.health = 75
	Music.start_gameplay()
	update_tip()

func clear_level() -> void:
	if opened_keys == LevelKey.ALL:
		finish_tutorial()

func finish_tutorial() -> void:
	if leaving:
		return
	leaving = true
	swap_parasite.cancel()
	if speed_tween != null and speed_tween.is_valid():
		speed_tween.kill()
	Engine.time_scale = 1
	if tutorial_finished.has_connections():
		tutorial_finished.emit()
	else:
		get_tree().change_scene_to_file.call_deferred("res://scenes/arena.tscn")

func _draw() -> void:
	super._draw()
	# Quiet floor arrows give a continuous route rather than a checklist.
	for x: int in range(224, 2590, 176):
		var point := Vector2(x, 448)
		draw_polyline(PackedVector2Array([point + Vector2(-7, -10), point + Vector2(4, 0), point + Vector2(-7, 10)]), Color("70efd0", 0.28), 2, true)
	draw_arc(HEART_PAD, 42, 0, TAU, 48, Color("70efd0", 0.7), 2, true)
	if heart_pad_time > 0 and not heart_pad_used:
		draw_arc(HEART_PAD, 37, -PI / 2, -PI / 2 + TAU * minf(heart_pad_time / 0.8, 1), 48, Color("70efd0"), 3, true)
	draw_string(FONT, HEART_PAD + Vector2(-38, 64), "HEART TEST", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("70efd0", 0.7))
