class_name LevelKey
extends RefCounted

const ALL: int = 7
const NAMES: Array[String] = ["ALPHA", "BETA", "GAMMA"]
const COLORS: Array[Color] = [Color("f07579"), Color("71aaff"), Color("f4d36c")]

static func draw_icon(canvas: CanvasItem, origin: Vector2, key_id: int, scale: float = 1.0, opacity: float = 1.0) -> void:
	var tint := Color(COLORS[key_id], opacity)
	canvas.draw_circle(origin, 7.0 * scale, Color(Color("101d26"), opacity))
	canvas.draw_arc(origin, 6.0 * scale, 0.0, TAU, 24, tint, 2.0 * scale, true)
	canvas.draw_line(origin + Vector2(6, 0) * scale, origin + Vector2(21, 0) * scale, tint, 2.5 * scale, true)
	canvas.draw_line(origin + Vector2(16, 0) * scale, origin + Vector2(16, 5) * scale, tint, 2.5 * scale, true)
	canvas.draw_line(origin + Vector2(21, 0) * scale, origin + Vector2(21, 5) * scale, tint, 2.5 * scale, true)

