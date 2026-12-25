class_name CopyAudio
extends RefCounted


static func _make_pcm(samples: PackedFloat32Array, mix_rate: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	wav.loop_end = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, v)
	wav.data = bytes
	return wav


static func create_lab_ambience() -> AudioStreamWAV:
	var sr := 22050
	var dur := 2.4
	var n := int(sr * dur)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var lfo := 0.75 + 0.25 * sin(TAU * 0.42 * t)
		s[i] = (sin(TAU * 52.0 * t) * 0.12 + sin(TAU * 104.0 * t) * 0.06 + sin(TAU * 156.0 * t) * 0.025) * lfo
	return _make_pcm(s, sr, true)


static func create_copy_whisper_cue() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.85)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := sin(PI * (t / 0.85))
		var mod := sin(TAU * 420.0 * t) * 0.08 + (randf() * 2.0 - 1.0) * 0.14
		s[i] = mod * env
	return _make_pcm(s, sr, false)


static func create_record_chime() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.45)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var f := 660.0 if t < 0.18 else 990.0
		s[i] = sin(TAU * f * t) * 0.20 * exp(-t * 6.0)
	return _make_pcm(s, sr, false)


static func create_shutdown_klaxon() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 1.4)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var f := lerpf(320.0, 95.0, t / 1.4)
		s[i] = (sin(TAU * f * t) * 0.26 + sin(TAU * f * 2.0 * t) * 0.10) * sin(PI * (t / 1.4))
	return _make_pcm(s, sr, false)


static func create_cctv_static() -> AudioStreamWAV:
	var sr := 22050
	var n := int(sr * 0.9)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		s[i] = (randf() * 2.0 - 1.0) * 0.09
	return _make_pcm(s, sr, true)
