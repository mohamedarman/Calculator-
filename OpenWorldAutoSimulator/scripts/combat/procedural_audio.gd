class_name ProceduralAudio
extends RefCounted
## Generates crisp, lightweight 16-bit PCM AudioStreamWAV sound effects in memory
## so weapons, reloads, impacts, pickups, vehicle crashes, and engine rumble all have
## real audio with zero external audio files required.

const SAMPLE_RATE: int = 22050

static var _cache: Dictionary = {}


static func get_sfx(key: String) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key] as AudioStreamWAV
	var stream: AudioStreamWAV = null
	match key:
		"baton_swing":
			stream = _synth_sweep(0.16, 420.0, 120.0, 0.35, 0.28)
		"dart_fire":
			stream = _synth_sweep(0.11, 980.0, 180.0, 0.48, 0.22)
		"arc_fire":
			stream = _synth_sweep(0.085, 1380.0, 320.0, 0.40, 0.28)
		"shotgun_fire":
			stream = _synth_sweep(0.19, 360.0, 62.0, 0.60, 0.68)
		"plasma_fire":
			stream = _synth_sweep(0.13, 1650.0, 220.0, 0.44, 0.16)
		"eat":
			stream = _synth_double_click(0.24, 340.0, 260.0, 0.34)
		"cash":
			stream = _synth_double_click(0.22, 880.0, 1320.0, 0.38)
		"door":
			stream = _synth_sweep(0.18, 220.0, 95.0, 0.36, 0.18)
		"reload":
			stream = _synth_double_click(0.24, 620.0, 880.0, 0.34)
		"hit_spark":
			stream = _synth_sweep(0.09, 1800.0, 620.0, 0.30, 0.40)
		"target_break":
			stream = _synth_sweep(0.22, 340.0, 75.0, 0.52, 0.65)
		"crash_thud":
			stream = _synth_sweep(0.26, 165.0, 42.0, 0.62, 0.55)
		"pickup":
			stream = _synth_double_click(0.20, 660.0, 1046.0, 0.35)
		"blocked":
			stream = _synth_sweep(0.14, 240.0, 180.0, 0.28, 0.0)
		"engine_loop":
			stream = _synth_engine_loop(0.35)
	if stream != null:
		_cache[key] = stream
	return stream


static func play_one_shot(parent: Node, key: String, vol_db: float = -6.0, pitch: float = 1.0) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var st: AudioStreamWAV = get_sfx(key)
	if st == null:
		return
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.play()


static func _pack_pcm(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data: PackedByteArray = PackedByteArray()
	data.resize(samples.size() * 2)
	for i: int in range(samples.size()):
		var v: int = clampi(int(roundf(samples[i] * 32767.0)), -32767, 32767)
		data.encode_s16(i * 2, v)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func _synth_sweep(dur: float, f0: float, f1: float, amp: float, noise_mix: float) -> AudioStreamWAV:
	var n: int = maxi(64, int(dur * float(SAMPLE_RATE)))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(f0 * 17.0 + f1 * 3.0)
	var phase: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var freq: float = lerpf(f0, f1, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.8)
		var tone: float = sin(phase)
		var nz: float = rng.randf_range(-1.0, 1.0)
		buf[i] = (tone * (1.0 - noise_mix) + nz * noise_mix) * env * amp
	return _pack_pcm(buf, false)


static func _synth_double_click(dur: float, f1: float, f2: float, amp: float) -> AudioStreamWAV:
	var n: int = maxi(64, int(dur * float(SAMPLE_RATE)))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var ph: float = 0.0
	for i: int in range(n):
		var t: float = float(i) / float(n)
		var freq: float = f1 if t < 0.45 else f2
		ph += TAU * freq / float(SAMPLE_RATE)
		var local_t: float = (t / 0.45) if t < 0.45 else ((t - 0.5) / 0.5)
		var env: float = 0.0
		if local_t >= 0.0 and local_t <= 1.0:
			env = pow(1.0 - local_t, 2.5)
		buf[i] = sin(ph) * env * amp
	return _pack_pcm(buf, false)


static func _synth_engine_loop(dur: float) -> AudioStreamWAV:
	var n: int = int(dur * float(SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	var cycles_1: float = 20.0 # ~57 Hz fundamental loops seamlessly over 0.35s
	for i: int in range(n):
		var u: float = float(i) / float(n)
		var s: float = sin(u * TAU * cycles_1) * 0.45 + sin(u * TAU * cycles_1 * 2.0) * 0.25 + sin(u * TAU * cycles_1 * 3.0) * 0.14
		buf[i] = clampf(s * 0.24, -0.5, 0.5)
	return _pack_pcm(buf, true)
