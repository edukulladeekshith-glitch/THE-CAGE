extends CharacterBody3D

signal died(zombie: Node)
signal attack_hit_player(damage: int, is_heavy: bool)

enum ZombieType { NORMAL, FAST, HEAVY }

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

@export var zombie_type: ZombieType = ZombieType.NORMAL
@export var max_hp: int = 100

var hp: int = 100
var is_dead: bool = false
var ai_paused: bool = false
var _chase_speed: float = 3.1
var _attack_damage: int = 12
var _attack_range: float = 1.85
var _attack_cooldown: float = 1.35
var _attack_timer: float = 0.0
var _is_attacking: bool = false
var _attack_elapsed: float = 0.0
var _attack_hit_sent: bool = false
var _hit_flash_timer: float = 0.0
var _stagger_timer: float = 0.0
var _step_timer: float = 0.0
var _growl_timer: float = 2.0
var _walk_phase: float = 0.0
var _target_player: CharacterBody3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _flesh_mat: StandardMaterial3D
var _clothes_mat: StandardMaterial3D
var _wound_mat: StandardMaterial3D
var _socket_mat: StandardMaterial3D
var _teeth_mat: StandardMaterial3D
var _eye_mat: StandardMaterial3D
var _bar_fill_mat: StandardMaterial3D

@onready var collider: CollisionShape3D = $Collider
@onready var model_root: Node3D = $Model
@onready var pelvis_mesh: MeshInstance3D = $Model/Pelvis
@onready var spine_pivot: Node3D = $Model/SpinePivot
@onready var chest_mesh: MeshInstance3D = $Model/SpinePivot/Chest
@onready var shoulders_mesh: MeshInstance3D = $Model/SpinePivot/Shoulders
@onready var chest_wound: MeshInstance3D = $Model/SpinePivot/ChestWound
@onready var neck_pivot: Node3D = $Model/SpinePivot/NeckPivot
@onready var cranium_mesh: MeshInstance3D = $Model/SpinePivot/NeckPivot/Cranium
@onready var brow_mesh: MeshInstance3D = $Model/SpinePivot/NeckPivot/BrowRidge
@onready var eye_socket_l: MeshInstance3D = $Model/SpinePivot/NeckPivot/EyeSocketL
@onready var eye_socket_r: MeshInstance3D = $Model/SpinePivot/NeckPivot/EyeSocketR
@onready var eye_l: MeshInstance3D = $Model/SpinePivot/NeckPivot/EyeL
@onready var eye_r: MeshInstance3D = $Model/SpinePivot/NeckPivot/EyeR
@onready var jaw_pivot: Node3D = $Model/SpinePivot/NeckPivot/JawPivot
@onready var jaw_mesh: MeshInstance3D = $Model/SpinePivot/NeckPivot/JawPivot/JawMesh
@onready var teeth_mesh: MeshInstance3D = $Model/SpinePivot/NeckPivot/JawPivot/Teeth
@onready var arm_l: Node3D = $Model/SpinePivot/ArmL
@onready var elbow_l: Node3D = $Model/SpinePivot/ArmL/ElbowL
@onready var arm_r: Node3D = $Model/SpinePivot/ArmR
@onready var elbow_r: Node3D = $Model/SpinePivot/ArmR/ElbowR
@onready var leg_l: Node3D = $Model/LegL
@onready var knee_l: Node3D = $Model/LegL/KneeL
@onready var leg_r: Node3D = $Model/LegR
@onready var knee_r: Node3D = $Model/LegR/KneeR
@onready var bar_root: Node3D = $HealthBarRoot
@onready var bar_fill: MeshInstance3D = $HealthBarRoot/BarFill
@onready var growl_audio: AudioStreamPlayer3D = $GrowlAudio
@onready var step_audio: AudioStreamPlayer3D = $StepAudio


func _ready() -> void:
	_setup_variant_stats_and_materials()
	reset_zombie(global_position)


func _setup_variant_stats_and_materials() -> void:
	_socket_mat = StandardMaterial3D.new()
	_socket_mat.albedo_color = Color(0.04, 0.03, 0.04)
	_socket_mat.roughness = 0.95

	_teeth_mat = StandardMaterial3D.new()
	_teeth_mat.albedo_color = Color(0.68, 0.62, 0.48)
	_teeth_mat.roughness = 0.65

	_bar_fill_mat = StandardMaterial3D.new()
	_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill_mat.albedo_color = Color(0.9, 0.16, 0.22)
	bar_fill.material_override = _bar_fill_mat

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var pitch := 1.0
	var flesh_col := Color("#6D7860")
	var cloth_col := Color("#2B3230")
	if zombie_type == ZombieType.FAST:
		_chase_speed = 4.6
		_attack_damage = 10
		_attack_cooldown = 0.95
		_attack_range = 1.75
		model_root.scale = Vector3(0.88, 0.96, 0.90)
		flesh_col = Color("#7A524C")
		cloth_col = Color("#341B1E")
		_eye_mat.albedo_color = Color(1.0, 0.28, 0.22)
		pitch = 1.35
	elif zombie_type == ZombieType.HEAVY:
		_chase_speed = 2.2
		_attack_damage = 15
		_attack_cooldown = 1.7
		_attack_range = 2.1
		model_root.scale = Vector3(1.32, 1.15, 1.28)
		flesh_col = Color("#595264")
		cloth_col = Color("#1F1B26")
		_eye_mat.albedo_color = Color(0.95, 0.60, 0.18)
		pitch = 0.72
	else:
		_chase_speed = 3.1
		_attack_damage = 12
		_attack_cooldown = 1.35
		_attack_range = 1.85
		model_root.scale = Vector3.ONE
		flesh_col = Color("#6D7860")
		cloth_col = Color("#2B3230")
		_eye_mat.albedo_color = Color(0.88, 0.92, 0.45)
		pitch = 1.0

	_flesh_mat = ProceduralMaterials.create_concrete_wall(flesh_col, 0.02, 0.86)
	_clothes_mat = ProceduralMaterials.create_cardboard_material(cloth_col, 0.02, 0.92)
	_wound_mat = ProceduralMaterials.create_concrete_wall(Color("#340B0E"), 0.05, 0.68)

	cranium_mesh.material_override = _flesh_mat
	brow_mesh.material_override = _flesh_mat
	jaw_mesh.material_override = _flesh_mat
	teeth_mesh.material_override = _teeth_mat
	eye_socket_l.material_override = _socket_mat
	eye_socket_r.material_override = _socket_mat
	eye_l.material_override = _eye_mat
	eye_r.material_override = _eye_mat
	chest_wound.material_override = _wound_mat

	pelvis_mesh.material_override = _clothes_mat
	chest_mesh.material_override = _clothes_mat
	shoulders_mesh.material_override = _clothes_mat
	for upper in [$Model/SpinePivot/ArmL/UpperArm, $Model/SpinePivot/ArmR/UpperArm, $Model/LegL/Thigh, $Model/LegR/Thigh]:
		(upper as MeshInstance3D).material_override = _clothes_mat
	for skin_part in [$Model/SpinePivot/ArmL/ElbowL/Forearm, $Model/SpinePivot/ArmL/ElbowL/Hand, $Model/SpinePivot/ArmR/ElbowR/Forearm, $Model/SpinePivot/ArmR/ElbowR/Hand]:
		(skin_part as MeshInstance3D).material_override = _flesh_mat
	for leg_part in [$Model/LegL/KneeL/Shin, $Model/LegL/KneeL/Foot, $Model/LegR/KneeR/Shin, $Model/LegR/KneeR/Foot]:
		(leg_part as MeshInstance3D).material_override = _clothes_mat

	growl_audio.stream = ProceduralAudio.create_zombie_growl(pitch)
	step_audio.stream = ProceduralAudio.create_footstep_thud()


func set_target_player(player_node: CharacterBody3D) -> void:
	_target_player = player_node


func reset_zombie(spawn_pos: Vector3) -> void:
	hp = max_hp
	is_dead = false
	ai_paused = false
	_is_attacking = false
	_attack_timer = 0.4
	_attack_elapsed = 0.0
	_attack_hit_sent = false
	_hit_flash_timer = 0.0
	_stagger_timer = 0.0
	_walk_phase = randf() * TAU
	_growl_timer = randf_range(0.8, 3.0)
	global_position = spawn_pos
	velocity = Vector3.ZERO
	model_root.rotation = Vector3.ZERO
	model_root.position = Vector3.ZERO
	# Negative X leans torso forward toward -Z
	spine_pivot.rotation = Vector3(deg_to_rad(-16.0 if zombie_type == ZombieType.FAST else -10.0), 0.0, 0.0)
	neck_pivot.rotation = Vector3(deg_to_rad(10.0), 0.0, deg_to_rad(6.0 if zombie_type != ZombieType.HEAVY else -4.0))
	jaw_pivot.rotation.x = deg_to_rad(14.0)
	# Positive X extends outstretched arms forward toward -Z
	arm_l.rotation = Vector3(deg_to_rad(62.0), 0.0, 0.0)
	arm_r.rotation = Vector3(deg_to_rad(62.0), 0.0, 0.0)
	elbow_l.rotation = Vector3(deg_to_rad(28.0), 0.0, 0.0)
	elbow_r.rotation = Vector3(deg_to_rad(28.0), 0.0, 0.0)
	leg_l.rotation = Vector3.ZERO
	leg_r.rotation = Vector3.ZERO
	knee_l.rotation = Vector3.ZERO
	knee_r.rotation = Vector3.ZERO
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

	if ai_paused:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
		spine_pivot.rotation.x = lerpf(spine_pivot.rotation.x, deg_to_rad(14.0), clampf(delta * 16.0, 0.0, 1.0))
		velocity.x = move_toward(velocity.x, 0.0, delta * 9.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 9.0)
		move_and_slide()
		return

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
			move_dir = (dir + side * sin(_walk_phase * 1.35) * 0.42).normalized()

		velocity.x = move_dir.x * _chase_speed
		velocity.z = move_dir.z * _chase_speed
		_animate_walk(delta)

	move_and_slide()


func _animate_walk(delta: float) -> void:
	var stride_rate := _chase_speed * 2.5
	_walk_phase += delta * stride_rate
	var s := sin(_walk_phase)
	var c := cos(_walk_phase)
	var limp_bias := 0.14 if zombie_type == ZombieType.NORMAL else 0.0

	# Organic thigh swing + natural backward knee bend (-X rotation bends shin to +Z)
	leg_l.rotation.x = s * 0.62
	leg_r.rotation.x = -s * 0.56 - limp_bias
	knee_l.rotation.x = -maxf(0.0, c) * 0.68
	knee_r.rotation.x = -maxf(0.0, -c) * 0.68

	# Forward hunch (-X), shoulder counter-twist, zombie head bob
	var lean := deg_to_rad(-18.0 if zombie_type == ZombieType.FAST else -11.0)
	spine_pivot.rotation.x = lerpf(spine_pivot.rotation.x, lean - absf(s) * 0.05, clampf(delta * 10.0, 0.0, 1.0))
	spine_pivot.rotation.y = c * 0.14
	spine_pivot.rotation.z = s * (0.09 if zombie_type == ZombieType.NORMAL else 0.05)
	neck_pivot.rotation.z = deg_to_rad(7.0) - s * 0.08
	jaw_pivot.rotation.x = deg_to_rad(10.0 + absf(s) * 14.0)

	# Outstretched forward arms (+X points -Y toward -Z) with elbow flexion
	arm_l.rotation.x = deg_to_rad(64.0) + s * 0.22
	arm_r.rotation.x = deg_to_rad(64.0) - s * 0.22
	elbow_l.rotation.x = deg_to_rad(26.0) + maxf(0.0, s) * 0.18
	elbow_r.rotation.x = deg_to_rad(26.0) + maxf(0.0, -s) * 0.18
	model_root.position.y = absf(s) * 0.04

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
		var raise_ang := lerpf(62.0, 132.0 if zombie_type == ZombieType.HEAVY else 108.0, t)
		arm_l.rotation.x = deg_to_rad(raise_ang)
		arm_r.rotation.x = deg_to_rad(raise_ang)
		elbow_l.rotation.x = deg_to_rad(42.0)
		elbow_r.rotation.x = deg_to_rad(42.0)
		spine_pivot.rotation.x = deg_to_rad(lerpf(-10.0, 8.0, t))
		jaw_pivot.rotation.x = deg_to_rad(lerpf(12.0, 32.0, t))
	else:
		var t2 := clampf((_attack_elapsed - windup) / (total - windup), 0.0, 1.0)
		var slam_ang := lerpf(125.0, 22.0, t2)
		arm_l.rotation.x = deg_to_rad(slam_ang)
		arm_r.rotation.x = deg_to_rad(slam_ang)
		elbow_l.rotation.x = deg_to_rad(lerpf(42.0, 12.0, t2))
		elbow_r.rotation.x = deg_to_rad(lerpf(42.0, 12.0, t2))
		spine_pivot.rotation.x = deg_to_rad(lerpf(8.0, -24.0, t2))
		if not _attack_hit_sent:
			_attack_hit_sent = true
			if current_dist <= _attack_range + 0.45:
				attack_hit_player.emit(_attack_damage, zombie_type == ZombieType.HEAVY)

	if _attack_elapsed >= total:
		_is_attacking = false
		_attack_timer = _attack_cooldown
		arm_l.rotation.x = deg_to_rad(62.0)
		arm_r.rotation.x = deg_to_rad(62.0)
		jaw_pivot.rotation.x = deg_to_rad(14.0)


func take_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_update_health_bar()
	_hit_flash_timer = 0.16
	_stagger_timer = 0.14 if zombie_type != ZombieType.HEAVY else 0.09
	if _flesh_mat:
		_flesh_mat.emission_enabled = true
		_flesh_mat.emission = Color(0.85, 0.1, 0.12)
		_flesh_mat.emission_energy_multiplier = 0.85

	if knock_dir.length() > 0.01:
		velocity += knock_dir.normalized() * (2.6 if zombie_type == ZombieType.HEAVY else 4.5)

	if hp <= 0:
		_die()


func _reset_flash_color() -> void:
	if _flesh_mat:
		_flesh_mat.emission_enabled = false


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
	_stagger_timer = 0.0
	velocity = Vector3.ZERO
	collider.disabled = true
	bar_root.visible = false
	growl_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_ease(Tween.EASE_IN)
	tw.set_trans(Tween.TRANS_QUAD)
	tw.tween_property(spine_pivot, "rotation:x", deg_to_rad(-36.0), 0.25)
	tw.tween_property(model_root, "rotation:x", deg_to_rad(-88.0), 0.48)
	tw.tween_property(model_root, "position:y", 0.16, 0.48)

	died.emit(self)
