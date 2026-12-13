extends Control
## Non-modal, location-aware tips. These never stop the game or capture attacks.

signal skip_requested

const GLASS: Shader = preload("res://shaders/tutorial_glass.gdshader")
var tip: Dictionary
var notice: Dictionary
var skip := Button.new()
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui_theme := Theme.new()
	ui_theme.default_font = preload("res://assets/fonts/Inter-Variable.ttf")
	ui_theme.default_font_size = 17
	ui_theme.set_color("font_color", "Label", Color("eff5f2"))
	theme = ui_theme
	# Capture the world once, before drawing either glass box or the skip button.
	var capture := BackBufferCopy.new()
	capture.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(capture)
	tip = make_card("Tip")
	notice = make_card("Notice")
	notice.panel.hide()
	notice.glass.hide()
	var skip_glass := ColorRect.new()
	skip_glass.material = glass_material()
	skip_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skip_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skip_glass.show_behind_parent = true
	skip.name = "SkipTutorial"
	skip.text = "SKIP TUTORIAL  >"
	skip.custom_minimum_size = Vector2(184, 44)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		skip.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	skip.add_theme_color_override("font_color", Color("dfebe7"))
	skip.add_theme_color_override("font_hover_color", Color("70efd0"))
	skip.add_child(skip_glass)
	add_child(skip)
	skip.resized.connect(func() -> void: skip_glass.material.set_shader_parameter("surface_size", skip.size))
	skip.pressed.connect(func() -> void: skip_requested.emit())
	resized.connect(layout_hud)
	layout_hud()

func glass_material() -> ShaderMaterial:
	var surface := ShaderMaterial.new()
	surface.shader = GLASS
	return surface

func make_card(card_name: String) -> Dictionary:
	var glass := ColorRect.new()
	glass.name = card_name + "Glass"
	glass.material = glass_material()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glass)
	var panel := PanelContainer.new()
	panel.name = card_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var margins := StyleBoxEmpty.new()
	margins.content_margin_left = 18
	margins.content_margin_right = 18
	margins.content_margin_top = 14
	margins.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", margins)
	add_child(panel)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 6)
	panel.add_child(content)
	var heading := Label.new()
	heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heading.add_theme_font_size_override("font_size", 12)
	heading.add_theme_color_override("font_color", Color("70efd0"))
	content.add_child(heading)
	var body := Label.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(body)
	panel.minimum_size_changed.connect(func() -> void: layout_hud.call_deferred())
	return {"panel": panel, "glass": glass, "heading": heading, "body": body}

func show_tip(heading: String, message: String) -> void:
	if tip.body.text == message:
		return
	tip.heading.text = heading
	tip.body.text = message
	layout_hud.call_deferred()

func show_notice(message: String, heading: String) -> void:
	notice.heading.text = heading
	notice.body.text = message
	notice.panel.show()
	notice.glass.show()
	layout_hud.call_deferred()

func hide_notice() -> void:
	notice.panel.hide()
	notice.glass.hide()

func layout_hud() -> void:
	if not is_node_ready():
		return
	var card_width: float = minf(460.0, size.x - 40.0)
	for card: Dictionary in [tip, notice]:
		card.panel.custom_minimum_size.x = card_width
		card.panel.reset_size()
	tip.panel.position = Vector2(20, size.y - tip.panel.size.y - 24)
	notice.panel.position = tip.panel.position - Vector2(0, notice.panel.size.y + 10)
	for card: Dictionary in [tip, notice]:
		card.glass.position = card.panel.position
		card.glass.size = card.panel.size
		card.glass.material.set_shader_parameter("surface_size", card.panel.size)
	skip.size = skip.custom_minimum_size
	skip.position = Vector2(size.x - skip.size.x - 24, 24)
	var minimap: Control = arena.get_node("HUD/Minimap")
	if size.x < 880:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		minimap.position = Vector2(24, 96)
		minimap.size = Vector2(136, 100)
	else:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		minimap.position = Vector2(size.x - 220, size.y - 168)
		minimap.size = Vector2(196, 144)

func pointer_over_controls() -> bool:
	# Tips pass mouse input through to combat. Only Skip is an interactive control.
	return skip.get_global_rect().has_point(get_global_mouse_position())
