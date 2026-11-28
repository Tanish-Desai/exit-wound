extends AudioStreamPlayer

@export_range(0.25, 1.0, 0.05) var minimum_music_speed: float = 0.6

func _ready() -> void:
	var music := load("res://assets/audio/bgm.mp3") as AudioStreamMP3
	music.loop = true
	stream = music
	volume_db = -12.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	play()

func _process(_delta: float) -> void:
	# Audio does not follow simulation speed automatically.
	# Map gameplay's 25–100% ramp to a gentler music ramp.
	var blend: float = clampf((Engine.time_scale - 0.25) / 0.75, 0.0, 1.0)
	pitch_scale = lerpf(minimum_music_speed, 1.0, blend)

func _exit_tree() -> void:
	stop()
	stream = null
