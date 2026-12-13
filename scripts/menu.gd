extends Control

signal start_requested
signal tutorial_requested
signal resume_requested
signal main_menu_requested
signal quit_requested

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

@export_range(0.1, 0.6, 0.02) var fade_seconds: float = 0.24
var paused_menu: bool = false
var confirmation_action: String = ""
var transition_tween: Tween
var modal_tween: Tween
var ring_tween: Tween
var ring_position := Vector2.ZERO:
	set(value):
		ring_position = value
		queue_redraw()

@onready var heading: Control = $Heading
@onready var actions: VBoxContainer = $Actions
@onready var controls: Control = $Controls
@onready var resume_button: Button = $Actions/Resume
@onready var start_button: Button = $Actions/Start
@onready var tutorial_button: Button = $Actions/Tutorial
@onready var show_controls_button: Button = $Actions/ShowControls
@onready var main_menu_button: Button = $Actions/MainMenu
@onready var quit_button: Button = $Actions/Quit
@onready var back_button: Button = $Controls/Margin/Content/Back
@onready var confirmation: Control = $Confirmation
@onready var cancel_button: Button = $Confirmation/Margin/Content/Buttons/Cancel
@onready var confirm_button: Button = $Confirmation/Margin/Content/Buttons/Confirm

func _ready() -> void:
	var menu_theme := Theme.new()
	menu_theme.default_font = preload("res://assets/fonts/Inter-Variable.ttf")
	menu_theme.default_font_size = 18
	menu_theme.set_color("font_color", "Label", Color("e3eee9"))
	for state: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		# The shader behind each native button supplies the outline and glass.
		var style := StyleBoxEmpty.new()
		style.content_margin_left = 20.0
		style.content_margin_right = 20.0
		menu_theme.set_stylebox(state, "Button", style)
	menu_theme.set_color("font_color", "Button", Color("c4d5d3"))
	menu_theme.set_color("font_hover_color", "Button", ACCENT)
	menu_theme.set_color("font_focus_color", "Button", ACCENT)
	menu_theme.set_color("font_pressed_color", "Button", Color.WHITE)
	theme = menu_theme
	$Version.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	for binding: Array in CONTROLS:
		var key := Label.new()
		key.text = binding[0]
		key.add_theme_color_override("font_color", ACCENT)
		key.add_theme_font_size_override("font_size", 16)
		controls.get_node("Margin/Content/Scroll/Body/Bindings").add_child(key)
		var description := Label.new()
		description.text = binding[1]
		description.add_theme_font_size_override("font_size", 16)
		controls.get_node("Margin/Content/Scroll/Body/Bindings").add_child(description)
	start_button.pressed.connect(func() -> void:
		if paused_menu:
			show_confirmation("restart")
		else:
			start_requested.emit()
	)
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	tutorial_button.pressed.connect(func() -> void: tutorial_requested.emit())
	main_menu_button.pressed.connect(func() -> void: show_confirmation("main"))
	quit_button.pressed.connect(func() -> void: quit_requested.emit())
	show_controls_button.pressed.connect(show_controls)
	back_button.pressed.connect(hide_controls)
	cancel_button.pressed.connect(hide_confirmation)
	confirm_button.pressed.connect(confirm_action)
	for button: Button in actions.get_children():
		button.focus_entered.connect(func() -> void: select_button(button))
		button.mouse_entered.connect(func() -> void: button.grab_focus())
	actions.sort_children.connect(func() -> void: sync_selection.call_deferred())
	resized.connect(layout_menu)
	layout_menu()

func presentation_tween() -> Tween:
	# Deliberately real-time and active while the simulation is paused.
	return create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func show_menu(is_paused: bool) -> void:
	if transition_tween != null and transition_tween.is_valid():
		transition_tween.kill()
	paused_menu = is_paused
	$Backdrop.paused_menu = is_paused
	heading.paused_menu = is_paused
	resume_button.visible = is_paused
	tutorial_button.visible = not is_paused
	main_menu_button.visible = is_paused
	quit_button.visible = not is_paused
	start_button.text = "RESTART RUN" if is_paused else "START RUN"
	show()
	modulate.a = 0.0
	hide_confirmation(false)
	hide_controls()
	layout_menu()
	var first_button: Button = resume_button if paused_menu else tutorial_button
	first_button.grab_focus()
	select_button(first_button, true)
	transition_tween = presentation_tween()
	transition_tween.tween_property(self, "modulate:a", 1.0, fade_seconds)

func fade_out() -> void:
	if transition_tween != null and transition_tween.is_valid():
		transition_tween.kill()
	set_buttons_enabled(false)
	transition_tween = presentation_tween()
	transition_tween.tween_property(self, "modulate:a", 0.0, fade_seconds)
	await transition_tween.finished
	hide()
	set_buttons_enabled(true)

func set_buttons_enabled(enabled: bool) -> void:
	for button: Node in find_children("*", "Button", true, false):
		(button as Button).disabled = not enabled

func show_controls() -> void:
	actions.hide()
	heading.hide()
	controls.show()
	back_button.grab_focus()
	layout_menu()
	queue_redraw()

func hide_controls() -> void:
	controls.hide()
	actions.show()
	heading.show()
	(resume_button if paused_menu else start_button).grab_focus()
	queue_redraw()

func controls_visible() -> bool:
	return visible and controls.visible

func show_confirmation(action: String) -> void:
	confirmation_action = action
	$Confirmation/Margin/Content/Title.text = "START OVER?" if action == "restart" else "QUIT TO MENU?"
	confirm_button.text = "RESTART" if action == "restart" else "LEAVE RUN"
	$ModalShade.show()
	$ModalCapture.show()
	confirmation.show()
	# Keep keyboard navigation inside the modal, just as mouse input is blocked.
	for button: Button in actions.get_children():
		button.focus_mode = Control.FOCUS_NONE
	cancel_button.focus_neighbor_left = cancel_button.get_path_to(confirm_button)
	cancel_button.focus_neighbor_right = cancel_button.get_path_to(confirm_button)
	cancel_button.focus_next = cancel_button.get_path_to(confirm_button)
	cancel_button.focus_previous = cancel_button.get_path_to(confirm_button)
	confirm_button.focus_neighbor_left = confirm_button.get_path_to(cancel_button)
	confirm_button.focus_neighbor_right = confirm_button.get_path_to(cancel_button)
	confirm_button.focus_next = confirm_button.get_path_to(cancel_button)
	confirm_button.focus_previous = confirm_button.get_path_to(cancel_button)
	cancel_button.grab_focus()
	if modal_tween != null and modal_tween.is_valid():
		modal_tween.kill()
	confirmation.modulate.a = 0.0
	modal_tween = presentation_tween()
	modal_tween.tween_property(confirmation, "modulate:a", 1.0, 0.16)
	queue_redraw()

func hide_confirmation(restore_focus: bool = true) -> void:
	if modal_tween != null and modal_tween.is_valid():
		modal_tween.kill()
	confirmation.hide()
	$ModalShade.hide()
	$ModalCapture.hide()
	for button: Button in actions.get_children():
		button.focus_mode = Control.FOCUS_ALL
	if restore_focus:
		(start_button if confirmation_action == "restart" else main_menu_button).grab_focus()
	confirmation_action = ""
	queue_redraw()

func confirm_action() -> void:
	if confirmation_action == "restart":
		start_requested.emit()
	elif confirmation_action == "main":
		main_menu_requested.emit()

func close_submenu() -> bool:
	if confirmation.visible:
		hide_confirmation()
		return true
	if controls.visible:
		hide_controls()
		return true
	return false

func layout_menu() -> void:
	if not is_node_ready():
		return
	var margin: float = clampf(size.x * 0.045, 24.0, 64.0)
	var narrow: bool = size.x < 720.0
	var button_width: float = clampf(size.x * 0.24, 210.0, 300.0)
	if narrow:
		actions.size.x = minf(300.0, size.x - margin * 2.0)
		actions.position = Vector2(size.x - margin - actions.size.x, minf(size.y * 0.55, size.y - actions.get_combined_minimum_size().y - 64.0))
		heading.position = Vector2(margin, size.y * 0.09)
		heading.size = Vector2(size.x - margin * 2.0, minf(size.y * 0.32, maxf(actions.position.y - heading.position.y - 60.0, 80.0)))
	else:
		heading.position = Vector2(margin, size.y * 0.24)
		heading.size = Vector2(size.x * 0.63 - margin, size.y * 0.40)
		actions.size.x = button_width
		actions.position = Vector2(size.x - margin - button_width, (size.y - actions.get_combined_minimum_size().y) * 0.5)
	controls.size = Vector2(minf(760.0, size.x - margin * 2.0), minf(650.0, size.y - 64.0))
	controls.position = (size - controls.size) * 0.5
	confirmation.size = Vector2(minf(430.0, size.x - 40.0), 198.0)
	confirmation.position = (size - confirmation.size) * 0.5
	for surface: Control in [controls, confirmation]:
		surface.get_node("Glass").material.set_shader_parameter("surface_size", surface.size)
	sync_selection()

func sync_selection() -> void:
	var focused: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused) and focused.get_parent() == actions:
		select_button(focused as Button, true)

func select_button(button: Button, snap: bool = false) -> void:
	if ring_tween != null and ring_tween.is_valid():
		ring_tween.kill()
	var destination: Vector2 = actions.position + button.position + Vector2(-18.0, button.size.y * 0.5)
	if snap:
		ring_position = destination
	else:
		ring_tween = presentation_tween()
		ring_tween.tween_property(self, "ring_position", destination, 0.14)

func _draw() -> void:
	if paused_menu:
		draw_rect(Rect2(Vector2(16, 16), size - Vector2(32, 32)), Color(0.44, 0.94, 0.82, 0.45), false, 1.0)
	if is_node_ready() and actions.visible and not confirmation.visible:
		draw_arc(ring_position, 6.0, 0.0, TAU, 32, ACCENT, 1.5, true)
