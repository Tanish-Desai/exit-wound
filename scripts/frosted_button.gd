extends Button

var glass: ColorRect
var focus_tween: Tween
var focus_amount: float = 0.0:
	set(value):
		focus_amount = value
		if is_instance_valid(glass):
			glass.material.set_shader_parameter("focus_amount", value)

func _ready() -> void:
	glass = ColorRect.new()
	glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glass.show_behind_parent = true
	var glass_material := ShaderMaterial.new()
	glass_material.shader = preload("res://shaders/menu_glass.gdshader")
	glass.material = glass_material
	add_child(glass)
	resized.connect(update_surface)
	mouse_entered.connect(update_focus)
	mouse_exited.connect(update_focus)
	focus_entered.connect(update_focus)
	focus_exited.connect(update_focus)
	update_surface()

func update_surface() -> void:
	glass.material.set_shader_parameter("surface_size", size)

func update_focus() -> void:
	if focus_tween != null and focus_tween.is_valid():
		focus_tween.kill()
	# Menu presentation follows real time, including while gameplay is paused.
	focus_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	focus_tween.tween_property(self, "focus_amount", 1.0 if has_focus() or is_hovered() else 0.0, 0.14)
