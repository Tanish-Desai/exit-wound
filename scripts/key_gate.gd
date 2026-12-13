@tool
class_name KeyGate
extends StaticBody2D

signal unlocked(gate: KeyGate)

@export_enum("Alpha", "Beta", "Gamma") var key_id: int = 0:
	set(value):
		key_id = value
		queue_redraw()
@export var gate_size := Vector2(24, 96):
	set(value):
		gate_size = value
		if is_node_ready():
			update_shape()
		queue_redraw()
var opened: bool = false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 2
	update_shape()
	queue_redraw()

func update_shape() -> void:
	var collider := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if collider == null:
		collider = CollisionShape2D.new()
		collider.name = "CollisionShape2D"
		add_child(collider)
	var shape := RectangleShape2D.new()
	shape.size = gate_size
	collider.shape = shape

func world_rect() -> Rect2:
	return Rect2(global_position - gate_size * 0.5, gate_size)

func can_reach(body: ArenaBody) -> bool:
	return world_rect().grow(26.0).has_point(body.global_position)

func try_unlock(body: ArenaBody) -> bool:
	if opened or not body.alive or body.health <= 0.0 or not body.player_controlled or not can_reach(body):
		return false
	var bit: int = 1 << key_id
	if body.key_mask & bit == 0:
		return false
	body.key_mask &= ~bit
	body.queue_redraw()
	opened = true
	# Remove the physical barrier as well as the swap/visibility obstruction.
	collision_layer = 0
	$CollisionShape2D.set_deferred("disabled", true)
	unlocked.emit(self)
	queue_redraw()
	return true

func _draw() -> void:
	var tint: Color = LevelKey.COLORS[key_id]
	var rect := Rect2(-gate_size * 0.5, gate_size)
	if opened:
		draw_rect(rect, Color("101a17", 0.45))
		var end: Vector2 = Vector2(0, gate_size.y * 0.5) if gate_size.y > gate_size.x else Vector2(gate_size.x * 0.5, 0)
		# Retracted shutter housings stay outside the walkable opening.
		for point: Vector2 in [end, -end]:
			draw_rect(Rect2(point - Vector2(12, 6), Vector2(24, 12)) if gate_size.y > gate_size.x else Rect2(point - Vector2(6, 12), Vector2(12, 24)), Color("536052"))
		draw_circle(end, 5.0, tint)
		draw_circle(-end, 5.0, tint)
	else:
		draw_rect(Rect2(rect.position + Vector2(4, 5), rect.size), Color("101814", 0.55))
		draw_rect(rect, Color("27352e"))
		draw_rect(rect.grow(-2), Color("536052"))
		draw_rect(rect, tint.darkened(0.2), false, 2.0)
		if gate_size.y > gate_size.x:
			for y: int in range(int(-gate_size.y * 0.5 + 8), int(gate_size.y * 0.5 - 4), 8):
				draw_line(Vector2(-10, y), Vector2(10, y), Color("202e27"), 2.0)
			draw_line(Vector2(-9, -gate_size.y * 0.5 + 4), Vector2(-9, gate_size.y * 0.5 - 4), tint, 3)
		else:
			for x: int in range(int(-gate_size.x * 0.5 + 8), int(gate_size.x * 0.5 - 4), 8):
				draw_line(Vector2(x, -10), Vector2(x, 10), Color("202e27"), 2.0)
			draw_line(Vector2(-gate_size.x * 0.5 + 4, -9), Vector2(gate_size.x * 0.5 - 4, -9), tint, 3)
	var font: Font = ThemeDB.fallback_font
	var label: String = LevelKey.NAMES[key_id] + (" / OPEN" if opened else "")
	var width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	# Keep the label inside the passage so fog cannot cut off its far half.
	if gate_size.y > gate_size.x:
		draw_set_transform(Vector2(0, -8 if not opened else 0), -PI * 0.5)
		draw_string(font, Vector2(-width * 0.5, 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tint)
		draw_set_transform(Vector2.ZERO)
		if not opened:
			LevelKey.draw_icon(self, Vector2(-7, 28), key_id, 0.7)
	else:
		draw_string(font, Vector2(-width * 0.5, -1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tint)
		if not opened:
			LevelKey.draw_icon(self, Vector2(-7, 7), key_id, 0.55)

