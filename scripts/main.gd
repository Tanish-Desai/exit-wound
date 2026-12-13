extends Node

const ARENA: PackedScene = preload("res://scenes/arena.tscn")
const TUTORIAL: PackedScene = preload("res://scenes/tutorial.tscn")

@export_range(0.0, 0.3, 0.01) var pause_zoom_out_fraction: float = 0.12

var arena: Node2D
var transitioning: bool = false
var pause_camera_zoom := Vector2.ONE
var camera_tween: Tween
@onready var menu: Control = $MenuLayer/Menu

func _ready() -> void:
	Music.stop_for_menu()
	menu.start_requested.connect(start_from_menu)
	menu.tutorial_requested.connect(tutorial_from_menu)
	menu.resume_requested.connect(resume_game)
	menu.main_menu_requested.connect(return_to_main_menu)
	menu.quit_requested.connect(quit_game)
	menu.show_menu(false)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if transitioning:
			return
		if menu.visible and menu.close_submenu():
			return
		elif is_instance_valid(arena):
			if get_tree().paused:
				resume_game()
			else:
				pause_game()

func start_game(scene: PackedScene = ARENA) -> void:
	stop_camera_tween()
	# Free the previous arena before creating another so its exit restores speed first.
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	get_tree().paused = false
	Engine.time_scale = 1.0
	arena = scene.instantiate()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	arena.restart_requested.connect(restart_game)
	if arena.has_signal("tutorial_finished"):
		arena.tutorial_finished.connect(func() -> void: start_game.call_deferred())
	menu.hide()
	Music.start_gameplay()

func restart_game() -> void:
	if is_instance_valid(arena) and arena.has_method("restart_tutorial"):
		arena.restart_tutorial()
	elif is_instance_valid(arena) and arena.finished and not arena.level_cleared:
		arena.restart_level()
	else:
		start_game()

func start_from_menu() -> void:
	if transitioning:
		return
	transitioning = true
	await menu.fade_out()
	start_game()
	transitioning = false

func tutorial_from_menu() -> void:
	if transitioning:
		return
	transitioning = true
	await menu.fade_out()
	start_game(TUTORIAL)
	transitioning = false

func pause_game() -> void:
	if transitioning or not is_instance_valid(arena) or get_tree().paused:
		return
	# Defeat owns the presentation from the moment the body dies, including
	# the heart/skull transition before the Game Over banner appears.
	if arena.finished and not arena.level_cleared:
		return
	get_tree().paused = true
	Music.set_paused_mix(true)
	pause_camera_zoom = arena.get_node("PlayerCamera").zoom
	tween_pause_camera(pause_camera_zoom * (1.0 - pause_zoom_out_fraction))
	menu.show_menu(true)

func resume_game() -> void:
	if transitioning or not is_instance_valid(arena) or not get_tree().paused:
		return
	transitioning = true
	tween_pause_camera(pause_camera_zoom)
	await menu.fade_out()
	stop_camera_tween()
	apply_pause_zoom(pause_camera_zoom)
	get_tree().paused = false
	Music.set_paused_mix(false)
	transitioning = false

func tween_pause_camera(destination: Vector2) -> void:
	stop_camera_tween()
	var camera: Camera2D = arena.get_node("PlayerCamera")
	# Presentation alone uses real time and runs while the arena is paused.
	# The gameplay camera retains its own follow / swap / parasite behavior.
	camera_tween = create_tween().set_ignore_time_scale(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	camera_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	camera_tween.tween_method(apply_pause_zoom, camera.zoom, destination, menu.fade_seconds)

func apply_pause_zoom(value: Vector2) -> void:
	if not is_instance_valid(arena):
		return
	var camera: Camera2D = arena.get_node("PlayerCamera")
	camera.zoom = value
	camera.force_update_scroll()
	# Refresh only view-dependent drawing. Gameplay, death/clear tweens,
	# recovery, target selection, and swap effects remain paused.
	arena.get_node("BarrierFog/Clouds")._process(0.0)
	arena.get_node("SwapFocus/Overlay").queue_redraw()
	var swap_effect: Node2D = arena.get_node_or_null("SwapFocus/Parasite")
	if swap_effect != null:
		swap_effect.queue_redraw()
	arena.get_node("HUD/Outcome").queue_redraw()

func stop_camera_tween() -> void:
	if camera_tween != null and camera_tween.is_valid():
		camera_tween.kill()

func return_to_main_menu() -> void:
	if transitioning:
		return
	transitioning = true
	await menu.fade_out()
	stop_camera_tween()
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
		arena = null
	get_tree().paused = false
	Engine.time_scale = 1.0
	Music.stop_for_menu()
	menu.show_menu(false)
	transitioning = false

func quit_game() -> void:
	if transitioning:
		return
	transitioning = true
	await menu.fade_out()
	get_tree().quit()

func _exit_tree() -> void:
	stop_camera_tween()
	get_tree().paused = false
	Music.stop_for_menu()
