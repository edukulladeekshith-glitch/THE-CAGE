extends CharacterBody3D
class_name Cage05Dragon

signal died
signal player_hit(damage: int, knockback: Vector3)
signal phase_changed(new_phase: int)
signal hp_changed(new_hp: int, max_hp: int)
signal cycle_phase_changed(phase_name: String, elapsed_total: float)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ForestMaterials = preload("res://Game/Cage05/ForestMaterials.gd")

enum CyclePhase {
	FLYING,
	HOVERING,
	DEAD,
}

const MAX_HP: int = 300
const FLY_DURATION: float = 5.0
const HOVER_DURATION: float = 2.0
const FIREBALL_COOLDOWN: float = 5.5
const FIREBALL_SPEED: float = 15.5
const FIREBALL_DAMAGE: int = 14

var hp: int = MAX_HP
var is_dead: bool = false
var current_phase: int = 1

var _active: bool = false
var _cycle_phase: CyclePhase = CyclePhase.FLYING
var _phase_timer: float = 0.0
var _total_elapsed: float = 0.0
var _flight_path_t: float = 0.0
var _anim_time: float = 0.0
var _hover_anchor: Vector3 = Vector3.ZERO
var _flight_center: Vector3 = Vector3(0.0, 6.0, -242.0)
var _ground_y: float = 0.0
var _target_player: CharacterBody3D = null
var _fireball_timer: float = 2.8
var _hit_reaction_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _death_anim_t: float = 0.0
var _wing_sound_timer: float = 0.0

var model_root: Node3D
var _body_pivot: Node3D
var _neck_joints: Array[Node3D] = []
var _head_joint: Node3D
var _jaw_joint: Node3D
var _tail_joints: Array[Node3D] = []
var _wing_l_shoulder: Node3D
var _wing_l_outer: Node3D
var _wing_r_shoulder: Node3D
var _wing_r_outer: Node3D
var _legs: Array[Node3D] = []
var _scale_mats: Array[StandardMaterial3D] = []
var _hurtboxes: Array[Area3D] = []
var _health_bar_root: Node3D
var _health_bar_fill: MeshInstance3D

var _roar_audio: AudioStreamPlayer3D
var _wing_audio: AudioStreamPlayer3D
var _hit_audio: AudioStreamPlayer3D
var _fire_audio: AudioStreamPlayer3D
var _death_audio: AudioStreamPlayer3D
var _fire_projectiles: Array[Dictionary] = []


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_build_realistic_dragon_mesh()
	_build_hurtboxes()
	_build_health_bar()
	_setup_audio()


func start_forest_combat(center_pos: Vector3, ground_elevation: float, player_node: CharacterBody3D) -> void:
	hp = MAX_HP
	is_dead = false
	current_phase = 1
	_active = true
	_target_player = player_node
	_flight_center = center_pos
	_ground_y = ground_elevation
	_cycle_phase = CyclePhase.FLYING
	_phase_timer = 0.0
	_total_elapsed = 0.0
	_flight_path_t = 0.0
	_fireball_timer = 3.0
	_hit_reaction_timer = 0.0
	_death_anim_t = 0.0
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	global_position = _eval_flight_position(0.0)
	_hover_anchor = global_position
	_update_health_bar()
	hp_changed.emit(hp, MAX_HP)
	cycle_phase_changed.emit("FLYING", 0.0)
	if _roar_audio and is_inside_tree():
		_roar_audio.play()


func stop_and_deactivate() -> void:
	_active = false
	_clear_fireballs()
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED


func set_target_player(p: CharacterBody3D) -> void:
	_target_player = p


func set_flight_center(c: Vector3, ground_y: float = 0.0) -> void:
	_flight_center = c
	_ground_y = ground_y


func get_hp() -> int:
	return hp


func get_max_hp() -> int:
	return MAX_HP


func get_phase() -> int:
	return current_phase


func get_cycle_phase_name() -> String:
	match _cycle_phase:
		CyclePhase.FLYING:
			return "FLYING"
		CyclePhase.HOVERING:
			return "HOVERING"
		CyclePhase.DEAD:
			return "DEAD"
	return "UNKNOWN"


func get_cycle_elapsed() -> float:
	return _phase_timer


func get_hover_anchor() -> Vector3:
	return _hover_anchor


func _build_realistic_dragon_mesh() -> void:
	for ch in get_children():
		if ch.name in ["Model", "Collider", "HealthBarRoot"]:
			ch.queue_free()

	var col := CollisionShape3D.new()
	col.name = "Collider"
	var cap := CapsuleShape3D.new()
	cap.radius = 0.72
	cap.height = 2.6
	col.shape = cap
	col.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	col.position = Vector3(0.0, 0.15, 0.0)
	add_child(col)

	model_root = Node3D.new()
	model_root.name = "Model"
	add_child(model_root)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	model_root.add_child(_body_pivot)

	var dorsal_mat := ForestMaterials.create_dragon_scale_material(Color(0.17, 0.22, 0.14), false)
	var belly_mat := ForestMaterials.create_dragon_scale_material(Color(0.32, 0.28, 0.19), true)
	var horn_mat := StandardMaterial3D.new()
	horn_mat.albedo_color = Color(0.16, 0.14, 0.11)
	horn_mat.roughness = 0.58
	horn_mat.metallic = 0.08
	var claw_mat := StandardMaterial3D.new()
	claw_mat.albedo_color = Color(0.24, 0.22, 0.18)
	claw_mat.roughness = 0.52
	var tooth_mat := StandardMaterial3D.new()
	tooth_mat.albedo_color = Color(0.76, 0.72, 0.62)
	tooth_mat.roughness = 0.42
	var eye_mat := StandardMaterial3D.new()
	eye_mat.albedo_color = Color(0.78, 0.56, 0.12)
	eye_mat.roughness = 0.22
	eye_mat.metallic = 0.15
	var membrane_mat := ForestMaterials.create_dragon_wing_membrane_material()
	_scale_mats = [dorsal_mat, belly_mat]

	# Torso (medium-sized realistic ribcage + hips, facing -Z)
	var chest := _make_part("Chest", _make_ellipsoid(0.54, 0.46, 0.92), dorsal_mat, Vector3(0.0, 0.04, -0.35), _body_pivot)
	_make_part("BellyPlate", _make_ellipsoid(0.42, 0.24, 0.85), belly_mat, Vector3(0.0, -0.26, -0.25), _body_pivot)
	_make_part("Pelvis", _make_ellipsoid(0.42, 0.36, 0.72), dorsal_mat, Vector3(0.0, -0.02, 0.68), _body_pivot)

	# Dorsal spine ridges
	for si in range(6):
		var sp := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.08, 0.22 - float(si) * 0.015, 0.20)
		sp.mesh = pm
		sp.position = Vector3(0.0, 0.46, -0.82 + float(si) * 0.32)
		sp.material_override = horn_mat
		_body_pivot.add_child(sp)

	# 3-segment articulated neck
	_neck_joints.clear()
	var neck_parent: Node3D = chest
	var neck_offsets := [Vector3(0.0, 0.16, -0.78), Vector3(0.0, 0.14, -0.40), Vector3(0.0, 0.12, -0.36)]
	var neck_rads := [0.27, 0.23, 0.19]
	for ni in range(3):
		var nj := Node3D.new()
		nj.name = "NeckJoint_%d" % ni
		nj.position = neck_offsets[ni]
		neck_parent.add_child(nj)
		_make_part("NeckSeg_%d" % ni, _make_ellipsoid(neck_rads[ni], neck_rads[ni] * 0.92, 0.34), dorsal_mat, Vector3(0.0, 0.03, -0.18), nj)
		_neck_joints.append(nj)
		neck_parent = nj

	# Sculpted reptilian head + snout + horns + eyes + hinged jaw + teeth
	_head_joint = Node3D.new()
	_head_joint.name = "HeadJoint"
	_head_joint.position = Vector3(0.0, 0.08, -0.34)
	neck_parent.add_child(_head_joint)

	_make_part("Cranium", _make_ellipsoid(0.24, 0.19, 0.32), dorsal_mat, Vector3(0.0, 0.04, -0.18), _head_joint)
	_make_part("UpperSnout", _make_ellipsoid(0.16, 0.12, 0.34), dorsal_mat, Vector3(0.0, 0.01, -0.46), _head_joint)

	for side in [-1.0, 1.0]:
		# Swept cranial horns
		var horn := MeshInstance3D.new()
		var hc := CylinderMesh.new()
		hc.top_radius = 0.008
		hc.bottom_radius = 0.048
		hc.height = 0.44
		hc.radial_segments = 8
		horn.mesh = hc
		horn.position = Vector3(side * 0.14, 0.18, 0.02)
		horn.rotation_degrees = Vector3(-52.0, side * -18.0, side * 14.0)
		horn.material_override = horn_mat
		_head_joint.add_child(horn)

		# Detailed amber eyes + dark pupil slit
		var eye := _make_part("Eye", _make_ellipsoid(0.048, 0.042, 0.048), eye_mat, Vector3(side * 0.16, 0.08, -0.28), _head_joint)
		var pupil := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.012, 0.056, 0.03)
		pupil.mesh = pbox
		pupil.position = Vector3(side * 0.025, 0.0, -0.02)
		pupil.material_override = horn_mat
		eye.add_child(pupil)

		# Upper conical fangs
		for ti in range(4):
			var tooth := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.014
			tc.bottom_radius = 0.001
			tc.height = 0.065 if ti == 0 else 0.045
			tc.radial_segments = 6
			tooth.mesh = tc
			tooth.position = Vector3(side * 0.10, -0.06, -0.34 - float(ti) * 0.11)
			tooth.material_override = tooth_mat
			_head_joint.add_child(tooth)

	_jaw_joint = Node3D.new()
	_jaw_joint.name = "JawJoint"
	_jaw_joint.position = Vector3(0.0, -0.06, -0.22)
	_head_joint.add_child(_jaw_joint)
	_make_part("LowerJaw", _make_ellipsoid(0.13, 0.07, 0.28), belly_mat, Vector3(0.0, -0.02, -0.24), _jaw_joint)
	for side in [-1.0, 1.0]:
		for ti in range(3):
			var lt := MeshInstance3D.new()
			var ltc := CylinderMesh.new()
			ltc.top_radius = 0.001
			ltc.bottom_radius = 0.012
			ltc.height = 0.045
			ltc.radial_segments = 6
			lt.mesh = ltc
			lt.position = Vector3(side * 0.085, 0.03, -0.16 - float(ti) * 0.10)
			lt.material_override = tooth_mat
			_jaw_joint.add_child(lt)

	# 4 articulated legs with claws
	_legs.clear()
	var leg_roots := [
		Vector3(-0.44, -0.18, -0.52),
		Vector3(0.44, -0.18, -0.52),
		Vector3(-0.38, -0.16, 0.62),
		Vector3(0.38, -0.16, 0.62),
	]
	for li in range(4):
		var lroot := Node3D.new()
		lroot.name = "Leg_%d" % li
		lroot.position = leg_roots[li]
		_body_pivot.add_child(lroot)
		_make_part("Thigh", _make_ellipsoid(0.14, 0.28, 0.16), dorsal_mat, Vector3(0.0, -0.20, 0.04), lroot).rotation_degrees.x = -22.0
		_make_part("Shin", _make_ellipsoid(0.10, 0.26, 0.11), dorsal_mat, Vector3(0.0, -0.52, -0.02), lroot).rotation_degrees.x = 18.0
		var foot := _make_part("Foot", _make_ellipsoid(0.13, 0.07, 0.18), dorsal_mat, Vector3(0.0, -0.74, -0.06), lroot)
		for ci in [-1, 0, 1]:
			var claw := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.002
			cm.bottom_radius = 0.022
			cm.height = 0.14
			cm.radial_segments = 6
			claw.mesh = cm
			claw.position = Vector3(float(ci) * 0.055, -0.02, -0.16)
			claw.rotation_degrees = Vector3(-75.0, 0.0, 0.0)
			claw.material_override = claw_mat
			foot.add_child(claw)
		_legs.append(lroot)

	# 5-segment tapering articulated tail
	_tail_joints.clear()
	var t_parent: Node3D = _body_pivot
	for ti in range(5):
		var tj := Node3D.new()
		tj.name = "TailJoint_%d" % ti
		tj.position = Vector3(0.0, -0.02, 1.05 if ti == 0 else 0.56)
		t_parent.add_child(tj)
		var r := lerpf(0.24, 0.06, float(ti) / 4.0)
		_make_part("TailSeg_%d" % ti, _make_ellipsoid(r, r * 0.88, 0.36), dorsal_mat, Vector3(0.0, 0.0, 0.28), tj)
		_tail_joints.append(tj)
		t_parent = tj

	# Twin articulated bat-like wings (~6.4m wingspan)
	for side in [-1.0, 1.0]:
		var sh := Node3D.new()
		sh.name = "WingShoulder_%s" % ("L" if side < 0.0 else "R")
		sh.position = Vector3(side * 0.42, 0.26, -0.42)
		_body_pivot.add_child(sh)

		var inner_spar := _make_part("InnerArm", _make_ellipsoid(0.72, 0.09, 0.11), dorsal_mat, Vector3(side * 0.68, 0.0, -0.05), sh)
		inner_spar.rotation_degrees.y = side * -10.0

		# Inner wing membrane
		var inner_mem := MeshInstance3D.new()
		inner_mem.mesh = _build_wing_membrane_quad(
			Vector3(0.0, 0.0, 0.0),
			Vector3(side * 1.35, 0.0, -0.22),
			Vector3(side * 1.15, -0.02, 1.25),
			Vector3(side * 0.05, -0.08, 0.95)
		)
		inner_mem.material_override = membrane_mat
		sh.add_child(inner_mem)

		var outer := Node3D.new()
		outer.name = "WingOuter"
		outer.position = Vector3(side * 1.35, 0.0, -0.22)
		sh.add_child(outer)

		var mid_spar := _make_part("OuterArm", _make_ellipsoid(0.95, 0.06, 0.08), dorsal_mat, Vector3(side * 0.90, 0.0, 0.08), outer)
		mid_spar.rotation_degrees.y = side * 12.0

		var outer_mem := MeshInstance3D.new()
		outer_mem.mesh = _build_wing_scalloped_fan(
			Vector3(0.0, 0.0, 0.0),
			Vector3(side * 1.72, 0.0, 0.34),
			Vector3(side * 1.48, -0.02, 1.38),
			Vector3(side * 0.72, -0.04, 1.18),
			Vector3(side * -0.18, -0.02, 1.42)
		)
		outer_mem.material_override = membrane_mat
		outer.add_child(outer_mem)

		# Finger spars across outer wing membrane
		for fi in range(3):
			var f_ang := 0.25 + float(fi) * 0.36
			var f_len := 1.45 - float(fi) * 0.22
			var f_spar := _make_part("FingerSpar_%d" % fi, _make_ellipsoid(f_len * 0.5, 0.025, 0.025), horn_mat, Vector3(side * cos(f_ang) * f_len * 0.5, -0.01, sin(f_ang) * f_len * 0.5), outer)
			f_spar.rotation_degrees.y = side * rad_to_deg(f_ang)

		if side < 0.0:
			_wing_l_shoulder = sh
			_wing_l_outer = outer
		else:
			_wing_r_shoulder = sh
			_wing_r_outer = outer


func _make_ellipsoid(rx: float, ry: float, rz: float) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	var arr := sm.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in range(verts.size()):
		verts[i] = Vector3(verts[i].x * rx, verts[i].y * ry, verts[i].z * rz)
		norms[i] = Vector3(norms[i].x / maxf(rx, 0.01), norms[i].y / maxf(ry, 0.01), norms[i].z / maxf(rz, 0.01)).normalized()
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


func _make_part(part_name: String, mesh_res: Mesh, mat: Material, pos: Vector3, parent_node: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh_res
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent_node.add_child(mi)
	return mi


func _build_wing_membrane_quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p1)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p0)
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(p2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(p3)
	st.generate_normals()
	return st.commit()


func _build_wing_scalloped_fan(root_p: Vector3, tip_p: Vector3, outer_t: Vector3, mid_scallop: Vector3, inner_t: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(root_p)
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(tip_p)
	st.set_uv(Vector2(0.85, 1.0)); st.add_vertex(outer_t)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(root_p)
	st.set_uv(Vector2(0.85, 1.0)); st.add_vertex(outer_t)
	st.set_uv(Vector2(0.45, 0.8)); st.add_vertex(mid_scallop)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(root_p)
	st.set_uv(Vector2(0.45, 0.8)); st.add_vertex(mid_scallop)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(inner_t)
	st.generate_normals()
	return st.commit()


func _build_hurtboxes() -> void:
	_hurtboxes.clear()
	_add_hurtbox("Torso", _body_pivot, Vector3(0.0, 0.05, 0.05), Vector3(1.55, 1.25, 2.55), "body")
	_add_hurtbox("Neck", _neck_joints[1] if _neck_joints.size() > 1 else _body_pivot, Vector3(0.0, 0.05, -0.20), Vector3(0.70, 0.65, 1.25), "body")
	_add_hurtbox("Head", _head_joint, Vector3(0.0, 0.02, -0.32), Vector3(0.75, 0.60, 0.98), "head")
	_add_hurtbox("WingL", _wing_l_shoulder, Vector3(-1.35, 0.0, 0.35), Vector3(2.6, 0.58, 1.55), "wing")
	_add_hurtbox("WingR", _wing_r_shoulder, Vector3(1.35, 0.0, 0.35), Vector3(2.6, 0.58, 1.55), "wing")
	_add_hurtbox("Tail", _tail_joints[1] if _tail_joints.size() > 1 else _body_pivot, Vector3(0.0, 0.0, 0.4), Vector3(0.65, 0.55, 1.85), "body")


func _add_hurtbox(hb_name: String, parent_node: Node3D, pos: Vector3, box_size: Vector3, part_tag: String) -> void:
	if not parent_node:
		return
	var area := Area3D.new()
	area.name = "Hurtbox_" + hb_name
	area.collision_layer = 8
	area.collision_mask = 0
	area.set_meta("dragon_owner", self)
	area.set_meta("hit_part", part_tag)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box_size
	cs.shape = b
	area.position = pos
	area.add_child(cs)
	parent_node.add_child(area)
	_hurtboxes.append(area)


func _build_health_bar() -> void:
	_health_bar_root = Node3D.new()
	_health_bar_root.name = "HealthBarRoot"
	_health_bar_root.position = Vector3(0.0, 1.75, 0.0)
	add_child(_health_bar_root)

	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(2.2, 0.14, 0.04)
	bg.mesh = bgm
	var bgmat := StandardMaterial3D.new()
	bgmat.albedo_color = Color(0.08, 0.06, 0.06)
	bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg.material_override = bgmat
	_health_bar_root.add_child(bg)

	_health_bar_fill = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(2.14, 0.10, 0.06)
	_health_bar_fill.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.86, 0.18, 0.16)
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_health_bar_fill.material_override = fmat
	_health_bar_root.add_child(_health_bar_fill)


func _setup_audio() -> void:
	_roar_audio = AudioStreamPlayer3D.new()
	_roar_audio.stream = ProceduralAudio.create_horror_ambience()
	_roar_audio.pitch_scale = 1.65
	_roar_audio.volume_db = -3.0
	add_child(_roar_audio)

	_wing_audio = AudioStreamPlayer3D.new()
	_wing_audio.stream = ProceduralAudio.create_dodge_whoosh()
	_wing_audio.pitch_scale = 0.58
	_wing_audio.volume_db = -8.0
	add_child(_wing_audio)

	_hit_audio = AudioStreamPlayer3D.new()
	_hit_audio.stream = ProceduralAudio.create_melee_hit(true)
	_hit_audio.pitch_scale = 0.78
	_hit_audio.volume_db = -2.0
	add_child(_hit_audio)

	_fire_audio = AudioStreamPlayer3D.new()
	_fire_audio.stream = ProceduralAudio.create_electrical_buzz()
	_fire_audio.pitch_scale = 0.65
	_fire_audio.volume_db = -6.0
	add_child(_fire_audio)

	_death_audio = AudioStreamPlayer3D.new()
	_death_audio.stream = ProceduralAudio.create_power_restore()
	_death_audio.pitch_scale = 0.42
	_death_audio.volume_db = -1.0
	add_child(_death_audio)


func _physics_process(delta: float) -> void:
	if not _active:
		return

	_update_fireballs(delta)

	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		if _hit_flash_timer <= 0.0:
			_set_hit_flash(false)

	if _hit_reaction_timer > 0.0:
		_hit_reaction_timer = maxf(0.0, _hit_reaction_timer - delta)

	if is_dead:
		_update_death_motion(delta)
		return

	# Authoritative 5s FLYING <-> 2s HOVERING state machine
	_total_elapsed += delta
	_phase_timer += delta
	if _cycle_phase == CyclePhase.FLYING:
		while _phase_timer >= FLY_DURATION:
			_phase_timer -= FLY_DURATION
			_cycle_phase = CyclePhase.HOVERING
			_hover_anchor = global_position
			cycle_phase_changed.emit("HOVERING", _total_elapsed)
			break
	elif _cycle_phase == CyclePhase.HOVERING:
		while _phase_timer >= HOVER_DURATION:
			_phase_timer -= HOVER_DURATION
			_cycle_phase = CyclePhase.FLYING
			cycle_phase_changed.emit("FLYING", _total_elapsed)
			break

	_anim_time += delta
	if _cycle_phase == CyclePhase.FLYING:
		_flight_path_t += delta * 0.46
		var next_pos := _eval_flight_position(_flight_path_t)
		var move_dir := (next_pos - global_position)
		global_position = global_position.lerp(next_pos, clampf(delta * 5.2, 0.0, 1.0))
		if move_dir.length() > 0.01:
			var target_yaw := atan2(-move_dir.x, -move_dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 4.2, 0.0, 1.0))
			var bank := clampf(sin(_flight_path_t * 1.4) * 0.34, -0.4, 0.4)
			_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, bank, clampf(delta * 4.0, 0.0, 1.0))
	elif _cycle_phase == CyclePhase.HOVERING:
		# Stay locked at _hover_anchor XZ with natural hovering wing-lift breathing
		var hover_pos := _hover_anchor + Vector3(0.0, sin(_anim_time * 3.8) * 0.14, 0.0)
		global_position = global_position.lerp(hover_pos, clampf(delta * 8.0, 0.0, 1.0))
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, 0.0, clampf(delta * 5.0, 0.0, 1.0))
		if _target_player and is_instance_valid(_target_player):
			var to_p := _target_player.global_position - global_position
			to_p.y = 0.0
			if to_p.length() > 0.2:
				var aim_yaw := atan2(-to_p.x, -to_p.z)
				rotation.y = lerp_angle(rotation.y, aim_yaw, clampf(delta * 3.6, 0.0, 1.0))

	_animate_dragon_limbs(delta)
	_update_attacks(delta)
	_orient_health_bar()


func _eval_flight_position(t: float) -> Vector3:
	# Smooth figure-8 orbit safely inside forest clearing (radius ~12.5m)
	var ox := sin(t) * 12.8
	var oz := sin(t * 2.0) * 6.8 + cos(t) * 5.5
	var oy := sin(t * 1.6) * 1.15 + 0.35
	return _flight_center + Vector3(ox, oy, oz)


func _animate_dragon_limbs(delta: float) -> void:
	var flap_speed := 6.6 if _cycle_phase == CyclePhase.FLYING else 9.2
	var flap_amp := 0.62 if _cycle_phase == CyclePhase.FLYING else 0.50
	var s := sin(_anim_time * flap_speed)
	var s_lag := sin(_anim_time * flap_speed - 0.72)
	var hit_dip := sin(clampf(_hit_reaction_timer / 0.45, 0.0, 1.0) * PI) * 0.35

	if _wing_l_shoulder and _wing_r_shoulder:
		_wing_l_shoulder.rotation.z = -(s * flap_amp + 0.12)
		_wing_r_shoulder.rotation.z = (s * flap_amp + 0.12)
	if _wing_l_outer and _wing_r_outer:
		_wing_l_outer.rotation.z = -(s_lag * 0.48)
		_wing_r_outer.rotation.z = (s_lag * 0.48)

	_wing_sound_timer -= delta
	if _wing_sound_timer <= 0.0:
		_wing_sound_timer = 0.85 if _cycle_phase == CyclePhase.FLYING else 0.66
		if _wing_audio and is_inside_tree():
			_wing_audio.pitch_scale = randf_range(0.52, 0.66)
			_wing_audio.play()

	# Body pitch adjusts with wing beat & hit stagger
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -s * 0.08 - hit_dip, clampf(delta * 8.0, 0.0, 1.0))

	# Natural sinuous tail wave
	for ti in range(_tail_joints.size()):
		var tj := _tail_joints[ti]
		tj.rotation.y = sin(_anim_time * 3.4 - float(ti) * 0.55) * (0.10 + float(ti) * 0.03)
		tj.rotation.x = cos(_anim_time * 3.0 - float(ti) * 0.5) * 0.07

	# Neck & head look naturally toward player when nearby
	var look_pitch := -0.06
	if _target_player and is_instance_valid(_target_player):
		var dy := (_target_player.global_position.y + 1.2) - global_position.y
		var dist := maxf(global_position.distance_to(_target_player.global_position), 2.0)
		look_pitch = clampf(atan2(dy, dist) * 0.45, -0.35, 0.25)
	for ni in range(_neck_joints.size()):
		_neck_joints[ni].rotation.x = sin(_anim_time * 2.4 + float(ni) * 0.4) * 0.05 + look_pitch * 0.28
	if _head_joint:
		_head_joint.rotation.x = look_pitch * 0.5 + hit_dip * 0.6
		_head_joint.rotation.y = sin(_anim_time * 1.7) * 0.10
	if _jaw_joint:
		var jaw_open := 0.16 + maxf(0.0, sin(_anim_time * 2.6)) * 0.22 + (0.28 if _hit_reaction_timer > 0.0 else 0.0)
		_jaw_joint.rotation.x = -jaw_open

	# Tuck legs in flight, slightly lower in hover
	var leg_tuck := -0.52 if _cycle_phase == CyclePhase.FLYING else -0.24
	for li in range(_legs.size()):
		_legs[li].rotation.x = leg_tuck + sin(_anim_time * 2.2 + float(li)) * 0.06


func _update_attacks(delta: float) -> void:
	if not _target_player or not is_instance_valid(_target_player):
		return
	_fireball_timer -= delta
	if _fireball_timer <= 0.0:
		_fireball_timer = FIREBALL_COOLDOWN
		_launch_fireball()


func _launch_fireball() -> void:
	if not _head_joint or not _target_player or not get_parent():
		return
	var start_pos := _head_joint.global_position - _head_joint.global_transform.basis.z * 0.5
	var target_pos := _target_player.global_position + Vector3(0.0, 1.15, 0.0)
	var dir := (target_pos - start_pos).normalized()

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.24
	sm.height = 0.48
	orb.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.48, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.08)
	mat.emission_energy_multiplier = 2.6
	orb.material_override = mat
	get_parent().add_child(orb)
	orb.global_position = start_pos

	if _fire_audio and is_inside_tree():
		_fire_audio.play()

	_fire_projectiles.append({
		"node": orb,
		"vel": dir * FIREBALL_SPEED,
		"life": 3.4,
	})


func _update_fireballs(delta: float) -> void:
	for i in range(_fire_projectiles.size() - 1, -1, -1):
		var fb: Dictionary = _fire_projectiles[i]
		var node: MeshInstance3D = fb["node"]
		if not is_instance_valid(node):
			_fire_projectiles.remove_at(i)
			continue
		fb["life"] -= delta
		node.global_position += fb["vel"] * delta
		if _target_player and is_instance_valid(_target_player):
			var hit_pt := _target_player.global_position + Vector3(0.0, 1.0, 0.0)
			if node.global_position.distance_to(hit_pt) < 1.15:
				var kb := (hit_pt - global_position).normalized() * 5.0
				player_hit.emit(FIREBALL_DAMAGE, kb)
				node.queue_free()
				_fire_projectiles.remove_at(i)
				continue
		if fb["life"] <= 0.0 or node.global_position.y <= _ground_y:
			node.queue_free()
			_fire_projectiles.remove_at(i)


func _clear_fireballs() -> void:
	for fb in _fire_projectiles:
		var n: Node = fb.get("node")
		if n and is_instance_valid(n):
			n.queue_free()
	_fire_projectiles.clear()


func take_damage(amount: int, _knockback: Vector3 = Vector3.ZERO, hit_part: String = "body") -> int:
	if is_dead or not _active:
		return 0
	var dmg := amount
	if hit_part == "head":
		dmg = int(round(float(amount) * 1.35))
	elif hit_part == "wing":
		dmg = int(round(float(amount) * 0.90))
	hp = maxi(0, hp - dmg)
	_hit_reaction_timer = 0.45
	_hit_flash_timer = 0.16
	_set_hit_flash(true)
	_spawn_dragon_ember_burst(global_position + Vector3(0, 1.2, 0), 8, Color(1.0, 0.42, 0.14))
	if _hit_audio and is_inside_tree():
		_hit_audio.play()
	_update_health_bar()
	hp_changed.emit(hp, MAX_HP)

	var new_phase := 1
	if hp <= 100:
		new_phase = 3
	elif hp <= 200:
		new_phase = 2
	if new_phase != current_phase:
		current_phase = new_phase
		phase_changed.emit(current_phase)

	if hp <= 0:
		_trigger_death()
	return dmg


func _set_hit_flash(flash_on: bool) -> void:
	for m in _scale_mats:
		if m:
			m.emission_enabled = flash_on
			m.emission = Color(0.95, 0.25, 0.15)
			m.emission_energy_multiplier = 0.65 if flash_on else 0.0


func _update_health_bar() -> void:
	if _health_bar_fill:
		var ratio := clampf(float(hp) / float(MAX_HP), 0.0, 1.0)
		_health_bar_fill.scale.x = maxf(0.01, ratio)
		_health_bar_fill.position.x = -(1.0 - ratio) * 1.07


func _orient_health_bar() -> void:
	if _health_bar_root and get_viewport():
		var cam := get_viewport().get_camera_3d()
		if cam:
			_health_bar_root.look_at(cam.global_position, Vector3.UP)


func _trigger_death() -> void:
	is_dead = true
	_cycle_phase = CyclePhase.DEAD
	_clear_fireballs()
	_spawn_dragon_ember_burst(global_position + Vector3(0, 1.5, 0), 22, Color(1.0, 0.28, 0.10))
	_set_hit_flash(false)
	for hb in _hurtboxes:
		if is_instance_valid(hb):
			hb.monitoring = false
			hb.monitorable = false
	if _health_bar_root:
		_health_bar_root.visible = false
	if _death_audio and is_inside_tree():
		_death_audio.play()
	cycle_phase_changed.emit("DEAD", _total_elapsed)
	died.emit()


func _spawn_dragon_ember_burst(pos: Vector3, count: int, col: Color) -> void:
	if not is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = mini(count, 10) if OS.has_feature("mobile") else count
	p.lifetime = 0.65
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 6.0
	p.gravity = Vector3(0.0, -3.5, 0.0)
	var bm := BoxMesh.new(); bm.size = Vector3(0.09, 0.09, 0.09)
	var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col; mat.emission_enabled = true; mat.emission = col
	bm.material = mat; p.mesh = bm
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)


func _update_death_motion(delta: float) -> void:
	_death_anim_t += delta
	var target_y := _ground_y + 0.55
	if global_position.y > target_y:
		global_position.y = maxf(target_y, global_position.y - delta * 6.5)
	_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, deg_to_rad(24.0), clampf(delta * 4.5, 0.0, 1.0))
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, deg_to_rad(-10.0), clampf(delta * 4.5, 0.0, 1.0))
	if _wing_l_shoulder and _wing_r_shoulder:
		_wing_l_shoulder.rotation.z = lerpf(_wing_l_shoulder.rotation.z, 0.72, clampf(delta * 4.0, 0.0, 1.0))
		_wing_r_shoulder.rotation.z = lerpf(_wing_r_shoulder.rotation.z, -0.72, clampf(delta * 4.0, 0.0, 1.0))
	for nj in _neck_joints:
		nj.rotation.x = lerpf(nj.rotation.x, -0.22, clampf(delta * 3.5, 0.0, 1.0))
	if _jaw_joint:
		_jaw_joint.rotation.x = lerpf(_jaw_joint.rotation.x, -0.28, clampf(delta * 3.0, 0.0, 1.0))
