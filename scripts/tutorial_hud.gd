extends Control
## Tutorial-only instructions; the normal run keeps its minimal HUD.

signal action_requested
signal retry_requested
signal skip_requested

const INK := Color("70efd0")
var panel := PanelContainer.new()
var progress := Label.new()
var title := Label.new()
var explanation := Label.new()
var task := Label.new()
var feedback := Label.new()
var action := Button.new()
var retry := Button.new()
var skip := Button.new()
@onready var arena: Node2D = get_parent().get_parent()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ui_theme := Theme.new()
	ui_theme.default_font = preload("res://assets/fonts/Inter-Variable.ttf")
	ui_theme.default_font_size = 16
	ui_theme.set_color("font_color", "Label", Color("e3eee9"))
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var button_style := StyleBoxFlat.new()
		button_style.bg_color = Color("142a29") if state in ["hover", "pressed"] else Color("101c20")
		button_style.border_color = INK if state in ["hover", "focus"] else Color("425a5c")
		button_style.set_border_width_all(1)
		button_style.content_margin_left = 14
		button_style.content_margin_right = 14
		ui_theme.set_stylebox(state, "Button", button_style)
	ui_theme.set_color("font_color", "Button", INK)
	ui_theme.set_color("font_disabled_color", "Button", Color("748988"))
	theme = ui_theme
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color(0.025, 0.05, 0.06, 0.97)
	surface.border_color = Color("486c6c")
	surface.set_border_width_all(1)
	surface.content_margin_left = 20
	surface.content_margin_right = 20
	surface.content_margin_top = 14
	surface.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", surface)
	add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 7)
	panel.add_child(content)
	for label: Label in [progress, title, explanation, task, feedback]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		content.add_child(label)
	progress.add_theme_font_size_override("font_size", 12)
	progress.add_theme_color_override("font_color", Color("91aaa9"))
	title.add_theme_font_size_override("font_size", 23)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task.add_theme_color_override("font_color", INK)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size", 14)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	content.add_child(buttons)
	for button: Button in [action, retry]:
		button.custom_minimum_size = Vector2(150, 40)
		buttons.add_child(button)
	retry.text = "RETRY LESSON / R"
	action.pressed.connect(func() -> void: action_requested.emit())
	retry.pressed.connect(func() -> void: retry_requested.emit())
	skip.name = "SkipTutorial"
	skip.text = "SKIP TUTORIAL  >"
	skip.custom_minimum_size = Vector2(190, 44)
	add_child(skip)
	skip.pressed.connect(func() -> void: skip_requested.emit())
	resized.connect(layout_hud)
	panel.minimum_size_changed.connect(layout_hud)
	layout_hud()

func show_lesson(index: int, total: int, lesson: Dictionary) -> void:
	progress.text = "TUTORIAL  /  %02d OF %02d  /  PRACTICE RESETS BETWEEN DRILLS" % [index + 1, total]
	title.text = lesson.title
	explanation.text = lesson.explanation
	task.text = lesson.task
	feedback.text = "Read first. Time and enemies wait until you press TRY IT."
	action.text = "TRY IT"
	action.disabled = false
	retry.disabled = false
	action.release_focus()
	layout_hud.call_deferred()

func show_started() -> void:
	action.text = "COMPLETE THE TASK"
	action.disabled = true
	action.release_focus()

func show_success(message: String, last: bool) -> void:
	feedback.text = message
	action.text = "START RUN  >" if last else "CONTINUE  >"
	action.disabled = false
	layout_hud.call_deferred()

func show_failure() -> void:
	feedback.text = "Body lost. R or RETRY LESSON restores this drill. In a run, Game Over retries the current level."
	action.text = "RETRY LESSON"
	action.disabled = false
	layout_hud.call_deferred()

func layout_hud() -> void:
	if not is_node_ready():
		return
	panel.custom_minimum_size.x = minf(660.0, size.x - 32.0) if size.x < 960 else minf(700.0, size.x - 340.0)
	panel.reset_size()
	panel.position = Vector2(16, size.y - panel.size.y - 16)
	skip.size = skip.custom_minimum_size
	skip.position = Vector2(size.x - skip.size.x - 24, 24)
	var minimap: Control = arena.get_node("HUD/Minimap")
	if size.x < 960:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		minimap.position = Vector2(24, 96)
		minimap.size = Vector2(172, 156)
	else:
		minimap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		minimap.position = Vector2(size.x - 292, size.y - 304)
		minimap.size = Vector2(268, 220)

func pointer_over_controls() -> bool:
	var cursor: Vector2 = get_global_mouse_position()
	return panel.get_global_rect().has_point(cursor) or skip.get_global_rect().has_point(cursor)
