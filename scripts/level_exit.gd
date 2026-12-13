@tool
class_name LevelExit
extends Node2D

@export var exit_size := Vector2(64, 96):
	set(value):
		exit_size = value
		queue_redraw()
var active: bool = false

func contains_body(body: ArenaBody) -> bool:
	return Rect2(global_position - exit_size * 0.5, exit_size).has_point(body.global_position)

func set_active(value: bool) -> void:
	active = value
	queue_redraw()

func _draw() -> void:
	var tint := Color("d9d2a4") if active else Color("7f8873")
	var rect := Rect2(-exit_size * 0.5, exit_size)
	draw_rect(rect, Color("19251d"))
	draw_rect(rect.grow(-4), Color("45513d"))
	for y: int in range(int(rect.position.y + 8), int(rect.end.y - 4), 12):
		draw_line(Vector2(rect.position.x + 5, y), Vector2(rect.end.x - 5, y), Color("29362a"), 2)
	draw_rect(rect, tint, false, 3.0)
	for x: float in [rect.position.x, rect.end.x]:
		draw_line(Vector2(x, -exit_size.y * 0.5 + 6), Vector2(x, exit_size.y * 0.5 - 6), tint, 5)
	draw_line(Vector2(-16, 0), Vector2(16, 0), tint, 3.0, true)
	draw_polyline(PackedVector2Array([Vector2(5, -11), Vector2(16, 0), Vector2(5, 11)]), tint, 3.0, true)
	var font: Font = ThemeDB.fallback_font
	var label: String = "EXIT" if active else "EXIT / LOCKED"
	var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(-width * 0.5, -exit_size.y * 0.5 - 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
	for key_id: int in range(3):
		draw_circle(Vector2(-16 + key_id * 16, exit_size.y * 0.5 - 12), 3.0, LevelKey.COLORS[key_id] if active else tint)

