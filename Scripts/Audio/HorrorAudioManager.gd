extends Node
class_name HorrorAudioManager

const ProceduralAudioRef = preload("res://Scripts/ProceduralAudio.gd")

const SAMPLE_RATE := 22050
const MAX_3D_VOICES := 8
const AUDIO_ROOT := "res://Assets/Audio/"

var _sfx_cache: Dictionary = {}
var _cooldowns: Dictionary = {}
var _ambience_player: AudioStreamPlayer = null
var _tension_player: AudioStreamPlayer = null
var _heartbeat_player: AudioStreamPlayer = null
var _voice_pool_3d: Array[AudioStreamPlayer3D] = []
var _voice_pool_2d: Array[AudioStreamPlayer] = []
var _current_ambience: String = ""
var _tension_level: float = 0.0
var _threat_level: float = 0.0
var _heartbeat_timer: float = 0.0
var _silence_timer: float = 0.0
var _reverb_bus_idx: int = -1


func _ready() -> void:
	_setup_audio_buses()
	_setup_players()


func _setup_audio_buses() -> void:
	if AudioServer.get_bus_index("HorrorSFX") == -1:
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, "HorrorSFX")
		AudioServer.set_bus_send(idx, "Master")
		var rev := AudioEffectReverb.new()
		rev.room_size = 0.58
		rev.damping = 0.65
		rev.wet = 0.22
		rev.dry = 0.90
		AudioServer.add_bus_effect(idx, rev)
		_reverb_bus_idx = idx
	else:
		_reverb_bus_idx = AudioServer.get_bus_index("HorrorSFX")


func _setup_players() -> void:
	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = "Master"
	_ambience_player.volume_db = -14.0
	add_child(_ambience_player)

	_tension_player = AudioStreamPlayer.new()
	_tension_player.name = "TensionPlayer"
	_tension_player.bus = "Master"
	_tension_player.volume_db = -40.0
	add_child(_tension_player)

	_heartbeat_player = AudioStreamPlayer.new()
	_heartbeat_player.name = "HeartbeatPlayer"
	_heartbeat_player.bus = "Master"
	_heartbeat_player.volume_db = -12.0
	add_child(_heartbeat_player)

	for i in range(4):
		var p2d := AudioStreamPlayer.new()
		p2d.bus = "HorrorSFX" if _reverb_bus_idx >= 0 else "Master"
		add_child(p2d)
		_voice_pool_2d.append(p2d)

	for i in range(MAX_3D_VOICES):
		var p3d := AudioStreamPlayer3D.new()
		p3d.bus = "HorrorSFX" if _reverb_bus_idx >= 0 else "Master"
		p3d.max_distance = 22.0
		p3d.unit_size = 2.5
		add_child(p3d)
		_voice_pool_3d.append(p3d)


func _process(delta: float) -> void:
	if _silence_timer > 0.0:
		_silence_timer = maxf(0.0, _silence_timer - delta)
		return

	if _tension_player and _tension_player.playing:
		var target_db := lerpf(-42.0, -11.0, clampf(_tension_level, 0.0, 1.0))
		_tension_player.volume_db = lerpf(_tension_player.volume_db, target_db, clampf(delta * 3.0, 0.0, 1.0))

	if _threat_level > 0.12:
		_heartbeat_timer -= delta
		if _heartbeat_timer <= 0.0:
			var interval := lerpf(1.05, 0.42, clampf(_threat_level, 0.0, 1.0))
			_heartbeat_timer = interval
			if _heartbeat_player:
				_heartbeat_player.stream = _get_or_build("heartbeat", _build_heartbeat_wav)
				_heartbeat_player.volume_db = lerpf(-22.0, -6.0, _threat_level)
				_heartbeat_player.play()


func enable_horror_reverb(preset: String) -> void:
	if _reverb_bus_idx < 0 or AudioServer.get_bus_effect_count(_reverb_bus_idx) == 0:
		return
	var rev := AudioServer.get_bus_effect(_reverb_bus_idx, 0) as AudioEffectReverb
	if not rev:
		return
	match preset:
		"tight":
			rev.room_size = 0.35; rev.damping = 0.72; rev.wet = 0.16
		"industrial":
			rev.room_size = 0.78; rev.damping = 0.52; rev.wet = 0.30
		"forest":
			rev.room_size = 0.45; rev.damping = 0.85; rev.wet = 0.10
		_:
			rev.room_size = 0.58; rev.damping = 0.65; rev.wet = 0.22


func set_tension(level_01: float) -> void:
	_tension_level = clampf(level_01, 0.0, 1.0)
	if _tension_level > 0.05 and _tension_player and not _tension_player.playing:
		_tension_player.stream = _get_or_build("tension_drone", _build_tension_wav)
		_tension_player.play()
	elif _tension_level <= 0.02 and _tension_player and _tension_player.playing:
		_tension_player.stop()


func set_threat_level(threat_01: float) -> void:
	_threat_level = clampf(threat_01, 0.0, 1.0)


func trigger_silence_drop(duration_sec: float = 1.4) -> void:
	_silence_timer = maxf(0.1, duration_sec)
	if _ambience_player and _ambience_player.playing:
		_ambience_player.volume_db = -48.0
	if _tension_player and _tension_player.playing:
		_tension_player.volume_db = -48.0
	get_tree().create_timer(_silence_timer).timeout.connect(func() -> void:
		if is_instance_valid(_ambience_player):
			_ambience_player.volume_db = -14.0
	)


func set_room_ambience(profile: String) -> void:
	if _current_ambience == profile and _ambience_player and _ambience_player.playing:
		return
	_current_ambience = profile
	if not _ambience_player:
		return
	var ext_path := AUDIO_ROOT + "ambience/%s.ogg" % profile
	if ResourceLoader.exists(ext_path):
		_ambience_player.stream = load(ext_path) as AudioStream
	else:
		_ambience_player.stream = ProceduralAudioRef.create_ambient_hum()
	_ambience_player.play()


func play_footstep(surface: String = "concrete", crouching: bool = false) -> void:
	var min_gap := 0.42 if crouching else 0.26
	if not _can_play("footstep", min_gap):
		return
	var key := "step_%s" % surface
	var ext_path := AUDIO_ROOT + "player/%s.ogg" % key
	var base_stream: AudioStream = load(ext_path) if ResourceLoader.exists(ext_path) else _get_or_build(key, func() -> AudioStreamWAV: return _build_footstep_wav(surface))
	var rand_stream := _wrap_randomizer(base_stream, 1.12, 1.5)
	_play_2d(rand_stream, -18.0 if crouching else -10.0)


func play_jump() -> void:
	if _can_play("jump", 0.35):
		_play_2d(_get_or_build("jump", func() -> AudioStreamWAV: return _build_footstep_wav("metal")), -11.0, 1.18)


func play_land() -> void:
	if _can_play("land", 0.25):
		_play_2d(_get_or_build("land", func() -> AudioStreamWAV: return _build_footstep_wav("concrete")), -8.0, 0.78)


func play_interact() -> void:
	if _can_play("interact", 0.14):
		_play_2d(ProceduralAudioRef.create_console_chime(), -12.0)


func play_breath(exhausted: bool = false) -> void:
	if _can_play("breath", 1.1 if exhausted else 2.2):
		_play_2d(_get_or_build("breath", _build_breath_wav), -12.0 if exhausted else -19.0, 1.08 if exhausted else 0.94)


func play_electrical_flicker() -> void:
	if _can_play("elec_flicker", 0.22):
		_play_2d(_get_or_build("elec_buzz", _build_electric_buzz_wav), -14.0, randf_range(0.92, 1.12))


func play_metal_door(opening: bool = true) -> void:
	if _can_play("door", 0.45):
		_play_2d(ProceduralAudioRef.create_door_mechanism(), -10.0, 1.04 if opening else 0.88)


func play_pipe_vent_cue(pos3d: Vector3) -> void:
	if _can_play("pipe_vent", 1.8):
		_play_3d(_get_or_build("pipe_drip", _build_pipe_drip_wav), pos3d, -12.0, randf_range(0.88, 1.15))


func play_creature_cue(cue: String, pos3d: Vector3) -> void:
	if not _can_play("creature_" + cue, 0.65):
		return
	var ext_path := AUDIO_ROOT + "enemies/%s.ogg" % cue
	var st: AudioStream = load(ext_path) if ResourceLoader.exists(ext_path) else _get_or_build("cr_" + cue, func() -> AudioStreamWAV: return _build_creature_wav(cue))
	_play_3d(_wrap_randomizer(st, 1.10, 1.2), pos3d, -6.0 if cue in ["chase", "attack"] else -11.0)


func _can_play(tag: String, cooldown_sec: float) -> bool:
	var now := float(Time.get_ticks_msec()) / 1000.0
	if now - float(_cooldowns.get(tag, -10.0)) < cooldown_sec:
		return false
	_cooldowns[tag] = now
	return true


func _play_2d(stream: AudioStream, vol_db: float, pitch: float = 1.0) -> void:
	for p in _voice_pool_2d:
		if not p.playing:
			p.stream = stream; p.volume_db = vol_db; p.pitch_scale = pitch; p.play()
			return


func _play_3d(stream: AudioStream, pos3d: Vector3, vol_db: float, pitch: float = 1.0) -> void:
	for p in _voice_pool_3d:
		if not p.playing:
			p.global_position = pos3d; p.stream = stream; p.volume_db = vol_db; p.pitch_scale = pitch; p.play()
			return


func _wrap_randomizer(base: AudioStream, pitch_spread: float, vol_db_spread: float) -> AudioStreamRandomizer:
	var r := AudioStreamRandomizer.new()
	r.add_stream(0, base)
	r.random_pitch = pitch_spread
	r.random_volume_offset_db = vol_db_spread
	return r


func _get_or_build(key: String, builder: Callable) -> AudioStreamWAV:
	if _sfx_cache.has(key):
		return _sfx_cache[key] as AudioStreamWAV
	var wav: AudioStreamWAV = builder.call()
	_sfx_cache[key] = wav
	return wav


func _samples_to_wav(samples: PackedFloat32Array, loop_mode: AudioStreamWAV.LoopMode) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var v := clampi(int(round(samples[i] * 32767.0)), -32768, 32767)
		pcm[i * 2] = v & 0xFF
		pcm[i * 2 + 1] = (v >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = loop_mode
	wav.loop_end = samples.size()
	wav.data = pcm
	return wav


func _build_footstep_wav(surface: String) -> AudioStreamWAV:
	var dur := 0.16 if surface == "water" else 0.11
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array(); s.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = surface.hash()
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * (18.0 if surface == "water" else 34.0))
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise, 0.25 if surface == "metal" else 0.12)
		var thud := sin(TAU * (190.0 if surface == "metal" else 95.0) * t) * exp(-t * 42.0) * 0.45
		s[i] = clampf((lp * 0.55 + thud) * env, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)


func _build_heartbeat_wav() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.36)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var b1 := sin(TAU * 48.0 * t) * exp(-t * 24.0) * 0.8
		var t2 := maxf(0.0, t - 0.13)
		var g2 := 1.0 if t >= 0.13 else 0.0
		var b2 := sin(TAU * 44.0 * t2) * exp(-t2 * 26.0) * 0.65 * g2
		s[i] = clampf(b1 + b2, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)


func _build_breath_wav() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.55)
	var s := PackedFloat32Array(); s.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = 3107
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * clampf(t / 0.55, 0.0, 1.0))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.09)
		s[i] = clampf(lp * env * 0.45, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)


func _build_electric_buzz_wav() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.18)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 14.0)
		var hum := sin(TAU * 120.0 * t) * 0.45 + sin(TAU * 240.0 * t) * 0.25
		s[i] = clampf(hum * env, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)


func _build_pipe_drip_wav() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 0.14)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var freq := lerpf(720.0, 1380.0, clampf(t / 0.12, 0.0, 1.0))
		s[i] = clampf(sin(TAU * freq * t) * exp(-t * 28.0) * 0.55, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)


func _build_tension_wav() -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * 2.0)
	var s := PackedFloat32Array(); s.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var d := sin(TAU * 42.0 * t) * 0.4 + sin(TAU * 63.0 * t) * 0.22 + sin(TAU * 85.5 * t) * 0.12
		s[i] = clampf(d * 0.55, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_FORWARD)


func _build_creature_wav(cue: String) -> AudioStreamWAV:
	var dur := 0.48 if cue in ["chase", "attack", "growl"] else 0.34
	var n := int(SAMPLE_RATE * dur)
	var s := PackedFloat32Array(); s.resize(n)
	var rng := RandomNumberGenerator.new(); rng.seed = cue.hash()
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0))
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.14)
		var growl := sin(TAU * (78.0 if cue == "attack" else 56.0) * t) * 0.45
		s[i] = clampf((growl + lp * 0.55) * env, -0.95, 0.95)
	return _samples_to_wav(s, AudioStreamWAV.LOOP_DISABLED)
