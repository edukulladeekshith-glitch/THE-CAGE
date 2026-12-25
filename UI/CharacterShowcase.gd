extends Control

const RIG_PATH := "res://Scripts/Core/ProtagonistRig.tscn"
const FALLBACK_MODEL_PATH := "res://Assets/Models/Protagonist/survivor_protagonist.glb"
const GLB_CRYO := "res://Game/Cage06/Assets/Models/cryo_pod.glb"
const GLB_DOOR := "res://Game/Cage06/Assets/Models/security_door_frame.glb"
const GLB_DESK := "res://Game/Cage06/Assets/Models/security_desk.glb"
const GLB_MON := "res://Game/Cage06/Assets/Models/monitor_rig.glb"
const GLB_ANALYZER := "res://Game/Cage06/Assets/Models/research_analyzer.glb"

@onready var _world: Node3D = $LobbyWorld
@onready var _player_node: Node3D = $LobbyWorld/PlayerNode
@onready var _warning_light: OmniLight3D = $LobbyWorld/WarningLight
@onready var _rim_light: OmniLight3D = $LobbyWorld/RimLight
@onready var _camera: Camera3D = $LobbyWorld/Camera3D

var _player_instance: Node3D = null
var _t: float = 0.0
var _user_yaw_offset: float = 0.0
var _dragging: bool = false
var _pulse_boost: float = 0.0
var _cam_target_pos: Vector3 = Vector3(0.0, 1.32, 3.25)
var _paused_render: bool = false
var _ring_mat: StandardMaterial3D = null
var _monitor_mat: StandardMaterial3D = null
var _equipped_slots: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 0.72
		vp.positional_shadow_atlas_size = 0
		vp.msaa_3d = Viewport.MSAA_DISABLED
	var w_env := get_node_or_null("LobbyWorld/WorldEnvironment") as WorldEnvironment
	if w_env and w_env.environment:
		w_env.environment.glow_enabled = false
		w_env.environment.fog_enabled = false
	var d_light := get_node_or_null("LobbyWorld/DirectionalLight3D") as DirectionalLight3D
	if d_light:
		d_light.shadow_enabled = false
	if _camera:
		_camera.current = true
	_build_lobby_facility()
	load_character()


func _make_pbr(tex_prefix: String, tint: Color, met: float, rgh: float, tile: float = 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = met
	m.roughness = rgh
	var alb := "res://Assets/Textures/%s_albedo.png" % tex_prefix
	var nrm := "res://Assets/Textures/%s_normal.png" % tex_prefix
	var rgt := "res://Assets/Textures/%s_roughness.png" % tex_prefix
	if ResourceLoader.exists(alb): m.albedo_texture = load(alb) as Texture2D
	if ResourceLoader.exists(nrm): m.normal_enabled = true; m.normal_texture = load(nrm) as Texture2D
	if ResourceLoader.exists(rgt): m.roughness_texture = load(rgt) as Texture2D
	m.uv1_scale = Vector3(tile * 6.0, tile * 6.0, 1.0)
	return m


func _mount_glb(path: String, pos: Vector3, yaw_deg: float, scl: Vector3 = Vector3.ONE) -> void:
	if not ResourceLoader.exists(path):
		return
	var ps := load(path) as PackedScene
	if not ps:
		return
	var inst := ps.instantiate() as Node3D
	if inst:
		inst.position = pos
		inst.rotation_degrees.y = yaw_deg
		inst.scale = scl
		_world.add_child(inst)


func _build_lobby_facility() -> void:
	var floor_m := _make_pbr("floor", Color(0.28, 0.32, 0.38), 0.35, 0.38, 0.55)
	var wall_m := _make_pbr("concrete", Color(0.32, 0.36, 0.42), 0.05, 0.88, 0.42)
	var steel_m := _make_pbr("metal", Color(0.20, 0.24, 0.29), 0.85, 0.32, 0.65)

	var add_box := func(pos: Vector3, sz: Vector3, mat: Material) -> void:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		mi.position = pos
		_world.add_child(mi)

	add_box.call(Vector3(0.0, -0.1, -1.5), Vector3(14.0, 0.2, 12.0), floor_m)
	add_box.call(Vector3(0.0, 4.2, -1.5), Vector3(14.0, 0.2, 12.0), wall_m)
	add_box.call(Vector3(0.0, 2.0, -5.2), Vector3(14.0, 4.2, 0.3), wall_m)
	add_box.call(Vector3(-5.8, 2.0, -1.0), Vector3(0.3, 4.2, 10.0), wall_m)
	add_box.call(Vector3(5.8, 2.0, -1.0), Vector3(0.3, 4.2, 10.0), wall_m)

	# Center containment platform
	var plat_mi := MeshInstance3D.new()
	var plat_cm := CylinderMesh.new()
	plat_cm.top_radius = 1.15
	plat_cm.bottom_radius = 1.28
	plat_cm.height = 0.08
	plat_mi.mesh = plat_cm
	plat_mi.material_override = steel_m
	plat_mi.position = Vector3(0.0, 0.04, 0.0)
	_world.add_child(plat_mi)

	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.24, 0.86, 1.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.24, 0.86, 1.0)
	_ring_mat.emission_energy_multiplier = 2.0
	var ring_mi := MeshInstance3D.new()
	var ring_cm := CylinderMesh.new()
	ring_cm.top_radius = 1.18
	ring_cm.bottom_radius = 1.18
	ring_cm.height = 0.02
	ring_mi.mesh = ring_cm
	ring_mi.material_override = _ring_mat
	ring_mi.position = Vector3(0.0, 0.085, 0.0)
	_world.add_child(ring_mi)

	# Structural Pillars & Overhead Pipes
	for px in [-3.4, 3.4]:
		add_box.call(Vector3(px, 2.0, -3.2), Vector3(0.55, 4.1, 0.55), steel_m)
	var pipe := MeshInstance3D.new()
	var pcm := CylinderMesh.new()
	pcm.top_radius = 0.09
	pcm.bottom_radius = 0.09
	pcm.height = 12.0
	pipe.mesh = pcm
	pipe.material_override = steel_m
	pipe.position = Vector3(0.0, 3.65, -3.8)
	pipe.rotation_degrees.z = 90.0
	_world.add_child(pipe)

	# Reused Facility Equipment
	_mount_glb(GLB_DOOR, Vector3(0.0, 0.0, -4.95), 0.0, Vector3(1.15, 1.05, 1.0))
	_mount_glb(GLB_CRYO, Vector3(-2.6, 0.0, -2.8), 22.0)
	_mount_glb(GLB_CRYO, Vector3(2.6, 0.0, -2.8), -22.0)
	_mount_glb(GLB_DESK, Vector3(-3.8, 0.0, -0.6), 72.0)
	_mount_glb(GLB_MON, Vector3(-3.8, 0.81, -0.6), 72.0)
	_mount_glb(GLB_ANALYZER, Vector3(3.6, 0.0, -0.8), -75.0)

	# Live status indicator strip on wall bulkhead
	_monitor_mat = StandardMaterial3D.new()
	_monitor_mat.albedo_color = Color(0.18, 0.72, 0.92)
	_monitor_mat.emission_enabled = true
	_monitor_mat.emission = Color(0.18, 0.72, 0.92)
	_monitor_mat.emission_energy_multiplier = 1.6
	var mon_strip := MeshInstance3D.new()
	var mbm := BoxMesh.new()
	mbm.size = Vector3(0.95, 0.42, 0.04)
	mon_strip.mesh = mbm
	mon_strip.material_override = _monitor_mat
	mon_strip.position = Vector3(-3.75, 1.32, -0.62)
	mon_strip.rotation_degrees.y = 72.0
	_world.add_child(mon_strip)

	# Atmospheric drifting particles
	var dust := CPUParticles3D.new()
	dust.amount = 24
	dust.lifetime = 4.5
	dust.position = Vector3(0.0, 1.4, -0.8)
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.2, 1.4, 2.4)
	dust.gravity = Vector3(0.0, 0.025, 0.0)
	dust.initial_velocity_min = 0.04
	dust.initial_velocity_max = 0.14
	var pm := BoxMesh.new()
	pm.size = Vector3(0.018, 0.018, 0.018)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.55, 0.85, 1.0, 0.42)
	pm.material = pmat
	dust.mesh = pm
	_world.add_child(dust)


func load_character() -> void:
	if ResourceLoader.exists(RIG_PATH):
		var rig_ps := load(RIG_PATH) as PackedScene
		if rig_ps:
			_player_instance = rig_ps.instantiate() as Node3D
			if _player_instance:
				_player_node.add_child(_player_instance)
				_player_node.position = Vector3(0.0, 0.08, 0.0)
				if _player_instance.has_method("play_clip"):
					_player_instance.play_clip("Idle", true, 0.05)
				return
	if ResourceLoader.exists(FALLBACK_MODEL_PATH):
		var glb_ps := load(FALLBACK_MODEL_PATH) as PackedScene
		if glb_ps:
			_player_instance = glb_ps.instantiate() as Node3D
			if _player_instance:
				_player_node.add_child(_player_instance)
				_player_node.position = Vector3(0.0, 0.08, 0.0)


# Architectural extension points for future character customization (Part 7)
func get_supported_customization_slots() -> PackedStringArray:
	return PackedStringArray(["outfit", "equipment", "skin", "collectible"])


func equip_preview_slot(slot_name: String, resource_path: String) -> bool:
	if slot_name == "" or not ResourceLoader.exists(resource_path):
		return false
	_equipped_slots[slot_name] = resource_path
	return true


func _gui_input(event: InputEvent) -> void:
	if _paused_render:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		_user_yaw_offset += (event as InputEventMouseMotion).relative.x * 0.012
	elif event is InputEventScreenDrag:
		_user_yaw_offset += (event as InputEventScreenDrag).relative.x * 0.012


func set_camera_framing(mode: String) -> void:
	match mode:
		"episodes":
			_cam_target_pos = Vector3(0.55, 1.32, 3.45)
		"vault":
			_cam_target_pos = Vector3(-0.35, 1.40, 3.65)
		_:
			_cam_target_pos = Vector3(0.0, 1.32, 3.25)


func set_paused_render(paused: bool) -> void:
	_paused_render = paused
	if _world and is_instance_valid(_world):
		_world.visible = not paused
	if _player_instance and is_instance_valid(_player_instance):
		_player_instance.set_process(not paused)


func pulse_response() -> void:
	_pulse_boost = 1.0


func _process(delta: float) -> void:
	if not visible or _paused_render:
		return
	_t += delta
	_pulse_boost = maxf(0.0, _pulse_boost - delta * 2.5)
	if not _dragging:
		_user_yaw_offset = lerpf(_user_yaw_offset, 0.0, minf(1.0, delta * 0.45))

	if _player_instance and is_instance_valid(_player_instance):
		_player_instance.rotation.y = PI + _user_yaw_offset + sin(_t * 0.45) * 0.14
		_player_instance.position.y = sin(_t * 1.9) * 0.01
		if _player_instance.has_method("update_state"):
			_player_instance.update_state(Vector2.ZERO, false, false, delta, 0.0)

	if _warning_light:
		_warning_light.light_energy = 1.3 + 1.15 * (0.5 + 0.5 * sin(_t * 2.8)) + _pulse_boost * 1.4
	if _rim_light:
		_rim_light.light_energy = 1.5 + 0.35 * sin(_t * 1.7) + _pulse_boost * 0.9
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 1.7 + 0.4 * sin(_t * 2.2) + _pulse_boost * 1.2
	if _monitor_mat:
		_monitor_mat.emission_energy_multiplier = 1.3 + 0.35 * sin(_t * 3.1)
	if _camera:
		var sway := Vector3(sin(_t * 0.38) * 0.045, cos(_t * 0.52) * 0.025, 0.0)
		_camera.position = _camera.position.lerp(_cam_target_pos + sway, minf(1.0, delta * 4.5))


func _exit_tree() -> void:
	set_paused_render(true)
