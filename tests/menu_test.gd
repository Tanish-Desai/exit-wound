extends SceneTree

var failures: int = 0
var checks: int = 0
var game: Node
var capture_screens: bool = false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(description)

func escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func capture(filename: String) -> void:
	if not capture_screens:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/tmp/npc-" + filename + ".png")

func reach_exit(arena: Node2D) -> void:
	for gate: KeyGate in arena.gates:
		arena.player.key_mask |= 1 << gate.key_id
		arena.player.position = gate.position - Vector2(30, 0)
		gate.try_unlock(arena.player)
	arena.player.position = arena.level_exit.position
	arena.update_objectives()

func run() -> void:
	capture_screens = OS.get_cmdline_user_args().has("--screenshots")
	root.size = Vector2i(1152, 768)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var menu: Control = game.menu
	var music: AudioStreamPlayer = root.get_node("Music")
	await menu.transition_tween.finished
	check(menu.visible and not is_instance_valid(game.arena), "Launch must show the start menu without running combat")
	check(not music.playing, "The start menu must be silent")
	check(not menu.resume_button.visible and menu.start_button.visible and menu.show_controls_button.visible, "Start menu must offer Start Game and Show Controls")
	check(menu.get_node("Version").text == "v" + ProjectSettings.get_setting("application/config/version"), "Menu must display the configured version")
	await capture("start-menu")
	menu.show_controls_button.pressed.emit()
	check(menu.controls_visible(), "Show Controls must open the bindings screen")
	check(not music.playing, "Start-menu controls must stay silent")
	await capture("controls")
	await escape()
	check(not menu.controls_visible() and menu.visible, "Escape from controls must return to the menu")
	menu.start_button.pressed.emit()
	check(menu.visible and game.transitioning and not is_instance_valid(game.arena), "Starting must fade the title before creating combat")
	await menu.transition_tween.finished
	var arena: Node2D = game.arena
	var opening_outcome: Control = arena.get_node("HUD/Outcome")
	check(opening_outcome.blackout.modulate.a == 1.0, "A new run must start covered in black")
	opening_outcome.transition_tween.custom_step(arena.level_reveal_seconds * 0.5)
	check(opening_outcome.blackout.modulate.a > 0.0 and opening_outcome.blackout.modulate.a < 1.0, "New-level reveal must fade through intermediate opacity")
	opening_outcome.transition_tween.custom_step(arena.level_reveal_seconds)
	check(opening_outcome.blackout.modulate.a == 0.0, "The reveal must uncover the full gameplay screen")
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	await process_frame
	check(not menu.visible and not paused and arena.hostile_count() == arena.bodies.size() - 1, "Start Game must begin the handcrafted level and dismiss the menu")
	check(music.playing and not music.paused_mix, "Starting a run must play unfiltered music")
	check(not AudioServer.is_bus_effect_enabled(music.music_bus_index, 0), "Gameplay must bypass the bass-cut filter")
	check(arena.get_node("HUD").get_child_count() == 4, "Gameplay HUD must include objectives, minimap, swap symbol, and outcome announcement")
	var target: ArenaBody = arena.bodies[1]
	target.position = arena.player.position + Vector2(80, 0)
	target.health = 75.0
	check(arena.inflict_self_damage(), "Swap test must open an emergency window")
	arena.selected = target
	arena.wheel_selection = true
	await process_frame
	var indicator: Control = arena.get_node("HUD/SwapIndicator")
	check(indicator.size == Vector2(100, 100), "The swap icon must have the larger corner footprint")
	indicator.set_process(false)
	indicator.update_indicator(false, 0.0, 0.0)
	indicator.update_indicator(true, 0.0, 0.08)
	check(indicator.visible and indicator.modulate.a > 0.0 and indicator.modulate.a < 1.0, "Activation must fade the icon with intermediate opacity")
	indicator.update_indicator(true, 0.2, 0.7)
	check(indicator.modulate.a == 1.0 and indicator.blink_period == 0.0, "Icon must hold solid after activation before halfway")
	indicator.update_indicator(true, 0.5, 0.1)
	var warning_period: float = indicator.blink_period
	check(warning_period > 0.0 and indicator.modulate.a > 0.0 and indicator.modulate.a < 1.0, "Halfway checkpoint must restart fading pulses")
	indicator.update_indicator(true, 0.75, 0.01)
	check(indicator.blink_period < warning_period, "Three-quarter checkpoint must pulse faster")
	indicator.update_indicator(true, 0.3, 0.0)
	await capture("swap-mode")
	var camera: Camera2D = arena.get_node("PlayerCamera")
	await escape()
	var zoom_before_pause: Vector2 = game.pause_camera_zoom
	check(paused and menu.visible and menu.resume_button.visible, "Escape during play must open the pause menu")
	check(music.playing and music.paused_mix and music.pitch_scale == 1.0, "Pausing must keep music playing at its original pitch")
	check(AudioServer.is_bus_effect_enabled(music.music_bus_index, 0) and AudioServer.is_bus_effect_enabled(music.music_bus_index, 1), "Pausing must enable both old-stereo filters")
	var bass_cut: AudioEffectHighPassFilter = AudioServer.get_bus_effect(music.music_bus_index, 0)
	check(bass_cut.cutoff_hz >= 500.0, "Paused music must remove bass below the midrange")
	check(menu.start_button.visible and menu.show_controls_button.visible, "Pause menu must also offer Start Game and Show Controls")
	await menu.transition_tween.finished
	check(camera.zoom.is_equal_approx(zoom_before_pause * (1.0 - game.pause_zoom_out_fraction)), "Pause must ease the camera out relative to the existing swap zoom")
	await capture("pause-menu")
	var swap_left: float = arena.swap_left
	var position: Vector2 = arena.player.position
	var speed: float = Engine.time_scale
	var indicator_opacity: float = indicator.modulate.a
	Input.action_press("move_right")
	await create_timer(0.2, true, false, true).timeout
	Input.action_release("move_right")
	check(arena.swap_left == swap_left and arena.player.position == position, "Pause must freeze countdowns and player movement")
	check(Engine.time_scale == speed and indicator.modulate.a == indicator_opacity, "Pause must freeze the slow-motion transition and icon")
	menu.show_controls_button.pressed.emit()
	await escape()
	check(paused and not menu.controls_visible(), "Back from paused controls must preserve pause")
	menu.start_button.pressed.emit()
	check(menu.confirmation.visible and game.arena == arena and paused, "Restart must open a confirmation without discarding the run")
	check(menu.confirmation.size.x <= 430.0 and menu.confirmation.size.y <= 200.0, "Run confirmations must stay compact")
	menu.modal_tween.custom_step(0.2)
	await capture("restart-confirmation")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.physical_keycode = KEY_TAB
	tab.pressed = true
	Input.parse_input_event(tab)
	await process_frame
	check(root.gui_get_focus_owner() == menu.confirm_button, "Tab must keep keyboard focus inside the confirmation")
	tab = tab.duplicate()
	tab.pressed = false
	Input.parse_input_event(tab)
	await escape()
	check(not menu.confirmation.visible and paused and game.arena == arena, "Escape must cancel a confirmation and preserve the paused run")
	menu.resume_button.pressed.emit()
	check(paused and menu.visible and game.transitioning, "Resume must keep combat frozen during its fade")
	await menu.transition_tween.finished
	check(not paused and not menu.visible and arena.selected == target, "Resume must preserve the selected swap target")
	check(camera.zoom.is_equal_approx(zoom_before_pause), "Resume must restore the pre-pause camera zoom")
	check(music.playing and not music.paused_mix and not AudioServer.is_bus_effect_enabled(music.music_bus_index, 0), "Resuming must restore the full music spectrum")
	check(arena.swap_to(target), "The preserved swap must still succeed after resuming")
	indicator.update_indicator(arena.targeting_slowed, 0.0, 0.0)
	check(not indicator.visible, "Completing a swap must hide the indicator")
	await escape()
	var swap_effect: Node2D = arena.get_node_or_null("SwapFocus/Parasite")
	var parasite_elapsed: float = swap_effect.elapsed if swap_effect != null else 0.0
	await menu.transition_tween.finished
	if swap_effect != null:
		check(swap_effect.elapsed == parasite_elapsed, "Pause zoom must leave the active swap animation frozen")
	menu.start_button.pressed.emit()
	menu.confirm_button.pressed.emit()
	await menu.transition_tween.finished
	arena = game.arena
	check(not paused and arena.level_index == 0 and arena.player.health == 100.0, "Start Game from pause must create a fresh run")
	arena.enemy_motion_frozen = true
	arena.enemy_attacks_disabled = true
	# Level announcements use real time but must still respect an explicit pause.
	reach_exit(arena)
	check(arena.level_cleared and arena.get_node("HUD/Outcome").text == "CLEARED", "Clearing must trigger the standalone CLEARED banner")
	var outcome: Control = arena.get_node("HUD/Outcome")
	check(outcome.modulate.a == 0.0, "Clearing must begin a fade rather than snap to the outline screen")
	outcome.transition_tween.custom_step(arena.clear_fade_seconds * 0.5)
	check(outcome.modulate.a > 0.0 and outcome.modulate.a < 1.0, "The quick clear fade must blend the outline screen over gameplay")
	await capture("clear-fade")
	outcome.transition_tween.custom_step(arena.clear_fade_seconds)
	check(outcome.modulate.a == 1.0 and outcome.blackout.modulate.a == 0.0, "The clear presentation must hold fully visible")
	check(arena.clear_hold_seconds > 2.0, "The clear screen must hold longer than the original two seconds")
	var coordinates: Dictionary = TextServerManager.get_primary_interface().font_get_variation_coordinates(outcome.clear_font.get_rids()[0])
	check(coordinates.values().has(900.0), "The clear banner must render the actual 900-weight font variation")
	check(is_equal_approx(outcome.CLEAR_INK.a, 0.7), "The clear banner must use seventy percent opacity")
	await capture("level-cleared")
	await escape()
	var advance_left: float = arena.advance_timer.time_left
	await create_timer(0.3, true, false, true).timeout
	check(arena.level_index == 0 and arena.advancing and arena.advance_timer.time_left == advance_left, "Pausing a clear announcement must stop automatic level advancement")
	game.resume_game()
	await menu.transition_tween.finished
	outcome.transition_tween.custom_step(arena.clear_hold_seconds)
	outcome.transition_tween.custom_step(arena.clear_to_black_seconds * 0.5)
	check(outcome.blackout.modulate.a > 0.0 and outcome.blackout.modulate.a < 1.0, "The clear screen must fade toward black before advancing")
	await capture("clear-to-black")
	outcome.transition_tween.custom_step(arena.clear_to_black_seconds)
	check(outcome.blackout.modulate.a == 1.0, "The old level must end fully black")
	arena._advance_level()
	check(outcome.blackout.modulate.a == 1.0, "The next level must load under a fully black screen")
	outcome.transition_tween.custom_step(arena.level_reveal_seconds * 0.5)
	await capture("level-reveal")
	check(arena.level_index == 1, "Level advancement must remain available after resuming")
	check(not arena.level_cleared and arena.get_node("HUD/Outcome").text.is_empty(), "Loading the next level must restore the normal arena colors")
	# Final-level completion uses the same treatment and retains the victory ending.
	arena.load_level(arena.level_scenes.size() - 1)
	# Exercise the ending presentation independently of each level's objectives.
	arena.clear_level()
	check(arena.level_cleared and not arena.advancing and arena.get_node("HUD/Outcome").text == "CLEARED", "Final victory must hold the clear screen instead of loading another level")
	outcome.transition_tween.custom_step(arena.clear_fade_seconds + 0.01)
	await capture("victory")
	var restart := InputEventKey.new()
	restart.physical_keycode = KEY_R
	restart.pressed = true
	Input.parse_input_event(restart)
	await process_frame
	check(game.arena.level_index == 0 and not menu.visible, "Restart must return directly to gameplay")
	game.arena.player.die()
	await escape()
	check(not paused and not menu.visible, "Escape must not pause the defeat animation")
	game.pause_game()
	check(not paused and not menu.visible, "Direct pause requests must also be blocked after defeat")
	game.arena._process(game.arena.death_sequence_seconds + 0.1)
	check(game.arena.get_node("HUD/Outcome").game_over, "Defeat must reach the Game Over screen")
	await escape()
	check(not paused and not menu.visible, "Escape must not open pause over Game Over")
	game.start_game()
	game.pause_game()
	menu.main_menu_button.pressed.emit()
	check(menu.confirmation.visible and paused, "Quit to menu must confirm without ending the run")
	menu.modal_tween.custom_step(0.2)
	await capture("quit-confirmation")
	menu.cancel_button.pressed.emit()
	check(not menu.confirmation.visible and paused, "Cancel must return to the pause actions")
	menu.main_menu_button.pressed.emit()
	menu.confirm_button.pressed.emit()
	await menu.transition_tween.finished
	check(not is_instance_valid(game.arena) and not paused and menu.visible and not menu.paused_menu, "Confirmed quit must return to the title without retaining combat")
	check(Engine.time_scale == 1.0 and not music.playing and not music.paused_mix, "Returning to title must reset simulation speed and music")
	await menu.transition_tween.finished
	var original_content_scale: Vector2i = root.content_scale_size
	root.content_scale_size = Vector2i(640, 768)
	root.size = Vector2i(640, 768)
	await process_frame
	await process_frame
	await capture("menu-narrow")
	check(menu.actions.position.y >= menu.heading.position.y + menu.heading.size.y, "Narrow menus must put actions below the title")
	root.size = Vector2i(1152, 768)
	root.content_scale_size = original_content_scale
	game.queue_free()
	await process_frame
	check(not paused and Engine.time_scale == 1.0, "Exiting the game must not leak pause or slow motion")
	check(not music.playing and not music.paused_mix, "Returning to menus or exiting gameplay must stop the track and clear its filters")
	print("Menus and swap indicator: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
