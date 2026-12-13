extends Control

var paused_menu: bool = false:
	set(value):
		paused_menu = value
		if is_node_ready():
			$PausedWorld.visible = value
		queue_redraw()
var walls: Array[Rect2] = []
var bodies: Array[Vector2] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Read the handcrafted map without adding it to the tree or running combat.
	var layout: Node2D = preload("res://scenes/levels/level_1.tscn").instantiate()
	for group: String in ["Walls", "SealedWalls"]:
		for collider: CollisionShape2D in layout.get_node(group).get_children():
			var shape := collider.shape as RectangleShape2D
			walls.append(Rect2(collider.position - shape.size * 0.5, shape.size))
	for body: Node2D in layout.get_node("Bodies").get_children():
		bodies.append(body.position)
	layout.free()
	$PausedWorld.visible = paused_menu
	resized.connect(queue_redraw)

func _draw() -> void:
	if paused_menu:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var scale_amount: float = maxf(size.x / 2400.0, size.y / 1440.0)
	var origin: Vector2 = (size - Vector2(2400, 1440) * scale_amount) * 0.5
	var ink := Color(0.75, 0.86, 0.85, 0.18)
	for wall: Rect2 in walls:
		draw_rect(Rect2(origin + wall.position * scale_amount, wall.size * scale_amount), ink, false, 1.0)
	for body: Vector2 in bodies:
		var point: Vector2 = origin + body * scale_amount
		draw_arc(point, 8.0, 0.0, TAU, 32, ink, 1.0, true)
		draw_rect(Rect2(point + Vector2(-11, -17), Vector2(22, 3)), ink, false, 1.0)
	var vacant: Vector2 = Vector2(size.x * 0.30, size.y * 0.79)
	draw_circle(vacant, 13.0, Color.BLACK)
	draw_arc(vacant, 13.0, 0.0, TAU, 48, ink, 1.0, true)
	draw_arc(vacant, 22.0, 0.0, TAU, 64, Color("70efd0"), 1.5, true)
