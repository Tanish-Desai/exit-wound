extends Control

const FONT_SIZE: int = 256
var paused_menu: bool = false:
	set(value):
		paused_menu = value
		queue_redraw()
var display_font := FontVariation.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	display_font.base_font = preload("res://assets/fonts/Inter-Variable.ttf")
	var text_server: TextServer = TextServerManager.get_primary_interface()
	display_font.variation_opentype = {text_server.name_to_tag("weight"): 900.0, text_server.name_to_tag("optical_size"): 32.0}
	resized.connect(queue_redraw)

func _draw() -> void:
	var words: Array[String] = ["EXIT", "WOUND"]
	if paused_menu:
		words.assign(["STILL", "HERE"])
	var reference: Vector2 = display_font.get_string_size("WOUND", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
	var stretch := Vector2(size.x / reference.x, size.y * 0.48 / reference.y)
	for line: int in range(2):
		draw_set_transform(Vector2(0.0, size.y * 0.50 * line), 0.0, stretch)
		draw_string(display_font, Vector2(0.0, display_font.get_ascent(FONT_SIZE)), words[line], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color(1.0, 1.0, 1.0, 0.7))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	if paused_menu:
		draw_string(ThemeDB.fallback_font, Vector2(4.0, size.y + 34.0), "P A U S E D", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("70efd0"))
