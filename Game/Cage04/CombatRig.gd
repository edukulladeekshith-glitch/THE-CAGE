extends Node3D

signal attack_landed(target: Node, damage: int, attack_type: String)
signal dodged

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

const PUNCH_DAMAGE: int = 20
const KICK_DAMAGE: int = 30
const HEAVY_KICK_DAMAGE: int = 40

const PUNCH_RANGE: float = 2.45
const KICK_RANGE: float = 2.65
const HEAVY_KICK_RANGE: float = 2.85

const PUNCH_COOLDOWN: float = 0.42
const KICK_COOLDOWN: float = 0.62
const HEAVY_KICK_COOLDOWN: float = 0.95
const DODGE_COOLDOWN: float = 0.9

@export var combat_enabled: bool = false

var is_blocking: bool = false
var is_dodging: bool = false
var is_attacking: bool = false
var _cooldown_timer: float = 0.0
var _dodge_cooldown_timer: float = 0.0
var _hit_registered_this_swing: bool = false
var _current_attack_type: String = ""
var _current_damage: int = 0
var _current_range: float = 2.4
var _attack_elapsed: float = 0.0
var _attack_hit_time: float = 0.12
var _attack_duration: float = 0.28
var _player: CharacterBody3D = null
var _arena_enemies: Array[Node] = []
var _shake_strength: float = 0.0

@onready var fist_mesh: MeshInstance3D = $RightFist
@onready var guard_mesh: MeshInstance3D = $LeftGuard
@onready var boot_mesh: MeshInstance3D = $BootKick
@onready var hit_sound: AudioStreamPlayer = $HitSound
@onready var heavy_hit_sound: AudioStreamPlayer = $HeavyHitSound
@onready var swing_sound: AudioStreamPlayer = $SwingSound


func _ready() -> void:
	hit_sound.stream = ProceduralAudio.create_melee_hit(false)
	heavy_hit_sound.stream = ProceduralAudio.create_melee_hit(true)
	swing_sound.stream = ProceduralAudio.create_footstep_thud()

	var sleeve_mat := ProceduralMaterials.create_dark_surface(Color("#242126"), 0.25, 0.72)
	var glove_mat := ProceduralMaterials.create_brushed_metal(Color("#38203F"), 0.45, 0.48)
	fist_mesh.material_override = glove_mat
	guard_mesh.material_override = sleeve_mat
	boot_mesh.material_override = glove_mat

	boot_mesh.visible = false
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
	_hit_registered_this_swing = false
	if fist_mesh:
		fist_mesh.position = Vector3(0.26, -0.22, -0.34)
	if guard_mesh:
		guard_mesh.position = Vector3(-0.32, -0.26, -0.32)
	if boot_mesh:
		boot_mesh.visible = false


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
	var target_guard := Vector3(-0.1, -0.1, -0.36) if is_blocking else Vector3(-0.32, -0.26, -0.32)
	guard_mesh.position = guard_mesh.position.lerp(target_guard, clampf(delta * 14.0, 0.0, 1.0))

	if is_attacking:
		_attack_elapsed += delta
		if not _hit_registered_this_swing and _attack_elapsed >= _attack_hit_time:
			_hit_registered_this_swing = true
			_perform_hit_check()
		_animate_attack()
		if _attack_elapsed >= _attack_duration:
			_finish_attack()


func _unhandled_input(event: InputEvent) -> void:
	if not combat_enabled or _player == null or _player.input_locked:
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			perform_punch()
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			perform_kick()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("heavy_kick"):
			perform_heavy_kick()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("dodge"):
			perform_dodge()
			get_viewport().set_input_as_handled()


func perform_punch() -> bool:
	return _start_attack("punch", PUNCH_DAMAGE, PUNCH_RANGE, 0.1, 0.26, PUNCH_COOLDOWN)


func perform_kick() -> bool:
	return _start_attack("kick", KICK_DAMAGE, KICK_RANGE, 0.14, 0.36, KICK_COOLDOWN)


func perform_heavy_kick() -> bool:
	return _start_attack("heavy_kick", HEAVY_KICK_DAMAGE, HEAVY_KICK_RANGE, 0.2, 0.5, HEAVY_KICK_COOLDOWN)


func perform_dodge() -> bool:
	if not combat_enabled or _player == null or _dodge_cooldown_timer > 0.0 or is_dodging:
		return false
	is_dodging = true
	_dodge_cooldown_timer = DODGE_COOLDOWN
	swing_sound.play()

	var move_dir := Vector3.ZERO
	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if input_vec.length() > 0.1:
		move_dir = (_player.global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
	else:
		move_dir = -_player.global_transform.basis.x
	move_dir.y = 0.0
	_player.velocity += move_dir.normalized() * 8.5
	_player.move_and_slide()
	dodged.emit()

	get_tree().create_timer(0.28).timeout.connect(func():
		is_dodging = false
	)
	return true


func _start_attack(attack_type: String, dmg: int, rng: float, hit_t: float, dur: float, cd: float) -> bool:
	if not combat_enabled or is_attacking or _cooldown_timer > 0.0:
		return false
	is_attacking = true
	is_blocking = false
	_hit_registered_this_swing = false
	_current_attack_type = attack_type
	_current_damage = dmg
	_current_range = rng
	_attack_hit_time = hit_t
	_attack_duration = dur
	_attack_elapsed = 0.0
	_cooldown_timer = cd
	swing_sound.play()
	return true


func _animate_attack() -> void:
	var p := clampf(_attack_elapsed / maxf(_attack_duration, 0.01), 0.0, 1.0)
	var thrust := sin(p * PI)
	if _current_attack_type == "punch":
		fist_mesh.position = Vector3(0.26 - thrust * 0.1, -0.22 + thrust * 0.06, -0.34 - thrust * 0.34)
	else:
		boot_mesh.visible = true
		var lift := 0.24 if _current_attack_type == "heavy_kick" else 0.14
		boot_mesh.position = Vector3(0.08, -0.45 + thrust * lift, -0.22 - thrust * 0.52)


func _finish_attack() -> void:
	is_attacking = false
	_hit_registered_this_swing = false
	fist_mesh.position = Vector3(0.26, -0.22, -0.34)
	boot_mesh.visible = false


func _perform_hit_check() -> void:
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
	var best_dist := _current_range + 0.1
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
		if dist <= _current_range:
			var dir: Vector3 = horiz.normalized() if dist > 0.001 else cam_fwd
			if cam_fwd.dot(dir) >= 0.42 and dist < best_dist:
				best_dist = dist
				best_target = enemy

	if best_target and best_target.has_method("take_damage"):
		var target_3d := best_target as Node3D
		var knock_dir: Vector3 = target_3d.global_position - _player.global_position
		knock_dir.y = 0.0
		if knock_dir.length() > 0.001:
			knock_dir = knock_dir.normalized()
		best_target.take_damage(_current_damage, knock_dir)
		if _current_attack_type == "heavy_kick":
			heavy_hit_sound.play()
			trigger_camera_shake(0.05)
		else:
			hit_sound.play()
			trigger_camera_shake(0.022)
		attack_landed.emit(best_target, _current_damage, _current_attack_type)
