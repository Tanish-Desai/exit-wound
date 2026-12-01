extends ColorRect

const MAX_BLOCKERS: int = 32
@export_range(0.5, 1.0, 0.01) var obscurity: float = 0.97
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Update after the camera so the mask follows the smoothed view exactly.
	process_priority = 100
	var fog_material := ShaderMaterial.new()
	fog_material.shader = preload("res://shaders/barrier_fog.gdshader")
	material = fog_material

func _process(_delta: float) -> void:
	visible = not arena.finished and is_instance_valid(arena.player)
	if not visible:
		return
	var canvas: Transform2D = get_viewport().get_canvas_transform()
	var rects := PackedVector4Array()
	for rect: Rect2 in arena.swap_blockers:
		var screen_rect: Rect2 = canvas * rect
		rects.append(Vector4(screen_rect.position.x, screen_rect.position.y, screen_rect.end.x, screen_rect.end.y))
	var count: int = mini(rects.size(), MAX_BLOCKERS)
	rects.resize(MAX_BLOCKERS)
	material.set_shader_parameter("blockers", rects)
	material.set_shader_parameter("blocker_count", count)
	material.set_shader_parameter("player_position", canvas * arena.player.global_position)
	material.set_shader_parameter("obscurity", obscurity)
	var bounds: Rect2 = canvas * Rect2(40, 136, 1072, 520)
	material.set_shader_parameter("arena_bounds", Vector4(bounds.position.x, bounds.position.y, bounds.end.x, bounds.end.y))

