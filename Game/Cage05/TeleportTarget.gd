extends StaticBody3D
class_name Cage05TeleportTarget

signal activated_by_spear(impact_pos: Vector3)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

var _triggered: bool = false
var _pulse_time: float = 0.0
var _outer_ring: MeshInstance3D
var _core_plate: MeshInstance3D
var _beacon_light: OmniLight3D
var _hit_area: Area3D
var _activate_sound: AudioStreamPlayer3D
var _core_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 1 | 4
	collision_mask = 1
	_build_visuals_and_hitbox()


func _build_visuals_and_hitbox() -> void:
	for ch in get_children():
		if ch.name.begins_with("Gen"):
			ch.queue_free()

	var backing := MeshInstance3D.new()
	backing.name = "GenBacking"
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 1.15
	b_cyl.bottom_radius = 1.25
	b_cyl.height = 0.18
	b_cyl.radial_segments = 24
	backing.mesh = b_cyl
	backing.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var back_mat := StandardMaterial3D.new()
	back_mat.albedo_color = Color(0.14, 0.16, 0.18)
	back_mat.metallic = 0.72
	back_mat.roughness = 0.42
	backing.material_override = back_mat
	add_child(backing)

	_outer_ring = MeshInstance3D.new()
	_outer_ring.name = "GenOuterRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 1.02
	torus.rings = 24
	torus.ring_segments = 16
	_outer_ring.mesh = torus
	_outer_ring.position = Vector3(0.0, 0.0, 0.10)
	_outer_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.16, 0.72, 0.62)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.18, 0.88, 0.72)
	_ring_mat.emission_energy_multiplier = 1.45
	_ring_mat.roughness = 0.35
	_outer_ring.material_override = _ring_mat
	add_child(_outer_ring)

	_core_plate = MeshInstance3D.new()
	_core_plate.name = "GenCorePlate"
	var bull := CylinderMesh.new()
	bull.top_radius = 0.56
	bull.bottom_radius = 0.56
	bull.height = 0.08
	bull.radial_segments = 20
	_core_plate.mesh = bull
	_core_plate.position = Vector3(0.0, 0.0, 0.11)
	_core_plate.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_core_mat = StandardMaterial3D.new()
	_core_mat.albedo_color = Color(0.10, 0.45, 0.38)
	_core_mat.emission_enabled = true
	_core_mat.emission = Color(0.22, 0.95, 0.76)
	_core_mat.emission_energy_multiplier = 0.95
	_core_mat.roughness = 0.30
	_core_plate.material_override = _core_mat
	add_child(_core_plate)

	var col := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col == null:
		col = CollisionShape3D.new()
		col.name = "GenCollision"
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.3, 2.3, 0.45)
		col.shape = bshape
		add_child(col)

	_hit_area = Area3D.new()
	_hit_area.name = "GenHitArea"
	_hit_area.collision_layer = 4
	_hit_area.collision_mask = 1 | 2 | 4
	var area_col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.25
	area_col.shape = sph
	area_col.position = Vector3(0.0, 0.0, 0.12)
	_hit_area.add_child(area_col)
	add_child(_hit_area)
	_hit_area.body_entered.connect(_on_area_body_entered)

	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "GenBeaconLight"
	_beacon_light.position = Vector3(0.0, 0.0, 0.75)
	_beacon_light.light_color = Color(0.26, 0.96, 0.74)
	_beacon_light.light_energy = 2.6
	_beacon_light.omni_range = 8.0
	add_child(_beacon_light)

	_activate_sound = AudioStreamPlayer3D.new()
	_activate_sound.name = "GenActivateAudio"
	_activate_sound.stream = ProceduralAudio.create_power_restore()
	_activate_sound.volume_db = -3.0
	add_child(_activate_sound)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _triggered:
		if _outer_ring:
			_outer_ring.rotate_z(delta * 4.5)
		return
	var pulse := 0.5 + 0.5 * sin(_pulse_time * 3.0)
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 1.15 + pulse * 0.75
	if _beacon_light:
		_beacon_light.light_energy = 2.0 + pulse * 1.1


func _on_area_body_entered(body: Node3D) -> void:
	if _triggered or body == null:
		return
	if body.has_method("launch") or body is Cage05Spear or body.name.contains("Spear"):
		notify_spear_hit(body.global_position)


func notify_spear_hit(impact_pos: Vector3) -> void:
	if _triggered:
		return
	_triggered = true
	if _core_mat:
		_core_mat.emission = Color(0.45, 1.0, 0.85)
		_core_mat.emission_energy_multiplier = 3.2
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 3.6
	if _beacon_light:
		_beacon_light.light_energy = 5.5
	if _activate_sound and is_inside_tree():
		_activate_sound.play()
	activated_by_spear.emit(impact_pos)


func reset_target() -> void:
	_triggered = false
	if _core_mat:
		_core_mat.emission = Color(0.22, 0.95, 0.76)
		_core_mat.emission_energy_multiplier = 0.95
	if _ring_mat:
		_ring_mat.emission_energy_multiplier = 1.45
	if _beacon_light:
		_beacon_light.light_energy = 2.6
