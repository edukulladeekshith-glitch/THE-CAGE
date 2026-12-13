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


static func create_horror_ambience() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)

	var air_lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 9417

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var d1 := sin(TAU * 32.0 * t) * 0.34
		var d2 := sin(TAU * 45.25 * t) * 0.18
		var d3 := sin(TAU * 136.0 * t) * (0.04 + 0.03 * sin(TAU * 0.5 * t))
		var pulse := 0.75 + 0.25 * sin(TAU * 0.25 * t)
		var noise := rng.randf_range(-1.0, 1.0)
		air_lp = lerpf(air_lp, noise, 0.02)
		samples[i] = clampf((d1 + d2 + d3) * pulse * 0.45 + air_lp * 0.24, -0.95, 0.95)

	var fade_len := 512
	for i in range(fade_len):
		var w := float(i) / float(fade_len)
		var tail_idx := sample_count - fade_len + i
		samples[i] = lerpf(samples[tail_idx], samples[i], w)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_FORWARD)


static func create_teleport_whoosh() -> AudioStreamWAV:
	var duration := 0.55
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9511

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI)
		var sweep_f := lerpf(180.0, 620.0, t / duration)
		var tone := sin(TAU * sweep_f * t) * 0.35 + sin(TAU * (sweep_f * 1.5) * t) * 0.16
		var shimmer := rng.randf_range(-1.0, 1.0) * 0.14
		samples[i] = clampf((tone + shimmer) * env * 0.65, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_melee_hit(heavy: bool = false) -> AudioStreamWAV:
	var duration := 0.22 if heavy else 0.14
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9613 if heavy else 9601
	var lp := 0.0

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var base_f := 88.0 if heavy else 135.0
		var thud := sin(TAU * base_f * t * exp(-t * 3.0)) * exp(-t * 18.0) * 0.75
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.25)
		var snap := lp * exp(-t * 26.0) * 0.45
		samples[i] = clampf(thud + snap, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_zombie_growl(pitch_scale: float = 1.0) -> AudioStreamWAV:
	var duration := 0.65
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9701
	var lp := 0.0

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI)
		var f := (72.0 + 18.0 * sin(t * 14.0)) * pitch_scale
		var rasp := sin(TAU * f * t) * 0.42 + sin(TAU * (f * 1.48) * t) * 0.24
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.12)
		samples[i] = clampf((rasp + lp * 0.35) * env * 0.65, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_footstep_thud() -> AudioStreamWAV:
	var duration := 0.09
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9777

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var thud := sin(TAU * 95.0 * t) * exp(-t * 42.0) * 0.55
		var grit := rng.randf_range(-1.0, 1.0) * exp(-t * 65.0) * 0.22
		samples[i] = clampf(thud + grit, -0.95, 0.95)

	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_electrical_buzz() -> AudioStreamWAV:
	var duration := 2.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9803
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var hum := sin(TAU * 60.0 * t) * 0.22 + sin(TAU * 120.0 * t) * 0.14 + sin(TAU * 180.0 * t) * 0.06
		var crackle := 0.0
		if rng.randf() > 0.992:
			crackle = rng.randf_range(-0.35, 0.35)
		samples[i] = clampf(hum * 0.45 + crackle * 0.4, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_FORWARD)


static func create_wire_snap() -> AudioStreamWAV:
	var duration := 0.14
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9817
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var click := sin(TAU * 920.0 * t) * exp(-t * 36.0) * 0.5
		var chirp := sin(TAU * 1480.0 * t) * exp(-t * 28.0) * 0.3
		var snap := rng.randf_range(-1.0, 1.0) * exp(-t * 55.0) * 0.25
		samples[i] = clampf(click + chirp + snap, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_spark_error() -> AudioStreamWAV:
	var duration := 0.32
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9829
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var buzz := sin(TAU * 155.0 * t) * 0.36 + sin(TAU * 233.0 * t) * 0.24
		var zap := rng.randf_range(-1.0, 1.0) * exp(-t * 10.0) * 0.45
		samples[i] = clampf((buzz * exp(-t * 7.0)) + zap, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_power_restore() -> AudioStreamWAV:
	var duration := 0.9
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var env := minf(t / 0.08, 1.0) * exp(-maxf(t - 0.15, 0.0) * 2.4)
		var freq := lerpf(160.0, 520.0, clampf(t / 0.45, 0.0, 1.0))
		var chord := sin(TAU * freq * t) * 0.35 + sin(TAU * (freq * 1.5) * t) * 0.22 + sin(TAU * 440.0 * t) * 0.2
		samples[i] = clampf(chord * env * 0.75, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_wood_hit(heavy_break: bool = false) -> AudioStreamWAV:
	var duration := 0.42 if heavy_break else 0.20
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9851 if heavy_break else 9839
	var lp := 0.0
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var thump := sin(TAU * (110.0 if not heavy_break else 76.0) * t) * exp(-t * 22.0) * 0.65
		var crack := sin(TAU * 480.0 * t) * exp(-t * 35.0) * 0.3
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.38)
		var splinter := lp * exp(-t * (11.0 if heavy_break else 24.0)) * (0.65 if heavy_break else 0.4)
		samples[i] = clampf(thump + crack + splinter, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_item_pickup() -> AudioStreamWAV:
	var duration := 0.38
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var note := 523.25 if t < 0.14 else 783.99
		var env := exp(-fmod(t, 0.14) * 14.0) if t < 0.14 else exp(-(t - 0.14) * 9.0)
		var tone := sin(TAU * note * t) * 0.42 + sin(TAU * note * 2.0 * t) * 0.15
		samples[i] = clampf(tone * env * 0.75, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_industrial_drip_ambience() -> AudioStreamWAV:
	var duration := 4.0
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6407
	var lp := 0.0

	var drop_times := [0.28, 0.95, 1.72, 2.38, 3.05, 3.68]
	var drop_pitches := [940.0, 1180.0, 860.0, 1290.0, 990.0, 1120.0]

	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		# Underground pipe groan + wet echo airflow
		var pipe_hum := sin(TAU * 48.0 * t) * 0.24 + sin(TAU * 72.0 * t) * 0.12
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.03)
		var val := pipe_hum * 0.35 + lp * 0.18

		for d in range(drop_times.size()):
			var dt := t - float(drop_times[d])
			if dt >= 0.0 and dt < 0.18:
				var freq := float(drop_pitches[d]) * (1.0 + dt * 3.8)
				val += sin(TAU * freq * dt) * exp(-dt * 26.0) * 0.48
		samples[i] = clampf(val, -0.95, 0.95)

	var fade_len := 512
	for i in range(fade_len):
		var w := float(i) / float(fade_len)
		samples[i] = lerpf(samples[sample_count - fade_len + i], samples[i], w)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_FORWARD)


static func create_block_impact() -> AudioStreamWAV:
	var duration := 0.16
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var damped := sin(TAU * 165.0 * t * exp(-t * 4.5)) * exp(-t * 28.0) * 0.62
		var guard_tap := rng.randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.18
		samples[i] = clampf(damped + guard_tap, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)


static func create_dodge_whoosh() -> AudioStreamWAV:
	var duration := 0.22
	var sample_count := int(MIX_RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(sample_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6623
	var lp := 0.0
	for i in range(sample_count):
		var t := float(i) / float(MIX_RATE)
		var env := sin(clampf(t / duration, 0.0, 1.0) * PI)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		samples[i] = clampf(lp * env * 0.42, -0.95, 0.95)
	return _samples_to_wav(samples, AudioStreamWAV.LOOP_DISABLED)
