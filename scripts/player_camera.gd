extends Camera2D

@export_range(0.5, 4.0, 0.05) var zoom_amount: float = 1.6
@export_range(0.1, 20.0, 0.1) var follow_strength: float = 4.0
@export_range(0.0, 0.8, 0.05) var swap_zoom_out_fraction: float = 0.4
@export_range(0.1, 20.0, 0.1) var zoom_strength: float = 6.0
@export_range(0.0, 100.0, 1.0) var swap_frame_padding: float = 24.0
@export_range(4.0, 40.0, 1.0) var parasite_follow_strength: float = 24.0
@export_range(0.05, 0.6, 0.01) var parasite_zoom_in_seconds: float = 0.22
@export_range(1.0, 2.0, 0.05) var parasite_zoom_multiplier: float = 1.35

var parasite: SwapParasite
var held_swap_zoom: float = 1.0
var handoff: float = 0.0
var zoom_in_elapsed: float = 0.0
var zoom_in_start: float = 1.0
var zoom_in_position: Vector2

@onready var arena: Node2D = get_parent()

func _ready() -> void:
	process_priority = 50
	zoom = Vector2.ONE * zoom_amount

func _process(delta: float) -> void:
	if not is_instance_valid(arena.player):
		return
	# Keep camera responsiveness consistent during slow motion.
	var real_delta: float = delta / maxf(Engine.time_scale, 0.001)
	if is_instance_valid(parasite) and parasite.active and parasite.waiting_for_camera:
		# Frame the departure completely before launching. Real time inherits pause.
		zoom_in_elapsed = minf(zoom_in_elapsed + real_delta, parasite_zoom_in_seconds)
		var t: float = zoom_in_elapsed / parasite_zoom_in_seconds
		var eased: float = t * t * (3.0 - 2.0 * t)
		zoom = Vector2.ONE * lerpf(zoom_in_start, held_swap_zoom, eased)
		global_position = zoom_in_position.lerp(parasite.origin, eased)
		if t >= 1.0:
			parasite.launch()
		force_update_scroll()
		return
	var focus: Vector2 = arena.player.global_position
	if is_instance_valid(parasite) and parasite.active:
		focus = parasite.focus_position
		handoff = 1.0
	else:
		handoff = move_toward(handoff, 0.0, real_delta / 0.18)
	var strength: float = lerpf(follow_strength, parasite_follow_strength, handoff)
	global_position = global_position.lerp(focus, 1.0 - exp(-strength * real_delta))
	zoom = zoom.lerp(Vector2.ONE * desired_zoom(), 1.0 - exp(-zoom_strength * real_delta))
	force_update_scroll()

func desired_zoom() -> float:
	if is_instance_valid(parasite) and parasite.active:
		return held_swap_zoom
	if not arena.is_swap_window_open():
		return zoom_amount
	var reach: float = arena.emergency_range if arena.emergency else arena.normal_range
	var offset: Vector2 = (global_position - arena.player.global_position).abs()
	var size: Vector2 = get_viewport_rect().size
	var fit: float = minf(size.x / (2.0 * (reach + swap_frame_padding + offset.x)), size.y / (2.0 * (reach + swap_frame_padding + offset.y)))
	var swap_zoom: float = minf(zoom_amount * (1.0 - swap_zoom_out_fraction), fit)
	return swap_zoom

func snap_to_player() -> void:
	parasite = null
	handoff = 0.0
	if is_instance_valid(arena.player):
		zoom = Vector2.ONE * zoom_amount
		global_position = arena.player.global_position
		force_update_scroll()

func follow_parasite(effect: SwapParasite) -> void:
	parasite = effect
	zoom_in_start = zoom.x
	zoom_in_position = global_position
	zoom_in_elapsed = 0.0
	held_swap_zoom = maxf(zoom_amount * parasite_zoom_multiplier, zoom.x)
	if not effect.completed.is_connected(_on_parasite_completed):
		effect.completed.connect(_on_parasite_completed)

func _on_parasite_completed() -> void:
	parasite = null
