extends Area3D
class_name Cage05SpearPickup

signal picked_up(player: Node)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@export var spear_scene: PackedScene = preload("res://Assets/Models/Tools/spear.tscn")
@export var interaction_distance: float = 2.0
@export var respawn_time: float = 2.0

var _is_available: bool = true
var _player_near: bool = false
var _respawn_timer: float = 0.0
var _bob_phase: float = 0.0
var _glint_particles: GPUParticles3D

var spear_visual: Node3D = null
var collision_shape: CollisionShape3D = null
var interaction_area: Area3D = null
var pickup_sound: AudioStreamPlayer3D = null
var glint_light: OmniLight3D = null

func _ready() -> void:
	spear_visual = get_node_or_null("SpearVisual") as Node3D
	collision_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	interaction_area = get_node_or_null("InteractionArea") as Area3D
	pickup_sound = get_node_or_null("PickupSound") as AudioStreamPlayer3D
	glint_light = get_node_or_null("GlintLight") as OmniLight3D

	if collision_shape == null:
		collision_shape = CollisionShape3D.new()
		collision_shape.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = Vector3(0.4, 1.8, 0.4)
		collision_shape.shape = box
		collision_shape.position = Vector3(0, 0.9, 0)
		add_child(collision_shape)
	if interaction_area == null:
		interaction_area = Area3D.new()
		interaction_area.name = "InteractionArea"
		add_child(interaction_area)
	if pickup_sound == null:
		pickup_sound = AudioStreamPlayer3D.new()
		pickup_sound.name = "PickupSound"
		add_child(pickup_sound)
	if glint_light == null:
		glint_light = OmniLight3D.new()
		glint_light.name = "GlintLight"
		glint_light.position = Vector3(0, 1.1, 0)
		add_child(glint_light)

	_setup_visuals()
	_setup_audio()
	_setup_interaction()

	if not interaction_area.body_entered.is_connected(_on_body_entered):
		interaction_area.body_entered.connect(_on_body_entered)
	if not interaction_area.body_exited.is_connected(_on_body_exited):
		interaction_area.body_exited.connect(_on_body_exited)

	# Check if already obtained from save
	if GameState.cage05_spear_obtained:
		_set_available(false)

func _setup_visuals() -> void:
	if not spear_visual and spear_scene:
		var inst = spear_scene.instantiate() as Node3D
		inst.name = "SpearVisual"
		if inst is RigidBody3D:
			inst.collision_layer = 0
			inst.collision_mask = 0
		add_child(inst)
		spear_visual = inst
		# Position vertically, leaning slightly
		spear_visual.rotation_degrees = Vector3(0, 45, 0)
		spear_visual.position = Vector3(0, 0.5, 0)

	# Subtle glint light
	if glint_light:
		glint_light.light_color = Color(0.9, 0.8, 0.6)
		glint_light.light_energy = 0.8
		glint_light.omni_range = 2.5
		glint_light.visible = _is_available

	# Glint particles
	_glint_particles = GPUParticles3D.new()
	_glint_particles.name = "GlintParticles"
	_glint_particles.amount = 6
	_glint_particles.lifetime = 1.2
	_glint_particles.one_shot = false
	_glint_particles.emitting = _is_available
	_glint_particles.local_coords = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = 0.3
	proc.direction = Vector3(0, 1, 0)
	proc.spread = 180.0
	proc.initial_velocity_min = 0.05
	proc.initial_velocity_max = 0.15
	proc.gravity = Vector3(0, 0.1, 0)
	proc.scale_min = 0.02
	proc.scale_max = 0.06

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.9, 0.6, 0.4),
		Color(1.0, 0.85, 0.5, 0.2),
		Color(0.9, 0.7, 0.3, 0.0)
	])
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	proc.color_ramp = tex
	_glint_particles.process_material = proc

	var quad := QuadMesh.new()
	quad.size = Vector2(0.05, 0.05)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.9, 0.6, 0.5)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	_glint_particles.draw_pass_1 = quad
	_glint_particles.position = Vector3(0, 1.2, 0)

	if spear_visual:
		spear_visual.add_child(_glint_particles)

func _setup_audio() -> void:
	if pickup_sound:
		pickup_sound.stream = ProceduralAudio.create_item_pickup()
		pickup_sound.volume_db = -6.0

func _setup_interaction() -> void:
	if interaction_area:
		var sphere = SphereShape3D.new()
		sphere.radius = interaction_distance
		var shape = interaction_area.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape:
			shape.shape = sphere
		else:
			var cs = CollisionShape3D.new()
			cs.shape = sphere
			interaction_area.add_child(cs)

func _process(delta: float) -> void:
	if not _is_available:
		if _respawn_timer > 0.0:
			_respawn_timer -= delta
			if _respawn_timer <= 0.0:
				_set_available(true)
		return

	# Subtle bobbing animation
	_bob_phase += delta * 1.2
	if spear_visual:
		spear_visual.position.y = 0.5 + sin(_bob_phase) * 0.04
		spear_visual.rotation_degrees.y = 45 + sin(_bob_phase * 0.5) * 8.0

	# Pulse glint light
	if glint_light:
		glint_light.light_energy = 0.8 + sin(_bob_phase * 2.0) * 0.3

func _on_body_entered(body: Node3D) -> void:
	if body.has_method("get_protagonist_rig") or body.name == "Player":
		_player_near = true
		GameState.set_mobile_interact_state(true, "TAKE SPEAR", true)

func _on_body_exited(body: Node3D) -> void:
	if body.has_method("get_protagonist_rig") or body.name == "Player":
		_player_near = false
		GameState.set_mobile_interact_state(false)

func try_pickup(player: Node) -> bool:
	if not _is_available:
		return false
	var close_enough := _player_near
	if not close_enough and player is Node3D:
		close_enough = global_position.distance_to((player as Node3D).global_position) <= interaction_distance + 0.75
	if not close_enough:
		return false

	_set_available(false)
	GameState.cage05_spear_obtained = true
	GameState.save_progress()

	if pickup_sound:
		pickup_sound.play()

	if glint_light:
		glint_light.visible = false
	if _glint_particles:
		_glint_particles.emitting = false

	# Play gentle pickup gesture without locking/snapping head orientation
	if player and player.has_method("get_protagonist_rig"):
		var rig := player.get_protagonist_rig() as Node3D
		if rig and rig.has_method("play_action"):
			rig.play_action("Pick Up", 0.42, 2.2)

	# Notify cage script
	picked_up.emit(player)

	# Give spear to player
	if player.has_method("equip_spear"):
		player.equip_spear(spear_scene)

	return true


func make_available_now() -> void:
	_respawn_timer = 0.0
	_set_available(true)

func _set_available(available: bool) -> void:
	_is_available = available
	if spear_visual:
		spear_visual.visible = available
	if collision_shape:
		collision_shape.set_deferred("disabled", not available)
	if glint_light:
		glint_light.visible = available
	if _glint_particles:
		_glint_particles.emitting = available

func respawn() -> void:
	_respawn_timer = respawn_time
	_set_available(false)