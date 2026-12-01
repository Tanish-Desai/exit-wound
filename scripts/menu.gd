extends Control

signal start_requested
signal resume_requested

const ACCENT := Color("70efd0")
const CONTROLS: Array[Array] = [
	["WASD / Arrows", "Move"],
	["Mouse", "Aim"],
	["LMB / Space", "Attack (hold)"],
	["RMB / E", "Swap into selected body"],
	["Mouse wheel", "Cycle swap targets"],
	["Q", "Self-damage · 4 HP"],
	["Esc", "Pause / resume"],
	["R", "Restart run"],
	["L", "Toggle enemy movement"],
	["K", "Toggle enemy attacks"],
]

var paused_menu: bool = false
@onready var heading: Label = $Center/Content/Heading
@onready var subtitle: Label = $Center/Content/Subtitle
@onready var actions: VBoxContainer = $Center/Content/Actions
@onready var controls: VBoxContainer = $Center/Content/Controls
@onready var resume_button: Button = $Center/Content/Actions/Resume
@onready var start_button: Button = $Center/Content/Actions/Start
@onready var show_controls_button: Button = $Center/Content/Actions/ShowControls
@onready var back_button: Button = $Center/Content/Controls/Back

func _ready() -> void:
	var menu_theme := Theme.new()
	menu_theme.default_font_size = 20
	menu_theme.set_color("font_color", "Label", Color("e3eee9"))
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("142b32") if state == "normal" else Color("234b50")
		style.border_color = ACCENT if state != "normal" else Color("36535b")
		style.set_border_width_all(2 if state == "focus" else 1)
		style.set_corner_radius_all(6)
		style.content_margin_left = 24.0
		style.content_margin_right = 24.0
		menu_theme.set_stylebox(state, "Button", style)
	menu_theme.set_color("font_color", "Button", Color("e3eee9"))
	menu_theme.set_color("font_hover_color", "Button", ACCENT)
	theme = menu_theme
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	for binding: Array in CONTROLS:
		var key := Label.new()
		key.text = binding[0]
		key.add_theme_color_override("font_color", ACCENT)
		key.add_theme_font_size_override("font_size", 17)
		controls.get_node("Bindings").add_child(key)
		var description := Label.new()
		description.text = binding[1]
		description.add_theme_font_size_override("font_size", 17)
		controls.get_node("Bindings").add_child(description)
	start_button.pressed.connect(func() -> void: start_requested.emit())
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	show_controls_button.pressed.connect(show_controls)
	back_button.pressed.connect(hide_controls)

func show_menu(is_paused: bool) -> void:
	paused_menu = is_paused
	show()
	hide_controls()

func show_controls() -> void:
	actions.hide()
	controls.show()
	heading.text = "CONTROLS"
	subtitle.text = "Every body carries its own health, weapon, and keys."
	back_button.grab_focus()

func hide_controls() -> void:
	controls.hide()
	actions.show()
	heading.text = "PAUSED" if paused_menu else "BORROWED BODIES"
	subtitle.text = "The next move is yours." if paused_menu else "One occupant. Many bodies."
	resume_button.visible = paused_menu
	if paused_menu:
		resume_button.grab_focus()
	else:
		start_button.grab_focus()

func controls_visible() -> bool:
	return visible and controls.visible
