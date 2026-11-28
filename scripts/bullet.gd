extends Node2D

var shooter: ArenaBody
var arena: Node2D
var direction: Vector2
var speed: float
var remaining: float
var damage: float
var player_shot: bool

func _physics_process(delta: float) -> void:
	if arena.finished:
		queue_free()
		return
	# Delta already follows Engine.time_scale. Sweep the entire step to avoid tunneling.
	var step: float = minf(speed * delta, remaining)
	var end: Vector2 = global_position + direction * step
	var query := PhysicsRayQueryParameters2D.create(global_position, end, 3, [shooter.get_rid()])
	var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		var target := hit.get("collider") as ArenaBody
		if target != null and target.alive and target.player_controlled != player_shot:
			target.take_damage(damage, shooter)
		queue_free()
		return
	global_position = end
	remaining -= step
	if remaining <= 0.0:
		queue_free()

func _draw() -> void:
	draw_line(-direction * 8.0, direction * 3.0, Color("70efd0") if player_shot else Color("efac70"), 3.0)
	draw_circle(Vector2.ZERO, 2.0, Color.WHITE)
