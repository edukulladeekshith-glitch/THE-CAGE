extends Node3D

signal attack_landed(target: Node, damage: int, attack_type: String)
signal dodged

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

const PUNCH_DAMAGE: int = 20
const KICK_DAMAGE: int = 30
const DOUBLE_PUNCH_STRIKE_DAMAGE: int = 20

const PUNCH_RANGE: float = 2.45
const KICK_RANGE: float = 2.65
const DOUBLE_PUNCH_RANGE: float = 2.5

const PUNCH_COOLDOWN: float = 0.42
const KICK_COOLDOWN: float = 0.60
const DOUBLE_PUNCH_COOLDOWN: float = 0.72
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
var _attack_duration: float = 0.34
var _idle_phase: float = 0.0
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

	leg_pivot.visible = false
	set_combat_enabled(combat_enabled)


func bind_player(player_node: CharacterBody3D) -> void:
	_player = player_node


func set_enemies(enemies: Array[Node]) -> void:
	_arena_enemies = enemies


func set_combat_enabled(enabled: bool) -> void:
	combat_enabled = enabled
	visible = enabled
	is_blocking = false
	is_dodging = false
	is_attacking = false
	_hit_1_done = false
	_hit_2_done = false
	if right_arm:
		right_arm.position = RIGHT_IDLE_POS
		right_arm.rotation = Vector3.ZERO
	if left_arm:
		left_arm.position = LEFT_IDLE_POS
		left_arm.rotation = Vector3.ZERO
	if leg_pivot:
		leg_pivot.visible = false
		leg_pivot.position = LEG_IDLE_POS
		leg_pivot.rotation = Vector3.ZERO
	if _player:
		var cam := _player.get_node_or_null("FP_Camera") as Camera3D
		if cam:
			cam.rotation.z = 0.0


func trigger_camera_shake(amount: float) -> void:
	_shake_strength = maxf(_shake_strength, amount)


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(0.0, _cooldown_timer - delta)
	if _dodge_cooldown_timer > 0.0:
		_dodge_cooldown_timer = maxf(0.0, _dodge_cooldown_timer - delta)

	var cam := _player.get_node_or_null("FP_Camera") as Camera3D if _player else null
	if cam and _shake_strength > 0.001:
		cam.h_offset = randf_range(-_shake_strength, _shake_strength)
		cam.v_offset = randf_range(-_shake_strength, _shake_strength)
		_shake_strength = move_toward(_shake_strength, 0.0, delta * 0.22)
	elif cam:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

	if not combat_enabled or _player == null or _player.input_locked:
		is_blocking = false
		return

	is_blocking = Input.is_action_pressed("block") and not is_attacking

	var spd := Vector2(_player.velocity.x, _player.velocity.z).length()
	var walk_blend := clampf(spd / 4.8, 0.0, 1.0)
	_idle_phase += delta * (2.6 + walk_blend * 6.5)
	var bob_y := sin(_idle_phase * 2.0) * (0.008 + walk_blend * 0.018)
	var bob_x := cos(_idle_phase) * (0.005 + walk_blend * 0.014)

	var cam_target_roll := 0.0
	if is_attacking:
		_attack_elapsed += delta
		cam_target_roll = _animate_attack(cam)
		if _attack_elapsed >= _attack_duration:
			_finish_attack()
	else:
		if is_blocking:
			_target_left_pos = Vector3(-0.14, -0.11, -0.34)
			_target_left_rot = Vector3(deg_to_rad(18.0), deg_to_rad(-28.0), deg_to_rad(-24.0))
			_target_right_pos = Vector3(0.18, -0.15, -0.32)
			_target_right_rot = Vector3(deg_to_rad(14.0), deg_to_rad(22.0), deg_to_rad(18.0))
		else:
			_target_right_pos = RIGHT_IDLE_POS + Vector3(bob_x, bob_y, 0.0)
			_target_right_rot = Vector3(deg_to_rad(8.0), deg_to_rad(8.0), 0.0)
			_target_left_pos = LEFT_IDLE_POS + Vector3(-bob_x, -bob_y * 0.8, 0.0)
			_target_left_rot = Vector3(deg_to_rad(8.0), deg_to_rad(-8.0), 0.0)
		leg_pivot.visible = false

	# Smooth blend between idle/walk, guard, and active attack poses
	var blend_t := clampf(delta * 20.0, 0.0, 1.0)
	right_arm.position = right_arm.position.lerp(_target_right_pos, blend_t)
	right_arm.rotation = right_arm.rotation.lerp(_target_right_rot, blend_t)
	left_arm.position = left_arm.position.lerp(_target_left_pos, blend_t)
	left_arm.rotation = left_arm.rotation.lerp(_target_left_rot, blend_t)
	if leg_pivot.visible:
		leg_pivot.position = leg_pivot.position.lerp(_target_leg_pos, clampf(delta * 24.0, 0.0, 1.0))
		leg_pivot.rotation = leg_pivot.rotation.lerp(_target_leg_rot, clampf(delta * 24.0, 0.0, 1.0))
	if cam:
		cam.rotation.z = lerpf(cam.rotation.z, cam_target_roll, clampf(delta * 12.0, 0.0, 1.0))


func _unhandled_input(event: InputEvent) -> void:
	if not combat_enabled or _player == null or _player.input_locked:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_A or event.keycode == KEY_A:
			perform_punch()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_S or event.keycode == KEY_S:
			perform_kick()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_D or event.keycode == KEY_D:
			perform_double_punch()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("dodge"):
			perform_dodge()
			get_viewport().set_input_as_handled()


func perform_punch() -> bool:
	return _start_attack("punch", 0.36, PUNCH_COOLDOWN)


func perform_kick() -> bool:
	return _start_attack("kick", 0.44, KICK_COOLDOWN)


func perform_double_punch() -> bool:
	return _start_attack("double_punch", 0.56, DOUBLE_PUNCH_COOLDOWN)


func perform_dodge() -> bool:
	if not combat_enabled or _player == null or _dodge_cooldown_timer > 0.0 or is_dodging:
		return false
	is_dodging = true
	_dodge_cooldown_timer = DODGE_COOLDOWN
	swing_sound.play()

	var move_dir := Vector3.ZERO
	var right_dir := _player.global_transform.basis.x
	var fwd_dir := _player.global_transform.basis.z
	if Input.is_key_pressed(KEY_LEFT):
		move_dir -= right_dir
	elif Input.is_key_pressed(KEY_RIGHT):
		move_dir += right_dir
	elif Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		move_dir -= fwd_dir
	else:
		move_dir = fwd_dir
	move_dir.y = 0.0
	if move_dir.length() > 0.01:
		_player.velocity += move_dir.normalized() * 8.5
		_player.move_and_slide()
	dodged.emit()

	get_tree().create_timer(0.28).timeout.connect(func():
		is_dodging = false
	)
	return true


func _start_attack(attack_type: String, dur: float, cd: float) -> bool:
	if not combat_enabled or is_attacking or _cooldown_timer > 0.0:
		return false
	is_attacking = true
	is_blocking = false
	_hit_1_done = false
	_hit_2_done = false
	_current_attack_type = attack_type
	_attack_duration = dur
	_attack_elapsed = 0.0
	_cooldown_timer = cd
	if attack_type == "kick":
		leg_pivot.visible = true
		leg_pivot.position = LEG_IDLE_POS
		leg_pivot.rotation = Vector3(deg_to_rad(-25.0), 0.0, 0.0)
	swing_sound.play()
	return true


func _animate_attack(_cam: Camera3D) -> float:
	var p := clampf(_attack_elapsed / maxf(_attack_duration, 0.01), 0.0, 1.0)
	var cam_roll := 0.0

	if _current_attack_type == "punch":
		# 0.00..0.24 windup | 0.24..0.50 snap strike | 0.50..1.00 smooth recovery
		if p < 0.24:
			var w := p / 0.24
			_target_right_pos = RIGHT_IDLE_POS + Vector3(0.06 * w, -0.02 * w, 0.12 * w)
			_target_right_rot = Vector3(deg_to_rad(-12.0 * w), deg_to_rad(-18.0 * w), deg_to_rad(-14.0 * w))
			_target_left_pos = LEFT_IDLE_POS + Vector3(-0.04 * w, 0.03 * w, -0.05 * w)
			_target_left_rot = Vector3.ZERO
			cam_roll = deg_to_rad(-1.6 * w)
		elif p < 0.50:
			var s := (p - 0.24) / 0.26
			var curve := sin(minf(s * 1.15, 1.0) * PI * 0.5)
			_target_right_pos = RIGHT_IDLE_POS + Vector3(-0.18 * curve, 0.09 * curve, -0.46 * curve)
			_target_right_rot = Vector3(deg_to_rad(8.0 * curve), deg_to_rad(20.0 * curve), deg_to_rad(28.0 * curve))
			_target_left_pos = LEFT_IDLE_POS + Vector3(-0.04, 0.01, 0.08 * curve)
			cam_roll = deg_to_rad(2.2 * curve)
			if not _hit_1_done and p >= 0.34:
				_hit_1_done = true
				_perform_hit_check(PUNCH_DAMAGE, PUNCH_RANGE, "punch", false)
		else:
			var r := (p - 0.50) / 0.50
			_target_right_pos = (RIGHT_IDLE_POS + Vector3(-0.18, 0.09, -0.46)).lerp(RIGHT_IDLE_POS, r)
			_target_right_rot = Vector3(deg_to_rad(8.0 * (1.0 - r)), deg_to_rad(20.0 * (1.0 - r)), deg_to_rad(28.0 * (1.0 - r)))
			_target_left_pos = LEFT_IDLE_POS
			_target_left_rot = Vector3.ZERO
			cam_roll = deg_to_rad(2.2 * (1.0 - r))

	elif _current_attack_type == "kick":
		leg_pivot.visible = true
		if p < 0.28:
			var w := p / 0.28
			_target_leg_pos = LEG_IDLE_POS + Vector3(-0.02 * w, 0.22 * w, 0.06 * w)
			_target_leg_rot = Vector3(deg_to_rad(22.0 * w), 0.0, deg_to_rad(-8.0 * w))
			_target_right_pos = RIGHT_IDLE_POS + Vector3(0.08 * w, -0.05 * w, 0.1 * w)
			_target_left_pos = LEFT_IDLE_POS + Vector3(-0.08 * w, -0.05 * w, 0.1 * w)
			cam_roll = deg_to_rad(-3.2 * w)
		elif p < 0.58:
			var s := (p - 0.28) / 0.30
			var curve := sin(minf(s * 1.15, 1.0) * PI * 0.5)
			_target_leg_pos = LEG_IDLE_POS + Vector3(-0.04 * curve, 0.32 * curve, -0.52 * curve)
			_target_leg_rot = Vector3(deg_to_rad(-18.0 + 26.0 * curve), 0.0, 0.0)
			_target_right_pos = RIGHT_IDLE_POS + Vector3(0.08, -0.05, 0.12)
			_target_left_pos = LEFT_IDLE_POS + Vector3(-0.08, -0.05, 0.12)
			cam_roll = deg_to_rad(-3.2 + 1.5 * curve)
			if not _hit_1_done and p >= 0.38:
				_hit_1_done = true
				_perform_hit_check(KICK_DAMAGE, KICK_RANGE, "kick", true)
		else:
			var r := (p - 0.58) / 0.42
			_target_leg_pos = (LEG_IDLE_POS + Vector3(-0.04, 0.32, -0.52)).lerp(LEG_IDLE_POS + Vector3(0, -0.15, 0.1), r)
			_target_leg_rot = Vector3(deg_to_rad(8.0 * (1.0 - r)), 0.0, 0.0)
			_target_right_pos = RIGHT_IDLE_POS
			_target_left_pos = LEFT_IDLE_POS
			cam_roll = deg_to_rad(-1.7 * (1.0 - r))

	elif _current_attack_type == "double_punch":
		# 0.00..0.38: Strike 1 Left Jab + wind Right | 0.38..0.72: Strike 2 Right Cross while Left retracts | 0.72..1.0: smooth recovery
		if p < 0.38:
			var s1 := sin(clampf(p / 0.38, 0.0, 1.0) * PI)
			_target_left_pos = LEFT_IDLE_POS + Vector3(0.18 * s1, 0.08 * s1, -0.48 * s1)
			_target_left_rot = Vector3(deg_to_rad(6.0 * s1), deg_to_rad(-18.0 * s1), deg_to_rad(-24.0 * s1))
			# Right coils back simultaneously for seamless follow-up
			var coil := clampf(p / 0.38, 0.0, 1.0)
			_target_right_pos = RIGHT_IDLE_POS + Vector3(0.08 * coil, -0.02 * coil, 0.14 * coil)
			_target_right_rot = Vector3(deg_to_rad(-14.0 * coil), deg_to_rad(-18.0 * coil), deg_to_rad(-14.0 * coil))
			cam_roll = deg_to_rad(-2.4 * s1)
			if not _hit_1_done and p >= 0.21:
				_hit_1_done = true
				_perform_hit_check(DOUBLE_PUNCH_STRIKE_DAMAGE, DOUBLE_PUNCH_RANGE, "double_punch_1", false)
		elif p < 0.74:
			var s2 := sin(clampf((p - 0.38) / 0.36, 0.0, 1.0) * PI)
			if s2 > 0.05 and p < 0.43:
				swing_sound.play()
			_target_right_pos = RIGHT_IDLE_POS + Vector3(-0.20 * s2, 0.09 * s2, -0.50 * s2)
			_target_right_rot = Vector3(deg_to_rad(8.0 * s2), deg_to_rad(22.0 * s2), deg_to_rad(30.0 * s2))
			var guard_back := clampf((p - 0.38) / 0.22, 0.0, 1.0)
			_target_left_pos = LEFT_IDLE_POS + Vector3(-0.04 * guard_back, 0.04 * guard_back, 0.06 * guard_back)
			_target_left_rot = Vector3.ZERO
			cam_roll = deg_to_rad(2.8 * s2)
			if not _hit_2_done and p >= 0.54:
				_hit_2_done = true
				_perform_hit_check(DOUBLE_PUNCH_STRIKE_DAMAGE, DOUBLE_PUNCH_RANGE, "double_punch_2", true)
		else:
			var r := (p - 0.74) / 0.26
			_target_right_pos = RIGHT_IDLE_POS
			_target_right_rot = Vector3.ZERO
			_target_left_pos = LEFT_IDLE_POS
			_target_left_rot = Vector3.ZERO
			cam_roll = deg_to_rad(1.2 * (1.0 - r))

	return cam_roll


func _finish_attack() -> void:
	is_attacking = false
	_hit_1_done = false
	_hit_2_done = false
	leg_pivot.visible = false


func _perform_hit_check(dmg: int, atk_range: float, atk_type: String, heavy_fx: bool) -> void:
	if _player == null:
		return
	var cam := _player.get_node_or_null("FP_Camera") as Camera3D
	if cam == null:
		return
	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length() > 0.001:
		cam_fwd = cam_fwd.normalized()

	var best_target: Node = null
	var best_dist := atk_range + 0.1
	for enemy in _arena_enemies:
		if not is_instance_valid(enemy) or enemy.is_dead:
			continue
		var enemy_node := enemy as Node3D
		if enemy_node == null:
			continue
		var target_pos: Vector3 = enemy_node.global_position + Vector3(0.0, 1.0, 0.0)
		var to_enemy: Vector3 = target_pos - cam_pos
		var horiz := Vector3(to_enemy.x, 0.0, to_enemy.z)
		var dist := horiz.length()
		if dist <= atk_range:
			var dir: Vector3 = horiz.normalized() if dist > 0.001 else cam_fwd
			if cam_fwd.dot(dir) >= 0.35 and dist < best_dist:
				best_dist = dist
				best_target = enemy

	if best_target and best_target.has_method("take_damage"):
		var target_3d := best_target as Node3D
		var knock_dir: Vector3 = target_3d.global_position - _player.global_position
		knock_dir.y = 0.0
		if knock_dir.length() > 0.001:
			knock_dir = knock_dir.normalized()
		best_target.take_damage(dmg, knock_dir)
		if heavy_fx:
			heavy_hit_sound.play()
			trigger_camera_shake(0.045)
		else:
			hit_sound.play()
			trigger_camera_shake(0.022)
		attack_landed.emit(best_target, dmg, atk_type)
