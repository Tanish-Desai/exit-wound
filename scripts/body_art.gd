class_name BodyArt
extends RefCounted
## Cosmetic state only. Atlas animation follows simulation time; the parasite
## moves in real time to remain readable during swap slow motion. Both inherit pause.

const ATLAS: Texture2D = preload("res://assets/art/guard_atlas.png")
const OUTLINE: Texture2D = preload("res://assets/art/guard_outline.png")
const CARBINE: Texture2D = preload("res://assets/art/carbine.png")
const CYAN := Color("70efd0")
const DEST := Rect2(-32, -32, 64, 64)

var clock: float = 0.0
var organism_clock: float = 0.0
var stride: float = 0.0
var moving: bool = false
var attack_left: float = 0.0
var firing: bool = false
var hit_left: float = 0.0
var entry_left: float = 0.0
var was_possessed: bool = false

func advance(delta: float, real_delta: float, body: ArenaBody) -> void:
	clock += delta
	organism_clock += real_delta
	# Locomotion is distance-based, so freeze/braking never leave feet running.
	moving = body.velocity.length_squared() > 16.0 and body.alive
	if moving:
		stride += body.velocity.length() * delta / 4.0
	attack_left = maxf(0.0, attack_left - delta)
	hit_left = maxf(0.0, hit_left - delta)
	entry_left = maxf(0.0, entry_left - real_delta)
	var possessed: bool = body.has_player_visuals()
	if possessed and not was_possessed:
		entry_left = 0.42
	was_possessed = possessed

func play_attack(gun: bool) -> void:
	firing = gun
	attack_left = 0.22 if gun else 0.28

func atlas_cell(body: ArenaBody) -> Vector2i:
	if not body.alive:
		return Vector2i(0, 7)
	if hit_left > 0.0:
		return Vector2i(clampi(int((1.0 - hit_left / 0.16) * 8.0), 0, 7), 6)
	if attack_left > 0.0:
		var duration: float = 0.22 if firing else 0.28
		return Vector2i(clampi(int((1.0 - attack_left / duration) * 8.0), 0, 7), 5 if firing else 2)
	return Vector2i(int(stride if moving else clock * 3.0) % 8, (4 if moving else 3) if body.has_gun else (1 if moving else 0))

func draw(canvas: CanvasItem, body: ArenaBody, base: Transform2D, outline_only: bool = false) -> void:
	var angle: float = body.facing.angle()
	var recoil: float = sin(clampf(attack_left / 0.22, 0.0, 1.0) * PI) * 2.0 if firing else 0.0
	var flinch: Vector2 = -body.facing * sin(hit_left / 0.16 * PI) * 1.4
	canvas.draw_set_transform_matrix(base * Transform2D(angle, flinch))
	if not outline_only:
		canvas.draw_set_transform_matrix(base * Transform2D(angle, Vector2(2, 4)))
		canvas.draw_circle(Vector2.ZERO, 17.0, Color(0.025, 0.035, 0.025, 0.45), true, -1.0, true)
		canvas.draw_set_transform_matrix(base * Transform2D(angle, flinch))
	var cell: Vector2i = atlas_cell(body)
	var tint: Color = Color.WHITE
	if not outline_only and not body.alive:
		tint = Color("646c5c")
	elif not outline_only and body.is_boss:
		tint = Color("c7aa8c")
	if not outline_only:
		tint = body.damage_tint(tint)
	canvas.draw_texture_rect_region(OUTLINE if outline_only else ATLAS, DEST, Rect2(Vector2(cell) * 128.0, Vector2(128, 128)), tint)
	if body.has_gun:
		var gun_rect := Rect2(3.0 - recoil, -6.0, 32, 12)
		if outline_only:
			canvas.draw_rect(gun_rect.grow(-2.0), Color.BLACK)
			canvas.draw_rect(gun_rect.grow(-2.0), Color.WHITE, false, 1.0)
		else:
			canvas.draw_texture_rect(CARBINE, gun_rect, false, tint)
	if body.alive and body.has_player_visuals() and not outline_only:
		draw_organism(canvas)
	elif body.alive and not outline_only and is_instance_valid(body.arena) and body.arena.is_swap_window_open() and body.arena.can_swap(body):
		# A prospective host's faint pulse is parasite perception, only visible
		# during a valid window. Keep the solid targeting rings independent.
		var beat: float = pow(maxf(0.0, sin(organism_clock * 4.5)), 3.0)
		var alpha: float = 0.25 if body.arena.selected == body else 0.1
		canvas.draw_arc(Vector2(-5, 0), 4.0 + beat * 2.0, -1.0, 1.0, 12, Color(CYAN, alpha + beat * 0.25), 1.5, true)
	# Restore the caller's transform: HUD, keys and rings stay upright.
	canvas.draw_set_transform_matrix(base)

func draw_organism(canvas: CanvasItem) -> void:
	var t: float = organism_clock
	var entry: float = entry_left / 0.42
	var center := Vector2(-5, 0)
	var points := PackedVector2Array()
	# An irregular, contracting crescent living in the armored back. Its
	# endpoints reverse gently rather than reading as a rotating UI spinner.
	var turn: float = t * 1.3 + sin(t * 2.1) * 1.4
	for i: int in range(19):
		var u: float = float(i) / 18.0
		var a: float = turn + u * PI * (1.1 + 0.2 * sin(t * 2.8))
		var radius: float = 5.3 + sin(a * 3.0 - t * 4.0) * 0.8 + entry * 3.0
		points.append(center + Vector2(cos(a) * 0.8, sin(a)) * radius)
	canvas.draw_polyline(points, Color("103d35"), 5.0, true)
	canvas.draw_polyline(points, CYAN, 2.6 + sin(t * 3.0) * 0.4, true)
	canvas.draw_circle(points[points.size() - 3], 1.6, Color("d7fff1"), true, -1.0, true)
	# Two short edge ripples, always within the host's immediate silhouette.
	for side: float in [-1.0, 1.0]:
		var tendril := PackedVector2Array()
		for i: int in range(9):
			var u: float = float(i) / 8.0
			tendril.append(Vector2(-8.0 + u * 11.0, side * (9.0 + sin(u * PI + t * 3.4 + side) * 1.4 + entry * 2.0)))
		canvas.draw_polyline(tendril, Color(CYAN, 0.65), 1.3, true)
