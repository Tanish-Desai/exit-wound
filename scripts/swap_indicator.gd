extends Control

const ACTIVATION_SECONDS: float = 0.7
const ACTIVATION_PERIOD: float = 0.35
const WARNING_PERIOD: float = 0.9
const URGENT_PERIOD: float = 0.4

var active: bool = false
var activation_left: float = 0.0
var pulse_phase: float = 0.0
var blink_period: float = 0.0
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()

func _process(delta: float) -> void:
	var duration: float = arena.emergency_window if arena.emergency else arena.normal_window
	var elapsed: float = 1.0 - arena.swap_left / maxf(duration, 0.001)
	# Visual pulses use real time; urgency checkpoints use the simulation's swap timer.
	update_indicator(arena.targeting_slowed, elapsed, delta / maxf(Engine.time_scale, 0.001))

func update_indicator(is_active: bool, elapsed: float, real_delta: float) -> void:
	if not is_active:
		active = false
		blink_period = 0.0
		hide()
		return
	if not active:
		active = true
		activation_left = ACTIVATION_SECONDS
		pulse_phase = 0.0
		blink_period = ACTIVATION_PERIOD
	show()
	activation_left = maxf(0.0, activation_left - real_delta)
	var period: float = 0.0
	if activation_left > 0.0:
		period = ACTIVATION_PERIOD
	elif elapsed >= 0.75:
		period = URGENT_PERIOD
	elif elapsed >= 0.5:
		period = WARNING_PERIOD
	blink_period = period
	if period > 0.0:
		pulse_phase = fmod(pulse_phase + real_delta / period, 1.0)
		# Cosine fades continuously from solid to transparent and back.
		modulate.a = 0.5 + 0.5 * cos(pulse_phase * TAU)
	else:
		pulse_phase = 0.0
		modulate.a = 1.0
	queue_redraw()

func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_circle(center, 38.0, Color.BLACK)
	draw_arc(center, 38.0, 0.0, TAU, 64, Color.WHITE, 2.0, true)
	var bar := StyleBoxFlat.new()
	bar.bg_color = Color.WHITE
	bar.set_corner_radius_all(2)
	for x: float in [-15.0, 5.0]:
		draw_style_box(bar, Rect2(center + Vector2(x, -17.0), Vector2(10.0, 34.0)))
