extends Control

@onready var arena: Node2D = get_parent().get_parent()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if arena.finished or not is_instance_valid(arena.player):
		return
	for key_id: int in range(3):
		var acquired: bool = ((arena.player.key_mask | arena.opened_keys) & (1 << key_id)) != 0
		LevelKey.draw_icon(self, Vector2(48 + key_id * 80, 52), key_id, 2.0, 1.0 if acquired else 0.35)
