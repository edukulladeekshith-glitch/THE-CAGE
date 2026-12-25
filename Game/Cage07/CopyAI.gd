class_name CopyAI
extends CharacterBody3D

signal copy_encountered(mode_name: String)
signal player_caught()

enum CopyMode { HIDDEN_STANDBY, GLASS_STALK, MIRROR_MIMIC, MIMIC_DELAYED, PURSUIT_STALK, MOTIONLESS_STARE, INVESTIGATE_HIDE }

const RIG_SCENE := preload("res://Scripts/Core/ProtagonistRig.tscn")
const CopyAudio = preload("res://Game/Cage07/CopyAudio.gd")

var mode: CopyMode = CopyMode.HIDDEN_STANDBY
var frozen: bool = false
var _player: CharacterBody3D = null
var _player_hidden: bool = false
var _rig: Node3D = null
var _cue_audio: AudioStreamPlayer3D = null
var _step_audio: AudioStreamPlayer3D = null
var _step_timer: float = 0.0

# Ring buffer for delayed mimicry (~1.25s delay at 60Hz)
var _history: Array[Dictionary] = []
const DELAY_SAMPLES: int = 75
var _mode_timer: float = 0.0
var _stare_target: Vector3 = Vector3.ZERO
var _catch_cooldown: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	_build_rig()


func _build_rig() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.38; cap.height = 1.78
	col.shape = cap; col.position.y = 0.90
	add_child(col)

	_rig = RIG_SCENE.instantiate() as Node3D
	add_child(_rig)

	# Subtle cold rim light so the Copy is clearly visible in corridors and behind glass
	var rim := OmniLight3D.new()
	rim.position = Vector3(0.0, 1.55, 0.35)
	rim.light_color = Color(0.76, 0.90, 1.0)
	rim.light_energy = 0.65
	rim.omni_range = 2.6
	add_child(rim)

	_cue_audio = AudioStreamPlayer3D.new()
	_cue_audio.stream = CopyAudio.create_copy_whisper_cue()
	_cue_audio.max_distance = 18.0
	_cue_audio.volume_db = -8.0
	add_child(_cue_audio)

	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.stream = CopyAudio.create_copy_whisper_cue()
	_step_audio.max_distance = 14.0
	_step_audio.pitch_scale = 0.45
	_step_audio.volume_db = -14.0
	add_child(_step_audio)

	var spot := SpotLight3D.new()
	spot.name = "CopyFlashlight"
	spot.position = Vector3(0.0, 1.45, -0.25)
	spot.light_color = Color(0.86, 0.94, 1.0)
	spot.light_energy = 2.4
	spot.spot_range = 12.0
	spot.spot_angle = 36.0
	spot.shadow_enabled = false
	spot.visible = false
	add_child(spot)
	visible = false


func setup(player_ref: CharacterBody3D) -> void:
	_player = player_ref
	_history.clear()
	_player_hidden = false
	frozen = false
	_catch_cooldown = 0.0
	mode = CopyMode.HIDDEN_STANDBY
	visible = false


func set_player_hidden(hidden: bool) -> void:
	_player_hidden = hidden


func set_frozen(val: bool) -> void:
	frozen = val
	if frozen:
		velocity = Vector3.ZERO
		if _cue_audio and _cue_audio.playing: _cue_audio.stop()
		if _step_audio and _step_audio.playing: _step_audio.stop()


func trigger_appearance(new_mode: CopyMode, world_pos: Vector3, yaw_deg: float = 0.0) -> void:
	if frozen:
		return
	mode = new_mode
	_mode_timer = 0.0
	global_position = world_pos
	rotation_degrees.y = yaw_deg
	_stare_target = world_pos
	visible = (new_mode != CopyMode.HIDDEN_STANDBY)
	collision_layer = 4 if (visible and new_mode != CopyMode.GLASS_STALK) else 0
	if visible and _cue_audio:
		_cue_audio.play()
	copy_encountered.emit(CopyMode.keys()[new_mode])


func hear_noise(world_pos: Vector3, intensity: float) -> void:
	if frozen or _player == null or _player_hidden:
		return
	if mode == CopyMode.PURSUIT_STALK:
		return
	if global_position.distance_to(world_pos) <= intensity:
		_stare_target = world_pos
		if mode == CopyMode.HIDDEN_STANDBY:
			trigger_appearance(CopyMode.PURSUIT_STALK, world_pos + Vector3(0.0, 0.0, 5.5), 0.0)


func _physics_process(delta: float) -> void:
	if frozen or _player == null:
		return

	_catch_cooldown = maxf(0.0, _catch_cooldown - delta)

	# Always record player breadcrumb for delayed mimicry
	_history.append({
		"pos": _player.global_position,
		"yaw": _player.rotation.y,
		"crouch": _player.is_crouching,
		"flashlight_on": bool(_player.get("is_flashlight_on")),
	})
	if _history.size() > 120:
		_history.pop_front()

	if mode == CopyMode.HIDDEN_STANDBY:
		_set_copy_flashlight(false)
		visible = false
		return

	_mode_timer += delta
	var move_vec := Vector3.ZERO
	var spd := 0.0
	var crouch_pose := false

	match mode:
		CopyMode.GLASS_STALK:
			_face_player(delta, 3.2)
			if _mode_timer > 14.0 and not _is_in_player_view():
				_vanish()
		CopyMode.MIRROR_MIMIC:
			# Position behind/beside player in South Corridor so both appear in CorridorMirror!
			var target_z := clampf(_player.global_position.z + 0.55, 7.6, 11.2)
			var target_x := clampf(-1.6 + (_player.global_position.x * -0.45), -3.2, -0.8)
			global_position = Vector3(target_x, 0.2, target_z)
			_face_player(delta, 4.0)
			crouch_pose = _player.is_crouching
			_set_copy_flashlight(bool(_player.get("is_flashlight_on")))
			if _mode_timer > 9.0 and not _is_in_player_view():
				_vanish()
		CopyMode.MIMIC_DELAYED:
			if _history.size() >= DELAY_SAMPLES:
				var sample: Dictionary = _history[_history.size() - DELAY_SAMPLES]
				var target_p := sample["pos"] as Vector3
				var diff := Vector3(target_p.x - global_position.x, 0.0, target_p.z - global_position.z)
				if diff.length() > 0.35:
					var dir := diff.normalized()
					spd = minf(3.8, diff.length() * 2.4)
					global_position += dir * spd * delta
					move_vec = dir * spd
				rotation.y = lerp_angle(rotation.y, float(sample["yaw"]), minf(1.0, 6.0 * delta))
				crouch_pose = bool(sample.get("crouch", false))
				_set_copy_flashlight(bool(sample.get("flashlight_on", false)))
			if _mode_timer > 11.0 and not _is_in_player_view():
				_vanish()
		CopyMode.PURSUIT_STALK:
			var goal := _stare_target if _player_hidden else _player.global_position
			var diff := Vector3(goal.x - global_position.x, 0.0, goal.z - global_position.z)
			var dist := diff.length()
			if dist > 0.85:
				var dir := diff.normalized()
				spd = 2.45 if _player_hidden else 3.45
				global_position += dir * spd * delta
				move_vec = dir * spd
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 6.5 * delta))
			crouch_pose = _player.is_crouching
			if not _player_hidden and dist <= 1.25 and _catch_cooldown <= 0.0:
				_catch_cooldown = 2.0
				player_caught.emit()
				return
			if _player_hidden and _mode_timer > 8.5 and not _is_in_player_view():
				_vanish()
			elif not _player_hidden and _mode_timer > 15.0 and dist > 10.0 and not _is_in_player_view():
				_vanish()
		CopyMode.MOTIONLESS_STARE:
			_face_player(delta, 2.5)
			if _mode_timer > 7.5 and not _is_in_player_view():
				_vanish()
		CopyMode.INVESTIGATE_HIDE:
			var d := Vector3(_stare_target.x - global_position.x, 0.0, _stare_target.z - global_position.z)
			if d.length() > 1.2:
				var dir := d.normalized()
				spd = 2.2
				global_position += dir * spd * delta
				move_vec = dir * spd
				rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 5.0 * delta))
			else:
				_face_player(delta, 2.2)
			if _mode_timer > 6.5 and not _is_in_player_view():
				_vanish()

	if _rig and _rig.has_method("update_state"):
		var local_v := global_transform.basis.inverse() * move_vec
		var idle_sway := sin(_mode_timer * 1.8) * 0.06 if spd < 0.1 else 0.0
		_rig.update_state(Vector2(local_v.x + idle_sway, -local_v.z), crouch_pose, false, delta, clampf(spd / 4.8, 0.0, 1.4))

	if spd > 0.4:
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.48
			if _step_audio:
				_step_audio.play()


func _face_player(delta: float, turn_spd: float) -> void:
	var d := Vector2(_player.global_position.x - global_position.x, _player.global_position.z - global_position.z)
	if d.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.y), minf(1.0, turn_spd * delta))


func _is_in_player_view() -> bool:
	var cam := get_viewport().get_camera_3d()
	if not cam:
		return false
	var to_copy := (global_position + Vector3(0, 1.3, 0)) - cam.global_position
	var fwd := -cam.global_transform.basis.z
	return fwd.dot(to_copy.normalized()) > 0.35 and to_copy.length() < 22.0


func _vanish() -> void:
	mode = CopyMode.HIDDEN_STANDBY
	_set_copy_flashlight(false)
	visible = false
	collision_layer = 0


func _set_copy_flashlight(on: bool) -> void:
	var spot := get_node_or_null("CopyFlashlight") as SpotLight3D
	if spot:
		spot.visible = on and visible
