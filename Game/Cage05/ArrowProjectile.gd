extends Node3D
class_name Cage05ArrowProjectile

signal hit_dragon(dragon: Node, hit_part: String, impact_pos: Vector3)
signal embedded_in_world(impact_pos: Vector3)
signal retrieved

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const GRAVITY: float = 9.8
const MAX_FLIGHT_TIME: float = 8.0

var _launched: bool = false
var _stuck: bool = false
var _retrievable: bool = false
var _vel: Vector3 = Vector3.ZERO
var _damage: int = 80
var _flight_time: float = 0.0
var _owner_rid: RID
var _impact_audio: AudioStreamPlayer3D
var _whoosh_audio: AudioStreamPlayer3D
var _retrieve_glow: OmniLight3D


func _ready() -> void:
	_build_arrow_visual()
	_setup_audio()


func launch(from_pos: Vector3, direction: Vector3, speed: float, dmg: int, owner_body: CollisionObject3D = null) -> void:
	global_position = from_pos
	var dir := direction.normalized()
	_vel = dir * speed
	_damage = dmg
	_launched = true
	_stuck = false
	_retrievable = false
	_flight_time = 0.0
	if owner_body:
		_owner_rid = owner_body.get_rid()
	if dir.length() > 0.01:
		look_at(global_position + dir, Vector3.UP)
	if _whoosh_audio and is_inside_tree():
		_whoosh_audio.play()


func is_retrievable() -> bool:
	return _stuck and _retrievable


func _build_arrow_visual() -> void:
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.42, 0.28, 0.16)
	shaft_mat.roughness = 0.72

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(0.70, 0.74, 0.78)
	head_mat.metallic = 0.88
	head_mat.roughness = 0.30

	var fletch_mat := StandardMaterial3D.new()
	fletch_mat.albedo_color = Color(0.78, 0.20, 0.18)
	fletch_mat.roughness = 0.65

	var shaft := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.008
	sc.bottom_radius = 0.008
	sc.height = 0.82
	sc.radial_segments = 8
	shaft.mesh = sc
	shaft.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	shaft.material_override = shaft_mat
	add_child(shaft)

	var tip := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.0
	tc.bottom_radius = 0.019
	tc.height = 0.10
	tc.radial_segments = 8
	tip.mesh = tc
	tip.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	tip.position = Vector3(0.0, 0.0, -0.45)
	tip.material_override = head_mat
	add_child(tip)

	for rot_z in [0.0, 60.0, 120.0]:
		var f := MeshInstance3D.new()
		var fb := BoxMesh.new()
		fb.size = Vector3(0.042, 0.004, 0.12)
		f.mesh = fb
		f.position = Vector3(0.0, 0.0, 0.34)
		f.rotation_degrees.z = rot_z
		f.material_override = fletch_mat
		add_child(f)


func _setup_audio() -> void:
	_whoosh_audio = AudioStreamPlayer3D.new()
	_whoosh_audio.stream = ProceduralAudio.create_dodge_whoosh()
	_whoosh_audio.pitch_scale = 1.65
	_whoosh_audio.volume_db = -10.0
	add_child(_whoosh_audio)

	_impact_audio = AudioStreamPlayer3D.new()
	_impact_audio.stream = ProceduralAudio.create_melee_hit(false)
	_impact_audio.pitch_scale = 1.35
	_impact_audio.volume_db = -6.0
	add_child(_impact_audio)


func _physics_process(delta: float) -> void:
	if not _launched or _stuck:
		return

	_flight_time += delta
	if _flight_time > MAX_FLIGHT_TIME:
		queue_free()
		return

	var prev_pos := global_position
	_vel.y -= GRAVITY * delta
	var next_pos := prev_pos + _vel * delta

	if _vel.length() > 0.2:
		look_at(next_pos, Vector3.UP)

	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space:
		var query := PhysicsRayQueryParameters3D.create(prev_pos, next_pos)
		query.collide_with_bodies = true
		query.collide_with_areas = true
		query.collision_mask = 1 | 2 | 8
		if _owner_rid.is_valid():
			query.exclude = [_owner_rid]
		var res := space.intersect_ray(query)
		if res.has("collider") and res["collider"] != null:
			_handle_impact(res["collider"], res["position"])
			return

	global_position = next_pos


func _handle_impact(collider: Object, hit_pos: Vector3) -> void:
	_stuck = true
	global_position = hit_pos
	if _impact_audio and is_inside_tree():
		_impact_audio.play()

	var dragon_node: Node = null
	var hit_part := "body"
	if collider is Area3D and collider.has_meta("dragon_owner"):
		dragon_node = collider.get_meta("dragon_owner")
		hit_part = str(collider.get_meta("hit_part", "body"))
	elif collider is Node and collider.has_method("take_damage"):
		dragon_node = collider

	if dragon_node and is_instance_valid(dragon_node) and dragon_node.has_method("take_damage"):
		dragon_node.take_damage(_damage, Vector3.ZERO, hit_part)
		hit_dragon.emit(dragon_node, hit_part, hit_pos)
		# Brief stick/fade on hit
		var tw := create_tween()
		tw.tween_interval(0.25)
		tw.tween_callback(queue_free)
	else:
		_retrievable = true
		_retrieve_glow = OmniLight3D.new()
		_retrieve_glow.light_color = Color(0.95, 0.85, 0.35)
		_retrieve_glow.light_energy = 0.85
		_retrieve_glow.omni_range = 2.0
		add_child(_retrieve_glow)
		embedded_in_world.emit(hit_pos)


func collect_arrow() -> void:
	if not _retrievable:
		return
	_retrievable = false
	retrieved.emit()
	queue_free()
