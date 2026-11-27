extends Node
## Placeholder audio (wind, footsteps, machinery), synthesised in code so the
## project needs no sound files.
## Swap any of these for recorded sounds later.

const RATE := 22050.0

var chase := false
var step_wav: AudioStreamWAV
var splash_wav: AudioStreamWAV
var bell_wav: AudioStreamWAV
var tinkle_wav: AudioStreamWAV
var creak_wav: AudioStreamWAV
var slam_wav: AudioStreamWAV
var sting_wav: AudioStreamWAV
var chime_wav: AudioStreamWAV

var _hum_pb: AudioStreamGeneratorPlayback
var _hum_t := 0.0
var _brown := 0.0
var _beat_pb: AudioStreamGeneratorPlayback
var _beat_t := 0.0
var _beat_level := 0.0


func _ready() -> void:
	step_wav = _wav(0.15, func(t: float) -> float:
		return sin(TAU * 90.0 * t) * exp(-t * 40.0) * 0.6 + randf_range(-1, 1) * exp(-t * 60.0) * 0.25)
	splash_wav = _wav(0.3, func(t: float) -> float:
		return randf_range(-1, 1) * exp(-t * 12.0) * 0.35 * (0.5 + 0.5 * sin(TAU * 30.0 * t)))
	bell_wav = _wav(1.6, func(t: float) -> float:
		return (sin(TAU * 1320.0 * t) * 0.45 + sin(TAU * 2650.0 * t) * 0.2) * exp(-t * 3.5))
	tinkle_wav = _wav(0.4, func(t: float) -> float:
		return (sin(TAU * 2400.0 * t) * 0.25 + sin(TAU * 3150.0 * t) * 0.12) * exp(-t * 12.0))
	creak_wav = _wav(1.0, func(t: float) -> float:
		var f := 70.0 + 45.0 * sin(TAU * 2.5 * t)
		return (sin(TAU * f * t * 1.5) * 0.3 + randf_range(-1, 1) * 0.08) * minf(1.0, t * 8.0) * exp(-t * 1.5))
	slam_wav = _wav(0.9, func(t: float) -> float:
		return randf_range(-1, 1) * exp(-t * 9.0) * 0.6 + sin(TAU * 55.0 * t) * exp(-t * 4.0) * 0.6)
	sting_wav = _wav(1.8, func(t: float) -> float:
		return (sin(TAU * 220.0 * t) + sin(TAU * 233.1 * t) + sin(TAU * 311.1 * t) + sin(TAU * 466.2 * t)) \
			* 0.18 * minf(1.0, t * 30.0) * exp(-t * 1.6))
	chime_wav = _wav(0.8, func(t: float) -> float:
		return (sin(TAU * 880.0 * t) * exp(-t * 5.0) + sin(TAU * 1320.0 * t) * exp(-maxf(0.0, t - 0.12) * 5.0) * float(t > 0.12)) * 0.3)

	var amb := AudioStreamPlayer.new()
	amb.stream = _generator()
	amb.volume_db = -6.0
	add_child(amb)
	amb.play()
	_hum_pb = amb.get_stream_playback()

	var beat := AudioStreamPlayer.new()
	beat.stream = _generator()
	beat.volume_db = -2.0
	add_child(beat)
	beat.play()
	_beat_pb = beat.get_stream_playback()
	Game.sound.connect(_on_sound)


func play(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func _on_sound(sound_name: String, _pos: Vector2) -> void:
	match sound_name:
		"step": play(step_wav, -14.0, randf_range(0.9, 1.1))
		"scrape": play(splash_wav, -10.0, randf_range(0.5, 0.6))
		"jump": play(step_wav, -12.0, 1.3)
		"land": play(step_wav, -5.0, 0.8)
		"ledge": play(step_wav, -8.0, 0.7)
		"grab": play(step_wav, -10.0, 1.6)
		"clunk": play(slam_wav, -10.0, 1.6)
		"shutter": play(creak_wav, -3.0, 0.6)
		"alarm": play(bell_wav, 0.0, 0.5)
		"slam": play(slam_wav, 0.0)
		"caught": play(sting_wav, -1.0)
		"spotted": play(sting_wav, -1.0, 1.2)
		"drowned": play(splash_wav, 0.0, 0.5)


func _process(_delta: float) -> void:
	_beat_level = move_toward(_beat_level, 1.0 if chase else 0.0, 0.02)
	if _hum_pb != null:
		# Wind: slowly wandering brown noise over a very low drone.
		for i in _hum_pb.get_frames_available():
			_hum_t = fmod(_hum_t + 1.0 / RATE, 20.0)
			_brown = clampf(_brown + randf_range(-1.0, 1.0) * 0.02, -1.0, 1.0) * 0.996
			var gust := 0.6 + 0.4 * sin(TAU * 0.07 * _hum_t) * sin(TAU * 0.11 * _hum_t + 1.0)
			var s := _brown * 0.5 * gust + 0.05 * sin(TAU * 41.0 * _hum_t) + 0.03 * sin(TAU * 61.5 * _hum_t)
			_hum_pb.push_frame(Vector2(s, s))
	if _beat_pb != null:
		for i in _beat_pb.get_frames_available():
			_beat_t = fmod(_beat_t + 1.0 / RATE, 0.6)
			var s := 0.0
			if _beat_level > 0.0:
				var lub := sin(TAU * 48.0 * _beat_t) * exp(-_beat_t * 22.0)
				var dt := maxf(0.0, _beat_t - 0.2)
				var dub := sin(TAU * 42.0 * dt) * exp(-dt * 26.0) * float(_beat_t > 0.2) * 0.7
				s = (lub + dub) * 0.7 * _beat_level
			_beat_pb.push_frame(Vector2(s, s))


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
