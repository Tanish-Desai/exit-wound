## Render with: godot --path . --rendering-method gl_compatibility --script tools/render_itch_cover.gd
## Uses the game's title, backdrop, and parasite drawing routines directly.
extends SceneTree

const COVER_SIZE := Vector2i(1260, 1000)

class CoverParasite extends SwapParasite:
	func _ready() -> void:
		set_process(false)
		# Use one compact game blob, with no separate trail/head junction.
		elapsed = extraction_seconds + travel_seconds * 0.9
		direction = Vector2.RIGHT
		focus_position = Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		# Keep the game's wobble, nested fills and highlight. The modest
		# stretch reads as one gooey mass rather than a head with a tail.
		draw_set_transform(Vector2(900, 790), -0.16, Vector2(11.0, 11.0))
		draw_blob(focus_position, 14.0, 1.35)

func _initialize() -> void:
	render_cover.call_deferred()

func render_cover() -> void:
	var canvas := SubViewport.new()
	canvas.size = COVER_SIZE
	canvas.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(canvas)
	var backdrop := Control.new()
	backdrop.set_script(load("res://scripts/menu_backdrop.gd"))
	backdrop.size = Vector2(COVER_SIZE)
	var paused_world := ColorRect.new()
	paused_world.name = "PausedWorld"
	backdrop.add_child(paused_world)
	canvas.add_child(backdrop)

	var heading := Control.new()
	heading.set_script(load("res://scripts/menu_heading.gd"))
	heading.position = Vector2(80, 170)
	heading.size = Vector2(1100, 430)
	canvas.add_child(heading)
	canvas.add_child(CoverParasite.new())
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = canvas.get_texture().get_image()
	image.save_png("res://output/itch/exit-wound-cover-native-v2-master.png")
	image.resize(630, 500, Image.INTERPOLATE_LANCZOS)
	image.save_png("res://output/itch/exit-wound-cover-native-v2-630x500.png")
	quit()
