extends Control

@onready var arena: Node2D = get_parent().get_parent()
var panel := StyleBoxFlat.new()

func _ready() -> void:
	panel.bg_color = Color(0.035, 0.06, 0.08, 0.94)
	panel.border_color = Color("334650")
	panel.set_border_width_all(1)

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if arena.finished or not is_instance_valid(arena.player):
		return
	var font: Font = ThemeDB.fallback_font
	draw_style_box(panel, Rect2(24, 24, 392, 100))
	draw_string(font, Vector2(40, 47), "LEVEL %d  /  OPEN THE GATES" % (arena.level_index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("b5c5cd"))
	for key_id: int in range(3):
		var bit: int = 1 << key_id
		var origin := Vector2(48 + key_id * 122, 72)
		var tint: Color = LevelKey.COLORS[key_id]
		LevelKey.draw_icon(self, origin, key_id, 0.7)
		draw_string(font, origin + Vector2(24, 5), LevelKey.NAMES[key_id], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
		var status: String = "OPEN" if arena.opened_keys & bit else "IN THIS BODY" if arena.player.key_mask & bit else "FIND KEY"
		draw_string(font, origin + Vector2(-5, 28), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("b5c5cd"))
	var hint: String = "Wound key carriers to 75% HP to possess them, or kill them for their key."
	if arena.swap_recovery_left > 0.0:
		draw_string(font, Vector2(40, 146), "SWAP RECOVERY  %.1fs" % arena.swap_recovery_left, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("efac70"))
	if arena.opened_keys == LevelKey.ALL:
		hint = "All gates open. Reach the EXIT — surviving enemies can be left behind."
	else:
		if is_instance_valid(arena.selected) and arena.selected.key_mask != 0:
			hint = "Possess the wounded carrier, then approach the matching gate."
		for gate: KeyGate in arena.gates:
			if not gate.opened and gate.can_reach(arena.player):
				hint = "This gate needs the %s key in your current body." % LevelKey.NAMES[gate.key_id]
	var width: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_rect(Rect2((size.x - width) * 0.5 - 18, size.y - 61, width + 36, 37), Color(0.035, 0.06, 0.08, 0.94))
	draw_string(font, Vector2((size.x - width) * 0.5, size.y - 36), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d7dee5"))


