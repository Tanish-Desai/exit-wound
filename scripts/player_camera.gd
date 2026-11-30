extends Camera2D

@export_range(0.5, 4.0, 0.05) var zoom_amount: float = 1.6
@export_range(0.1, 20.0, 0.1) var follow_strength: float = 4.0
@export_range(0.0, 0.8, 0.05) var swap_zoom_out_fraction: float = 0.4
@export_range(0.1, 20.0, 0.1) var zoom_strength: float = 6.0
@export_range(0.0, 100.0, 1.0) var swap_frame_padding: float = 24.0

@onready var arena: Node2D = get_parent()

func _ready() -> void:
	process_priority = 50
	zoom = Vector2.ONE * zoom_amount

func _process(delta: float) -> void:
	if not is_instance_valid(arena.player):
		return
	# Keep camera responsiveness consistent during slow motion.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	global_position = global_position.lerp(arena.player.global_position, 1.0 - exp(-follow_strength * real_delta))
	zoom = zoom.lerp(Vector2.ONE * desired_zoom(), 1.0 - exp(-zoom_strength * real_delta))
	force_update_scroll()

func desired_zoom() -> float:
	if arena.finished or arena.swap_left <= 0.0:
		return zoom_amount
	var reach: float = arena.emergency_range if arena.emergency else arena.normal_range
	var offset: Vector2 = (global_position - arena.player.global_position).abs()
	var size: Vector2 = get_viewport_rect().size
	var fit: float = minf(size.x / (2.0 * (reach + swap_frame_padding + offset.x)), size.y / (2.0 * (reach + swap_frame_padding + offset.y)))
	return minf(zoom_amount * (1.0 - swap_zoom_out_fraction), fit)

func snap_to_player() -> void:
	if is_instance_valid(arena.player):
		zoom = Vector2.ONE * zoom_amount
		global_position = arena.player.global_position
		force_update_scroll()
