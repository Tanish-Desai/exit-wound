extends Control

const FONT_SIZE: int = 256
const CLEAR_TEXT := "CLEARED"
const CLEAR_INK := Color(1.0, 1.0, 1.0, 0.7)

var text: String = "":
	set(value):
		text = value
		queue_redraw()

var clear_font := FontVariation.new()
var transition_tween: Tween
var blackout: ColorRect
var game_over: bool = false
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clear_font.base_font = preload("res://assets/fonts/Inter-Variable.ttf")
	var text_server: TextServer = TextServerManager.get_primary_interface()
	clear_font.variation_opentype = {text_server.name_to_tag("weight"): 900.0, text_server.name_to_tag("optical_size"): 32.0}
	blackout = ColorRect.new()
	blackout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	blackout.color = Color.BLACK
	blackout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(blackout)

func new_transition() -> void:
	if transition_tween != null and transition_tween.is_valid():
		transition_tween.kill()
	# Real-time presentation; the bound tween inherits gameplay's pause behavior.
	transition_tween = create_tween().set_ignore_time_scale(true)
	transition_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func reveal_level() -> void:
	game_over = false
	self_modulate = Color.WHITE
	new_transition()
	modulate.a = 1.0
	blackout.modulate.a = 1.0
	transition_tween.tween_property(blackout, "modulate:a", 0.0, arena.level_reveal_seconds)

func show_clear(advance_after: bool) -> void:
	new_transition()
	blackout.modulate.a = 0.0
	modulate.a = 0.0
	transition_tween.tween_property(self, "modulate:a", 1.0, arena.clear_fade_seconds)
	if advance_after:
		transition_tween.tween_interval(arena.clear_hold_seconds)
		transition_tween.tween_property(blackout, "modulate:a", 1.0, arena.clear_to_black_seconds)

func show_game_over() -> void:
	game_over = true
	self_modulate = Color("f05464")
	new_transition()
	blackout.modulate.a = 0.0
	modulate.a = 0.0
	transition_tween.tween_property(self, "modulate:a", 1.0, arena.clear_fade_seconds)
	queue_redraw()

func _process(_delta: float) -> void:
	# Redraw with the camera while it eases out of the final swap.
	if arena.level_cleared or game_over:
		queue_redraw()

func _draw() -> void:
	if arena.level_cleared or game_over:
		draw_clear_world()
		draw_clear_banner()
	elif not text.is_empty():
		var font: Font = ThemeDB.fallback_font
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)

func draw_clear_world() -> void:
	# Cover the colored world, then redraw the same geometry as black fills / white edges.
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	draw_set_transform_matrix(get_viewport().get_canvas_transform() * arena.global_transform)
	draw_rect(arena.level_bounds, Color.WHITE, false, 1.0)
	for wall: Rect2 in arena.wall_rects:
		draw_rect(wall, Color.BLACK)
		draw_rect(wall, Color.WHITE, false, 1.0)
	for body: ArenaBody in arena.bodies:
		if not is_instance_valid(body):
			continue
		draw_set_transform_matrix(get_viewport().get_canvas_transform() * body.global_transform)
		if game_over and body != arena.player and body.alive:
			# Enemy silhouettes keep their body/weapon shapes on defeat. Only
			# the possessed body uses the heart-to-skull presentation.
			body.draw_outline_visuals(self)
		else:
			body.draw_visuals(self, true)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if game_over:
		draw_rect(Rect2(Vector2(16, 16), size - Vector2(32, 32)), Color.WHITE, false, 2.0)

func draw_clear_banner() -> void:
	if game_over:
		draw_defeat_banner()
		return
	var banner: String = CLEAR_TEXT
	var text_size: Vector2 = clear_font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	# A deliberately expanded 900-weight face spans the viewport at any aspect ratio.
	var stretch := Vector2(size.x / text_size.x, size.y * 0.36 / text_size.y)
	var top: float = (size.y - text_size.y * stretch.y) * 0.5
	draw_set_transform(Vector2(0.0, top), 0.0, stretch)
	draw_string(clear_font, Vector2(0.0, clear_font.get_ascent(FONT_SIZE)), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, CLEAR_INK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if arena.level_index == arena.level_scenes.size() - 1:
		var font: Font = ThemeDB.fallback_font
		var width: float = font.get_string_size("YOU WIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.72), "YOU WIN", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)

func draw_defeat_banner() -> void:
	var banner := "GAME OVER"
	var text_size: Vector2 = clear_font.get_string_size(banner, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var stretch := Vector2(size.x / text_size.x, size.y * 0.36 / text_size.y)
	var top: float = (size.y - text_size.y * stretch.y) * 0.5
	draw_set_transform(Vector2(0, top), 0.0, stretch)
	draw_string(clear_font, Vector2(0, clear_font.get_ascent(FONT_SIZE)), banner, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, CLEAR_INK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_string(ThemeDB.fallback_font, Vector2(size.x * 0.5 - 72, size.y * 0.88), "R / RESTART", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
