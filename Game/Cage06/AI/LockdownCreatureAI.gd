class_name LockdownCreatureAI
extends CharacterBody3D

signal state_changed(new_state: String)
signal player_caught()
signal locker_banged(locker_id: String)

enum AIState { CONTAINED_IDLE, BREAKOUT, PATROL, HEAR_NOISE, INVESTIGATE, CHASE, SEARCH }

const BRUTE_GLB := preload("res://Assets/Models/Zombies/zombie-brute.glb")
const LockdownAudio = preload("res://Game/Cage06/Core/LockdownAudio.gd")

@export var patrol_speed: float = 2.0
@export var investigate_speed: float = 2.7
@export var chase_speed: float = 4.35
@export var sight_range: float = 13.5
@export var sight_fov_deg: float = 108.0

var state: AIState = AIState.CONTAINED_IDLE
var ai_active: bool = false
var frozen: bool = false
var _breakout_wps: Array[Vector3] = []
var _breakout_idx: int = 0
var _patrol_wps: Array[Vector3] = []
var _wp_idx: int = 0
var _player: CharacterBody3D = null
var _target_pos: Vector3 = Vector3.ZERO
var _state_timer: float = 0.0
var _pause_timer: float = 0.0
var _sight_meter: float = 0.0
var _attack_cooldown: float = 0.0

var _player_hidden: bool = false
var _hidden_locker_id: String = ""
var _hidden_locker_pos: Vector3 = Vector3.ZERO
var _locker_suspicion: float = 0.0
var _locker_visits: Dictionary = {}

var _model_root: Node3D
var _anim_player: AnimationPlayer
var _breath_audio: AudioStreamPlayer3D
var _roar_audio: AudioStreamPlayer3D
var _step_audio: AudioStreamPlayer3D
var _step_timer: float = 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	_build_body()


func setup_contained(chamber_pos: Vector3, breakout_wps: Array[Vector3], patrol_wps: Array[Vector3], player_ref: CharacterBody3D) -> void:
	global_position = chamber_pos
	_breakout_wps = breakout_wps
	_breakout_idx = 0
	_patrol_wps = patrol_wps
	_wp_idx = 0
	_player = player_ref
	state = AIState.CONTAINED_IDLE
	ai_active = true
	state_changed.emit("CONTAINED_IDLE")


func trigger_breakout() -> void:
	if state != AIState.CONTAINED_IDLE:
		return
	_enter_state(AIState.BREAKOUT)
	if _roar_audio:
		_roar_audio.play()


func set_player_hidden(hidden: bool, locker_id: String = "", locker_pos: Vector3 = Vector3.ZERO) -> void:
	_player_hidden = hidden
	_hidden_locker_id = locker_id
	_hidden_locker_pos = locker_pos
	if hidden and not locker_id.is_empty():
		var c := int(_locker_visits.get(locker_id, 0)) + 1
		_locker_visits[locker_id] = c
		if c >= 2:
			_locker_suspicion = minf(1.0, _locker_suspicion + 0.28 * float(c - 1))


func get_suspicion() -> float:
	return _locker_suspicion


func hear_noise(world_pos: Vector3, intensity: float) -> void:
	if not ai_active or state in [AIState.CONTAINED_IDLE, AIState.BREAKOUT, AIState.CHASE]:
		return
	var dist := global_position.distance_to(world_pos)
	var eff := intensity
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.4, 0), world_pos + Vector3(0, 1.1, 0), 1)
		if not space.intersect_ray(q).is_empty():
			eff *= 0.62
	if dist <= eff:
		_target_pos = world_pos
		if state in [AIState.PATROL, AIState.SEARCH]:
			_enter_state(AIState.HEAR_NOISE)


func _build_body() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new(); cap.radius = 0.44; cap.height = 1.95
	col.shape = cap; col.position.y = 0.975
	add_child(col)

	_model_root = BRUTE_GLB.instantiate() as Node3D
	_model_root.rotation.y = PI
	_model_root.scale = Vector3(1.12, 1.12, 1.12)
	add_child(_model_root)
	_anim_player = _model_root.find_child("*AnimationPlayer*", true, false) as AnimationPlayer

	var eye_l := OmniLight3D.new()
	eye_l.light_color = Color(1.0, 0.22, 0.16); eye_l.light_energy = 0.95; eye_l.omni_range = 3.2
	eye_l.position = Vector3(0.0, 1.75, -0.35); add_child(eye_l)

	_breath_audio = AudioStreamPlayer3D.new(); _breath_audio.stream = LockdownAudio.create_creature_breath()
	_breath_audio.max_distance = 16.0; _breath_audio.volume_db = -6.0; _breath_audio.autoplay = true; add_child(_breath_audio)
	_roar_audio = AudioStreamPlayer3D.new(); _roar_audio.stream = LockdownAudio.create_creature_roar()
	_roar_audio.max_distance = 24.0; _roar_audio.volume_db = -2.0; add_child(_roar_audio)
	_step_audio = AudioStreamPlayer3D.new(); _step_audio.stream = LockdownAudio.create_breaker_clunk()
	_step_audio.max_distance = 16.0; _step_audio.pitch_scale = 0.55; _step_audio.volume_db = -9.0; add_child(_step_audio)


func set_frozen(val: bool) -> void:
	frozen = val
	if frozen:
		velocity = Vector3.ZERO
		if _breath_audio and _breath_audio.playing:
			_breath_audio.stop()
		if _step_audio and _step_audio.playing:
			_step_audio.stop()


func _physics_process(delta: float) -> void:
	if frozen or not ai_active or _player == null:
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_state_timer += delta
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta

	if state in [AIState.CONTAINED_IDLE]:
		velocity.x = 0.0; velocity.z = 0.0; move_and_slide(); _update_anim(delta); return

	if state == AIState.BREAKOUT:
		if _breakout_idx < _breakout_wps.size():
			var wp := _breakout_wps[_breakout_idx]
			if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 0.7:
				_breakout_idx += 1
			else:
				_steer(wp, investigate_speed, delta)
		else:
			_enter_state(AIState.PATROL)
		move_and_slide(); _update_anim(delta); return

	if _player_hidden:
		var ld := global_position.distance_to(_hidden_locker_pos)
		_locker_suspicion = minf(1.0, _locker_suspicion + delta * (0.16 if ld < 7.5 else 0.03))
	else:
		_locker_suspicion = maxf(0.0, _locker_suspicion - delta * 0.10)

	var sees := _can_see_player()
	if sees:
		_sight_meter = minf(1.0, _sight_meter + delta * 2.2)
		_target_pos = _player.global_position
		if _sight_meter >= 0.72 and state != AIState.CHASE:
			_enter_state(AIState.CHASE)
	else:
		_sight_meter = maxf(0.0, _sight_meter - delta * 0.55)

	match state:
		AIState.PATROL: _proc_patrol(delta)
		AIState.HEAR_NOISE:
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta); velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			_face(_target_pos, 4.5, delta)
			if _state_timer >= 0.7: _enter_state(AIState.INVESTIGATE)
		AIState.INVESTIGATE: _proc_investigate(delta)
		AIState.CHASE: _proc_chase(delta, sees)
		AIState.SEARCH: _proc_search(delta)

	move_and_slide()
	_update_anim(delta)


func _enter_state(ns: AIState) -> void:
	if state == ns: return
	state = ns; _state_timer = 0.0; _pause_timer = 0.0
	if ns == AIState.CHASE and _roar_audio and not _roar_audio.playing:
		_roar_audio.play()
	state_changed.emit(AIState.keys()[ns])


func _proc_patrol(delta: float) -> void:
	if _patrol_wps.is_empty(): return
	if _pause_timer > 0.0:
		_pause_timer -= delta
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * delta); velocity.z = move_toward(velocity.z, 0.0, 8.0 * delta)
		rotation.y += sin(_state_timer * 1.4) * 0.35 * delta; return
	var wp := _patrol_wps[_wp_idx]
	if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 0.75:
		_wp_idx = (_wp_idx + 1) % _patrol_wps.size(); _pause_timer = 1.5; return
	_steer(wp, patrol_speed, delta)


func _proc_investigate(delta: float) -> void:
	if Vector2(_target_pos.x - global_position.x, _target_pos.z - global_position.z).length() > 1.1:
		_steer(_target_pos, investigate_speed, delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 9.0 * delta); velocity.z = move_toward(velocity.z, 0.0, 9.0 * delta)
		rotation.y += sin(_state_timer * 2.2) * 0.9 * delta
		if _state_timer >= 4.0: _enter_state(AIState.SEARCH)


func _proc_chase(delta: float, sees: bool) -> void:
	if _player_hidden and not sees:
		_target_pos = _hidden_locker_pos; _enter_state(AIState.SEARCH); return
	_steer(_target_pos, chase_speed, delta)
	if global_position.distance_to(_player.global_position) <= 1.55 and not _player_hidden and _attack_cooldown <= 0.0:
		_attack_cooldown = 1.35
		if _roar_audio: _roar_audio.play()
		player_caught.emit()
	elif not sees and _state_timer > 4.5 and Vector2(_target_pos.x - global_position.x, _target_pos.z - global_position.z).length() < 1.2:
		_enter_state(AIState.SEARCH)


func _proc_search(delta: float) -> void:
	if _player_hidden and _locker_suspicion >= 0.92 and not _hidden_locker_id.is_empty():
		if Vector2(_hidden_locker_pos.x - global_position.x, _hidden_locker_pos.z - global_position.z).length() > 1.35:
			_steer(_hidden_locker_pos, investigate_speed, delta)
		else:
			velocity.x = 0.0; velocity.z = 0.0; _face(_hidden_locker_pos, 6.0, delta)
			locker_banged.emit(_hidden_locker_id)
			_locker_suspicion = 0.45; _enter_state(AIState.CHASE)
		return
	if Vector2(_target_pos.x - global_position.x, _target_pos.z - global_position.z).length() > 1.2:
		_steer(_target_pos, investigate_speed * 0.9, delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 9.0 * delta); velocity.z = move_toward(velocity.z, 0.0, 9.0 * delta)
		rotation.y += sin(_state_timer * 2.5) * 1.15 * delta
	if _state_timer >= 6.0: _enter_state(AIState.PATROL)


func _steer(target: Vector3, spd: float, delta: float) -> void:
	var d := Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)
	if d.length() < 0.05: return
	var dir := d.normalized()
	if _player:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var to_cam := Vector3(cam.global_position.x - _player.global_position.x, 0.0, cam.global_position.z - _player.global_position.z)
			var to_me := Vector3(global_position.x - _player.global_position.x, 0.0, global_position.z - _player.global_position.z)
			if to_cam.length() > 0.2 and to_me.length() < 2.2 and to_cam.normalized().dot(to_me.normalized()) > 0.65:
				var side := Vector3(-to_cam.z, 0.0, to_cam.x).normalized()
				dir = (dir + side * 0.85).normalized()
	velocity.x = move_toward(velocity.x, dir.x * spd, 8.5 * delta)
	velocity.z = move_toward(velocity.z, dir.z * spd, 8.5 * delta)
	_face(target, 5.2, delta)


func _face(target: Vector3, spd: float, delta: float) -> void:
	var d := Vector2(target.x - global_position.x, target.z - global_position.z)
	if d.length() < 0.05: return
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.y), minf(1.0, spd * delta))


func _can_see_player() -> bool:
	if _player_hidden or _player == null: return false
	var to_p := _player.global_position - global_position
	var dist := to_p.length()
	var eff := sight_range * (0.62 if _player.is_crouching else 1.0)
	if dist > eff: return false
	var fwd := -global_transform.basis.z
	if rad_to_deg(fwd.angle_to(Vector3(to_p.x, 0.0, to_p.z).normalized())) > sight_fov_deg * 0.5 and dist > 2.2:
		return false
	var space := get_world_3d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.55, 0), _player.global_position + Vector3(0, 1.25, 0), 1)
		if not space.intersect_ray(q).is_empty(): return false
	return true


func _update_anim(delta: float) -> void:
	var hspd := Vector2(velocity.x, velocity.z).length()
	if _anim_player:
		var list := _anim_player.get_animation_list()
		var clip := ""
		if hspd > 3.1: clip = _match(list, ["run", "sprint", "chase", "walk"])
		elif hspd > 0.25: clip = _match(list, ["walk", "move"])
		else: clip = _match(list, ["idle", "breath"])
		if not clip.is_empty() and _anim_player.current_animation != clip:
			_anim_player.play(clip, 0.22)
	if hspd > 0.35:
		_step_timer -= delta * (hspd / 2.0)
		if _step_timer <= 0.0:
			_step_timer = 0.52
			if _step_audio: _step_audio.play()


func _match(list: PackedStringArray, needles: Array[String]) -> String:
	for n in needles:
		for a in list:
			if n in a.to_lower(): return a
	return list[0] if list.size() > 0 else ""
