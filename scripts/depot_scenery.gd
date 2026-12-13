class_name DepotScenery
extends Node2D
## Static, seeded decoration. Never creates collision or alters navigation.
## Kept on a separate canvas item so floor grain/props aren't rebuilt per frame.

const CONCRETE: Texture2D = preload("res://assets/art/concrete.png")
const FONT: Font = preload("res://assets/fonts/Inter-Variable.ttf")
const PAINT := Color("b3ad87", 0.28)
const EDGE := Color("777c68")
const STEEL := Color("414e49")
var arena: Node2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	z_index = -10

func rebuild() -> void:
	queue_redraw()

func _draw() -> void:
	if not is_instance_valid(arena):
		return
	var bounds: Rect2 = arena.level_bounds
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301 + arena.level_index * 103
	draw_texture_rect(CONCRETE, bounds, true)
	draw_slabs(bounds, rng)
	draw_landmarks(rng)
	# Small aggregate, oil scuffs and chips are low contrast; no tactical marks.
	for i: int in range(int(bounds.get_area() / 2500.0)):
		var p := Vector2(rng.randf_range(bounds.position.x, bounds.end.x), rng.randf_range(bounds.position.y, bounds.end.y))
		var shade := Color("131d19", rng.randf_range(0.1, 0.3))
		draw_line(p, p + Vector2(rng.randf_range(1, 6), rng.randf_range(-2, 2)), shade, rng.randf_range(1, 2))
	# Lamps are broad, static floor pools, never additional sight/fog rules.
	for gate: KeyGate in arena.gates:
		lamp_pool(gate.position + Vector2(-42, -28))
	for wall: Rect2 in arena.normal_wall_rects:
		draw_cover(wall, bounds, rng)
	for wall: Rect2 in arena.sealed_wall_rects:
		draw_sealed(wall)

func draw_slabs(bounds: Rect2, rng: RandomNumberGenerator) -> void:
	var y: float = bounds.position.y
	while y < bounds.end.y:
		var height: float = minf(rng.randf_range(260, 430), bounds.end.y - y)
		var x: float = bounds.position.x
		while x < bounds.end.x:
			var width: float = minf(rng.randf_range(280, 520), bounds.end.x - x)
			var rect := Rect2(x, y, width, height)
			draw_rect(rect.grow(-2), Color("a8ac90", rng.randf_range(0.0, 0.035)))
			draw_line(Vector2(x, y), Vector2(x + width, y), Color("161f1a", 0.46), 1.5)
			draw_line(Vector2(x, y), Vector2(x, y + height), Color("161f1a", 0.4), 1.5)
			if rng.randf() < 0.5:
				var crack := PackedVector2Array([Vector2(x+3, y+height*0.4), Vector2(x+14,y+height*0.4+9), Vector2(x+10,y+height*0.4+23), Vector2(x+27,y+height*0.4+32)])
				draw_polyline(crack, Color("111b17", 0.42), 1.0, true)
			x += width
		y += height

func draw_landmarks(rng: RandomNumberGenerator) -> void:
	# Each authored scene owns its floor landmarks; no implicit four-court grid.
	var walls: Node = arena.get_node("Walls")
	var landmarks: Array = walls.get_meta("landmarks", [])
	for landmark: Dictionary in landmarks:
		var rect: Rect2 = landmark["rect"]
		var style: String = landmark.get("style", "bay")
		var label: String = landmark["label"]
		var stamp: Vector2 = rect.position + Vector2(18, 32)
		var font_size: int = clampi(int(rect.size.x / 20.0), 12, 22)
		if style == "lane" and rect.size.y > rect.size.x:
			draw_set_transform(rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 20), -PI * 0.5)
			draw_string(FONT, Vector2.ZERO, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, PAINT)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_string(FONT, stamp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, PAINT)
		match style:
			"queue":
				for lane: int in range(2):
					var x: float = rect.position.x + 56 + lane * 128
					for dash: int in range(int((rect.size.y - 96) / 40)):
						draw_rect(Rect2(x, rect.position.y + 72 + dash * 40, 3, 18), PAINT)
			"loading":
				var start: Vector2 = rect.position + Vector2(rect.size.x * 0.5, rect.size.y - 64)
				for stripe: int in range(8):
					draw_line(start + Vector2(stripe * 20, 0), start + Vector2(stripe * 20 + 24, -36), PAINT, 4)
				for track: int in range(2):
					for mark: int in range(16):
						var p: Vector2 = rect.position + Vector2(rect.size.x * 0.7 + track * 22, 64 + mark * 12)
						draw_line(p, p + Vector2(6, 3), Color("111a16", 0.32), 3)
			"crossing":
				var c: Vector2 = rect.get_center()
				var radius: float = minf(rect.size.x, rect.size.y) * 0.24
				draw_polyline(PackedVector2Array([c + Vector2(-radius, 0), c + Vector2(0, -radius), c + Vector2(radius, 0), c + Vector2(0, radius), c + Vector2(-radius, 0)]), PAINT, 3, true)
			"vault":
				for inset: float in [28.0, 40.0]:
					draw_rect(rect.grow(-inset), Color(PAINT, 0.12), false, 2)
				for i: int in range(4):
					var p: Vector2 = rect.position + Vector2(56 + i * 24, rect.size.y - 56)
					draw_line(p, p + Vector2(12, -20), PAINT, 4)
			"lane":
				var horizontal: bool = rect.size.x > rect.size.y
				var length: float = rect.size.x if horizontal else rect.size.y
				for dash: int in range(int((length - 64) / 40)):
					var p: Vector2 = rect.position + (Vector2(32 + dash * 40, rect.size.y * 0.65) if horizontal else Vector2(rect.size.x * 0.72, 32 + dash * 40))
					draw_line(p, p + (Vector2(18, 0) if horizontal else Vector2(0, 18)), PAINT, 3)
			_:
				var bay := Rect2(rect.position + Vector2(40, 64), Vector2(minf(rect.size.x - 80, 224), 80))
				for corner: Vector2 in [bay.position, bay.position + Vector2(bay.size.x, 0), bay.end, bay.position + Vector2(0, bay.size.y)]:
					var inward: Vector2 = corner.direction_to(bay.get_center()).sign()
					draw_line(corner, corner + Vector2(inward.x * 20, 0), PAINT, 3)
					draw_line(corner, corner + Vector2(0, inward.y * 16), PAINT, 3)
		# Abrasion keeps the floor stamps quieter than cover and key colors.
		for chip: int in range(64):
			var p: Vector2 = stamp + Vector2(rng.randf_range(0, minf(rect.size.x - 32, 240)), rng.randf_range(-28, 12))
			draw_line(p, p + Vector2(rng.randf_range(1, 5), 0), Color("2c302a", 0.55), 1.2)

func shadow(rect: Rect2) -> void:
	draw_rect(Rect2(rect.position + Vector2(5, 7), rect.size + Vector2(3, 3)), Color("0c1410", 0.25))
	draw_rect(Rect2(rect.position + Vector2(2, 4), rect.size), Color("0c1410", 0.45))

func draw_cover(rect: Rect2, bounds: Rect2, rng: RandomNumberGenerator) -> void:
	shadow(rect)
	var interior: bool = bounds.grow(-1).encloses(rect)
	if interior and minf(rect.size.x, rect.size.y) > 40:
		draw_crate(rect)
		return
	# Concrete barricades: pale cap, dark south face, recessed panel joints.
	draw_rect(rect, Color("5d6455"))
	draw_rect(Rect2(rect.position + Vector2(2, 2), rect.size - Vector2(4, 7)), Color("767b67"))
	draw_line(rect.position + Vector2(1, 1), rect.position + Vector2(rect.size.x - 1, 1), Color("a0a18a"), 1.2)
	var vertical: bool = rect.size.y > rect.size.x
	var length: float = rect.size.y if vertical else rect.size.x
	for i: int in range(1, int(length / 96.0)):
		var p: Vector2 = rect.position + (Vector2(0, i * 96) if vertical else Vector2(i * 96, 0))
		draw_line(p, p + (Vector2(rect.size.x, 0) if vertical else Vector2(0, rect.size.y)), Color("414d41"), 2)
	for i: int in range(int(length / 24.0)):
		var p: Vector2 = rect.position + Vector2(rng.randf_range(3, rect.size.x - 3), rng.randf_range(3, rect.size.y - 3))
		draw_line(p, p + Vector2(2, 0), Color("c1bba0", 0.25), 1)

func draw_crate(rect: Rect2) -> void:
	draw_rect(rect, Color("242e24"))
	draw_rect(rect.grow(-3), Color("525f43"))
	draw_rect(rect.grow(-7), Color("687451"))
	for x: int in range(int(rect.position.x + 12), int(rect.end.x - 8), 12):
		draw_line(Vector2(x, rect.position.y + 8), Vector2(x, rect.end.y - 8), Color("465639"), 1)
	for y: float in [rect.position.y + 15, rect.end.y - 18]:
		draw_rect(Rect2(rect.position.x + 1, y, rect.size.x - 2, 6), Color("333f32"))
		draw_line(Vector2(rect.position.x + 2, y), Vector2(rect.end.x - 2, y), Color("889074"), 1)
	draw_string(FONT, rect.position + Vector2(12, rect.size.y * 0.57), "ARM / 07", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("c4bd92"))
	draw_line(rect.position + Vector2(1,1), rect.position + Vector2(rect.size.x-2,1), EDGE, 1.2)

func draw_sealed(rect: Rect2) -> void:
	shadow(rect)
	draw_rect(rect, Color("1a2423"))
	draw_rect(rect.grow(-2), STEEL)
	# A continuous violet gasket identifies ALL swap-impermeable geometry.
	draw_rect(rect.grow(-1), Color("9991ad"), false, 1.6)
	var vertical: bool = rect.size.y > rect.size.x
	var length: float = rect.size.y if vertical else rect.size.x
	for offset: int in range(12, int(length - 3), 40):
		var p: Vector2 = rect.position + (Vector2(3, offset) if vertical else Vector2(offset, 3))
		var rib := Rect2(p, Vector2(rect.size.x - 6, 5) if vertical else Vector2(5, rect.size.y - 6))
		draw_rect(rib, Color("222e2b"))
		draw_line(p, p + (Vector2(rect.size.x - 6, 0) if vertical else Vector2(0, rect.size.y - 6)), Color("727e70"), 1)
		for sign: float in [0.0, 1.0]:
			var bolt: Vector2 = p + (Vector2(sign * (rect.size.x - 7), 2) if vertical else Vector2(2, sign * (rect.size.y - 7)))
			draw_circle(bolt, 1.1, Color("afb59c"), true, -1.0, true)
	# Short warning bands at panel ends reinforce the sealed-wall distinction.
	for offset: int in [7, int(length - 10)]:
		var p: Vector2 = rect.position + (Vector2(4, offset) if vertical else Vector2(offset, 4))
		draw_line(p, p + (Vector2(rect.size.x - 8, 0) if vertical else Vector2(0, rect.size.y - 8)), Color("a69b6c"), 3)

func lamp_pool(p: Vector2) -> void:
	for i: int in range(12, 0, -1):
		draw_circle(p, i * 9.0, Color(0.86, 0.68, 0.32, 0.007), true, -1.0, true)
