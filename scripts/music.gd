extends AudioStreamPlayer

@export_range(0.25, 1.0, 0.05) var minimum_music_speed: float = 0.6

const MUSIC_BUS := "NPCMusic"
var music_bus_index: int = -1
var paused_mix: bool = false
var game_over_mix: bool = false

func _ready() -> void:
	var music := load("res://assets/audio/bgm.mp3") as AudioStreamMP3
	music.loop = true
	stream = music
	volume_db = -18.0
	process_mode = Node.PROCESS_MODE_ALWAYS
	music_bus_index = AudioServer.get_bus_index(MUSIC_BUS)
	if music_bus_index < 0:
		music_bus_index = AudioServer.bus_count
		AudioServer.add_bus()
		AudioServer.set_bus_name(music_bus_index, MUSIC_BUS)
		var bass_cut := AudioEffectHighPassFilter.new()
		bass_cut.cutoff_hz = 550.0
		bass_cut.resonance = 0.5
		bass_cut.db = AudioEffectFilter.FILTER_24DB
		AudioServer.add_bus_effect(music_bus_index, bass_cut)
		var treble_rolloff := AudioEffectLowPassFilter.new()
		treble_rolloff.cutoff_hz = 5500.0
		treble_rolloff.resonance = 0.5
		treble_rolloff.db = AudioEffectFilter.FILTER_12DB
		AudioServer.add_bus_effect(music_bus_index, treble_rolloff)
	bus = MUSIC_BUS
	set_paused_mix(false)

func start_gameplay() -> void:
	game_over_mix = false
	set_paused_mix(false)
	if not playing:
		play()

func stop_for_menu() -> void:
	game_over_mix = false
	stop()
	set_paused_mix(false)

func set_paused_mix(is_paused: bool) -> void:
	paused_mix = is_paused
	for index: int in range(AudioServer.get_bus_effect_count(music_bus_index)):
		AudioServer.set_bus_effect_enabled(music_bus_index, index, is_paused)
	if is_paused:
		pitch_scale = 1.0

func start_game_over() -> void:
	game_over_mix = true

func _process(delta: float) -> void:
	if paused_mix or not playing:
		return
	if game_over_mix:
		# Audio pitch also changes playback speed. Ease down in real time.
		pitch_scale = move_toward(pitch_scale, 0.45, delta / maxf(Engine.time_scale, 0.001) * 0.5)
		return
	# Audio does not follow simulation speed automatically.
	# Map gameplay's 25–100% ramp to a gentler music ramp.
	var blend: float = clampf((Engine.time_scale - 0.25) / 0.75, 0.0, 1.0)
	pitch_scale = lerpf(minimum_music_speed, 1.0, blend)

func _exit_tree() -> void:
	stop()
	stream = null
