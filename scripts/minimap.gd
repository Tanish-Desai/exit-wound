extends Control

const CELL_SIZE: float = 48.0
const FLOOR := Color("243b46")
const COVER := Color("72848b")
const SEALED := Color("a397bf")
@export_range(120.0, 600.0, 20.0) var reveal_radius: float = 360.0

var explored: Dictionary = {}
var terrain: Array[Dictionary] = []
var refresh_left: float = 0.0
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	arena.level_loaded.connect(reset_exploration)

func reset_exploration() -> void:
	explored.clear()
	terrain.clear()
	refresh_left = 0.0
	queue_redraw()

func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point - arena.level_bounds.position) / CELL_SIZE).floor())

func cell_rect(cell: Vector2i) -> Rect2:
	return Rect2(arena.level_bounds.position + Vector2(cell) * CELL_SIZE, Vector2.ONE * CELL_SIZE).intersection(arena.level_bounds)

func reveal_near_player() -> void:
	var origin: Vector2 = arena.player.global_position
	var first: Vector2i = cell_at(origin - Vector2.ONE * reveal_radius)
	var last: Vector2i = cell_at(origin + Vector2.ONE * reveal_radius)
	for x: int in range(first.x, last.x + 1):
		for y: int in range(first.y, last.y + 1):
			var cell := Vector2i(x, y)
			if explored.has(cell):
				continue
			var rect: Rect2 = cell_rect(cell)
			if not rect.has_area():
				continue
			# Reveal the nearest part of a tile so the near face of sealed walls
			# is mapped, while rooms behind them remain unexplored.
			var point: Vector2 = origin.clamp(rect.position + Vector2.ONE, rect.end - Vector2.ONE)
			if origin.distance_to(point) > reveal_radius or not arena.has_clear_swap_path(origin, point):
				continue
			explored[cell] = true
			terrain.append({"rect": rect, "color": FLOOR})
			for wall: Rect2 in arena.normal_wall_rects:
				if rect.intersects(wall):
					terrain.append({"rect": rect.intersection(wall), "color": COVER})
			for wall: Rect2 in arena.sealed_wall_rects:
				if rect.intersects(wall):
					terrain.append({"rect": rect.intersection(wall), "color": SEALED})

func _process(delta: float) -> void:
	visible = not arena.finished
	if not visible or not is_instance_valid(arena.player):
		return
	# UI sampling uses real time, follows possession, and inherits pause.
	refresh_left -= delta / maxf(Engine.time_scale, 0.001)
	if refresh_left > 0.0:
		return
	refresh_left = 0.1
	reveal_near_player()
	queue_redraw()

func map_scale() -> float:
	return minf((size.x - 28.0) / arena.level_bounds.size.x, (size.y - 64.0) / arena.level_bounds.size.y)

func map_origin() -> Vector2:
	return Vector2((size.x - arena.level_bounds.size.x * map_scale()) * 0.5, 32.0)

func map_point(point: Vector2) -> Vector2:
	return map_origin() + (point - arena.level_bounds.position) * map_scale()

func _draw() -> void:
	if not is_instance_valid(arena.player):
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.035, 0.06, 0.08, 0.96))
	draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color("334650"), false)
	var font: Font = ThemeDB.fallback_font
	draw_string(font, Vector2(14, 21), "EXPLORED / LEVEL %d" % (arena.level_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("b5c5cd"))
	draw_rect(Rect2(map_origin(), arena.level_bounds.size * map_scale()), Color("0a1119"))
	for patch: Dictionary in terrain:
		var rect: Rect2 = patch.rect
		draw_rect(Rect2(map_point(rect.position), rect.size * map_scale()), patch.color)
	for gate: KeyGate in arena.gates:
		var discovered: bool = explored.has(cell_at(gate.global_position))
		if not gate.opened and not discovered:
			discovered = arena.player.global_position.distance_to(gate.global_position) <= reveal_radius and arena.has_clear_swap_path(arena.player.global_position, gate.global_position, gate)
		if not gate.opened and not discovered:
			continue
		var point: Vector2 = map_point(gate.global_position)
		var tint: Color = LevelKey.COLORS[gate.key_id]
		if gate.opened:
			draw_arc(point, 4.0, 0.0, TAU, 16, tint, 1.5, true)
			draw_polyline(PackedVector2Array([point + Vector2(-2, 0), point + Vector2(0, 2), point + Vector2(3, -2)]), tint, 1.5, true)
		else:
			draw_rect(Rect2(point - Vector2(3, 3), Vector2(6, 6)), tint)
	# The exit is a destination beacon even before its district is explored.
	if is_instance_valid(arena.level_exit):
		var point: Vector2 = map_point(arena.level_exit.global_position)
		var tint := Color("70efd0") if arena.level_exit.active else Color("a1adb5")
		draw_rect(Rect2(point - Vector2(4, 4), Vector2(8, 8)), tint, false, 1.5)
		var label_position := Vector2(clampf(point.x + 7.0, 14.0, size.x - 38.0), clampf(point.y + 4.0, 42.0, size.y - 36.0))
		draw_string(font, label_position, "EXIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, tint)
	var player_point: Vector2 = map_point(arena.player.global_position)
	draw_circle(player_point, 4.0, Color("70efd0"))
	draw_line(player_point, player_point + arena.player.facing * 8.0, Color.WHITE, 1.5, true)
	draw_string(font, Vector2(14, size.y - 12), "● YOU    □ LOCKED    ✓ OPEN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("b5c5cd"))
