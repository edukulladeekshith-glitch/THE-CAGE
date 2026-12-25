extends RigidBody3D
class_name Cage05Spear

signal hit_target(target_node: Node, impact_position: Vector3, is_mechanism: bool)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const SPEAR_LENGTH: float = 2.5
const SPEAR_MASS: float = 2.8
const LAUNCH_SPEED: float = 38.0
const GRAVITY: float = 9.8
const EMBED_DEPTH: float = 0.35
const MAX_LIFETIME: float = 10.0

var _owner: Node = null
var _launched: bool = false
var _has_hit: bool = false
var _hit_target_node: Node = null
var _hit_position: Vector3 = Vector3.ZERO
var _hit_normal: Vector3 = Vector3.ZERO
var _lifetime: float = 0.0
var _impact_sound_played: bool = false
var _trail_particles: GPUParticles3D
var _spear_mesh: Node3D
var _collision_shape: CollisionShape3D
var _impact_sound: AudioStreamPlayer3D
var _whoosh_sound: AudioStreamPlayer3D

@export var is_mechanism_target: bool = false
@export var mechanism_id: String = ""

func _ready() -> void:
	_setup_spear_geometry()
	_setup_physics()
	_setup_audio()
	_setup_trail()

	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)

func _setup_spear_geometry() -> void:
	# Spear shaft - long cylinder
	var shaft_mesh := MeshInstance3D.new()
	shaft_mesh.name = "Shaft"
	var cylinder := CylinderMesh.new()
	cylinder.height = SPEAR_LENGTH
	cylinder.top_radius = 0.018
	cylinder.bottom_radius = 0.022
	cylinder.radial_segments = 12
	shaft_mesh.mesh = cylinder

	# Spearhead - cone at tip (using CylinderMesh with top_radius=0)
	var head_mesh := MeshInstance3D.new()
	head_mesh.name = "Spearhead"
	var cone := CylinderMesh.new()
	cone.height = 0.28
	cone.top_radius = 0.0
	cone.bottom_radius = 0.035
	cone.radial_segments = 16
	head_mesh.mesh = cone
	head_mesh.position = Vector3(0, -SPEAR_LENGTH * 0.5 - 0.14, 0)

	# Shaft material - weathered wood/metal
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color("#3D2B1F")
	shaft_mat.roughness = 0.78
	shaft_mat.metallic = 0.15
	shaft_mat.uv1_scale = Vector3(0.15, 4.0, 0.15)
	shaft_mat.uv1_triplanar = true

	# Spearhead material - worn steel
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color("#5A6268")
	head_mat.roughness = 0.42
	head_mat.metallic = 0.88

	shaft_mesh.material_override = shaft_mat
	head_mesh.material_override = head_mat

	_spear_mesh = Node3D.new()
	_spear_mesh.name = "SpearVisual"
	_spear_mesh.add_child(shaft_mesh)
	_spear_mesh.add_child(head_mesh)
	add_child(_spear_mesh)

	# Collision shape - capsule along shaft
	var capsule := CapsuleShape3D.new()
	capsule.height = SPEAR_LENGTH - 0.15
	capsule.radius = 0.025
	_collision_shape = CollisionShape3D.new()
	_collision_shape.shape = capsule
	_collision_shape.rotation_degrees = Vector3(90, 0, 0)
	_collision_shape.position = Vector3(0, -SPEAR_LENGTH * 0.5 + 0.075, 0)
	add_child(_collision_shape)

func _setup_physics() -> void:
	mass = SPEAR_MASS
	linear_damp = 0.02
	angular_damp = 0.15
	gravity_scale = 0.0
	freeze = true
	continuous_cd = true
	# CCD and sleep properties - use available RigidBody3D properties
	# ccd_motion_threshold and sleep_threshold not exposed in Godot 4.7.2
	collision_layer = 1
	collision_mask = 1 | 2 | 4 | 8

	# Initial orientation: pointing along -Z (forward)
	_spear_mesh.rotation_degrees = Vector3(90, 0, 0)

func _setup_audio() -> void:
	_impact_sound = AudioStreamPlayer3D.new()
	_impact_sound.name = "ImpactSound"
	_impact_sound.stream = ProceduralAudio.create_melee_hit(true)
	_impact_sound.volume_db = -8.0
	add_child(_impact_sound)

	_whoosh_sound = AudioStreamPlayer3D.new()
	_whoosh_sound.name = "WhooshSound"
	_whoosh_sound.stream = ProceduralAudio.create_dodge_whoosh()
	_whoosh_sound.volume_db = -14.0
	add_child(_whoosh_sound)

func _setup_trail() -> void:
	_trail_particles = GPUParticles3D.new()
	_trail_particles.name = "SpearTrail"
	_trail_particles.amount = 12
	_trail_particles.lifetime = 0.35
	_trail_particles.one_shot = false
	_trail_particles.emitting = false
	_trail_particles.local_coords = false

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	proc.direction = Vector3(0, 0, 1)
	proc.spread = 5.0
	proc.initial_velocity_min = 0.0
	proc.initial_velocity_max = 0.0
	proc.gravity = Vector3.ZERO
	proc.scale_min = 0.08
	proc.scale_max = 0.18
	proc.color_ramp = _make_trail_gradient()
	_trail_particles.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.06)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.6, 0.5, 0.35, 0.6)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	_trail_particles.draw_pass_1 = quad

	_trail_particles.position = Vector3(0, -SPEAR_LENGTH * 0.45, 0)
	_spear_mesh.add_child(_trail_particles)

func _make_trail_gradient() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([
		Color(0.55, 0.45, 0.3, 0.6),
		Color(0.45, 0.35, 0.25, 0.3),
		Color(0.35, 0.25, 0.2, 0.0)
	])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex

func launch(from_position: Vector3, direction: Vector3, owner_node: Node) -> void:
	_owner = owner_node
	_launched = true
	_has_hit = false
	freeze = false
	gravity_scale = 1.0
	global_position = from_position
	global_rotation = direction_to_rotation(direction)

	linear_velocity = direction.normalized() * LAUNCH_SPEED
	angular_velocity = Vector3(randf_range(-0.5, 0.5), randf_range(-0.5, 0.5), randf_range(-0.5, 0.5))

	# Mild ballistic compensation so throws still track crosshair closely
	linear_velocity.y += 0.9
	if _trail_particles:
		_trail_particles.emitting = true
	if _whoosh_sound and is_inside_tree():
		_whoosh_sound.play()

func direction_to_rotation(dir: Vector3) -> Vector3:
	var horizontal = Vector3(dir.x, 0, dir.z).normalized()
	var yaw = atan2(-horizontal.x, -horizontal.z)
	var pitch = atan2(dir.y, horizontal.length())
	return Vector3(-pitch, yaw, 0)

func _physics_process(delta: float) -> void:
	if _has_hit or not _launched:
		return

	_lifetime += delta
	if _lifetime > MAX_LIFETIME:
		queue_free()
		return

	# Orient spear along velocity
	if linear_velocity.length() > 0.5:
		var target_rot = linear_velocity.normalized()
		var current_dir = -global_transform.basis.z
		var new_dir = current_dir.lerp(target_rot, clampf(delta * 15.0, 0.0, 1.0))
		look_at(global_position + new_dir, Vector3.UP)
		rotate_x(PI * 0.5)  # Align spear along -Z

func _on_body_entered(body: Node3D) -> void:
	if _has_hit or not _launched or body == _owner:
		return

	# Get collision info from last physics frame
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(
		global_position - linear_velocity * 0.02,
		global_position + linear_velocity * 0.02
	)
	query.exclude = [get_rid(), _owner.get_rid()] if _owner else [get_rid()]
	query.collide_with_bodies = true
	query.collide_with_areas = true
	var result = space_state.intersect_ray(query)

	var impact_pos = global_position
	var impact_normal = -linear_velocity.normalized()

	if result:
		impact_pos = result.position
		impact_normal = result.normal

	_embed_spear(impact_pos, impact_normal, body)

func _embed_spear(impact_pos: Vector3, impact_normal: Vector3, target: Node3D) -> void:
	_has_hit = true
	_hit_target_node = target
	_hit_position = impact_pos
	_hit_normal = impact_normal

	# Stop physics
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	gravity_scale = 0.0
	# Sleep state control via PhysicsServer3D (3 args: rid, state, enable)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, true)
	_collision_shape.set_deferred("disabled", true)
	set_deferred("contact_monitor", false)

	# Position spear at impact with embed depth
	var embed_offset = impact_normal * EMBED_DEPTH
	global_position = impact_pos + embed_offset

	# Orient spear along impact normal (pointing into surface)
	look_at(global_position - impact_normal, Vector3.UP)
	rotate_x(PI * 0.5)

	# Stop trail
	if _trail_particles:
		_trail_particles.emitting = false

	# Play impact sound
	if not _impact_sound_played:
		_impact_sound_played = true
		if _impact_sound:
			_impact_sound.pitch_scale = randf_range(0.9, 1.1)
			_impact_sound.play()

	# Small dust particles at impact
	_spawn_impact_dust(impact_pos, impact_normal)

	# Check if hit the teleport target or dragon
	var is_mech := is_mechanism_target or (
		target.has_method("notify_spear_hit")
		or target.name.contains("TeleportTarget")
		or target.name.contains("TargetPlate")
	)
	if target.has_method("notify_spear_hit"):
		target.notify_spear_hit(impact_pos)
	elif is_mech and target.get_parent():
		var gm := target.get_parent().get_node_or_null("GateMechanism")
		if gm and gm.has_method("notify_spear_hit"):
			gm.notify_spear_hit(self)
	elif target.has_method("take_damage"):
		target.take_damage(150, -impact_normal * 4.0, "spear")

	hit_target.emit(target, impact_pos, is_mech)

	# If not mechanism, allow retrieval after delay
	if not is_mech:
		get_tree().create_timer(1.5).timeout.connect(_enable_retrieval)

func _spawn_impact_dust(pos: Vector3, normal: Vector3) -> void:
	var dust = GPUParticles3D.new()
	dust.name = "ImpactDust"
	dust.amount = 8
	dust.lifetime = 0.4
	dust.one_shot = true
	dust.explosiveness = 0.6

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.05
	proc.direction = normal
	proc.spread = 45.0
	proc.initial_velocity_min = 0.5
	proc.initial_velocity_max = 2.0
	proc.gravity = Vector3(0, -3.0, 0)
	proc.scale_min = 0.04
	proc.scale_max = 0.12

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 1.0])
	grad.colors = PackedColorArray([
		Color(0.5, 0.45, 0.4, 0.5),
		Color(0.4, 0.35, 0.3, 0.0)
	])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	proc.color_ramp = tex
	dust.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.5, 0.45, 0.4, 0.5)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	dust.draw_pass_1 = quad

	get_tree().root.add_child(dust)
	dust.global_position = pos
	dust.emitting = true
	get_tree().create_timer(1.0).timeout.connect(dust.queue_free)

func _enable_retrieval() -> void:
	# Could add interaction logic here for spear pickup
	pass

func retrieve() -> void:
	# Called when player picks up embedded spear
	_hit_target_node = null
	_hit_position = Vector3.ZERO
	_has_hit = false
	_collision_shape.disabled = false
	gravity_scale = 1.0
	# Wake body by setting sleeping state to false
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING, false)

	if _trail_particles:
		_trail_particles.emitting = true

func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if _has_hit:
		state.linear_velocity = Vector3.ZERO
		state.angular_velocity = Vector3.ZERO
