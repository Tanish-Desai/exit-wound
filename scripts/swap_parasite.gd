class_name SwapParasite
extends Node2D

signal completed

@export_range(0.02, 0.2, 0.01) var extraction_seconds: float = 0.06
@export_range(0.08, 0.5, 0.01) var travel_seconds: float = 0.20
@export_range(0.03, 0.2, 0.01) var entry_seconds: float = 0.09
@export_range(4.0, 20.0, 1.0) var blob_radius: float = 10.0
@export_range(0.04, 0.25, 0.01) var trail_seconds: float = 0.12

const EDGE := Color("70efd0")
const FLESH := Color("167c78")
const CORE := Color("123b47")

var active: bool = false
var waiting_for_camera: bool = false
var focus_position: Vector2
var elapsed: float = 0.0
var origin: Vector2
var destination: ArenaBody
var direction: Vector2 = Vector2.RIGHT
var trail: PackedVector2Array = PackedVector2Array()
var trail_ages: Array[float] = []

func _ready() -> void:
	# Update before the camera; rendering uses the final camera transform.
	process_priority = 40

func start(from: Vector2, target: ArenaBody) -> void:
	origin = from
	destination = target
	elapsed = 0.0
	focus_position = from
	direction = from.direction_to(target.global_position)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	trail.clear()
	trail_ages.clear()
	active = true
	waiting_for_camera = true
	target.queue_redraw()
	queue_redraw()

func launch() -> void:
	waiting_for_camera = false

func cancel() -> void:
	var was_active: bool = active
	active = false
	waiting_for_camera = false
	if is_instance_valid(destination):
		destination.queue_redraw()
	destination = null
	trail.clear()
	trail_ages.clear()
	queue_redraw()
	if was_active:
		completed.emit()

func _process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(destination) or not destination.alive:
		cancel()
		return
	if waiting_for_camera:
		return
	# Cosmetic travel uses real time, but this node inherits the game's pause.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	elapsed += real_delta
	if elapsed >= extraction_seconds + travel_seconds + entry_seconds:
		cancel()
		return
	var end: Vector2 = destination.global_position
	var offset: float = minf(18.0, origin.distance_to(end) * 0.2)
	direction = origin.direction_to(end)
	if direction.is_zero_approx():
		direction = Vector2.RIGHT
	if elapsed < extraction_seconds:
		var t: float = elapsed / extraction_seconds
		focus_position = origin + direction * offset * t * t
	elif elapsed < extraction_seconds + travel_seconds:
		var t: float = (elapsed - extraction_seconds) / travel_seconds
		var eased: float = t * t * (3.0 - 2.0 * t)
		focus_position = (origin + direction * offset).lerp(end - direction * offset * 0.5, eased)
	else:
		var t: float = entry_progress()
		focus_position = end - direction * offset * 0.5 * (1.0 - t)
	for i: int in range(trail_ages.size()):
		trail_ages[i] += real_delta
	while not trail_ages.is_empty() and trail_ages[0] > trail_seconds:
		trail_ages.pop_front()
		trail.remove_at(0)
	trail.append(focus_position)
	trail_ages.append(0.0)
	queue_redraw()

func entry_progress() -> float:
	return clampf((elapsed - extraction_seconds - travel_seconds) / entry_seconds, 0.0, 1.0)

func _draw() -> void:
	if not active or waiting_for_camera or not is_instance_valid(destination):
		return
	# This scene lives after the dim overlay in SwapFocus, below sealed fog.
	# All geometry is in world space, including through ordinary walls.
	draw_set_transform_matrix(get_viewport().get_canvas_transform())
	var entry: float = entry_progress()
	var scale: float = 1.0 - entry * entry
	if elapsed < extraction_seconds:
		scale *= lerpf(0.45, 1.0, elapsed / extraction_seconds)
		draw_tether(scale)
	draw_trail(entry, scale)
	var travel: float = clampf((elapsed - extraction_seconds) / travel_seconds, 0.0, 1.0)
	var stretch: float = 1.0 + sin(travel * PI) * 0.8
	draw_blob(focus_position, blob_radius * scale, stretch)
	if entry > 0.0:
		draw_arc(destination.global_position, lerpf(18.0, 38.0, entry), 0.0, TAU, 48, Color(EDGE, (1.0 - entry) * 0.8), 2.0 * (1.0 - entry), true)

func draw_tether(scale: float) -> void:
	var points := PackedVector2Array()
	for i: int in range(12):
		var t: float = float(i) / 11.0
		points.append(origin.lerp(focus_position, t) + direction.orthogonal() * sin(t * PI) * 2.0)
	draw_polyline(points, EDGE, 5.0 * scale, true)
	draw_polyline(points, FLESH, 2.5 * scale, true)

func draw_trail(entry: float, scale: float) -> void:
	if trail.size() < 2:
		return
	var centers := PackedVector2Array()
	var edges := PackedVector2Array()
	for i: int in range(trail.size()):
		var freshness: float = 1.0 - clampf(trail_ages[i] / trail_seconds, 0.0, 1.0)
		var point: Vector2 = trail[i].lerp(focus_position, entry)
		var tangent: Vector2 = direction
		if i + 1 < trail.size() and trail[i].distance_squared_to(trail[i + 1]) > 0.01:
			tangent = trail[i].direction_to(trail[i + 1])
		var width: float = blob_radius * 0.65 * freshness * scale
		width *= 1.0 + 0.16 * sin(freshness * TAU * 2.0 + elapsed * 30.0)
		centers.append(point)
		edges.append(tangent.orthogonal() * width)
	for pass_index: int in range(2):
		var inset: float = 1.0 if pass_index == 0 else 0.65
		var color: Color = EDGE if pass_index == 0 else FLESH
		for i: int in range(centers.size()):
			if i % 3 == 0:
				draw_circle(centers[i], edges[i].length() * 1.2 * inset, color, true, -1.0, true)
			if i + 1 == centers.size():
				continue
			var a: Vector2 = centers[i] + edges[i] * inset
			var b: Vector2 = centers[i + 1] + edges[i + 1] * inset
			var c: Vector2 = centers[i + 1] - edges[i + 1] * inset
			var d: Vector2 = centers[i] - edges[i] * inset
			fill_triangle(a, b, d, color)
			fill_triangle(b, c, d, color)

func fill_triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	# Stationary/merging samples have zero area and cannot be triangulated.
	if absf((b - a).cross(c - a)) > 0.01:
		draw_colored_polygon(PackedVector2Array([a, b, c]), color)

func draw_blob(center: Vector2, radius: float, stretch: float) -> void:
	if radius < 0.05:
		return
	var outline := PackedVector2Array()
	var inside := PackedVector2Array()
	var core := PackedVector2Array()
	for i: int in range(40):
		var angle: float = TAU * float(i) / 40.0
		var wobble: float = 1.0 + 0.09 * sin(angle * 3.0 + elapsed * 44.0) + 0.05 * cos(angle * 5.0 - elapsed * 32.0)
		var local := Vector2(cos(angle) * stretch, sin(angle) / sqrt(stretch)) * radius * wobble
		local = local.rotated(direction.angle())
		outline.append(center + local)
		inside.append(center + local * 0.78)
		core.append(center + local * 0.48 - direction * radius * 0.15)
	draw_colored_polygon(outline, EDGE)
	draw_colored_polygon(inside, FLESH)
	draw_colored_polygon(core, CORE)
	var highlight: Vector2 = center + direction * radius * 0.4 - direction.orthogonal() * radius * 0.3
	draw_circle(highlight, radius * 0.18, Color("d0fff0"), true, -1.0, true)
