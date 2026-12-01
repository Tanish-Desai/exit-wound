extends Node

const ARENA: PackedScene = preload("res://scenes/arena.tscn")

var arena: Node2D
@onready var menu: Control = $MenuLayer/Menu

func _ready() -> void:
	Music.stop_for_menu()
	menu.start_requested.connect(start_game)
	menu.resume_requested.connect(resume_game)
	menu.show_menu(false)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		get_viewport().set_input_as_handled()
		if menu.controls_visible():
			menu.hide_controls()
		elif is_instance_valid(arena):
			if get_tree().paused:
				resume_game()
			else:
				pause_game()

func start_game() -> void:
	# Free the previous arena before creating another so its exit restores speed first.
	if is_instance_valid(arena):
		remove_child(arena)
		arena.queue_free()
	get_tree().paused = false
	Engine.time_scale = 1.0
	arena = ARENA.instantiate()
	arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(arena)
	arena.restart_requested.connect(start_game)
	menu.hide()
	Music.start_gameplay()

func pause_game() -> void:
	get_tree().paused = true
	Music.set_paused_mix(true)
	menu.show_menu(true)

func resume_game() -> void:
	menu.hide()
	get_tree().paused = false
	Music.set_paused_mix(false)

func _exit_tree() -> void:
	get_tree().paused = false
	Music.stop_for_menu()
