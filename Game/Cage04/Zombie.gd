extends CharacterBody3D

signal died(zombie: Node)
signal attack_hit_player(damage: int, is_heavy: bool)

enum ZombieType { NORMAL, FAST, HEAVY }

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const MODEL_WALKER: PackedScene = preload("res://Assets/Models/Zombies/zombie-walker.glb")
const MODEL_RUNNER: PackedScene = preload("res://Assets/Models/Zombies/zombie-runner.glb")
const MODEL_BRUTE: PackedScene = preload("res://Assets/Models/Zombies/zombie-brute.glb")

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
var _stuck_timer: float = 0.0
var _avoid_sign: float = 1.0
var _target_player: CharacterBody3D = null
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _model_instance: Node3D = null
var _anim_player: AnimationPlayer = null
var _skeleton: Skeleton3D = null
var _skin_mats: Array[StandardMaterial3D] = []
var _bar_fill_mat: StandardMaterial3D
var _locomotion_clip: String = "Walk"
var _locomotion_speed: float = 1.3

@onready var collider: CollisionShape3D = $Collider
@onready var model_root: Node3D = $Model
@onready var bar_root: Node3D = $HealthBarRoot
@onready var bar_fill: MeshInstance3D = $HealthBarRoot/BarFill
@onready var growl_audio: AudioStreamPlayer3D = $GrowlAudio
@onready var step_audio: AudioStreamPlayer3D = $StepAudio


func _ready() -> void:
	_setup_variant_stats_and_model()
	reset_zombie(global_position)


func _setup_variant_stats_and_model() -> void:
	_bar_fill_mat = StandardMaterial3D.new()
	_bar_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bar_fill_mat.albedo_color = Color(0.9, 0.16, 0.22)
	bar_fill.material_override = _bar_fill_mat

	var pitch := 1.0
	var packed_model := MODEL_WALKER
	if zombie_type == ZombieType.FAST:
		packed_model = MODEL_RUNNER
		_chase_speed = 4.6
		_attack_damage = 10
		_attack_cooldown = 0.95
		_attack_range = 1.75
		_locomotion_clip = "Run"
		_locomotion_speed = 1.25
		model_root.scale = Vector3(0.96, 0.98, 0.96)
		bar_root.position.y = 2.04
		pitch = 1.35
	elif zombie_type == ZombieType.HEAVY:
		packed_model = MODEL_BRUTE
		_chase_speed = 2.2
		_attack_damage = 15
		_attack_cooldown = 1.7
		_attack_range = 2.1
		_locomotion_clip = "Walk"
		_locomotion_speed = 1.05
		model_root.scale = Vector3(1.02, 1.02, 1.02)
		bar_root.position.y = 2.58
		if collider.shape is CapsuleShape3D:
			var cap := (collider.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
			cap.radius = 0.52
			cap.height = 2.25
			collider.shape = cap
			collider.position.y = 1.125
		pitch = 0.72
	else:
		packed_model = MODEL_WALKER
		_chase_speed = 3.1
		_attack_damage = 12
		_attack_cooldown = 1.35
		_attack_range = 1.85
		_locomotion_clip = "Walk"
		_locomotion_speed = 1.45
		model_root.scale = Vector3.ONE
		bar_root.position.y = 2.08
		pitch = 1.0

	for c in model_root.get_children():
		c.queue_free()

	_model_instance = packed_model.instantiate() as Node3D
	if _model_instance:
		# Imported GLBs face +Z; rotate 180 deg so local forward (-Z) aligns with Zombie AI yaw
		_model_instance.rotation.y = PI
		model_root.add_child(_model_instance)
		_anim_player = _model_instance.find_child("*AnimationPlayer*", true, false) as AnimationPlayer
		_skeleton = _model_instance.find_child("*Skeleton3D*", true, false) as Skeleton3D
		_configure_animations()
		_apply_horror_materials(_model_instance)

	growl_audio.stream = ProceduralAudio.create_zombie_growl(pitch)
	step_audio.stream = ProceduralAudio.create_footstep_thud()
	step_audio.pitch_scale = 0.72 if zombie_type == ZombieType.HEAVY else (1.28 if zombie_type == ZombieType.FAST else 1.0)
	_avoid_sign = -1.0 if zombie_type == ZombieType.FAST else 1.0


func _configure_animations() -> void:
	if not _anim_player:
		return
	for loop_name in ["Idle", "Walk", "Run"]:
		if _anim_player.has_animation(loop_name):
			_anim_player.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	for once_name in ["Attack", "Bite", "Hit", "Death", "Scream"]:
		if _anim_player.has_animation(once_name):
			_anim_player.get_animation(once_name).loop_mode = Animation.LOOP_NONE


func _apply_horror_materials(node: Node) -> void:
	_skin_mats.clear()
	_process_material_recursive(node)


func _process_material_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var m := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					var n := m.resource_name.to_lower()
					if n.begins_with("skin"):
						# Greasy, wet, decayed flesh sheen preserving packed albedo/normal textures
						m.roughness = 0.26
						m.metallic = 0.08
						m.normal_scale = 1.35
						if zombie_type == ZombieType.FAST:
							m.albedo_color = m.albedo_color * Color(0.84, 0.72, 0.70)
						elif zombie_type == ZombieType.HEAVY:
							m.albedo_color = m.albedo_color * Color(0.70, 0.74, 0.68)
						else:
							m.albedo_color = m.albedo_color * Color(0.78, 0.80, 0.72)
						_skin_mats.append(m)
					elif n.begins_with("eye"):
						m.roughness = 0.08
						m.emission_enabled = true
						m.emission = Color(0.72, 0.16, 0.14) if zombie_type == ZombieType.FAST else Color(0.55, 0.52, 0.22)
						m.emission_energy_multiplier = 0.35
					elif n == "gum":
						m.roughness = 0.12
						m.albedo_color = m.albedo_color * Color(0.82, 0.58, 0.58)
					else:
						# Oil-stained, damp, weathered clothing while preserving original hues and tears
						m.roughness = minf(m.roughness, 0.58)
						m.metallic = maxf(m.metallic, 0.04)
						m.albedo_color = m.albedo_color * Color(0.74, 0.72, 0.70)
					mi.set_surface_override_material(s, m)
	for c in node.get_children():
		_process_material_recursive(c)


func _play_anim(anim_name: String, speed: float = 1.0, blend: float = 0.14, force_restart: bool = false) -> void:
	if not _anim_player or not _anim_player.has_animation(anim_name):
		return
	if not force_restart and _anim_player.current_animation == anim_name and _anim_player.is_playing():
		_anim_player.speed_scale = speed
		return
	_anim_player.speed_scale = speed
	_anim_player.play(anim_name, blend)


func get_available_animations() -> PackedStringArray:
	if _anim_player:
		return _anim_player.get_animation_list()
	return PackedStringArray()


func get_bone_count() -> int:
	if _skeleton:
		return _skeleton.get_bone_count()
	return 0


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
	collider.disabled = false
	bar_root.visible = true
	_update_health_bar()
	_reset_flash_color()
	if _anim_player:
		_anim_player.stop()
		_play_anim("Idle", 1.0, 0.0, true)
		_anim_player.advance(0.01)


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

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
		velocity.x = move_toward(velocity.x, 0.0, delta * 9.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 9.0)
		move_and_slide()
		return

	if ai_paused:
		velocity.x = 0.0
		velocity.z = 0.0
		_play_anim("Idle", 1.0, 0.16)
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
		_play_anim("Idle", 1.0, 0.16)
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
			_walk_phase += delta * _chase_speed * 2.5
			var side := Vector3(-dir.z, 0.0, dir.x)
			var weave := sin(_walk_phase * 1.35) * (0.18 if dist < 3.2 else 0.44)
			move_dir = (dir + side * weave).normalized()
		elif zombie_type == ZombieType.NORMAL:
			_walk_phase += delta * _chase_speed * 1.6
			var sway := Vector3(-dir.z, 0.0, dir.x) * sin(_walk_phase) * 0.14
			move_dir = (dir + sway).normalized()

		# Obstacle slide steering so zombies do not get stuck on arena pillars/walls
		if _stuck_timer > 0.25 and get_slide_collision_count() > 0:
			var col := get_slide_collision(0)
			var n := col.get_normal()
			n.y = 0.0
			if n.length() > 0.1:
				var tangent := n.normalized().cross(Vector3.UP) * _avoid_sign
				move_dir = (move_dir * 0.35 + tangent * 0.85).normalized()

		var speed_now := _chase_speed * (1.14 if (zombie_type == ZombieType.FAST and dist < 3.4) else 1.0)
		velocity.x = move_dir.x * speed_now
		velocity.z = move_dir.z * speed_now
		_play_anim(_locomotion_clip, _locomotion_speed, 0.16)

		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = clampf(1.2 / maxf(speed_now, 1.0), 0.24, 0.6)
			if not step_audio.playing:
				step_audio.play()

	move_and_slide()
	if not _is_attacking and dist > _attack_range and get_real_velocity().length() < 0.28:
		_stuck_timer += delta
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - delta * 2.0)


func _start_attack() -> void:
	_is_attacking = true
	_attack_elapsed = 0.0
	_attack_hit_sent = false
	var atk_speed := 1.25 if zombie_type == ZombieType.HEAVY else 1.55
	_play_anim("Attack", atk_speed, 0.10, true)
	if not growl_audio.playing:
		growl_audio.play()


func _process_attack(delta: float, current_dist: float) -> void:
	_attack_elapsed += delta
	var impact_t := 0.44 if zombie_type == ZombieType.HEAVY else 0.30
	var total := 0.92 if zombie_type == ZombieType.HEAVY else 0.68

	if _attack_elapsed >= impact_t and not _attack_hit_sent:
		_attack_hit_sent = true
		if current_dist <= _attack_range + 0.45:
			attack_hit_player.emit(_attack_damage, zombie_type == ZombieType.HEAVY)

	if _attack_elapsed >= total:
		_is_attacking = false
		_attack_timer = _attack_cooldown


func take_damage(amount: int, knock_dir: Vector3 = Vector3.ZERO, attack_type: String = "punch") -> void:
	if is_dead:
		return
	hp = maxi(0, hp - amount)
	_update_health_bar()
	_hit_flash_timer = 0.18
	var is_heavy_strike := attack_type == "kick" or attack_type == "double_punch_2"
	var base_stagger := 0.36 if is_heavy_strike else (0.30 if attack_type == "double_punch_1" else 0.22)
	_stagger_timer = base_stagger if zombie_type != ZombieType.HEAVY else base_stagger * 0.62
	for m in _skin_mats:
		m.emission_enabled = true
		m.emission = Color(0.85, 0.1, 0.12)
		m.emission_energy_multiplier = 0.85 if is_heavy_strike else 0.65

	if knock_dir.length() > 0.01:
		velocity += knock_dir.normalized() * (2.6 if zombie_type == ZombieType.HEAVY else 4.5)

	if hp <= 0:
		_die()
	else:
		_is_attacking = false
		_play_anim("Hit", 1.15 if is_heavy_strike else 1.6, 0.08, true)


func _reset_flash_color() -> void:
	for m in _skin_mats:
		m.emission_enabled = false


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
	_play_anim("Death", 1.25, 0.10, true)
	died.emit(self)
