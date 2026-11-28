extends Node2D

@onready var arena: Node2D = get_parent().get_parent()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var blend: float = clampf((1.0 - Engine.time_scale) / maxf(1.0 - arena.swap_time_scale, 0.001), 0.0, 1.0)
	if blend <= 0.0:
		return
	draw_rect(get_viewport_rect(), Color(0.0, 0.0, 0.0, arena.swap_dim_strength * blend))
	for body: ArenaBody in [arena.player, arena.selected]:
		if not is_instance_valid(body) or not body.alive:
			continue
		draw_set_transform_matrix(get_viewport().get_canvas_transform() * body.global_transform)
		body.draw_visuals(self)
		if body == arena.selected:
			draw_arc(Vector2.ZERO, 35.0, 0.0, TAU, 32, Color.WHITE, 3.0)
