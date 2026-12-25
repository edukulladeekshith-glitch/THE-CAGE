class_name FacilityWorldBuilder
extends RefCounted

const Mats = preload("res://Game/Cage06/Core/LockdownMaterials.gd")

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
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = sz; cs.shape = bs; r.add_child(cs)
	return r


static func _cyl(p: Node3D, n: String, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = n; mi.position = pos; mi.rotation_degrees = rot_deg
	var cm := CylinderMesh.new(); cm.top_radius = r_top; cm.bottom_radius = r_bot; cm.height = h; cm.radial_segments = 12
	mi.mesh = cm; mi.material_override = mat; p.add_child(mi)
	return mi


static func _mount(p: Node3D, ps: PackedScene, n: String, pos: Vector3, yaw: float = 0.0, col_sz: Vector3 = Vector3.ZERO, col_off: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var r: Node3D = StaticBody3D.new() if col_sz != Vector3.ZERO else Node3D.new()
	r.name = n; r.position = pos; r.rotation_degrees.y = yaw; p.add_child(r)
	var inst := ps.instantiate() as Node3D; inst.scale = scl; r.add_child(inst)
	if col_sz != Vector3.ZERO:
		var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = col_sz; cs.shape = bs; cs.position = col_off; r.add_child(cs)
	return r


static func _doorway(p: Node3D, n: String, center: Vector3, span: float, h: float, hole_w: float, hole_h: float, thick: float, mat: Material, along_x: bool) -> void:
	var side_w := maxf(0.25, (span - hole_w) * 0.5)
	var off := (hole_w + side_w) * 0.5
	var top_h := maxf(0.25, h - hole_h)
	var fs := Vector3(hole_w / 3.2, hole_h / 2.8, maxf(0.85, (thick + 0.14) / 0.58))
	if along_x:
		_box(p, n + "_L", center + Vector3(-off, h * 0.5, 0.0), Vector3(side_w, h, thick), mat, true)
		_box(p, n + "_R", center + Vector3(off, h * 0.5, 0.0), Vector3(side_w, h, thick), mat, true)
		_box(p, n + "_Top", center + Vector3(0.0, hole_h + top_h * 0.5, 0.0), Vector3(hole_w, top_h, thick), mat, true)
		_mount(p, _glb("res://Game/Cage06/Assets/Models/security_door_frame.glb"), n + "_Frame", center, 0.0, Vector3.ZERO, Vector3.ZERO, fs)
	else:
		_box(p, n + "_L", center + Vector3(0.0, h * 0.5, -off), Vector3(thick, h, side_w), mat, true)
		_box(p, n + "_R", center + Vector3(0.0, h * 0.5, off), Vector3(thick, h, side_w), mat, true)
		_box(p, n + "_Top", center + Vector3(0.0, hole_h + top_h * 0.5, 0.0), Vector3(thick, top_h, hole_w), mat, true)
		_mount(p, _glb("res://Game/Cage06/Assets/Models/security_door_frame.glb"), n + "_Frame", center, 90.0, Vector3.ZERO, Vector3.ZERO, fs)


static func _interact(p: Node3D, n: String, iid: String, prompt: String, pos: Vector3, sz: Vector3, yaw: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = n; sb.position = pos; sb.rotation_degrees.y = yaw
	sb.collision_layer = 2; sb.collision_mask = 0
	sb.add_to_group("lockdown_interactable")
	sb.set_meta("interact_id", iid); sb.set_meta("prompt", prompt)
	p.add_child(sb)
	var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = sz
	cs.shape = bs; cs.position.y = sz.y * 0.5; sb.add_child(cs)
	return sb


static func _beacon(p: Node3D, txt: String, pos: Vector3, col: Color, rng: float = 2.6, energy: float = 1.15) -> void:
	var lbl := Label3D.new(); lbl.text = txt; lbl.position = pos; lbl.font_size = 26; lbl.pixel_size = 0.0038
	lbl.modulate = col; lbl.outline_size = 6; lbl.outline_modulate = Color(0.02, 0.03, 0.05, 0.92)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED; p.add_child(lbl)
	var ol := OmniLight3D.new(); ol.position = pos + Vector3(0.0, 0.15, 0.25); ol.light_color = col
	ol.omni_range = rng; ol.light_energy = energy; ol.omni_attenuation = 1.4; p.add_child(ol)


static func _sign(p: Node3D, txt: String, pos: Vector3, yaw: float, col: Color) -> void:
	var r := Node3D.new(); r.position = pos; r.rotation_degrees.y = yaw; p.add_child(r)
	_box(r, "Plate", Vector3(0, 0, -0.02), Vector3(2.2, 0.34, 0.04), Mats.make_metal(Color(0.09, 0.11, 0.14)), false)
	var lbl := Label3D.new(); lbl.text = txt; lbl.font_size = 30; lbl.modulate = col; lbl.pixel_size = 0.0035
	r.add_child(lbl)


static func _lamp(p: Node3D, pos: Vector3, col: Color, energy: float, rng: float, shadow: bool = false) -> Dictionary:
	_box(p, "LampBody", pos + Vector3(0, 0.04, 0), Vector3(1.25, 0.08, 0.34), Mats.make_metal(Color(0.14, 0.16, 0.18)), false)
	var emit := _box(p, "LampEmit", pos, Vector3(1.10, 0.02, 0.24), Mats.make_emissive(col, 1.9), false)
	var ol := OmniLight3D.new(); ol.position = pos + Vector3(0, -0.45, 0)
	ol.light_color = col; ol.light_energy = energy; ol.omni_range = rng; ol.omni_attenuation = 1.2
	ol.shadow_enabled = shadow
	p.add_child(ol)
	return {"light": ol, "emit": emit}


static func _locker(p: Node3D, lid: String, pos: Vector3, yaw: float) -> void:
	_mount(p, _glb("res://Game/Cage06/Assets/Models/industrial_locker.glb"), lid + "_Mesh", pos, yaw, Vector3(1.88, 2.10, 0.58), Vector3(0.0, 1.05, 0.0))
	var sb := _interact(p, lid, "hide_" + lid, "HIDE IN LOCKER [E]", pos, Vector3(2.05, 2.20, 0.95), yaw)
	sb.set_meta("locker_id", lid)
	var rad := deg_to_rad(yaw)
	sb.set_meta("hide_pos", pos + Vector3(sin(rad) * 0.12, 0.15, cos(rad) * 0.12))
	sb.set_meta("exit_pos", pos + Vector3(sin(rad) * 1.15, 0.20, cos(rad) * 1.15))


static func build(parent: Node3D) -> Dictionary:
	var root := Node3D.new(); root.name = "LockdownFacility"; parent.add_child(root)

	var wall_m := Mats.make_concrete(Color(0.52, 0.55, 0.58))
	var floor_m := Mats.make_floor(Color(0.44, 0.47, 0.51))
	var steel_m := Mats.make_metal(Color(0.24, 0.28, 0.34))
	var rust_m := Mats.make_rusted(Color(0.34, 0.22, 0.17))
	var glass_m := Mats.make_glass()

	_box(root, "FacilityFloor", Vector3(0.0, -0.2, -0.5), Vector3(34.0, 0.4, 35.0), floor_m, true)
	_box(root, "FacilityCeiling", Vector3(0.0, 4.2, -0.5), Vector3(34.0, 0.4, 35.0), wall_m, true)

	# Perimeter & Wing Walls
	_box(root, "Outer_W", Vector3(-16.5, 2.0, -0.5), Vector3(0.4, 4.0, 35.0), wall_m, true)
	_box(root, "Outer_E", Vector3(16.5, 2.0, -0.5), Vector3(0.4, 4.0, 35.0), wall_m, true)
	_box(root, "Outer_S", Vector3(0.0, 2.0, 16.5), Vector3(34.0, 4.0, 0.4), wall_m, true)
	_box(root, "Outer_N", Vector3(0.0, 2.0, -17.5), Vector3(34.0, 4.0, 0.4), wall_m, true)

	# 1. Awakening Room (Z = 8.5..16.5) with SEALED bulkhead door that opens after lockdown
	_box(root, "Awake_W", Vector3(-4.5, 2.0, 12.5), Vector3(0.4, 4.0, 8.0), wall_m, true)
	_box(root, "Awake_E", Vector3(4.5, 2.0, 12.5), Vector3(0.4, 4.0, 8.0), wall_m, true)
	_doorway(root, "AwakeDoor", Vector3(0.0, 0.0, 8.5), 9.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	var awake_door := _box(root, "AwakeDoorLeaf", Vector3(0.0, 1.4, 8.5), Vector3(2.95, 2.72, 0.20), steel_m, true)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/medical_bed.glb"), "AwakeCot", Vector3(-2.1, 0.0, 13.8), 10.0, Vector3(0.86, 0.92, 2.02), Vector3(0.0, 0.46, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "AwakeSideTable", Vector3(2.6, 0.0, 14.5), -90.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "AwakeVitalsMon", Vector3(2.6, 0.81, 14.5), -90.0)
	_sign(root, "OBSERVATION QUARANTINE // UNIT 06", Vector3(0.0, 3.1, 8.75), 0.0, Color(0.55, 0.88, 1.0))

	# 2. Main Security Corridor + Stealth Cover (Pillars, Overturned Cart, Conduit Trays)
	_doorway(root, "MaintDoor", Vector3(-4.5, 0.0, 2.0), 11.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_doorway(root, "GenDoor", Vector3(-4.5, 0.0, -7.5), 9.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_doorway(root, "SecDoor", Vector3(4.5, 0.0, 2.0), 11.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_doorway(root, "ObsDoor", Vector3(4.5, 0.0, -7.5), 9.0, 4.0, 3.0, 2.75, 0.4, wall_m, false)
	_box(root, "CorridorPillar_W", Vector3(-1.9, 2.0, 4.5), Vector3(0.75, 4.0, 0.75), steel_m, true)
	_box(root, "CorridorPillar_E", Vector3(1.9, 2.0, -2.5), Vector3(0.75, 4.0, 0.75), steel_m, true)
	var cart := _box(root, "OverturnedCart", Vector3(-2.1, 0.55, -5.2), Vector3(1.4, 1.1, 0.85), rust_m, true)
	cart.rotation_degrees = Vector3(0.0, 22.0, 8.0)
	_cyl(root, "OverheadPipe_W", Vector3(-3.8, 3.65, -1.5), 0.10, 0.10, 19.0, rust_m, Vector3(90, 0, 0))
	_cyl(root, "OverheadPipe_E", Vector3(3.8, 3.65, -1.5), 0.10, 0.10, 19.0, steel_m, Vector3(90, 0, 0))
	_sign(root, "<- ELECTRICAL MAINT.   |   SECURITY OFFICE ->", Vector3(0.0, 3.2, 2.0), 0.0, Color(0.96, 0.78, 0.32))
	_sign(root, "<- BACKUP GENERATOR   |   CONTAINMENT ->", Vector3(0.0, 3.2, -7.5), 0.0, Color(0.42, 0.86, 1.0))

	# Wing Partitions
	_box(root, "Wing_SW_S", Vector3(-10.5, 2.0, 8.5), Vector3(12.0, 4.0, 0.4), wall_m, true)
	_box(root, "Wing_SE_S", Vector3(10.5, 2.0, 8.5), Vector3(12.0, 4.0, 0.4), wall_m, true)
	_doorway(root, "WestLoopDoor", Vector3(-10.5, 0.0, -2.5), 12.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	_doorway(root, "EastLoopDoor", Vector3(10.5, 0.0, -2.5), 12.0, 4.0, 3.0, 2.75, 0.4, wall_m, true)
	_box(root, "Wing_NW_N", Vector3(-10.5, 2.0, -11.5), Vector3(12.0, 4.0, 0.4), wall_m, true)
	_box(root, "Wing_NE_N", Vector3(10.5, 2.0, -11.5), Vector3(12.0, 4.0, 0.4), wall_m, true)

	# 3. Electrical Maintenance: Task 1 (Fuse Box w/ Hinged Door & Slot) + Task 2 (Interactive Breaker Panel)
	var fuse_box := _interact(root, "FuseBox", "task_fuse_box", "INSTALL FUSE [E]", Vector3(-16.05, 0.0, 2.0), Vector3(0.85, 2.0, 1.0), 90.0)
	_box(fuse_box, "Housing", Vector3(0.0, 1.35, 0.0), Vector3(0.80, 1.05, 0.24), steel_m, false)
	_beacon(fuse_box, "1. FUSE BOX", Vector3(0.0, 2.15, 0.22), Color(1.0, 0.78, 0.28), 2.8, 1.05)
	var fuse_door := Node3D.new(); fuse_door.name = "FuseDoorPivot"; fuse_door.position = Vector3(-0.38, 1.35, 0.13); fuse_box.add_child(fuse_door)
	_box(fuse_door, "DoorLeaf", Vector3(0.38, 0.0, 0.0), Vector3(0.76, 0.98, 0.04), rust_m, false)
	var fuse_slot := _cyl(fuse_box, "InsertedFuse", Vector3(0.0, 1.35, 0.12), 0.045, 0.045, 0.28, Mats.make_emissive(Color(0.98, 0.80, 0.24), 2.0), Vector3(0, 0, 90))
	fuse_slot.visible = false
	var fuse_led := _box(fuse_box, "FuseLED", Vector3(0.0, 1.76, 0.14), Vector3(0.30, 0.08, 0.04), Mats.make_emissive(Color(1.0, 0.20, 0.18), 2.2), false)
	var fuse_sparks := CPUParticles3D.new()
	fuse_sparks.name = "FuseSparks"; fuse_sparks.position = Vector3(0.0, 1.35, 0.18)
	fuse_sparks.amount = 18; fuse_sparks.lifetime = 0.55; fuse_sparks.one_shot = true; fuse_sparks.explosiveness = 0.92; fuse_sparks.emitting = false
	fuse_sparks.direction = Vector3(0.0, 0.2, 1.0); fuse_sparks.spread = 52.0; fuse_sparks.initial_velocity_min = 1.8; fuse_sparks.initial_velocity_max = 4.6
	var fsp_m := BoxMesh.new(); fsp_m.size = Vector3(0.03, 0.03, 0.03); fsp_m.material = Mats.make_emissive(Color(1.0, 0.78, 0.26), 3.2)
	fuse_sparks.mesh = fsp_m; fuse_box.add_child(fuse_sparks)
	var fuse_conduit := _box(root, "MaintConduit", Vector3(-16.1, 2.8, 2.0), Vector3(0.10, 1.8, 0.18), Mats.make_emissive(Color(0.3, 0.1, 0.1), 0.4), false)

	var breaker_panel := _interact(root, "BreakerPanel", "task_breakers", "ACTIVATE BREAKERS [E]", Vector3(-10.5, 0.0, 8.15), Vector3(1.5, 2.0, 0.7), 180.0)
	_box(breaker_panel, "PanelCabinet", Vector3(0.0, 1.35, 0.0), Vector3(1.35, 0.95, 0.22), steel_m, false)
	_beacon(breaker_panel, "2. BREAKER PANEL (240V)", Vector3(0.0, 2.10, 0.22), Color(1.0, 0.78, 0.28), 3.0, 1.1)
	var bp_light := OmniLight3D.new(); bp_light.position = Vector3(0.0, 1.55, 0.55); bp_light.omni_range = 3.2; bp_light.light_energy = 0.85; bp_light.light_color = Color(0.95, 0.88, 0.76); breaker_panel.add_child(bp_light)
	var breaker_led := _box(breaker_panel, "BreakerMasterLED", Vector3(0.0, 1.70, 0.13), Vector3(0.85, 0.08, 0.04), Mats.make_emissive(Color(1.0, 0.24, 0.18), 2.0), false)
	var breaker_levers: Array[Node3D] = []
	for i in range(3):
		var lpiv := Node3D.new(); lpiv.name = "BreakerLever_%d" % i
		lpiv.position = Vector3(-0.34 + float(i) * 0.34, 1.24, 0.12); lpiv.rotation_degrees.x = -38.0
		_box(lpiv, "Stem", Vector3(0.0, 0.12, 0.05), Vector3(0.05, 0.26, 0.05), steel_m, false)
		_box(lpiv, "Handle", Vector3(0.0, 0.24, 0.07), Vector3(0.12, 0.06, 0.08), Mats.make_emissive(Color(0.96, 0.62, 0.20), 1.4), false)
		breaker_panel.add_child(lpiv); breaker_levers.append(lpiv)
	_box(root, "MaintCoverTable", Vector3(-10.5, 0.42, 3.0), Vector3(1.8, 0.84, 0.9), rust_m, true)
	_locker(root, "Locker_Maint", Vector3(-15.5, 0.0, -1.2), 90.0)

	# 4. Backup Generator Room: Task 3 (Prime + Hold-to-Crank + Spinning Rotor)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/machinery_generator.glb"), "BackupGenerator", Vector3(-12.5, 0.0, -7.8), 90.0, Vector3(1.80, 1.65, 1.15), Vector3(0.0, 0.825, 0.0))
	var gen_rotor := Node3D.new(); gen_rotor.name = "GenRotor"; gen_rotor.position = Vector3(-11.8, 0.95, -7.8); root.add_child(gen_rotor)
	_box(gen_rotor, "BladeA", Vector3.ZERO, Vector3(0.10, 0.65, 0.12), Mats.make_emissive(Color(0.96, 0.66, 0.24), 1.4), false)
	_box(gen_rotor, "BladeB", Vector3.ZERO, Vector3(0.10, 0.12, 0.65), Mats.make_emissive(Color(0.96, 0.66, 0.24), 1.4), false)
	var gen_ctrl := _interact(root, "GeneratorConsole", "task_generator", "START GENERATOR [E]", Vector3(-10.2, 0.0, -7.8), Vector3(1.1, 1.95, 1.1), 90.0)
	_box(gen_ctrl, "Stand", Vector3(0.0, 0.55, 0.0), Vector3(0.45, 1.1, 0.45), rust_m, false)
	_beacon(gen_ctrl, "3. BACKUP GENERATOR", Vector3(0.0, 1.65, 0.0), Color(1.0, 0.78, 0.28), 3.2, 1.2)
	var gen_led := _box(gen_ctrl, "GenLED", Vector3(0.0, 1.14, 0.0), Vector3(0.28, 0.08, 0.28), Mats.make_emissive(Color(1.0, 0.22, 0.18), 2.2), false)
	_locker(root, "Locker_Gen", Vector3(-15.5, 0.0, -10.0), 90.0)
	# Environmental dressing: wall conduits, vents, and industrial crates
	_cyl(root, "WallConduit_GenN", Vector3(-12.0, 2.9, -11.2), 0.08, 0.08, 8.0, rust_m, Vector3(0, 0, 90))
	_box(root, "GenCrateA", Vector3(-15.6, 0.45, -6.2), Vector3(0.9, 0.9, 0.9), rust_m, true)
	_box(root, "SecWallVent", Vector3(16.25, 2.8, 3.0), Vector3(0.12, 0.65, 1.6), steel_m, false)
	_box(root, "SecSupplyShelf", Vector3(15.7, 0.9, 0.2), Vector3(0.8, 1.8, 2.2), steel_m, true)

	# 5. Security Office: Desk, Monitors, Sticky Clue, Spare Fuse, Printed Access Card
	_mount(root, _glb("res://Game/Cage06/Assets/Models/security_desk.glb"), "SecDesk", Vector3(11.5, 0.0, 3.0), -90.0, Vector3(2.26, 0.81, 1.04), Vector3(0.0, 0.405, 0.0))
	_mount(root, _glb("res://Game/Cage06/Assets/Models/monitor_rig.glb"), "SecMonitors", Vector3(11.5, 0.81, 3.0), -90.0)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/office_chair.glb"), "SecChair", Vector3(10.4, 0.0, 3.2), 115.0, Vector3(0.54, 0.95, 0.54), Vector3(0.0, 0.475, 0.0))
	var fuse_pick := _interact(root, "FusePickup", "pickup_fuse", "PICK UP FUSE [E]", Vector3(8.5, 0.0, 6.8), Vector3(1.05, 1.95, 1.05), 0.0)
	_box(fuse_pick, "Cabinet", Vector3(0.0, 0.42, 0.0), Vector3(0.85, 0.84, 0.65), steel_m, false)
	_box(fuse_pick, "CabinetTrim", Vector3(0.0, 0.85, 0.0), Vector3(0.90, 0.04, 0.70), rust_m, false)
	var fuse_mesh := _cyl(fuse_pick, "FuseProp", Vector3(0.0, 0.92, 0.0), 0.06, 0.06, 0.34, Mats.make_emissive(Color(1.0, 0.82, 0.24), 2.8), Vector3(0, 0, 90))
	_beacon(fuse_pick, "HIGH-VOLTAGE FUSE", Vector3(0.0, 1.45, 0.0), Color(1.0, 0.82, 0.28), 2.8, 1.25)

	# Detailed Printed Security Access Card on desk
	var card_pick := _interact(root, "AccessCardPickup", "pickup_card", "COLLECT ACCESS CARD [E]", Vector3(11.5, 0.81, 3.0), Vector3(1.05, 1.35, 1.05), -90.0)
	var card_mesh := Node3D.new(); card_mesh.position = Vector3(-0.32, 0.03, 0.14); card_pick.add_child(card_mesh)
	_box(card_mesh, "CardBase", Vector3.ZERO, Vector3(0.26, 0.016, 0.17), Mats.make_paper(Color(0.94, 0.98, 1.0)), false)
	_box(card_mesh, "CardStripe", Vector3(0.0, 0.010, -0.04), Vector3(0.23, 0.008, 0.035), Mats.make_emissive(Color(0.22, 0.88, 1.0), 3.0), false)
	_box(card_mesh, "CardPhoto", Vector3(-0.07, 0.010, 0.03), Vector3(0.06, 0.008, 0.07), steel_m, false)
	_beacon(card_pick, "SECURITY ACCESS CARD", Vector3(-0.32, 0.72, 0.14), Color(0.32, 0.90, 1.0), 2.5, 1.2)
	_interact(root, "SecStickyNote", "read_sec_note", "READ SECURITY MEMO [E]", Vector3(11.5, 0.81, 2.2), Vector3(0.9, 1.3, 0.9), -90.0)
	_locker(root, "Locker_Sec", Vector3(15.5, 0.0, 6.8), -90.0)

	# 6. Containment Observation & NE Containment Chamber (Creature starts INSIDE!)
	_box(root, "ObsGlassKnee", Vector3(10.5, 0.5, -7.8), Vector3(0.24, 1.0, 5.2), wall_m, true)
	_box(root, "ObsGlassPane", Vector3(10.5, 2.0, -7.8), Vector3(0.06, 2.0, 5.0), glass_m, true)
	_mount(root, _glb("res://Game/Cage06/Assets/Models/cryo_pod.glb"), "BrokenSubject006Pod", Vector3(13.6, 0.0, -9.2), 24.0, Vector3(1.15, 2.7, 1.15), Vector3(0.0, 1.35, 0.0), Vector3(1.0, 0.95, 1.0))
	var pod_glass_intact := _cyl(root, "PodGlassIntact", Vector3(13.6, 1.35, -9.2), 0.62, 0.62, 1.85, glass_m, Vector3.ZERO)
	var pod_glass_shards: Array[Node3D] = []
	for s_i in range(7):
		var sh := _box(root, "PodShard_%d" % s_i, Vector3(13.6, 1.25, -8.55), Vector3(0.18, 0.26, 0.03), glass_m, false)
		sh.visible = false; pod_glass_shards.append(sh)
	var breach_spark := CPUParticles3D.new()
	breach_spark.name = "BreachSparks"; breach_spark.position = Vector3(13.6, 1.3, -8.4)
	breach_spark.amount = 22; breach_spark.lifetime = 0.75; breach_spark.one_shot = true; breach_spark.explosiveness = 0.90; breach_spark.emitting = false
	breach_spark.direction = Vector3(-0.3, 0.3, 1.0); breach_spark.spread = 65.0; breach_spark.initial_velocity_min = 2.2; breach_spark.initial_velocity_max = 5.5
	var bsp_m := BoxMesh.new(); bsp_m.size = Vector3(0.04, 0.04, 0.04); bsp_m.material = Mats.make_emissive(Color(1.0, 0.45, 0.22), 3.0)
	breach_spark.mesh = bsp_m; root.add_child(breach_spark)
	var obs_term := _interact(root, "ContainmentTerminal", "read_obs_terminal", "INSPECT CONTAINMENT LOG [E]", Vector3(8.5, 0.0, -8.5), Vector3(0.9, 1.6, 0.9), 0.0)
	_box(obs_term, "Stand", Vector3(0.0, 0.65, 0.0), Vector3(0.55, 1.3, 0.45), steel_m, false)
	_box(obs_term, "Screen", Vector3(0.0, 1.18, 0.24), Vector3(0.42, 0.28, 0.04), Mats.make_emissive(Color(1.0, 0.28, 0.22), 2.2), false)
	_locker(root, "Locker_Obs", Vector3(8.5, 0.0, -10.5), 0.0)

	# 7. Final Exit Corridor & Card Reader
	_box(root, "Exit_W", Vector3(-4.5, 2.0, -14.5), Vector3(0.4, 4.0, 6.0), wall_m, true)
	_box(root, "Exit_E", Vector3(4.5, 2.0, -14.5), Vector3(0.4, 4.0, 6.0), wall_m, true)
	_doorway(root, "ExitDoorway", Vector3(0.0, 0.0, -11.5), 9.0, 4.0, 3.2, 2.8, 0.4, wall_m, true)
	var exit_door := _box(root, "ExitBlastDoor", Vector3(0.0, 1.4, -11.5), Vector3(3.1, 2.75, 0.22), steel_m, true)
	var exit_strip := _box(root, "ExitStatusStrip", Vector3(0.0, 2.95, -11.24), Vector3(1.6, 0.10, 0.06), Mats.make_emissive(Color(1.0, 0.18, 0.16), 2.4), false)
	var reader := _interact(root, "ExitCardReader", "use_exit_reader", "USE ACCESS CARD [E]", Vector3(2.15, 0.0, -10.95), Vector3(1.05, 1.95, 1.05), 0.0)
	_box(reader, "Stand", Vector3(0.0, 0.60, 0.0), Vector3(0.24, 1.2, 0.24), steel_m, false)
	var reader_led := _box(reader, "ReaderLED", Vector3(0.0, 1.12, 0.14), Vector3(0.18, 0.10, 0.04), Mats.make_emissive(Color(1.0, 0.22, 0.20), 2.2), false)
	_beacon(reader, "EXIT CARD READER", Vector3(0.0, 1.65, 0.14), Color(0.32, 0.92, 1.0), 2.6, 1.0)

	var exit_zone := Area3D.new(); exit_zone.name = "ExitZone"; exit_zone.position = Vector3(0.0, 1.0, -15.2)
	exit_zone.collision_layer = 0; exit_zone.collision_mask = 1; root.add_child(exit_zone)
	var ez_cs := CollisionShape3D.new(); var ez_bs := BoxShape3D.new(); ez_bs.size = Vector3(4.0, 2.5, 2.5); ez_cs.shape = ez_bs; exit_zone.add_child(ez_cs)

	# Calm Clinical White Lights initially -> Lockdown switches them to Emergency Red!
	var lamps: Array[Dictionary] = []
	for lp in [
		[Vector3(0.0, 3.96, 13.0), 2.5, 12.0, false],
		[Vector3(0.0, 3.96, 3.0), 2.2, 13.0, false],
		[Vector3(0.0, 3.96, -7.0), 2.2, 13.0, false],
		[Vector3(-10.5, 3.96, 2.5), 2.3, 13.0, false],
		[Vector3(-10.5, 3.96, -7.5), 2.2, 13.0, false],
		[Vector3(10.5, 3.96, 3.0), 2.5, 13.0, true],
		[Vector3(10.5, 3.96, -7.5), 2.3, 13.0, false],
	]:
		lamps.append(_lamp(root, lp[0], Color(0.84, 0.92, 1.0), lp[1], lp[2], lp[3]))

	var probe := ReflectionProbe.new(); probe.name = "LockdownProbe"; probe.position = Vector3(0.0, 2.0, 0.0)
	probe.size = Vector3(36.0, 6.0, 36.0); probe.update_mode = ReflectionProbe.UPDATE_ONCE; probe.intensity = 0.65
	root.add_child(probe)

	return {
		"root": root,
		"spawn": Vector3(0.0, 0.25, 13.8),
		"creature_chamber_pos": Vector3(13.2, 0.2, -9.0),
		"breakout_waypoints": [Vector3(11.2, 0.2, -4.5), Vector3(4.5, 0.2, -7.5), Vector3(0.0, 0.2, -7.5)],
		"patrol_waypoints": [
			Vector3(0.0, 0.2, -7.5), Vector3(-10.5, 0.2, -7.5), Vector3(-10.5, 0.2, 2.0),
			Vector3(0.0, 0.2, 2.0), Vector3(10.5, 0.2, 2.0), Vector3(10.5, 0.2, -7.5),
		],
		"awake_door": awake_door,
		"fuse_door": fuse_door,
		"fuse_slot": fuse_slot,
		"fuse_led": fuse_led,
		"fuse_sparks": fuse_sparks,
		"fuse_conduit": fuse_conduit,
		"fuse_mesh": fuse_mesh,
		"breaker_led": breaker_led,
		"breaker_levers": breaker_levers,
		"gen_rotor": gen_rotor,
		"gen_led": gen_led,
		"card_mesh": card_mesh,
		"pod_glass_intact": pod_glass_intact,
		"pod_glass_shards": pod_glass_shards,
		"breach_spark": breach_spark,
		"reader_led": reader_led,
		"exit_door": exit_door,
		"exit_strip": exit_strip,
		"exit_zone": exit_zone,
		"lamps": lamps,
	}
