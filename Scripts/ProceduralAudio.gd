class_name ProceduralAudio
extends RefCounted

const MIX_RATE: int = 22050


static func create_ambient_hum() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var phase1 := 0.0
	var phase2 := 0.0
	var phase3 := 0.0
	var air_lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 4019

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		# Loop-exact harmonics (integer cycles over 4.0s)
		phase1 = TAU * 55.0 * t
		phase2 = TAU * 110.0 * t
		phase3 = TAU * 165.0 * t
		var pulse := 0.85 + 0.15 * sin(TAU * 0.5 * t)

		var noise := rng.randf_range(-1.0, 1.0)
		air_lp = lerpf(air_lp, noise, 0.04)

		var drone := (sin(phase1) * 0.32 + sin(phase2) * 0.14 + sin(phase3) * 0.05) * pulse
		var val := clampf(drone * 0.35 + air_lp * 0.18, -0.95, 0.95)
		samples[i] = val

	# Crossfade loop seam softly over last/first 512 samples
	var fade_len := 512
	for i in range(fade_len):
		var w := float(i) / float(fade_len)
		var tail_idx := sample_count - fade_len + i
		var blended := lerpf(samples[tail_idx], samples[i], w)
		samples[i] = blended

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_FORWARD)


static func create_console_chime() -> AudioStreamWAV:
	var duration := 0.65
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		# Crisp two-note futuristic uplink chime (E5 -> B5) + warm sub
		var tone1 := sin(TAU * 659.25 * t) * exp(-t * 7.5) * 0.42
		var t2 := maxf(0.0, t - 0.09)
		var gate2 := 1.0 if t >= 0.09 else 0.0
		var tone2 := sin(TAU * 987.77 * t2) * exp(-t2 * 5.2) * 0.45 * gate2
		var shimmer := sin(TAU * 1975.53 * t2) * exp(-t2 * 9.0) * 0.14 * gate2
		var sub := sin(TAU * 164.81 * t) * exp(-t * 4.5) * 0.25
		samples[i] = clampf(tone1 + tone2 + shimmer + sub, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_door_mechanism() -> AudioStreamWAV:
	var duration := 1.15
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	var lp_rumble := 0.0
	var hp_prev := 0.0

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var raw_noise := rng.randf_range(-1.0, 1.0)
		lp_rumble = lerpf(lp_rumble, raw_noise, 0.05)
		var hiss := raw_noise - hp_prev
		hp_prev = raw_noise * 0.85

		# Initial solenoid unlatch click (0.0 - 0.08s)
		var latch := sin(TAU * 140.0 * t) * exp(-t * 42.0) * 0.55
		# Pneumatic air release (0.04 - 0.35s)
		var t_hiss := maxf(0.0, t - 0.04)
		var hiss_env := (1.0 if t >= 0.04 else 0.0) * exp(-t_hiss * 8.5)
		# Heavy servo slide (0.08 - 0.95s)
		var slide_env := sin(clampf(t / 1.0, 0.0, 1.0) * PI) * 0.65
		var servo := sin(TAU * (78.0 + 18.0 * sin(t * 3.0)) * t) * slide_env * 0.28
		# End-stop magnetic thud (~0.98s)
		var t_end := maxf(0.0, t - 0.96)
		var thud_gate := 1.0 if t >= 0.96 else 0.0
		var thud := sin(TAU * 82.0 * t_end) * exp(-t_end * 28.0) * 0.5 * thud_gate

		var val := latch + hiss * hiss_env * 0.22 + lp_rumble * slide_env * 0.45 + servo + thud
		samples[i] = clampf(val, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_completion_chord() -> AudioStreamWAV:
	var duration := 1.8
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var freqs := [220.0, 329.63, 440.0, 554.37, 659.25]
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var attack := clampf(t / 0.12, 0.0, 1.0)
		var decay := exp(-t * 1.45)
		var chord := 0.0
		for idx in range(freqs.size()):
			var weight := 1.0 / (1.0 + float(idx) * 0.45)
			chord += sin(TAU * freqs[idx] * t) * weight
		samples[i] = clampf((chord / 2.6) * attack * decay * 0.65, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func _samples_to_wav(samples: PackedFloat32Array, loop_mode: AudioStreamWAV.LoopMode) -> AudioStreamWAV:
	var byte_data := PackedByteArray()
	byte_data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampi(int(samples[i] * 32767.0), -32768, 32767)
		byte_data.encode_s16(i * 2, s)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = byte_data
	wav.loop_mode = loop_mode
	if loop_mode != AudioStreamWAV.LOOP_DISABLED:
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func create_dark_ambient_hum() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var air_lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7311

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		# Loop-exact low sub-bass harmonics + eerie slow beat
		var sub1 := sin(TAU * 38.0 * t) * 0.36
		var sub2 := sin(TAU * 76.0 * t) * 0.16
		var beat := 0.72 + 0.28 * sin(TAU * 0.25 * t)
		var noise := rng.randf_range(-1.0, 1.0)
		air_lp = lerpf(air_lp, noise, 0.025)
		var val := clampf((sub1 + sub2) * beat * 0.42 + air_lp * 0.22, -0.95, 0.95)
		samples[i] = val

	var fade_len := 512
	for i in range(fade_len):
		var w := float(i) / float(fade_len)
		var tail_idx := sample_count - fade_len + i
		samples[i] = lerpf(samples[tail_idx], samples[i], w)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_FORWARD)


static func create_flashlight_click() -> AudioStreamWAV:
	var duration := 0.075
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5103

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var snap := sin(TAU * 1350.0 * t) * exp(-t * 95.0) * 0.55
		var body := sin(TAU * 280.0 * t) * exp(-t * 60.0) * 0.35
		var click_noise := rng.randf_range(-1.0, 1.0) * exp(-t * 140.0) * 0.35
		samples[i] = clampf(snap + body + click_noise, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_keypad_beep(high: bool = true) -> AudioStreamWAV:
	var duration := 0.09
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var freq := 1046.5 if high else 783.99

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var env := clampf(t / 0.005, 0.0, 1.0) * exp(-t * 28.0)
		samples[i] = clampf(sin(TAU * freq * t) * env * 0.5, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_keypad_error() -> AudioStreamWAV:
	var duration := 0.38
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var pulse1 := 1.0 if t < 0.14 else 0.0
		var pulse2 := 1.0 if (t >= 0.19 and t < 0.35) else 0.0
		var tone := (sin(TAU * 145.0 * t) * 0.55 + sin(TAU * 218.0 * t) * 0.3)
		samples[i] = clampf(tone * (pulse1 + pulse2) * 0.65, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_clue_chime() -> AudioStreamWAV:
	var duration := 0.5
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var n1 := sin(TAU * 523.25 * t) * exp(-t * 8.0) * 0.4
		var t2 := maxf(0.0, t - 0.08)
		var g2 := 1.0 if t >= 0.08 else 0.0
		var n2 := sin(TAU * 783.99 * t2) * exp(-t2 * 6.0) * 0.42 * g2
		samples[i] = clampf(n1 + n2, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)
