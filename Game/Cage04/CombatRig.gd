extends Node3D

signal attack_landed(target: Node, damage: int, attack_type: String)
signal dodged

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

const PUNCH_DAMAGE: int = 20
const CROSS_DAMAGE: int = 25
const HOOK_DAMAGE: int = 25
const UPPERCUT_DAMAGE: int = 28
const KICK_DAMAGE: int = 30
const DOUBLE_PUNCH_STRIKE_DAMAGE: int = 20

const PUNCH_RANGE: float = 2.45
const KICK_RANGE: float = 2.65
const DOUBLE_PUNCH_RANGE: float = 2.5

const PUNCH_COOLDOWN: float = 0.38
const CROSS_COOLDOWN: float = 0.44
const HOOK_COOLDOWN: float = 0.46
const KICK_COOLDOWN: float = 0.60
const DOUBLE_PUNCH_COOLDOWN: float = 0.70
const DODGE_COOLDOWN: float = 0.85

const RIGHT_IDLE_POS: Vector3 = Vector3(0.32, -0.28, -0.22)
const LEFT_IDLE_POS: Vector3 = Vector3(-0.32, -0.28, -0.22)
const LEG_IDLE_POS: Vector3 = Vector3(0.10, -0.58, -0.14)

@export var combat_enabled: bool = false

var is_blocking: bool = false
var is_dodging: bool = false
var is_attacking: bool = false
var _cooldown_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _hit_1_done: bool = false
var _hit_2_done: bool = false
var _current_attack_type: String = ""
var _attack_elapsed: float = 0.0
var _attack_duration: float = 0.38
var _queued_combo_cross: bool = false
var _last_jab_msec: int = -10000
var _idle_phase: float = 0.0
var _punch_combo_step: int = 0
var _kick_combo_step: int = 0
var _last_attack_msec: int = -10000
var _player: CharacterBody3D = null
var _arena_enemies: Array[Node] = []
var _shake_strength: float = 0.0

var _target_right_pos: Vector3 = RIGHT_IDLE_POS
var _target_right_rot: Vector3 = Vector3.ZERO
var _target_left_pos: Vector3 = LEFT_IDLE_POS
var _target_left_rot: Vector3 = Vector3.ZERO
var _target_leg_pos: Vector3 = LEG_IDLE_POS
var _target_leg_rot: Vector3 = Vector3.ZERO

@onready var right_arm: Node3D = $RightArmPivot
@onready var left_arm: Node3D = $LeftArmPivot
@onready var leg_pivot: Node3D = $LegPivot
@onready var hit_sound: AudioStreamPlayer = $HitSound
@onready var heavy_hit_sound: AudioStreamPlayer = $HeavyHitSound
@onready var swing_sound: AudioStreamPlayer = $SwingSound
var _dodge_sound: AudioStreamPlayer
var _block_sound: AudioStreamPlayer


func _ready() -> void:
	hit_sound.stream = ProceduralAudio.create_melee_hit(false)
	heavy_hit_sound.stream = ProceduralAudio.create_melee_hit(true)
	swing_sound.stream = ProceduralAudio.create_footstep_thud()

	var sleeve_mat := ProceduralMaterials.create_cardboard_material(Color("#1E1B24"), 0.04, 0.85)
	var glove_mat := ProceduralMaterials.create_concrete_wall(Color("#362A32"), 0.08, 0.72)
	$RightArmPivot/Forearm.material_override = sleeve_mat
	$LeftArmPivot/Forearm.material_override = sleeve_mat
	$RightArmPivot/Fist.material_override = glove_mat
	$LeftArmPivot/Fist.material_override = glove_mat
	$LegPivot/Shin.material_override = sleeve_mat
	$LegPivot/Boot.material_override = glove_mat

	visible = false
	_dodge_sound = AudioStreamPlayer.new()
	_dodge_sound.stream = ProceduralAudio.create_dodge_whoosh()
	_dodge_sound.volume_db = -5.0
	add_child(_dodge_sound)
	_block_sound = AudioStreamPlayer.new()
	_block_sound.stream = ProceduralAudio.create_block_impact()
	_block_sound.volume_db = -4.0
	add_child(_block_sound)
	if right_arm:
		right_arm.visible = false
	if left_arm:
		left_arm.visible = false
	if leg_pivot:
		leg_pivot.visible = false
	set_combat_enabled(combat_enabled)
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action_triggered):
		GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)


func _on_mobile_action_triggered(action_name: String) -> void:
	if not combat_enabled or _player == null or _player.input_locked:
		return
	if action_name == "jab":
		perform_jab()
	elif action_name == "cross":
		perform_cross()
	elif action_name == "hook":
		perform_hook()
	elif action_name == "uppercut":
		perform_uppercut()
	elif action_name == "kick":
		perform_kick()
	elif action_name == "double_punch":
		perform_double_punch()
	elif action_name == "dodge":
		perform_dodge()


func bind_player(player_node: CharacterBody3D) -> void:
	_player = player_node


func set_enemies(enemies: Array[Node]) -> void:
	_arena_enemies = enemies


func set_combat_enabled(enabled: bool) -> void:
	combat_enabled = enabled
	# Keep primitive capsule viewmodel hidden; real 3D Protagonist handles all visual combat animations
	visible = false
	is_blocking = false
	is_dodging = false
	is_attacking = false
	_hit_1_done = false
	_hit_2_done = false
	if _player and "is_blocking" in _player:
		_player.is_blocking = false
	var cam: Camera3D = _get_player_camera()
	if cam:
		cam.rotation.z = 0.0


func _get_player_camera() -> Camera3D:
	if _player == null:
		return null
	if _player.has_method("get_camera"):
		return _player.get_camera()
	return _player.get_node_or_null("FP_Camera") as Camera3D


func trigger_camera_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, amount)


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)

	var cam := _get_player_camera()
	if cam and _shake_strength > 0.001:
		cam.h_offset = randf_range(-_shake_strength, _shake_strength)
		cam.v_offset = randf_range(-_shake_strength, _shake_strength)
		_shake_strength = move_toward(_shake_strength, 0.0, delta * 0.22)
	elif cam:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

	if not combat_enabled or _player == null or _player.input_locked:
		is_blocking = false
		if _player and "is_blocking" in _player:
			_player.is_blocking = false
		return

	is_blocking = (Input.is_action_pressed("block") or GameState.is_mobile_action_held("block")) and not is_attacking
	if "is_blocking" in _player:
		_player.is_blocking = is_blocking

	var cam_target_roll := 0.0
	if is_attacking:
		_attack_elapsed += delta
		cam_target_roll = _process_attack_windows()
		if _queued_combo_cross and _current_attack_type == "jab" and _hit_1_done and _attack_elapsed >= 0.16:
			_queued_combo_cross = false
			_launch_combo_cross()
		elif _attack_elapsed >= _attack_duration:
			_finish_attack()

	if cam:
		cam.rotation.z = lerpf(cam.rotation.z, cam_target_roll, clampf(delta * 12.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not combat_enabled or _player == null or _player.input_locked:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_A or event.keycode == KEY_A:
			perform_jab()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_S or event.keycode == KEY_S:
			perform_kick()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_D or event.keycode == KEY_D:
			perform_cross()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_Z or event.keycode == KEY_Z:
			perform_hook()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_X or event.keycode == KEY_X:
			perform_uppercut()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("dodge"):
			perform_dodge()
			get_viewport().set_input_as_handled()


func perform_punch() -> bool:
	return perform_jab()


func perform_jab() -> bool:
	return _start_attack("jab", 0.38, PUNCH_COOLDOWN)


func perform_cross() -> bool:
	if not combat_enabled or _player == null or _player.input_locked:
		return false
	# A followed by D chains seamlessly into the Jab-Cross combination
	if is_attacking and _current_attack_type == "jab":
		if _hit_1_done and _attack_elapsed >= 0.15:
			_queued_combo_cross = false
			return _launch_combo_cross()
		_queued_combo_cross = true
		return true
	return _start_attack("cross", 0.46, CROSS_COOLDOWN)


func perform_hook() -> bool:
	return _start_attack("hook", 0.46, HOOK_COOLDOWN)


func perform_uppercut() -> bool:
	return _start_attack("uppercut", 0.48, HOOK_COOLDOWN)


func perform_kick() -> bool:
	return _start_attack("kick", 0.44, KICK_COOLDOWN)


func perform_double_punch() -> bool:
	return _start_attack("double_punch", 0.64, DOUBLE_PUNCH_COOLDOWN)


func perform_dodge() -> bool:
	if not combat_enabled or _player == null or _dodge_cooldown_timer > 0.0 or is_dodging:
		return false
	is_dodging = true
	_dodge_cooldown_timer = DODGE_COOLDOWN
	if _dodge_sound:
		_dodge_sound.play()
	else:
		swing_sound.play()

	var move_dir := Vector3.ZERO
	var right_dir := _player.global_transform.basis.x
	var fwd_dir := _player.global_transform.basis.z
	var dodge_clip := "Dodge_Back"
	if GameState.virtual_move_vector.length() > 0.25:
		move_dir = right_dir * GameState.virtual_move_vector.x + fwd_dir * GameState.virtual_move_vector.y
		if GameState.virtual_move_vector.x < -0.35:
			dodge_clip = "Dodge_Left"
		elif GameState.virtual_move_vector.x > 0.35:
			dodge_clip = "Dodge_Right"
	elif Input.is_key_pressed(KEY_LEFT):
		move_dir -= right_dir
		dodge_clip = "Dodge_Left"
	elif Input.is_key_pressed(KEY_RIGHT):
		move_dir += right_dir
		dodge_clip = "Dodge_Right"
	elif Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_dir -= fwd_dir
	else:
		move_dir = fwd_dir
	move_dir.y = 0.0
	if move_dir.length() > 0.01:
		_player.velocity += move_dir.normalized() * 8.5
		_player.move_and_slide()
	if _player.has_method("get_protagonist_rig") and _player.get_protagonist_rig():
		_player.get_protagonist_rig().play_action(dodge_clip, 0.34)
	dodged.emit()

	var tw_dodge := create_tween()
	tw_dodge.tween_interval(0.28)
	tw_dodge.tween_callback(func():
		is_dodging = false
	)
	return true


func play_block_feedback() -> void:
	if _block_sound:
		_block_sound.play()
	trigger_camera_shake(0.018)


func _start_attack(attack_type: String, dur: float, cd: float) -> bool:
	if not combat_enabled or is_attacking or _cooldown_timer > 0.0:
		return false
	var now := Time.get_ticks_msec()
	if now - _last_attack_msec > 1250:
		_punch_combo_step = 0
		_kick_combo_step = 0
	_last_attack_msec = now

	is_attacking = true
	is_blocking = false
	_queued_combo_cross = false
	_hit_1_done = false
	_hit_2_done = false
	_current_attack_type = attack_type
	_attack_duration = dur
	_attack_elapsed = 0.0
	_cooldown_timer = cd
	swing_sound.play()
	if attack_type == "jab":
		_last_jab_msec = now

	if _player and _player.has_method("get_protagonist_rig") and _player.get_protagonist_rig():
		var rig: Node3D = _player.get_protagonist_rig()
		if attack_type == "jab" or attack_type == "punch":
			_attack_duration = 0.38
			rig.play_action("Punch_Jab", 0.38)
		elif attack_type == "cross":
			_attack_duration = 0.46
			rig.play_action("Punch_Cross", 0.46)
		elif attack_type == "hook":
			_attack_duration = 0.46
			rig.play_action("Punch_Hook", 0.46)
		elif attack_type == "uppercut":
			_attack_duration = 0.48
			rig.play_action("Punch_Uppercut", 0.48)
		elif attack_type == "kick":
			var kick_clips := ["Kick_Front", "Kick_Roundhouse"]
			var kclip: String = kick_clips[_kick_combo_step % kick_clips.size()]
			_kick_combo_step = (_kick_combo_step + 1) % kick_clips.size()
			var k_dur := 0.44 if kclip == "Kick_Front" else 0.50
			_attack_duration = k_dur
			rig.play_action(kclip, k_dur)
		elif attack_type == "double_punch":
			_attack_duration = 0.64
			rig.play_action("Double_Punch", 0.64)
	return true


func _launch_combo_cross() -> bool:
	is_attacking = true
	is_blocking = false
	_hit_1_done = false
	_hit_2_done = false
	_current_attack_type = "combo_cross"
	_attack_duration = 0.42
	_attack_elapsed = 0.0
	_cooldown_timer = CROSS_COOLDOWN
	swing_sound.play()
	if _player and _player.has_method("get_protagonist_rig") and _player.get_protagonist_rig():
		_player.get_protagonist_rig().play_action("Punch_Combo_Cross", 0.42)
	return true


func _process_attack_windows() -> float:
	var p := clampf(_attack_elapsed / maxf(_attack_duration, 0.01), 0.0, 1.0)
	var cam_roll := 0.0

	if _current_attack_type == "jab" or _current_attack_type == "punch":
		cam_roll = deg_to_rad(-1.6 * sin(p * PI))
		if not _hit_1_done and p >= 0.40:
			_hit_1_done = true
			_perform_hit_check(PUNCH_DAMAGE, PUNCH_RANGE, "jab", false, 0.45)
	elif _current_attack_type == "cross" or _current_attack_type == "combo_cross":
		cam_roll = deg_to_rad(2.2 * sin(p * PI))
		if not _hit_1_done and p >= 0.40:
			_hit_1_done = true
			_perform_hit_check(CROSS_DAMAGE, PUNCH_RANGE, _current_attack_type, true, 1.0)
	elif _current_attack_type == "hook":
		cam_roll = deg_to_rad(2.4 * sin(p * PI))
		if not _hit_1_done and p >= 0.43:
			_hit_1_done = true
			_perform_hit_check(HOOK_DAMAGE, PUNCH_RANGE, "hook", true, 0.9)
	elif _current_attack_type == "uppercut":
		cam_roll = deg_to_rad(2.0 * sin(p * PI))
		if not _hit_1_done and p >= 0.44:
			_hit_1_done = true
			_perform_hit_check(UPPERCUT_DAMAGE, PUNCH_RANGE, "uppercut", true, 1.1)
	elif _current_attack_type == "kick":
		cam_roll = deg_to_rad(-2.2 * sin(p * PI))
		if not _hit_1_done and p >= 0.44:
			_hit_1_done = true
			_perform_hit_check(KICK_DAMAGE, KICK_RANGE, "kick", true)
	elif _current_attack_type == "double_punch":
		if p < 0.5:
			cam_roll = deg_to_rad(-2.0 * sin(p * 2.0 * PI))
			if not _hit_1_done and p >= 0.22:
				_hit_1_done = true
				_perform_hit_check(DOUBLE_PUNCH_STRIKE_DAMAGE, DOUBLE_PUNCH_RANGE, "double_punch_1", false, 0.25)
		else:
			if p >= 0.5 and p < 0.56 and not swing_sound.playing:
				swing_sound.play()
			cam_roll = deg_to_rad(2.2 * sin((p - 0.5) * 2.0 * PI))
			if not _hit_2_done and p >= 0.69:
				_hit_2_done = true
				_perform_hit_check(CROSS_DAMAGE, DOUBLE_PUNCH_RANGE, "double_punch_2", true, 1.0)

	return cam_roll


func _finish_attack() -> void:
	is_attacking = false
	_queued_combo_cross = false
	_hit_1_done = false
	_hit_2_done = false


func _perform_hit_check(dmg: int, atk_range: float, atk_type: String, heavy_fx: bool, knock_scale: float = 1.0) -> void:
	if _player == null:
		return
	var origin: Vector3 = _player.global_position + Vector3(0.0, 1.0, 0.0)
	var aim_fwd: Vector3 = -_player.global_transform.basis.z
	aim_fwd.y = 0.0
	if aim_fwd.length() > 0.001:
		aim_fwd = aim_fwd.normalized()

	var best_target: Node = null
	var best_dist := atk_range + 0.1
	for enemy in _arena_enemies:
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var enemy_node := enemy as Node3D
		if enemy_node == null:
			continue
		var target_pos: Vector3 = enemy_node.global_position + Vector3(0.0, 1.0, 0.0)
		var to_enemy: Vector3 = target_pos - origin
		var horiz := Vector3(to_enemy.x, 0.0, to_enemy.z)
		var dist := horiz.length()
		if dist <= atk_range:
			var dir: Vector3 = horiz.normalized() if dist > 0.001 else aim_fwd
			var min_dot := -0.05 if dist < 0.95 else (0.15 if dist < 1.35 else 0.35)
			if aim_fwd.dot(dir) >= min_dot and dist < best_dist:
				best_dist = dist
				best_target = enemy

	if best_target and best_target.has_method("take_damage"):
		var target_3d := best_target as Node3D
		var knock_dir: Vector3 = target_3d.global_position - _player.global_position
		knock_dir.y = 0.0
		if knock_dir.length() > 0.001:
			knock_dir = knock_dir.normalized()
		best_target.take_damage(dmg, knock_dir * knock_scale, atk_type)
		if heavy_fx:
			heavy_hit_sound.play()
			trigger_camera_shake(0.045)
		else:
			hit_sound.play()
			trigger_camera_shake(0.022)
		attack_landed.emit(best_target, dmg, atk_type)
