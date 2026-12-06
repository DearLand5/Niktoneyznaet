extends Node

var theme := AudioStreamPlayer.new()
var atmosphere := AudioStreamPlayer.new()
var engine := AudioStreamPlayer.new()
var sounds: Dictionary = {}
var settings: Dictionary
var track := ""
var voices: Array[AudioStreamPlayer3D] = []
var next_voice := 0
var local_voices: Array[AudioStreamPlayer] = []

func setup(prefs: Dictionary) -> void:
	settings = prefs
	for player in [theme, atmosphere, engine]:
		add_child(player)
	for i in 12:
		var voice := AudioStreamPlayer3D.new()
		voice.max_distance = 43
		voice.unit_size = 5.0
		add_child(voice)
		voices.append(voice)
	levels()

func sample(key: String) -> AudioStreamWAV:
	if not sounds.has(key):
		sounds[key] = load("res://audio/" + key + ".wav")
	return sounds[key]

func levels() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(settings.volume))))
	theme.volume_db = linear_to_db(maxf(0.0001, float(settings.music))) - 7.0
	atmosphere.volume_db = linear_to_db(maxf(0.0001, float(settings.air))) - 9.0
	engine.volume_db = atmosphere.volume_db - 5.0

func loop(player: AudioStreamPlayer, key: String) -> void:
	var sound := sample(key).duplicate() as AudioStreamWAV
	sound.loop_mode = AudioStreamWAV.LOOP_FORWARD
	sound.loop_end = sound.data.size() / (2 if sound.format == AudioStreamWAV.FORMAT_16_BITS else 1)
	player.stream = sound
	player.play()

func music(key: String) -> void:
	if track != key:
		track = key
		loop(theme, key)

func region(chapter: int) -> void:
	music(["menu", "party", "road", "night", "night", "night", "dawn", "honesty", "denial", "ruthless"][chapter])
	if chapter in [0, 2, 3, 4, 5, 6]:
		if not atmosphere.playing:
			loop(atmosphere, "rain")
	else:
		atmosphere.stop()
	engine.stop()

func motor(on: bool, rev: float) -> void:
	if on and not engine.playing:
		loop(engine, "motor")
	elif not on and engine.playing:
		engine.stop()
	engine.pitch_scale = 0.91 + rev * 0.85

func at(key: String, position: Vector3, volume := -5.0, pitch := 1.0) -> void:
	var voice := voices[next_voice]
	next_voice = (next_voice + 1) % voices.size()
	voice.stop()
	voice.stream = sample(key)
	voice.global_position = position
	voice.volume_db = volume + linear_to_db(maxf(0.0001, float(settings.air)))
	voice.pitch_scale = pitch
	voice.play()

func local(key: String, volume := -7.0) -> void:
	var voice := AudioStreamPlayer.new()
	voice.stream = sample(key)
	voice.volume_db = volume + linear_to_db(maxf(0.0001, float(settings.radio)))
	add_child(voice)
	local_voices.append(voice)
	voice.finished.connect(func():
		local_voices.erase(voice)
		voice.queue_free()
	)
	voice.play()

func stop_all() -> void:
	for player in [theme, atmosphere, engine]:
		player.stop()
		player.stream = null
	for voice in voices:
		voice.stop()
		voice.stream = null
	for voice in local_voices:
		voice.stop()
		voice.stream = null
		voice.queue_free()
	local_voices.clear()
