class_name LockdownAudio
extends RefCounted


static func _pcm(samples: PackedFloat32Array, sr: int = 22050, loop: bool = false) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.stereo = false
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD if loop else AudioStreamWAV.LOOP_DISABLED
	w.loop_end = samples.size()
	var b := PackedByteArray()
	b.resize(samples.size() * 2)
	for i in range(samples.size()):
		b.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	w.data = b
	return w


static func create_calm_hum() -> AudioStreamWAV:
	var sr := 22050; var n := sr * 2; var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = sin(TAU * 68.0 * t) * 0.08 + sin(TAU * 136.0 * t) * 0.04
	return _pcm(s, sr, true)


static func create_lockdown_alarm() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 1.8); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var ph := fmod(t, 0.9)
		var env := sin(PI * (ph / 0.44)) if ph < 0.44 else 0.0
		var f := lerpf(560.0, 410.0, ph / 0.44)
		s[i] = sin(TAU * f * t) * 0.24 * env
	return _pcm(s, sr, true)


static func create_breach_crash() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 1.6); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * 2.4)
		var metal := sin(TAU * 115.0 * t) * 0.35 + sin(TAU * 285.0 * t) * 0.22
		var glass := (randf() * 2.0 - 1.0) * (0.45 if t < 0.45 else 0.12)
		s[i] = (metal + glass) * env
	return _pcm(s, sr, false)


static func create_fuse_snap() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 0.32); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = (sin(TAU * 310.0 * t) * 0.30 + (randf() * 2.0 - 1.0) * 0.38) * exp(-t * 18.0)
	return _pcm(s, sr, false)


static func create_breaker_clunk() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 0.22); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = (sin(TAU * 175.0 * t) * 0.36 + (randf() * 2.0 - 1.0) * 0.20) * exp(-t * 24.0)
	return _pcm(s, sr, false)


static func create_generator_startup() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 1.5); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var k := t / 1.5
		var f := lerpf(38.0, 125.0, k * k)
		s[i] = (sin(TAU * f * t) * 0.28 + sin(TAU * f * 2.0 * t) * 0.14 + (randf() * 2.0 - 1.0) * 0.08) * minf(1.0, t * 3.5)
	return _pcm(s, sr, false)


static func create_card_swipe() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 0.42); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var f := 880.0 if t < 0.16 else 1320.0
		s[i] = sin(TAU * f * t) * 0.24 * exp(-fmod(t, 0.2) * 14.0)
	return _pcm(s, sr, false)


static func create_door_hydraulic() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 1.1); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = (sin(TAU * 90.0 * t) * 0.22 + (randf() * 2.0 - 1.0) * 0.18) * sin(PI * (t / 1.1))
	return _pcm(s, sr, false)


static func create_creature_breath() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 1.8); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = ((randf() * 2.0 - 1.0) * 0.14 + sin(TAU * 54.0 * t) * 0.16) * sin(PI * (t / 1.8))
	return _pcm(s, sr, true)


static func create_creature_roar() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 0.95); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		var f := lerpf(158.0, 70.0, t / 0.95)
		s[i] = (sin(TAU * f * t) * 0.36 + (randf() * 2.0 - 1.0) * 0.24) * sin(PI * (t / 0.95))
	return _pcm(s, sr, false)


static func create_metal_bang() -> AudioStreamWAV:
	var sr := 22050; var n := int(sr * 0.45); var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(sr)
		s[i] = (sin(TAU * 130.0 * t) * 0.35 + (randf() * 2.0 - 1.0) * 0.35) * exp(-t * 11.0)
	return _pcm(s, sr, false)
