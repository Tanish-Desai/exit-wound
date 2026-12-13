extends Control

const FONT_SIZE: int = 256
const CLEAR_TEXT := "CLEARED"
const GAME_OVER_PHRASES: Array[String] = ["Body Less", "Ghosted", "Stranded", "Second Death"]
const CLEAR_INK := Color(1.0, 1.0, 1.0, 0.7)
const VICTORY_CYAN := Color("70efd0")

var text: String = "":
	set(value):
		text = value
		queue_redraw()

var clear_font := FontVariation.new()
var transition_tween: Tween
var blackout: ColorRect
var game_over: bool = false
var game_over_phrase: String = ""
var victory: bool = false
var victory_clock: float = 0.0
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
	victory = false
	victory_clock = 0.0
	game_over = false
	game_over_phrase = ""
	self_modulate = Color.WHITE
	new_transition()
	modulate.a = 1.0
	blackout.modulate.a = 1.0
	transition_tween.tween_property(blackout, "modulate:a", 0.0, arena.level_reveal_seconds)

func show_clear(advance_after: bool) -> void:
	victory = not advance_after and arena.level_index == arena.level_scenes.size() - 1
	victory_clock = 0.0
	new_transition()
	blackout.modulate.a = 0.0
	modulate.a = 0.0
	transition_tween.tween_property(self, "modulate:a", 1.0, arena.clear_fade_seconds)
	if advance_after:
		transition_tween.tween_interval(arena.clear_hold_seconds)
		transition_tween.tween_property(blackout, "modulate:a", 1.0, arena.clear_to_black_seconds)
	queue_redraw()

func show_game_over() -> void:
	victory = false
	if not game_over:
		game_over_phrase = GAME_OVER_PHRASES.pick_random()
	game_over = true
	self_modulate = Color("f05464")
	new_transition()
	blackout.modulate.a = 0.0
	modulate.a = 0.0
	transition_tween.tween_property(self, "modulate:a", 1.0, arena.clear_fade_seconds)
	queue_redraw()

func _process(delta: float) -> void:
	# Heartbeat presentation uses real time and inherits the outcome's pause.
	if victory:
		victory_clock += delta / maxf(Engine.time_scale, 0.001)
	# Redraw with the camera while it eases out of the final swap.
	if arena.level_cleared or game_over:
		queue_redraw()

func _draw() -> void:
	if victory:
		draw_victory()
	elif arena.level_cleared or game_over:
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

func victory_heartbeat() -> float:
	# A soft double beat followed by a rest, rather than a spinning UI pulse.
	var phase: float = fposmod(victory_clock, 1.15)
	return exp(-pow((phase - 0.16) / 0.075, 2.0)) + 0.55 * exp(-pow((phase - 0.34) / 0.09, 2.0))

func draw_victory() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("050d12"))
	var margin: float = minf(size.x, size.y) * 0.045
	draw_rect(Rect2(Vector2.ONE * margin, size - Vector2.ONE * margin * 2.0), Color(VICTORY_CYAN, 0.35), false, 1.5)
	var title := "STILL BEATING"
	var title_size: Vector2 = clear_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var stretch := Vector2(size.x * 0.86 / title_size.x, size.y * 0.15 / title_size.y)
	draw_set_transform(Vector2(size.x * 0.07, size.y * 0.23), 0.0, stretch)
	draw_string(clear_font, Vector2(0, clear_font.get_ascent(FONT_SIZE)), title, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color("e4f4f0"))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var center := Vector2(size.x * 0.5, size.y * 0.58)
	var heart_size: float = minf(size.x * 0.22, size.y * 0.16)
	var beat: float = victory_heartbeat()
	# Broad dim halos support the solid heart without obscuring its silhouette.
	for layer: int in range(5, 0, -1):
		draw_circle(center, heart_size * (0.72 + layer * 0.16 + beat * 0.06), Color(VICTORY_CYAN, 0.012))
	var ripple: float = fposmod(victory_clock, 1.15) / 1.15
	draw_arc(center, heart_size * (0.8 + ripple * 0.65), 0.0, TAU, 96, Color(VICTORY_CYAN, (1.0 - ripple) * 0.24), 1.5, true)
	draw_set_transform(center)
	DeathIcon.heart(self, VICTORY_CYAN, heart_size / 16.0 * (1.0 + beat * 0.12))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var font: Font = ThemeDB.fallback_font
	var caption_size: int = clampi(int(size.x / 48.0), 14, 20)
	for item: Array in [["ALL LEVELS COMPLETE", 0.15, VICTORY_CYAN], ["R / NEW RUN", 0.87, Color("9db6b5")]]:
		var caption: String = item[0]
		var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size).x
		draw_string(font, Vector2((size.x - width) * 0.5, size.y * item[1]), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, caption_size, item[2])

func defeat_letter_scale() -> Vector2:
	var reference: Vector2 = clear_font.get_string_size(CLEAR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var reference_width: float = reference.x
	# Use one shared width reference, so letters have identical proportions
	# across phrases and individual words never need to be stretched to fit.
	for phrase: String in GAME_OVER_PHRASES:
		for word: String in phrase.to_upper().split(" "):
			reference_width = maxf(reference_width, clear_font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x)
	return Vector2(maxf(size.x - 96.0, 1.0) / reference_width, size.y * 0.30 / reference.y)

func defeat_paragraph() -> TextParagraph:
	var paragraph := TextParagraph.new()
	paragraph.width = maxf(size.x - 96.0, 1.0) / defeat_letter_scale().x
	paragraph.alignment = HORIZONTAL_ALIGNMENT_CENTER
	paragraph.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	paragraph.add_string(game_over_phrase.to_upper(), clear_font, FONT_SIZE)
	return paragraph

func draw_defeat_banner() -> void:
	# Match CLEARED's heavy, expanded treatment with shared letter scaling.
	var paragraph: TextParagraph = defeat_paragraph()
	var letter_scale: Vector2 = defeat_letter_scale()
	var height: float = paragraph.get_size().y * letter_scale.y
	var top: float = maxf(32.0, (size.y - height - 112.0) * 0.5)
	draw_set_transform(Vector2(48.0, top), 0.0, letter_scale)
	paragraph.draw(get_canvas_item(), Vector2.ZERO, CLEAR_INK)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var font: Font = ThemeDB.fallback_font
	var subtext_y: float = top + height + 32.0
	for line: int in range(2):
		var caption: String = "GAME OVER" if line == 0 else "R / RESTART"
		var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, Vector2((size.x - width) * 0.5, subtext_y + line * 44.0), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color.WHITE)
