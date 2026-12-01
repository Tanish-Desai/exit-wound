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
	var tint := Color("70efd0") if active else Color("64747e")
	draw_rect(Rect2(-exit_size * 0.5, exit_size), Color(tint, 0.12))
	draw_rect(Rect2(-exit_size * 0.5, exit_size), tint, false, 3.0)
	draw_line(Vector2(-16, 0), Vector2(16, 0), tint, 3.0, true)
	draw_polyline(PackedVector2Array([Vector2(5, -11), Vector2(16, 0), Vector2(5, 11)]), tint, 3.0, true)
	var font: Font = ThemeDB.fallback_font
	var label: String = "EXIT" if active else "EXIT / LOCKED"
	var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, Vector2(-width * 0.5, -exit_size.y * 0.5 - 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
	for key_id: int in range(3):
		draw_circle(Vector2(-16 + key_id * 16, exit_size.y * 0.5 - 12), 3.0, LevelKey.COLORS[key_id] if active else tint)

