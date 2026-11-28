extends AudioStreamPlayer

func _ready() -> void:
	var music := load("res://assets/audio/bgm.mp3") as AudioStreamMP3
	music.loop = true
	stream = music
	volume_db = -12.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	play()

func _process(_delta: float) -> void:
	# Audio does not follow simulation speed automatically.
	pitch_scale = Engine.time_scale

func _exit_tree() -> void:
	stop()
	stream = null
