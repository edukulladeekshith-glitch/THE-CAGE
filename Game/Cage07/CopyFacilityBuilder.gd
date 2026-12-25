class_name CopyFacilityBuilder
extends RefCounted

const Mats = preload("res://Game/Cage07/CopyMaterials.gd")

static var _glb_cache: Dictionary = {}


static func clear_cache() -> void:
	_glb_cache.clear()


static func _glb(path: String) -> PackedScene:
	if _glb_cache.has(path):
		return _glb_cache[path] as PackedScene
	var ps := load(path) as PackedScene
	_glb_cache[path] = ps
	return ps


static func _box(p: Node3D, n: String, pos: Vector3, sz: Vector3, mat: Material, col: bool = true) -> Node3D:
	var r: Node3D = StaticBody3D.new() if col else Node3D.new()
	r.name = n; r.position = pos; p.add_child(r)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz
	mi.mesh = bm; mi.material_override = mat; r.add_child(mi)
	if col:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = sz; cs.shape = bs; r.add_child(cs)
	return r


static func _mount(p: Node3D, ps: PackedScene, n: String, pos: Vector3, yaw: float = 0.0, col_sz: Vector3 = Vector3.ZERO, col_off: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var r: Node3D = StaticBody3D.new() if col_sz != Vector3.ZERO else Node3D.new()
	r.name = n; r.position = pos; r.rotation_degrees.y = yaw; p.add_child(r)
	var inst := ps.instantiate() as Node3D; inst.scale = scl; r.add_child(inst)
	if col_sz != Vector3.ZERO:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = col_sz; cs.shape = bs; cs.position = col_off; r.add_child(cs)
	return r


static func _doorway(p: Node3D, n: String, center: Vector3, span: float, h: float, hole_w: float, hole_h: float, thick: float, mat: Material, along_x: bool) -> void:
	var side_w := maxf(0.25, (span - hole_w) * 0.5)
	var off := (hole_w + side_w) * 0.5
	var top_h := maxf(0.25, h - hole_h)
	var frame_scl := Vector3(hole_w / 3.2, hole_h / 2.8, maxf(0.85, (thick + 0.14) / 0.58))
	if along_x:
		_box(p, n + "_L", center + Vector3(-off, h * 0.5, 0.0), Vector3(side_w, h, thick), mat, true)
		_box(p, n + "_R", center + Vector3(off, h * 0.5, 0.0), Vector3(side_w, h, thick), mat, true)
		_box(p, n + "_Top", center + Vector3(0.0, hole_h + top_h * 0.5, 0.0), Vector3(hole_w, top_h, thick), mat, true)
		_mount(p, _glb("res://Game/Cage06/Assets/Models/security_door_frame.glb"), n + "_Frame", center, 0.0, Vector3.ZERO, Vector3.ZERO, frame_scl)
	else:
		_box(p, n + "_L", center + Vector3(0.0, h * 0.5, -off), Vector3(thick, h, side_w), mat, true)
		_box(p, n + "_R", center + Vector3(0.0, h * 0.5, off), Vector3(thick, h, side_w), mat, true)
		_box(p, n + "_Top", center + Vector3(0.0, hole_h + top_h * 0.5, 0.0), Vector3(thick, top_h, hole_w), mat, true)
		_mount(p, _glb("res://Game/Cage06/Assets/Models/security_door_frame.glb"), n + "_Frame", center, 90.0, Vector3.ZERO, Vector3.ZERO, frame_scl)


static func _glass_partition(p: Node3D, n: String, center: Vector3, len_z: float, wall_m: Material, glass_m: Material) -> void:
	_box(p, n + "_Knee", center + Vector3(0.0, 0.5, 0.0), Vector3(0.24, 1.0, len_z), wall_m, true)
	_box(p, n + "_Header", center + Vector3(0.0, 3.45, 0.0), Vector3(0.24, 1.1, len_z), wall_m, true)
	_box(p, n + "_Glass", center + Vector3(0.0, 1.95, 0.0), Vector3(0.05, 1.9, len_z - 0.1), glass_m, true)


static func _interact(p: Node3D, n: String, iid: String, prompt: String, pos: Vector3, sz: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = n; sb.position = pos; sb.rotation_degrees.y = yaw
	sb.collision_layer = 2; sb.collision_mask = 0
	sb.add_to_group("cage07_interactable")
	sb.set_meta("interact_id", iid); sb.set_meta("prompt", prompt)
	p.add_child(sb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = sz
	cs.shape = bs; cs.position.y = sz.y * 0.5; sb.add_child(cs)
	return sb


static func _beacon(p: Node3D, txt: String, pos: Vector3, col: Color, rng: float = 2.6, energy: float = 1.05) -> void:
	var lbl := Label3D.new(); lbl.text = txt; lbl.position = pos; lbl.font_size = 24; lbl.pixel_size = 0.0036
	lbl.modulate = col; lbl.outline_size = 6; lbl.outline_modulate = Color(0.02, 0.03, 0.05, 0.92)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; p.add_child(lbl)
	var ol := OmniLight3D.new(); ol.position = pos + Vector3(0.0, 0.15, 0.2); ol.light_color = col
	ol.omni_range = rng; ol.light_energy = energy; ol.omni_attenuation = 1.4; p.add_child(ol)


static func _sign(p: Node3D, txt: String, pos: Vector3, yaw: float, col: Color) -> void:
	var root := Node3D.new(); root.position = pos; root.rotation_degrees.y = yaw; p.add_child(root)
	var plate_m := StandardMaterial3D.new()
	plate_m.albedo_color = Color(0.04, 0.05, 0.07)
	plate_m.roughness = 0.92
	plate_m.metallic = 0.05
	_box(root, "Plate", Vector3(0, 0, -0.02), Vector3(2.45, 0.38, 0.04), plate_m, false)
	var lbl := Label3D.new(); lbl.text = txt; lbl.position = Vector3(0, 0, 0.02); lbl.font_size = 32; lbl.modulate = col; lbl.pixel_size = 0.0036
	lbl.outline_size = 4; lbl.outline_modulate = Color(0.01, 0.02, 0.03, 0.95)
	root.add_child(lbl)


static func _lamp(p: Node3D, pos: Vector3, col: Color, energy: float, rng: float, shadow: bool = false) -> OmniLight3D:
	_box(p, "LampBody", pos + Vector3(0, 0.04, 0), Vector3(1.3, 0.08, 0.36), Mats.make_metal(Color(0.18, 0.21, 0.25)), false)
	_box(p, "LampEmit", pos, Vector3(1.15, 0.02, 0.26), Mats.make_emissive(col, 2.0), false)
	var ol := OmniLight3D.new(); ol.position = pos + Vector3(0, -0.45, 0)
	ol.light_color = col; ol.light_energy = energy; ol.omni_range = rng; ol.omni_attenuation = 1.2
	ol.shadow_enabled = shadow
	p.add_child(ol)
	return ol


static func _locker(p: Node3D, lid: String, pos: Vector3, yaw: float) -> void:
	_mount(p, _glb("res://Game/Cage06/Assets/Models/industrial_locker.glb"), lid + "_Mesh", pos, yaw, Vector3(1.88, 2.10, 0.58), Vector3(0.0, 1.05, 0.0))
	var sb := _interact(p, lid, "hide_" + lid, "HIDE IN LOCKER [E]", pos, Vector3(2.05, 2.20, 0.95), yaw)
	sb.set_meta("locker_id", lid)
	var rad := deg_to_rad(yaw)
	sb.set_meta("hide_pos", pos + Vector3(sin(rad) * 0.12, 0.15, cos(rad) * 0.12))
	sb.set_meta("exit_pos", pos + Vector3(sin(rad) * 1.15, 0.20, cos(rad) * 1.15))


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "Cage07_DuplicationFacility"
	parent.add_child(root)

	# Distinct Clinical White & Cool Slate Visual Identity
	var wall_m := Mats.make_concrete(Color(0.76, 0.80, 0.85), 0.42)
	var floor_m := Mats.make_floor(Color(0.68, 0.73, 0.78), 0.5)
	floor_m.roughness = 0.36
	var steel_m := Mats.make_metal(Color(0.32, 0.37, 0.42), 0.88, 0.28)
	var glass_m := Mats.make_glass(Color(0.55, 0.85, 0.95, 0.26))
	var paper_m := Mats.make_paper(Color(0.92, 0.94, 0.98))

	_box(root, "LabFloor", Vector3(0.0, -0.2, 0.0), Vector3(36.0, 0.4, 36.0), floor_m, true)
	_box(root, "LabCeiling", Vector3(0.0, 4.2, 0.0), Vector3(36.0, 0.4, 36.0), wall_m, true)

	# Outer Perimeter
	_box(root, "Outer_W", Vector3(-17.5, 2.0, 0.0), Vector3(0.4, 4.0, 36.0), wall_m, true)
	_box(root, "Outer_E", Vector3(17.5, 2.0, 0.0), Vector3(0.4, 4.0, 36.0), wall_m, true)
	_box(root, "Outer_S", Vector3(0.0, 2.0, 17.5), Vector3(36.0, 4.0, 0.4), wall_m, true)
	_box(root, "Outer_N", Vector3(0.0, 2.0, -17.5), Vector3(36.0, 4.0, 0.4), wall_m, true)

	# Area 1: Facility Entrance (Z = 10..17.5)
	_box(root, "Ent_W", Vector3(-4.5, 2.0, 13.75), Vector3(0.4, 4.0, 7.5), wall_m, true)
	_box(root, "Ent_E", Vector3(4.5, 2.0, 13.75), Vector3(0.4, 4.0, 7.5), wall_m, true)
	_doorway(root, "EntAirlock", Vector3(0.0, 0.0, 10.0), 9.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	_sign(root, "PROJECT MIRROR // DUPLICATION RESEARCH", Vector3(0.0, 3.42, 10.26), 0.0, Color(0.32, 0.88, 1.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "EntReceptionDesk", Vector3(2.8, 0.0, 14.2), -90.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "EntCheckInMon", Vector3(2.8, 0.81, 14.2), -90.0)

	# Area 2: Main Research Corridor (X = -4.5..4.5, Z = -12..10) with Observation Glass Sightlines
	_sign(root, "<- OBSERVATION   |   EXPERIMENT LAB ->", Vector3(0.0, 3.42, 5.5), 0.0, Color(0.45, 0.90, 1.0))
	_sign(root, "<- RECORDS ARCHIVE   |   DUPLICATION ->", Vector3(0.0, 3.42, -6.0), 0.0, Color(0.45, 0.90, 1.0))
	_sign(root, "EMERGENCY SHUTDOWN // NORTH EXIT", Vector3(0.0, 3.42, -11.22), 0.0, Color(0.98, 0.74, 0.32))
	# Live planar mirror using SubViewport camera facing +X into corridor
	var m_vp := SubViewport.new(); m_vp.name = "MirrorViewport"; m_vp.size = Vector2i(384, 384)
	m_vp.msaa_3d = Viewport.MSAA_DISABLED; m_vp.positional_shadow_atlas_size = 0
	m_vp.render_target_update_mode = SubViewport.UPDATE_ONCE; root.add_child(m_vp)
	var m_cam := Camera3D.new(); m_cam.fov = 62.0; m_vp.add_child(m_cam)
	m_cam.look_at_from_position(Vector3(-4.18, 1.55, 9.2), Vector3(0.5, 1.45, 9.2))
	var m_mat := StandardMaterial3D.new(); m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.albedo_texture = m_vp.get_texture(); m_mat.uv1_scale = Vector3(-1.0, 1.0, 1.0)
	m_mat.albedo_color = Color(0.86, 0.94, 1.0)
	var mirror_mi := MeshInstance3D.new(); mirror_mi.name = "CorridorMirror"; mirror_mi.position = Vector3(-4.26, 1.65, 9.2)
	mirror_mi.rotation_degrees.y = 90.0
	var mirror_qm := QuadMesh.new(); mirror_qm.size = Vector2(1.8, 1.9); mirror_mi.mesh = mirror_qm
	mirror_mi.material_override = m_mat; root.add_child(mirror_mi)
	_box(root, "CorridorMirrorFrame", Vector3(-4.28, 1.65, 9.2), Vector3(0.04, 2.0, 1.92), steel_m, false)
	_doorway(root, "ObsDoor", Vector3(-4.5, 0.0, 6.5), 7.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_glass_partition(root, "ObsCorridorGlass", Vector3(-4.5, 0.0, 0.5), 5.0, wall_m, glass_m)
	_doorway(root, "LabDoor", Vector3(4.5, 0.0, 6.5), 7.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_glass_partition(root, "LabCorridorGlass", Vector3(4.5, 0.0, 0.5), 5.0, wall_m, glass_m)
	_doorway(root, "ArcNorthDoor", Vector3(-4.5, 0.0, -6.0), 8.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_doorway(root, "DupNorthDoor", Vector3(4.5, 0.0, -6.0), 8.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)

	# Wing Dividers
	_box(root, "Wing_W_S", Vector3(-11.0, 2.0, 10.0), Vector3(13.0, 4.0, 0.4), wall_m, true)
	_box(root, "Wing_E_S", Vector3(11.0, 2.0, 10.0), Vector3(13.0, 4.0, 0.4), wall_m, true)
	_doorway(root, "WestPassage", Vector3(-11.0, 0.0, -1.5), 13.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	_doorway(root, "EastPassage", Vector3(11.0, 0.0, -1.5), 13.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	_box(root, "Wing_W_N", Vector3(-11.0, 2.0, -11.5), Vector3(13.0, 4.0, 0.4), wall_m, true)
	_box(root, "Wing_E_N", Vector3(11.0, 2.0, -11.5), Vector3(13.0, 4.0, 0.4), wall_m, true)

	# Area 7 & 8: Emergency Shutdown Room (Z = -11.5) & Exit Corridor (Z = -17.5..-11.5)
	_doorway(root, "ExitBulkhead", Vector3(0.0, 0.0, -11.5), 9.0, 4.0, 3.2, 2.8, 0.4, wall_m, true)
	_box(root, "Exit_W", Vector3(-4.5, 2.0, -14.5), Vector3(0.4, 4.0, 6.0), wall_m, true)
	_box(root, "Exit_E", Vector3(4.5, 2.0, -14.5), Vector3(0.4, 4.0, 6.0), wall_m, true)
	var door_mat := Mats.make_metal(Color(0.24, 0.28, 0.34), 0.72, 0.52)
	var exit_door := _box(root, "ExitDoor7", Vector3(0.0, 1.4, -11.5), Vector3(3.1, 2.75, 0.22), door_mat, true)
	for ry in [-0.95, 0.0, 0.95]:
		_box(exit_door, "BlastRib_%d" % int((ry + 1.0) * 10), Vector3(0.0, ry, 0.12), Vector3(2.9, 0.12, 0.05), steel_m, false)
	_box(exit_door, "BlastSeam", Vector3(0.0, 0.0, 0.12), Vector3(0.08, 2.65, 0.05), Mats.make_metal(Color(0.14, 0.17, 0.21), 0.8, 0.4), false)

	# Area 3: Observation Room (SW)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "ObsDesk", Vector3(-10.5, 0.0, 4.5), 90.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "ObsMons", Vector3(-10.5, 0.81, 4.5), 90.0)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/research_analyzer.glb"), "ObsAnalyzer", Vector3(-10.5, 0.81, 5.2), 90.0)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/office_chair.glb"), "ObsChair", Vector3(-9.5, 0.0, 4.5), -90.0, Vector3(0.54, 0.95, 0.54), Vector3(0.0, 0.475, 0.0))
	_locker(root, "Locker_Obs7", Vector3(-16.2, 0.0, 7.8), 90.0)

	# Area 4: Experiment Laboratory (SE) + Record 1
	_mount(root, _glb("res://Game/Cage06/Assets/Models/medical_bed.glb"), "LabBedA", Vector3(11.5, 0.0, 5.2), 0.0, Vector3(0.86, 0.92, 2.02), Vector3(0.0, 0.46, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/medical_bed.glb"), "LabBedB", Vector3(11.5, 0.0, 1.8), 0.0, Vector3(0.86, 0.92, 2.02), Vector3(0.0, 0.46, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "LabDesk", Vector3(14.5, 0.0, 2.5), -90.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/research_analyzer.glb"), "LabAnalyzer", Vector3(14.5, 0.81, 3.0), -90.0)
	var rec1 := _interact(root, "Record_1", "record_1", "COLLECT RECORD I [E]", Vector3(14.5, 0.0, 2.1), Vector3(1.05, 1.95, 1.05), -90.0)
	var rec1_m := _box(rec1, "Folder1", Vector3(0.0, 0.85, 0.0), Vector3(0.36, 0.05, 0.26), paper_m, false)
	_beacon(rec1, "RECORD I", Vector3(0.0, 1.45, 0.0), Color(0.36, 0.92, 1.0), 2.5, 1.05)
	_locker(root, "Locker_Lab7", Vector3(16.2, 0.0, 8.2), -90.0)

	# Area 5: Records Archive (NW) + Record 2 + Shelving dressing
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "ArchiveDesk7", Vector3(-11.0, 0.0, -6.5), 0.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "ArchiveMon7", Vector3(-10.3, 0.81, -6.5), 0.0)
	var rec2 := _interact(root, "Record_2", "record_2", "COLLECT RECORD II [E]", Vector3(-11.0, 0.0, -6.5), Vector3(1.05, 1.95, 1.05), 0.0)
	var rec2_m := _box(rec2, "Folder2", Vector3(0.0, 0.85, 0.0), Vector3(0.36, 0.05, 0.26), paper_m, false)
	_beacon(rec2, "RECORD II", Vector3(0.0, 1.45, 0.0), Color(0.36, 0.92, 1.0), 2.5, 1.05)
	_locker(root, "Locker_Arc7", Vector3(-16.2, 0.0, -9.8), 90.0)
	# Open-frame Archive Shelving with paper folders instead of solid blocks
	for sy in [0.45, 1.05, 1.65]:
		_box(root, "ArcShelfN_%d" % int(sy * 10), Vector3(-11.0, sy, -10.8), Vector3(3.0, 0.05, 0.65), steel_m, false)
		_box(root, "ArcFolderN_%d" % int(sy * 10), Vector3(-11.4, sy + 0.09, -10.8), Vector3(0.6, 0.14, 0.35), paper_m, false)
	for sx in [-12.45, -9.55]:
		_box(root, "ArcPostN_%d" % int(abs(sx)), Vector3(sx, 1.0, -10.8), Vector3(0.08, 2.0, 0.65), steel_m, true)
	_box(root, "EntVent_E", Vector3(4.25, 2.9, 13.8), Vector3(0.10, 0.55, 1.4), steel_m, false)
	_box(root, "EntBench_W", Vector3(-3.8, 0.25, 14.5), Vector3(0.7, 0.5, 2.2), steel_m, true)

	# Architectural Corridor Ribs, Overhead Coolant Pipes & Cable Trays (placed on solid piers, clear of doorways)
	for rz in [-10.4, -1.7, 2.8, 9.6]:
		_box(root, "CorridorRib_W_%d" % int(abs(rz * 10)), Vector3(-4.24, 2.0, rz), Vector3(0.18, 4.0, 0.26), steel_m, false)
		_box(root, "CorridorRib_E_%d" % int(abs(rz * 10)), Vector3(4.24, 2.0, rz), Vector3(0.18, 4.0, 0.26), steel_m, false)
		_box(root, "CeilingBeam_%d" % int(abs(rz * 10)), Vector3(0.0, 3.86, rz), Vector3(8.5, 0.24, 0.26), steel_m, false)
	var pipe_mat := Mats.make_metal(Color(0.24, 0.30, 0.36), 0.78, 0.34)
	for px in [-3.4, 3.4]:
		var pipe := MeshInstance3D.new(); var pcm := CylinderMesh.new()
		pcm.top_radius = 0.08; pcm.bottom_radius = 0.08; pcm.height = 21.1
		pipe.mesh = pcm; pipe.material_override = pipe_mat
		pipe.position = Vector3(px, 3.68, -0.75); pipe.rotation_degrees.x = 90.0
		root.add_child(pipe)
	_box(root, "CorridorCableTray", Vector3(0.0, 3.74, -0.75), Vector3(0.55, 0.06, 21.1), steel_m, false)
	_box(root, "HazardStrip_N", Vector3(0.0, 0.005, -10.4), Vector3(3.2, 0.01, 0.22), Mats.make_emissive(Color(0.85, 0.45, 0.14), 0.8), false)

	# Area 6: Duplication Chamber (NE) — Twin Pods + Record 3
	_mount(root, _glb("res://Game/Cage06/Assets/Models/cryo_pod.glb"), "DupPod_Original", Vector3(10.0, 0.0, -9.2), 0.0, Vector3(1.15, 2.7, 1.15), Vector3(0.0, 1.35, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/cryo_pod.glb"), "DupPod_Copy", Vector3(13.2, 0.0, -9.2), 18.0, Vector3(1.15, 2.7, 1.15), Vector3(0.0, 1.35, 0.0))
	for pod_ring in [[Vector3(10.0, 0.02, -9.2), Color(0.32, 0.88, 1.0)], [Vector3(13.2, 0.02, -9.2), Color(0.95, 0.42, 0.28)]]:
		var pr := MeshInstance3D.new(); var prm := CylinderMesh.new()
		prm.top_radius = 0.92; prm.bottom_radius = 0.92; prm.height = 0.03
		pr.mesh = prm; pr.material_override = Mats.make_emissive(pod_ring[1], 1.5); pr.position = pod_ring[0]
		root.add_child(pr)
	_box(root, "PodStandA", Vector3(10.0, 2.82, -9.2), Vector3(0.08, 0.26, 0.08), steel_m, false)
	_sign(root, "POD A // ORIGINAL?", Vector3(10.0, 2.95, -9.2), 0.0, Color(0.55, 0.92, 1.0))
	_box(root, "PodStandB", Vector3(13.2, 2.82, -9.2), Vector3(0.08, 0.26, 0.08), steel_m, false)
	_sign(root, "POD B // COPY?", Vector3(13.2, 2.95, -9.2), 18.0, Color(0.98, 0.56, 0.38))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/machinery_generator.glb"), "DupCondenser", Vector3(15.6, 0.0, -4.2), -90.0, Vector3(1.80, 1.65, 1.15), Vector3(0.0, 0.825, 0.0))
	var rec3 := _interact(root, "Record_3", "record_3", "COLLECT RECORD III [E]", Vector3(11.6, 0.0, -6.2), Vector3(1.05, 1.95, 1.05), 0.0)
	_box(rec3, "Stand3", Vector3(0.0, 0.45, 0.0), Vector3(0.55, 0.9, 0.55), steel_m, false)
	var rec3_m := _box(rec3, "Folder3", Vector3(0.0, 0.93, 0.0), Vector3(0.36, 0.05, 0.26), paper_m, false)
	_beacon(rec3, "RECORD III", Vector3(0.0, 1.50, 0.0), Color(0.36, 0.92, 1.0), 2.5, 1.05)

	# Area 7: Emergency Shutdown Console + Area 8: Exit Trigger
	var sd_btn := _interact(root, "ShutdownLever", "shutdown_lever", "ACTIVATE EMERGENCY SHUTDOWN [E]", Vector3(2.0, 0.0, -10.8), Vector3(1.05, 1.95, 1.05), 0.0)
	_box(sd_btn, "Console", Vector3(0.0, 0.52, 0.0), Vector3(0.62, 1.04, 0.44), steel_m, false)
	_box(sd_btn, "ConsoleTop", Vector3(0.0, 1.06, 0.04), Vector3(0.68, 0.08, 0.50), Mats.make_metal(Color(0.20, 0.24, 0.28), 0.7, 0.45), false)
	_mount(sd_btn, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "ShutdownMonitor", Vector3(-0.14, 1.10, -0.04), 0.0, Vector3.ZERO, Vector3.ZERO, Vector3(0.55, 0.55, 0.55))
	_box(sd_btn, "LeverArm", Vector3(0.20, 1.24, 0.05), Vector3(0.06, 0.28, 0.06), Mats.make_emissive(Color(0.98, 0.65, 0.22), 1.4), false)
	var sd_led := _box(sd_btn, "ShutdownLED", Vector3(0.20, 1.08, 0.24), Vector3(0.22, 0.07, 0.04), Mats.make_emissive(Color(1.0, 0.26, 0.22), 2.2), false)
	_beacon(sd_btn, "EMERGENCY SHUTDOWN", Vector3(0.0, 1.72, 0.14), Color(1.0, 0.68, 0.28), 2.8, 1.1)

	var exit_zone := Area3D.new(); exit_zone.name = "ExitZone"; exit_zone.position = Vector3(0.0, 1.0, -15.6)
	exit_zone.collision_layer = 0; exit_zone.collision_mask = 1; root.add_child(exit_zone)
	var ez_cs := CollisionShape3D.new(); var ez_bs := BoxShape3D.new(); ez_bs.size = Vector3(4.0, 2.5, 2.5); ez_cs.shape = ez_bs; exit_zone.add_child(ez_cs)

	# Clinical White / Cyan Laboratory Lighting
	var lights: Array[OmniLight3D] = []
	lights.append(_lamp(root, Vector3(0.0, 3.96, 13.8), Color(0.86, 0.94, 1.0), 2.4, 12.0, false))
	lights.append(_lamp(root, Vector3(0.0, 3.96, 4.0), Color(0.84, 0.93, 1.0), 2.2, 14.0, false))
	var corr_spot := SpotLight3D.new()
	corr_spot.name = "CorridorShadowSpot"
	corr_spot.position = Vector3(0.0, 3.85, 4.0)
	corr_spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	corr_spot.light_color = Color(0.86, 0.94, 1.0)
	corr_spot.light_energy = 1.6
	corr_spot.spot_range = 14.0
	corr_spot.spot_angle = 68.0
	corr_spot.shadow_enabled = true
	root.add_child(corr_spot)
	var flicker_lamp := _lamp(root, Vector3(0.0, 3.96, -6.0), Color(0.76, 0.92, 1.0), 2.5, 14.0, false)
	lights.append(flicker_lamp)
	lights.append(_lamp(root, Vector3(-11.0, 3.96, 4.0), Color(0.80, 0.92, 1.0), 2.3, 13.0, false))
	lights.append(_lamp(root, Vector3(11.0, 3.96, 4.0), Color(0.82, 0.95, 1.0), 2.4, 13.0, true))
	lights.append(_lamp(root, Vector3(-11.0, 3.96, -6.5), Color(0.78, 0.90, 1.0), 2.2, 13.0, false))
	lights.append(_lamp(root, Vector3(11.6, 3.96, -7.0), Color(0.55, 0.88, 1.0), 2.6, 14.0, false))

	var probe := ReflectionProbe.new(); probe.name = "CopyLabProbe"; probe.position = Vector3(0.0, 2.0, 0.0)
	probe.size = Vector3(38.0, 6.0, 38.0); probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.intensity = 0.85
	root.add_child(probe)

	return {
		"root": root,
		"spawn": Vector3(0.0, 0.25, 14.8),
		"rec_meshes": {"record_1": rec1_m, "record_2": rec2_m, "record_3": rec3_m},
		"sd_led": sd_led,
		"exit_door": exit_door,
		"exit_zone": exit_zone,
		"flicker_lamp": flicker_lamp,
		"mirror_vp": m_vp,
		"lights": lights,
	}
