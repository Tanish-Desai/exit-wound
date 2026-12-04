class_name DeathIcon
extends RefCounted

static func heart(canvas: CanvasItem, tint: Color, scale: float = 1.0) -> void:
	var points := PackedVector2Array()
	for i: int in range(64):
		var angle: float = TAU * i / 64.0
		points.append(Vector2(16.0 * pow(sin(angle), 3), -(13.0 * cos(angle) - 5.0 * cos(2.0 * angle) - 2.0 * cos(3.0 * angle) - cos(4.0 * angle))) * scale)
	canvas.draw_colored_polygon(points, tint)

static func skull(canvas: CanvasItem, tint: Color, scale: float = 1.0) -> void:
	canvas.draw_circle(Vector2(0, -4) * scale, 12.0 * scale, tint)
	canvas.draw_rect(Rect2(Vector2(-8, 2) * scale, Vector2(16, 12) * scale), tint)
	for x: float in [-5.0, 5.0]:
		canvas.draw_circle(Vector2(x, -4) * scale, 3.5 * scale, Color.BLACK)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(-2, 4) * scale, Vector2(2, 4) * scale, Vector2(0, 0) * scale]), Color.BLACK)
	for x: float in [-4.0, 0.0, 4.0]:
		canvas.draw_line(Vector2(x, 9) * scale, Vector2(x, 14) * scale, Color.BLACK, scale * 1.5)
