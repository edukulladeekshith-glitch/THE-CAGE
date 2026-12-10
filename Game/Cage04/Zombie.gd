extends CharacterBody3D

signal died(zombie: Node)
signal attack_hit_player(damage: int, is_heavy: bool)

enum ZombieType { NORMAL, FAST, HEAVY }

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@export var zombie_type: ZombieType = ZombieType.NORMAL
@export var max_hp: int = 100

var hp: int = 100
var is_dead: bool = false
var _chase_speed: float = 3.1
var _attack_damage: int = 12
var _attack_range: float = 1.85
var _attack_cooldown: float = 1.35
var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _attack_elapsed: float = 0.0
var _attack_hit_sent: bool = false
var _hit_flash_timer: float = 0.0
var _step_timer: float = 0.0
var _growl_timer: float = 2.0
var _walk_phase: float = 0.0
var _target_player: CharacterBody3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _body_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _bar_fill_mat: StandardMaterial3D

@onready var collider: CollisionShape3D = $Collider
@onready var model_root: Node3D = $Model
@onready var head_mesh: MeshInstance3D = $Model/Head
@onready var torso_mesh: MeshInstance3D = $Model/Torso
@onready var arm_l: Node3D = $Model/ArmL
@onready var arm_r: Node3D = $Model/ArmR
@onready var leg_l: Node3D = $Model/LegL
@onready var leg_r: Node3D = $Model/LegR
@onready var bar_root: Node3D = $HealthBarRoot
@onready var bar_fill: MeshInstance3D = $HealthBarRoot/BarFill
@onready var growl_audio: AudioStreamPlayer3D = $GrowlAudio
@onready var step_audio: AudioStreamPlayer3D = $StepAudio


func _ready() -> void:
	_setup_variant_stats_and_materials()
	reset_zombie(global_position)


func _setup_variant_stats_and_materials() -> void:
	_body_mat = StandardMaterial3D.new()
	_head_mat = StandardMaterial3D.new()
	_bar_fill_mat = StandardMaterial3D.new()
	_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill_mat.albedo_color = Color(0.86, 0.14, 0.2)
	bar_fill.material_override = _bar_fill_mat

	var pitch := 1.0
	if zombie_type == ZombieType.FAST:
		_chase_speed = 4.6
		_attack_damage = 10
		_attack_cooldown = 0.95
		_attack_range = 1.75
		model_root.scale = Vector3(0.9, 0.96, 0.9)
		_body_mat.albedo_color = Color(0.28, 0.14, 0.16)
		_head_mat.albedo_color = Color(0.45, 0.25, 0.25)
		pitch = 1.35
	elif zombie_type == ZombieType.HEAVY:
		_chase_speed = 2.2
		_attack_damage = 15
		_attack_cooldown = 1.7
		_attack_range = 2.1
		model_root.scale = Vector3(1.28, 1.14, 1.24)
		_body_mat.albedo_color = Color(0.18, 0.11, 0.22)
		_head_mat.albedo_color = Color(0.32, 0.24, 0.34)
		pitch = 0.72
	else:
		_chase_speed = 3.1
		_attack_damage = 12
		_attack_cooldown = 1.35
		_attack_range = 1.85
		model_root.scale = Vector3.ONE
		_body_mat.albedo_color = Color(0.22, 0.26, 0.22)
		_head_mat.albedo_color = Color(0.38, 0.44, 0.36)
		pitch = 1.0

	_body_mat.roughness = 0.78
	_head_mat.roughness = 0.72
	torso_mesh.material_override = _body_mat
	head_mesh.material_override = _head_mat
	for limb in [arm_l.get_child(0), arm_r.get_child(0), leg_l.get_child(0), leg_r.get_child(0)]:
		if limb is MeshInstance3D:
			limb.material_override = _body_mat

	growl_audio.stream = ProceduralAudio.create_zombie_growl(pitch)
	step_audio.stream = ProceduralAudio.create_footstep_thud()


func set_target_player(player_node: CharacterBody3D) -> void:
	_target_player = player_node


func reset_zombie(spawn_pos: Vector3) -> void:
	hp = max_hp
	is_dead = false
	_is_attacking = false
	_attack_timer = 0.4
	_attack_elapsed = 0.0
	_attack_hit_sent = false
	_hit_flash_timer = 0.0
	_walk_phase = randf() * TAU
	_growl_timer = randf_range(0.8, 3.0)
	global_position = spawn_pos
	velocity = Vector3.ZERO
	model_root.rotation = Vector3.ZERO
	model_root.position = Vector3.ZERO
	arm_l.rotation = Vector3(deg_to_rad(-65.0), 0.0, 0.0)
	arm_r.rotation = Vector3(deg_to_rad(-65.0), 0.0, 0.0)
	leg_l.rotation = Vector3.ZERO
	leg_r.rotation = Vector3.ZERO
	collider.disabled = false
	bar_root.visible = true
	_update_health_bar()
	_reset_flash_color()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= delta
		if _hit_flash_timer <= 0.0:
			_reset_flash_color()

	if _attack_timer > 0.0:
		_attack_timer -= delta

	_growl_timer -= delta
	if _growl_timer <= 0.0:
		_growl_timer = randf_range(2.6, 5.2)
		if not growl_audio.playing:
			growl_audio.play()

	if _target_player == null or not is_instance_valid(_target_player):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_player := _target_player.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0.001 else Vector3.FORWARD

	# Face player smoothly
	var desired_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, desired_yaw, clampf(delta * 8.0, 0.0, 1.0))

	if _is_attacking:
		_process_attack(delta, dist)
		velocity.x = move_toward(velocity.x, 0.0, delta * 12.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 12.0)
	elif dist <= _attack_range and _attack_timer <= 0.0:
		_start_attack()
	else:
		var move_dir := dir
		if zombie_type == ZombieType.FAST:
			var side := Vector3(-dir.z, 0.0, dir.x)
			move_dir = (dir + side * sin(_walk_phase * 1.4) * 0.48).normalized()

		velocity.x = move_dir.x * _chase_speed
		velocity.z = move_dir.z * _chase_speed
		_animate_walk(delta)

	move_and_slide()


func _animate_walk(delta: float) -> void:
	var stride_rate := _chase_speed * 2.4
	_walk_phase += delta * stride_rate
	var swing := sin(_walk_phase) * 0.55
	leg_l.rotation.x = swing
	leg_r.rotation.x = -swing
	arm_l.rotation.x = deg_to_rad(-65.0) + swing * 0.25
	arm_r.rotation.x = deg_to_rad(-65.0) - swing * 0.25

	_step_timer -= delta
	if _step_timer <= 0.0:
		_step_timer = clampf(1.2 / maxf(_chase_speed, 1.0), 0.24, 0.6)
		if not step_audio.playing:
			step_audio.play()


func _start_attack() -> void:
	_is_attacking = true
	_attack_elapsed = 0.0
	_attack_hit_sent = false
	if not growl_audio.playing:
		growl_audio.play()


func _process_attack(delta: float, current_dist: float) -> void:
	_attack_elapsed += delta
	var windup := 0.42 if zombie_type == ZombieType.HEAVY else 0.24
	var total := 0.72 if zombie_type == ZombieType.HEAVY else 0.48

	if _attack_elapsed < windup:
		var t := _attack_elapsed / windup
		var raise_ang := lerpf(-65.0, -135.0 if zombie_type == ZombieType.HEAVY else -105.0, t)
		arm_l.rotation.x = deg_to_rad(raise_ang)
		arm_r.rotation.x = deg_to_rad(raise_ang)
	else:
		var t2 := clampf((_attack_elapsed - windup) / (total - windup), 0.0, 1.0)
		var slam_ang := lerpf(-125.0, -25.0, t2)
		arm_l.rotation.x = deg_to_rad(slam_ang)
		arm_r.rotation.x = deg_to_rad(slam_ang)
		if not _attack_hit_sent:
			_attack_hit_sent = true
			if current_dist <= _attack_range + 0.45:
				attack_hit_player.emit(_attack_damage, zombie_type == ZombieType.HEAVY)

	if _attack_elapsed >= total:
		_is_attacking = false
		_attack_timer = _attack_cooldown
		arm_l.rotation.x = deg_to_rad(-65.0)
		arm_r.rotation.x = deg_to_rad(-65.0)


func take_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_update_health_bar()
	_hit_flash_timer = 0.16
	if _body_mat:
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(0.85, 0.1, 0.12)
		_body_mat.emission_energy_multiplier = 1.2

	if knock_dir.length() > 0.01:
		velocity += knock_dir.normalized() * (2.6 if zombie_type == ZombieType.HEAVY else 4.5)

	if hp <= 0:
		_die()


func _reset_flash_color() -> void:
	if _body_mat:
		_body_mat.emission_enabled = false


func _update_health_bar() -> void:
	if bar_fill:
		var ratio := clampf(float(hp) / float(max_hp), 0.0, 1.0)
		bar_fill.scale.x = maxf(ratio, 0.001)
		bar_fill.position.x = -(1.0 - ratio) * 0.42


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_is_attacking = false
	velocity = Vector3.ZERO
	collider.disabled = true
	bar_root.visible = false
	growl_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(model_root, "rotation:x", deg_to_rad(-88.0), 0.45)
	tw.tween_property(model_root, "position:y", 0.18, 0.45)

	died.emit(self)
