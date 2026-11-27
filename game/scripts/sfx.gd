extends Node
## All game audio. Footsteps, creaks, doors and impacts are recorded sounds
## (CC0, see sounds/CREDITS.md); wind, water, the heartbeat, bells, crows and
## the bike are synthesised here.
##
## Game.sound.emit(name, position) plays a sound. Footsteps carry the surface:
## "step:grass", "step:stone", "step:wood", "step:metal", "step:water".
## Sounds from monsters and machines are positional (louder when nearer).

const RATE := 22050.0
const DIR := "res://sounds/"

var chase := false
var tinkle_wav: AudioStreamWAV

var _sets: Dictionary = {}
var _splash: AudioStreamWAV
var _bell: AudioStreamWAV
var _sting: AudioStreamWAV
var _boom: AudioStreamWAV
var _caw: AudioStreamWAV
var _tick: AudioStreamWAV
var _rustle_t := 4.0

var _wind_pb: AudioStreamGeneratorPlayback
var _wind_t := 0.0
var _lp1 := 0.0
var _lp2 := 0.0
var _beat_pb: AudioStreamGeneratorPlayback
var _beat_t := 0.0
var _beat_level := 0.0


func _ready() -> void:
	_load_set("grass", ["step_grass_1", "step_grass_2", "step_grass_3", "step_gravel_1"])
	_load_set("stone", ["step_stone_1", "step_stone_2", "step_stone_3", "step_stone_4", "step_stone_5"])
	_load_set("wood", ["step_wood_1", "step_wood_2", "step_wood_3"])
	_load_set("metal", ["step_metal_1", "step_metal_2", "step_metal_3"])
	_load_set("heavy", ["step_heavy_1", "step_heavy_2", "step_heavy_3", "step_heavy_4", "step_heavy_5", "step_heavy_6"])
	_load_set("cloth", ["cloth_1", "cloth_2", "cloth_3", "cloth_4"])
	_load_set("creak", ["creak_1", "creak_2", "creak_3"])
	_load_set("clang", ["clang_1", "clang_2"])
	for one in ["latch", "click", "door_open", "door_slam", "thud", "impact"]:
		_load_set(one, [one])

	_splash = _wav(0.45, func(t: float) -> float:
		return randf_range(-1, 1) * exp(-t * 9.0) * 0.45 * (0.6 + 0.4 * sin(TAU * 23.0 * t)))
	_bell = _wav(1.6, func(t: float) -> float:
		return (sin(TAU * 1320.0 * t) * 0.45 + sin(TAU * 2650.0 * t) * 0.2) * exp(-t * 3.5))
	tinkle_wav = _wav(0.4, func(t: float) -> float:
		return (sin(TAU * 2400.0 * t) * 0.25 + sin(TAU * 3150.0 * t) * 0.12) * exp(-t * 12.0))
	_sting = _wav(1.8, func(t: float) -> float:
		return (sin(TAU * 110.0 * t) + sin(TAU * 116.5 * t) + sin(TAU * 155.6 * t) + sin(TAU * 233.1 * t)) \
			* 0.2 * minf(1.0, t * 30.0) * exp(-t * 1.4))
	_boom = _wav(1.2, func(t: float) -> float:
		return randf_range(-1, 1) * exp(-t * 7.0) * 0.5 + sin(TAU * 48.0 * t) * exp(-t * 3.0) * 0.7)
	_caw = _wav(0.35, func(t: float) -> float:
		var f := 700.0 - 400.0 * t
		var saw := fmod(t * f, 1.0) * 2.0 - 1.0
		return (saw * 0.35 + randf_range(-1, 1) * 0.15) * sin(PI * minf(1.0, t / 0.35)))
	_tick = _wav(0.05, func(t: float) -> float:
		return randf_range(-1, 1) * exp(-t * 120.0) * 0.5 + sin(TAU * 2200.0 * t) * exp(-t * 90.0) * 0.2)

	var wind := AudioStreamPlayer.new()
	wind.stream = _generator()
	wind.volume_db = -4.0
	add_child(wind)
	wind.play()
	_wind_pb = wind.get_stream_playback()
	var beat := AudioStreamPlayer.new()
	beat.stream = _generator()
	beat.volume_db = -1.0
	add_child(beat)
	beat.play()
	_beat_pb = beat.get_stream_playback()
	Game.sound.connect(_on_sound)


func _load_set(key: String, names: Array) -> void:
	var list: Array = []
	for n in names:
		var s = load(DIR + n + ".ogg")
		if s != null:
			list.append(s)
	_sets[key] = list


func _pick(key: String) -> AudioStream:
	var list: Array = _sets.get(key, [])
	return null if list.is_empty() else list[randi() % list.size()]


## Plays a sound. With a position it is heard from that spot in the world.
func play(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0, pos = null) -> void:
	if stream == null:
		return
	var p: Node
	if pos == null:
		var ap := AudioStreamPlayer.new()
		ap.stream = stream
		ap.volume_db = volume_db
		ap.pitch_scale = pitch
		p = ap
	else:
		var ap2 := AudioStreamPlayer2D.new()
		ap2.stream = stream
		ap2.volume_db = volume_db
		ap2.pitch_scale = pitch
		ap2.max_distance = 2400.0
		ap2.attenuation = 1.4
		ap2.global_position = pos
		p = ap2
	add_child(p)
	p.finished.connect(p.queue_free)
	p.call("play")


func _on_sound(sound_name: String, pos: Vector2) -> void:
	var parts := sound_name.split(":")
	var kind := parts[0]
	var surface := parts[1] if parts.size() > 1 else "grass"
	var rp := randf_range(0.92, 1.08)
	match kind:
		"step":
			if surface == "water":
				play(_splash, -10.0, randf_range(0.9, 1.2))
			else:
				play(_pick(surface), -6.0 if surface != "grass" else -3.0, rp)
		"land":
			if surface == "water":
				play(_splash, -2.0, 0.8)
			else:
				play(_pick(surface), -2.0, 0.85)
				play(_pick("thud"), -8.0, rp)
		"jump": play(_pick("cloth"), -6.0, rp)
		"ledge":
			play(_pick("cloth"), -3.0, rp)
			play(_pick("thud"), -12.0, 1.2)
		"grab": play(_pick("cloth"), -4.0, rp)
		"hide":
			play(_pick("grass"), 0.0, 0.7)
			play(_pick("grass"), -4.0, 0.55)
		"scrape": play(_pick("wood"), -6.0, randf_range(0.45, 0.6))
		"clunk": play(_pick("clang"), -6.0, 0.6, pos)
		"lever":
			play(_pick("latch"), 0.0, 0.9, pos)
			play(_pick("creak"), -2.0, 0.7, pos)
		"shutter", "gate": play(_pick("creak"), 0.0, 0.5, pos)
		"alarm": play(_bell, 0.0, 0.5, pos)
		"slam":
			play(_pick("door_slam"), 2.0, 0.8, pos)
			play(_boom, -4.0, 1.0, pos)
		"monster_step": play(_pick("heavy"), -2.0, randf_range(0.7, 0.8), pos)
		"gardener_step": play(_pick("heavy"), -6.0, randf_range(0.85, 0.95), pos)
		"alert": play(_sting, 0.0, 0.8)
		"caught": play(_sting, 0.0, 1.0)
		"spotted": play(_sting, 0.0, 1.2)
		"fell": play(_pick("thud"), 0.0, 0.6)
		"drowned":
			play(_splash, 2.0, 0.5)
			play(_splash, -2.0, 0.7)
		"crow": play(_caw, -6.0, randf_range(0.85, 1.15), pos)
		"wings": play(_pick("cloth"), -8.0, 1.6, pos)
		"bike_tick": play(_tick, -14.0, randf_range(0.9, 1.1))
		"bike_mount":
			play(_pick("click"), -4.0, 1.0)
			play(_pick("cloth"), -6.0, rp)
		"bike_land":
			play(_pick("clang"), -6.0, 1.3)
			play(_pick("thud"), -2.0, 0.8)
		"bike_drop": play(_pick("clang"), -4.0, 1.1, pos)


func _process(delta: float) -> void:
	_beat_level = move_toward(_beat_level, 1.0 if chase else 0.0, delta * 1.2)
	if _wind_pb != null:
		# Wind: noise through two soft low-pass filters whose cutoff gusts up
		# and down, so it howls and sighs instead of hissing.
		for i in _wind_pb.get_frames_available():
			_wind_t = fmod(_wind_t + 1.0 / RATE, 600.0)
			var gust := 0.55 + 0.45 * sin(TAU * 0.05 * _wind_t) * sin(TAU * 0.083 * _wind_t + 1.3)
			var a := 0.004 + 0.03 * gust * gust
			_lp1 += (randf_range(-1.0, 1.0) - _lp1) * a
			_lp2 += (_lp1 - _lp2) * a
			var s := _lp2 * (2.2 + 2.0 * gust)
			_wind_pb.push_frame(Vector2(s, s * 0.92))
	if _beat_pb != null:
		for i in _beat_pb.get_frames_available():
			_beat_t = fmod(_beat_t + 1.0 / RATE, 0.55)
			var s := 0.0
			if _beat_level > 0.0:
				var lub := sin(TAU * 48.0 * _beat_t) * exp(-_beat_t * 22.0)
				var dt := maxf(0.0, _beat_t - 0.19)
				var dub := sin(TAU * 42.0 * dt) * exp(-dt * 26.0) * float(_beat_t > 0.19) * 0.7
				s = (lub + dub) * 0.75 * _beat_level
			_beat_pb.push_frame(Vector2(s, s))
	# Now and then the wind rustles leaves somewhere nearby.
	_rustle_t -= delta
	if _rustle_t <= 0.0:
		_rustle_t = randf_range(4.0, 11.0)
		play(_pick("grass"), -16.0, randf_range(0.5, 0.7))


func _generator() -> AudioStreamGenerator:
	var g := AudioStreamGenerator.new()
	g.mix_rate = RATE
	g.buffer_length = 0.25
	return g


func _wav(duration: float, fn: Callable) -> AudioStreamWAV:
	var n := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var s: float = fn.call(i / RATE)
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.stereo = false
	w.data = data
	return w
