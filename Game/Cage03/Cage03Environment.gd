extends RefCounted
class_name Cage03Environment

## Builds Cage 03's realistic abandoned industrial interior:
## - Aged sky-blue & chalky off-white painted masonry over poured concrete dado
## - Realistic industrial plumbing runs with 90° elbows, bolted flanges, wall brackets & spoked valves
## - 4 physically grounded pipe leaks (mineral crust, wall water streaks, subtle droplets, puddles)
## - Irregular domain-warped wall cracks & spall debris
## - Multi-part industrial furniture visuals (preserving exact StaticBody3D colliders)

const TEX_DIR := "res://Game/Cage03/Textures/"
const WORLD_SHADER_PATH := "res://Game/Cage03/Shaders/Cage03WorldSurface.gdshader"


static func apply_materials(cage: Node3D) -> Dictionary:
	var wall_mat := _make_world_shader_mat(
		TEX_DIR + "cage03_wall_albedo.png",
		TEX_DIR + "cage03_wall_normal.png",
		TEX_DIR + "cage03_wall_rough.png",
		Color(1.0, 1.0, 1.0),
		false,
		0.25,
		3.2,
		1.25,
		0.03
	)
	var wall_short_mat := wall_mat
	var wall_top_mat := wall_mat
	var floor_mat := _make_world_shader_mat(
		TEX_DIR + "cage03_floor_albedo.png",
		TEX_DIR + "cage03_floor_normal.png",
		TEX_DIR + "cage03_floor_rough.png",
		Color(1.0, 1.0, 1.0),
		true,
		0.25,
		3.2,
		1.15,
		0.04
	)
	var ceiling_mat := _make_world_shader_mat(
		TEX_DIR + "cage03_ceiling_albedo.png",
		TEX_DIR + "cage03_ceiling_normal.png",
		TEX_DIR + "cage03_ceiling_rough.png",
		Color(0.95, 0.97, 0.99),
		true,
		0.25,
		3.2,
		1.10,
		0.03
	)
	var metal_steel_mat := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.76, 0.82, 0.88),
		0.62,
		0.78,
		Vector3(1.5, 1.5, 1.0),
		1.1
	)
	var door_steel_mat := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.84, 0.92, 0.98),
		0.55,
		0.72,
		Vector3(1.2, 2.0, 1.0),
		1.0
	)
	var dark_iron_mat := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.46, 0.50, 0.55),
		0.65,
		0.84,
		Vector3(1.2, 1.2, 1.0),
		1.1
	)
	var slate_mat := StandardMaterial3D.new()
	slate_mat.albedo_color = Color("#1F2832")
	slate_mat.metallic = 0.55
	slate_mat.roughness = 0.48

	# Apply to Chamber Floor, Ceiling & Walls
	(cage.get_node("Chamber/Floor/FloorMesh") as MeshInstance3D).material_override = floor_mat
	(cage.get_node("Chamber/Ceiling") as MeshInstance3D).material_override = ceiling_mat
	for wall_name in ["NorthWall", "WestWall", "EastWall"]:
		(cage.get_node("Chamber/%s/Mesh" % wall_name) as MeshInstance3D).material_override = wall_mat
	(cage.get_node("Chamber/SouthWall_Left/Mesh") as MeshInstance3D).material_override = wall_short_mat
	(cage.get_node("Chamber/SouthWall_Right/Mesh") as MeshInstance3D).material_override = wall_short_mat
	(cage.get_node("Chamber/SouthWall_Top/Mesh") as MeshInstance3D).material_override = wall_top_mat

	# Replace sci-fi glowing cyan corner strips with subdued painted corner steel guards
	var corner_guard_mat := _make_solid_metal(Color("#5C7488"), 0.48, 0.58)
	var accent_trim_mat := StandardMaterial3D.new()
	accent_trim_mat.albedo_color = Color("#3A4854")
	accent_trim_mat.metallic = 0.5
	accent_trim_mat.roughness = 0.52
	accent_trim_mat.emission_enabled = false

	for child in cage.get_node("Chamber/Pillars").get_children():
		if child is MeshInstance3D:
			if child.name.begins_with("Strip_"):
				child.material_override = accent_trim_mat
			else:
				child.material_override = corner_guard_mat

	var ceiling_strip_mat := StandardMaterial3D.new()
	ceiling_strip_mat.albedo_color = Color("#DCEBF5")
	ceiling_strip_mat.roughness = 0.35
	ceiling_strip_mat.emission_enabled = true
	ceiling_strip_mat.emission = Color("#D6EEFF")
	ceiling_strip_mat.emission_energy_multiplier = 2.0
	(cage.get_node("Chamber/CeilingLightDiffuser") as MeshInstance3D).material_override = ceiling_strip_mat

	# Doorframe & Airlock Corridor
	(cage.get_node("Chamber/DoorFrame/Jamb_Left") as MeshInstance3D).material_override = metal_steel_mat
	(cage.get_node("Chamber/DoorFrame/Jamb_Right") as MeshInstance3D).material_override = metal_steel_mat
	(cage.get_node("Chamber/DoorFrame/Header") as MeshInstance3D).material_override = metal_steel_mat
	(cage.get_node("Chamber/AirlockCorridor/Airlock_Left/Mesh") as MeshInstance3D).material_override = wall_short_mat
	(cage.get_node("Chamber/AirlockCorridor/Airlock_Right/Mesh") as MeshInstance3D).material_override = wall_short_mat
	(cage.get_node("Chamber/AirlockCorridor/Airlock_Back/Mesh") as MeshInstance3D).material_override = wall_short_mat
	(cage.get_node("Chamber/AirlockCorridor/Airlock_Ceiling") as MeshInstance3D).material_override = ceiling_mat

	(cage.get_node("Door/LeftDoor") as MeshInstance3D).material_override = door_steel_mat
	(cage.get_node("Door/RightDoor") as MeshInstance3D).material_override = door_steel_mat

	var door_strip_mat := StandardMaterial3D.new()
	door_strip_mat.albedo_color = Color("#B83228")
	door_strip_mat.emission_enabled = true
	door_strip_mat.emission = Color("#E74C3C")
	door_strip_mat.emission_energy_multiplier = 1.5
	(cage.get_node("Door/LeftDoor/LeftDoor_Strip") as MeshInstance3D).material_override = door_strip_mat
	(cage.get_node("Door/RightDoor/RightDoor_Strip") as MeshInstance3D).material_override = door_strip_mat
	(cage.get_node("Chamber/DoorFrame/Door_Status_Bar") as MeshInstance3D).material_override = door_strip_mat

	var keypad_led_mat := StandardMaterial3D.new()
	keypad_led_mat.albedo_color = Color("#B83228")
	keypad_led_mat.emission_enabled = true
	keypad_led_mat.emission = Color("#E74C3C")
	keypad_led_mat.emission_energy_multiplier = 1.8
	(cage.get_node("KeypadUnit/KeypadLED") as MeshInstance3D).material_override = keypad_led_mat
	(cage.get_node("KeypadUnit/KeypadBody") as MeshInstance3D).material_override = dark_iron_mat
	(cage.get_node("FloorClue/SlateMesh") as MeshInstance3D).material_override = slate_mat

	var plaque_board_mat := StandardMaterial3D.new()
	plaque_board_mat.albedo_color = Color("#E4EFF8")
	plaque_board_mat.roughness = 0.72
	(cage.get_node("ReferencePlaque/Board") as MeshInstance3D).material_override = plaque_board_mat

	var clue_glint_mat := StandardMaterial3D.new()
	clue_glint_mat.albedo_color = Color("#38BDF8")
	clue_glint_mat.emission_enabled = true
	clue_glint_mat.emission = Color("#38BDF8")
	clue_glint_mat.emission_energy_multiplier = 0.55
	(cage.get_node("FloorClue/SlateGlint") as MeshInstance3D).material_override = clue_glint_mat

	# Replace plain single-BoxMesh furniture with multi-part detailed industrial visuals
	_upgrade_furniture_visuals(cage, metal_steel_mat, dark_iron_mat)

	return {
		"accent_trim_mat": accent_trim_mat,
		"ceiling_strip_mat": ceiling_strip_mat,
		"door_strip_mat": door_strip_mat,
		"keypad_led_mat": keypad_led_mat,
		"plaque_board_mat": plaque_board_mat,
		"clue_glint_mat": clue_glint_mat,
		"metal_steel_mat": metal_steel_mat,
		"dark_iron_mat": dark_iron_mat,
	}


static func build_interior(cage: Node3D, mats: Dictionary) -> Dictionary:
	var root := Node3D.new()
	root.name = "PipesAndDecay"
	cage.add_child(root)

	var pipe_galv := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.86, 0.92, 0.96),
		0.58,
		0.76,
		Vector3(2.0, 1.0, 1.0),
		1.0
	)
	var pipe_dark := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.56, 0.62, 0.68),
		0.66,
		0.84,
		Vector3(1.5, 1.0, 1.0),
		1.15
	)
	var pipe_rust := _make_pbr_mat(
		TEX_DIR + "cage03_pipe_albedo.png",
		TEX_DIR + "cage03_pipe_normal.png",
		TEX_DIR + "cage03_pipe_rough.png",
		Color(0.54, 0.38, 0.30),
		0.45,
		0.90,
		Vector3(1.5, 1.5, 1.0),
		1.25
	)
	var valve_wheel_mat := _make_solid_metal(Color("#7C3A32"), 0.35, 0.68) # weathered dark red valve handwheel
	var brass_mat := _make_solid_metal(Color("#8E7344"), 0.72, 0.44)
	var mineral_crust_mat := _make_solid_metal(Color("#C2CCCB"), 0.02, 0.94)
	var concrete_trim_mat := _make_solid_metal(Color("#5C6268"), 0.02, 0.94)

	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle_mat.albedo_texture = _load_tex(TEX_DIR + "cage03_puddle_albedo.png")
	puddle_mat.normal_enabled = true
	puddle_mat.normal_scale = 0.75
	puddle_mat.normal_texture = _load_tex(TEX_DIR + "cage03_puddle_normal.png")
	puddle_mat.roughness_texture = _load_tex(TEX_DIR + "cage03_puddle_rough.png")
	puddle_mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	puddle_mat.metallic = 0.14
	puddle_mat.roughness = 1.0

	var streak_mat := StandardMaterial3D.new()
	streak_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_mat.albedo_texture = _load_tex(TEX_DIR + "cage03_leak_streak_albedo.png")
	streak_mat.roughness = 0.42
	streak_mat.metallic = 0.04

	var crack_mat_a := _make_crack_mat(TEX_DIR + "cage03_crack_albedo.png", TEX_DIR + "cage03_crack_normal.png")
	var crack_mat_b := _make_crack_mat(TEX_DIR + "cage03_crack_b_albedo.png", TEX_DIR + "cage03_crack_b_normal.png")

	# ===== 1. ARCHITECTURAL BASEBOARD & CEILING BEAMS =====
	_build_architectural_framing(root, concrete_trim_mat, pipe_dark)

	# ===== 2. MEDIUM-SIZED INDUSTRIAL PLUMBING NETWORK =====
	_build_plumbing_network(root, pipe_galv, pipe_dark, pipe_rust, valve_wheel_mat, brass_mat, mineral_crust_mat)

	# ===== 3. PHYSICALLY GROUNDED WATER LEAKS, WALL STREAKS & PUDDLES =====
	var drip_emitters := _build_leaks_and_puddles(root, puddle_mat, streak_mat)

	# ===== 4. NATURAL IRREGULAR WALL CRACKS =====
	_build_wall_cracks(root, crack_mat_a, crack_mat_b)

	# ===== 5. BELIEVABLE ABANDONED INDUSTRIAL DEBRIS =====
	_build_industrial_debris(root, pipe_galv, pipe_dark, pipe_rust, concrete_trim_mat, puddle_mat)

	# Subtle dry floating dust motes (very sparse)
	var dust_particles := _make_dust_particles(root)

	return {
		"drip_emitters": drip_emitters,
		"dust_particles": dust_particles,
		"puddle_mat": puddle_mat,
	}


static func _build_architectural_framing(parent: Node3D, concrete_mat: Material, steel_mat: Material) -> void:
	# Concrete floor-wall perimeter plinth (leaves south doorway |x| < 1.35 open)
	_add_box(parent, "Plinth_N", Vector3(0.0, 0.055, -3.98), Vector3(7.9, 0.11, 0.04), concrete_mat)
	_add_box(parent, "Plinth_W", Vector3(-3.98, 0.055, 0.0), Vector3(0.04, 0.11, 7.9), concrete_mat)
	_add_box(parent, "Plinth_E", Vector3(3.98, 0.055, 0.0), Vector3(0.04, 0.11, 7.9), concrete_mat)
	_add_box(parent, "Plinth_SL", Vector3(-2.68, 0.055, 3.98), Vector3(2.6, 0.11, 0.04), concrete_mat)
	_add_box(parent, "Plinth_SR", Vector3(2.68, 0.055, 3.98), Vector3(2.6, 0.11, 0.04), concrete_mat)

	# Structural reinforced concrete ceiling beams (East-West ribs)
	_add_box(parent, "CeilBeam_N", Vector3(0.0, 3.09, -1.65), Vector3(7.9, 0.22, 0.24), concrete_mat)
	_add_box(parent, "CeilBeam_S", Vector3(0.0, 3.09, 1.65), Vector3(7.9, 0.22, 0.24), concrete_mat)

	# Industrial luminaire shroud & protective steel rails around CeilingLightDiffuser (0, 3.18, 0)
	_add_box(parent, "LightShroud_N", Vector3(0.0, 3.16, -0.36), Vector3(2.50, 0.09, 0.05), steel_mat)
	_add_box(parent, "LightShroud_S", Vector3(0.0, 3.16, 0.36), Vector3(2.50, 0.09, 0.05), steel_mat)
	_add_box(parent, "LightShroud_W", Vector3(-1.23, 3.16, 0.0), Vector3(0.05, 0.09, 0.72), steel_mat)
	_add_box(parent, "LightShroud_E", Vector3(1.23, 3.16, 0.0), Vector3(0.05, 0.09, 0.72), steel_mat)
	for rx in [-0.8, 0.0, 0.8]:
		_add_box(parent, "LightGuard_%s" % str(rx), Vector3(rx, 3.14, 0.0), Vector3(0.03, 0.02, 0.70), steel_mat)


static func _build_plumbing_network(
	parent: Node3D,
	pipe_galv: Material,
	pipe_dark: Material,
	pipe_rust: Material,
	wheel_mat: Material,
	brass_mat: Material,
	mineral_mat: Material
) -> void:
	var r_main := 0.092   # ~18.4 cm outer diameter medium industrial header
	var r_branch := 0.068 # ~13.6 cm secondary coolant/drain line

	# --- Ceiling Main Loop (y = 2.78, safely under the 3.09m beams) ---
	# North header
	_add_pipe_seg(parent, "Header_N", Vector3(-3.65, 2.78, -3.35), Vector3(3.65, 2.78, -3.35), r_main, pipe_galv)
	# South header
	_add_pipe_seg(parent, "Header_S", Vector3(-3.65, 2.78, 2.95), Vector3(3.65, 2.78, 2.95), r_main, pipe_galv)
	# West cross header
	_add_pipe_seg(parent, "Header_W", Vector3(-3.65, 2.78, -3.35), Vector3(-3.65, 2.78, 2.95), r_branch, pipe_dark)
	# East cross header
	_add_pipe_seg(parent, "Header_E", Vector3(3.65, 2.78, -3.35), Vector3(3.65, 2.78, 2.95), r_branch, pipe_dark)
	# Mid-East overhead branch feeding server/cooling loop (runs cleanly above x=2.55)
	_add_pipe_seg(parent, "Overhead_Branch_E", Vector3(2.55, 2.86, -3.35), Vector3(2.55, 2.86, 2.95), r_branch, pipe_galv)

	# Curved 90-deg corner elbows + flanged tees connecting overhead loop
	for corner in [
		[Vector3(-3.65, 2.78, -3.35), r_main],
		[Vector3(3.65, 2.78, -3.35), r_main],
		[Vector3(-3.65, 2.78, 2.95), r_main],
		[Vector3(3.65, 2.78, 2.95), r_main],
	]:
		_add_elbow_hub(parent, corner[0], corner[1], pipe_dark)

	# Ceiling drop hanger brackets (attached securely to ceiling y=3.20)
	for hx in [-2.6, -0.8, 1.0, 2.55]:
		_add_ceiling_hanger(parent, Vector3(hx, 2.78, -3.35), r_main, pipe_dark)
		_add_ceiling_hanger(parent, Vector3(hx, 2.78, 2.95), r_main, pipe_dark)
	for hz in [-2.05, 0.2, 1.8]:
		_add_ceiling_hanger(parent, Vector3(2.55, 2.86, hz), r_branch, pipe_dark)

	# Bolted flanged pipe couplings along main runs
	for fc in [
		[Vector3(-1.4, 2.78, -3.35), "x", r_main, false],
		[Vector3(1.1, 2.78, -3.35), "x", r_main, false],
		[Vector3(-1.80, 2.78, 2.95), "x", r_main, true],   # Leak 2 (SW ceiling flange)
		[Vector3(1.35, 2.78, 2.95), "x", r_main, false],
		[Vector3(2.55, 2.86, -2.05), "z", r_branch, true], # Leak 1 (NE overhead branch flange)
		[Vector3(2.55, 2.86, 0.95), "z", r_branch, false],
	]:
		_add_flange_coupling(parent, fc[0], fc[1], fc[2], pipe_rust if fc[3] else pipe_dark, true)
		if fc[3]:
			_add_mineral_crust(parent, fc[0], fc[2], mineral_mat)

	# --- Vertical Wall Risers (anchored with proper brackets + curved elbows to ceiling headers) ---
	# 1. NW corner riser: ceiling (-3.65, 2.78, -3.35) -> wall (-3.80, 2.78, -3.35) -> floor
	_add_pipe_seg(parent, "NW_Tap", Vector3(-3.65, 2.78, -3.35), Vector3(-3.80, 2.78, -3.35), r_branch, pipe_dark)
	_add_elbow_hub(parent, Vector3(-3.80, 2.78, -3.35), r_branch, pipe_dark)
	_add_pipe_seg(parent, "NW_Riser", Vector3(-3.80, 0.0, -3.35), Vector3(-3.80, 2.78, -3.35), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(-3.80, 2.10, -3.35), Vector3(1, 0, 0), r_branch, pipe_dark)
	_add_wall_bracket(parent, Vector3(-3.80, 1.05, -3.35), Vector3(1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(-3.80, 0.05, -3.35), "y", r_branch, pipe_dark, false)

	# 2. West wall horizontal branch feeding leaking valve gland at (-3.80, 2.48, -1.80)
	_add_flange_coupling(parent, Vector3(-3.80, 2.48, -3.35), "y", r_branch, pipe_dark, true)
	_add_pipe_seg(parent, "W_Branch", Vector3(-3.80, 2.48, -3.35), Vector3(-3.80, 2.48, -1.80), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(-3.80, 2.48, -2.55), Vector3(1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(-3.80, 2.48, -1.80), "z", r_branch, pipe_rust, true) # Leak 4
	_add_mineral_crust(parent, Vector3(-3.80, 2.48, -1.80), r_branch, mineral_mat)
	_add_spoked_valve(parent, Vector3(-3.80, 2.48, -1.80), Vector3(1, 0, 0), brass_mat, wheel_mat)

	# 3. SW corner riser with lower gate valve (x=-3.80, z=2.95)
	_add_pipe_seg(parent, "SW_Tap", Vector3(-3.65, 2.78, 2.95), Vector3(-3.80, 2.78, 2.95), r_branch, pipe_dark)
	_add_elbow_hub(parent, Vector3(-3.80, 2.78, 2.95), r_branch, pipe_dark)
	_add_pipe_seg(parent, "SW_Riser", Vector3(-3.80, 0.0, 2.95), Vector3(-3.80, 2.78, 2.95), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(-3.80, 2.05, 2.95), Vector3(1, 0, 0), r_branch, pipe_dark)
	_add_wall_bracket(parent, Vector3(-3.80, 0.95, 2.95), Vector3(1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(-3.80, 0.05, 2.95), "y", r_branch, pipe_dark, false)
	_add_spoked_valve(parent, Vector3(-3.80, 1.42, 2.95), Vector3(1, 0, 0), brass_mat, wheel_mat)

	# 4. NE corner riser (x=3.80, z=-3.35)
	_add_pipe_seg(parent, "NE_Tap", Vector3(3.65, 2.78, -3.35), Vector3(3.80, 2.78, -3.35), r_branch, pipe_dark)
	_add_elbow_hub(parent, Vector3(3.80, 2.78, -3.35), r_branch, pipe_dark)
	_add_pipe_seg(parent, "NE_Riser", Vector3(3.80, 0.0, -3.35), Vector3(3.80, 2.78, -3.35), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(3.80, 2.10, -3.35), Vector3(-1, 0, 0), r_branch, pipe_dark)
	_add_wall_bracket(parent, Vector3(3.80, 1.05, -3.35), Vector3(-1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(3.80, 0.05, -3.35), "y", r_branch, pipe_dark, false)

	# 5. East wall riser (z=2.05) + horizontal leak manifold reaching z=0.85 (clear of Square marking at z=-0.2)
	_add_pipe_seg(parent, "SE_Tap", Vector3(3.65, 2.78, 2.05), Vector3(3.80, 2.78, 2.05), r_branch, pipe_dark)
	_add_elbow_hub(parent, Vector3(3.80, 2.78, 2.05), r_branch, pipe_dark)
	_add_pipe_seg(parent, "SE_Riser", Vector3(3.80, 0.0, 2.05), Vector3(3.80, 2.78, 2.05), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(3.80, 2.10, 2.05), Vector3(-1, 0, 0), r_branch, pipe_dark)
	_add_wall_bracket(parent, Vector3(3.80, 0.95, 2.05), Vector3(-1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(3.80, 0.05, 2.05), "y", r_branch, pipe_dark, false)
	_add_spoked_valve(parent, Vector3(3.80, 1.44, 2.05), Vector3(-1, 0, 0), brass_mat, wheel_mat)

	_add_flange_coupling(parent, Vector3(3.80, 2.38, 2.05), "y", r_branch, pipe_dark, true)
	_add_pipe_seg(parent, "E_Branch", Vector3(3.80, 2.38, 2.05), Vector3(3.80, 2.38, 0.85), r_branch, pipe_galv)
	_add_wall_bracket(parent, Vector3(3.80, 2.38, 1.45), Vector3(-1, 0, 0), r_branch, pipe_dark)
	_add_flange_coupling(parent, Vector3(3.80, 2.38, 0.85), "z", r_branch, pipe_rust, true) # Leak 3
	_add_mineral_crust(parent, Vector3(3.80, 2.38, 0.85), r_branch, mineral_mat)
	_add_pressure_gauge(parent, Vector3(3.74, 1.72, 2.05), -90.0, brass_mat)


static func _build_leaks_and_puddles(parent: Node3D, puddle_mat: Material, streak_mat: Material) -> Array[GPUParticles3D]:
	var emitters: Array[GPUParticles3D] = []

	# 4 physical drip sources beneath corroded joints
	var drip_pts := [
		["Drip_1_NE", Vector3(2.55, 2.76, -2.05)],
		["Drip_2_SW", Vector3(-1.80, 2.68, 2.95)],
		["Drip_3_E", Vector3(3.78, 2.28, 0.85)],
		["Drip_4_W", Vector3(-3.78, 2.38, -1.80)],
	]
	for d in drip_pts:
		emitters.append(_make_water_drip(parent, d[0], d[1]))

	# Puddles + mineral dampness directly beneath each leak
	var puddle_pts := [
		[Vector3(2.55, 0.006, -2.05), 0.78, 15.0],
		[Vector3(-1.80, 0.006, 2.95), 0.74, -38.0],
		[Vector3(3.55, 0.006, 0.85), 0.68, 72.0],
		[Vector3(-3.55, 0.006, -1.80), 0.72, 114.0],
	]
	for p in puddle_pts:
		_add_decal_quad(parent, p[0], Vector2(p[1] * 2.0, p[1] * 2.0), Vector3(-90.0, p[2], 0.0), puddle_mat)

	# Physically explained wall streaks descending strictly from wall-mounted brackets & manifold seepage
	var wall_streaks := [
		[Vector3(3.992, 1.24, 1.45), Vector2(0.48, 2.20), Vector3(0.0, -90.0, 0.0)],   # East bracket plate seepage
		[Vector3(-3.992, 1.28, -2.55), Vector2(0.48, 2.30), Vector3(0.0, 90.0, 0.0)],  # West bracket plate seepage
		[Vector3(-3.992, 1.05, -3.35), Vector2(0.42, 1.95), Vector3(0.0, 90.0, 0.0)],  # NW riser bracket rust seepage
		[Vector3(3.992, 1.05, -3.35), Vector2(0.42, 1.95), Vector3(0.0, -90.0, 0.0)],  # NE riser bracket rust seepage
		[Vector3(-3.992, 1.02, 2.95), Vector2(0.44, 1.90), Vector3(0.0, 90.0, 0.0)],   # SW riser seepage
		[Vector3(3.992, 1.02, 2.05), Vector2(0.44, 1.90), Vector3(0.0, -90.0, 0.0)],   # SE riser seepage
	]
	for s in wall_streaks:
		_add_decal_quad(parent, s[0], s[1], s[2], streak_mat)

	return emitters


static func _build_wall_cracks(parent: Node3D, crack_a: Material, crack_b: Material) -> void:
	# Placed asymmetrically at structural stress points (corners, lintel, dado borders), clear of markings/poster/plaque
	var placements := [
		[Vector3(0.32, 1.25, -3.992), Vector2(1.25, 1.15), Vector3(0.0, 0.0, 14.0), crack_a],
		[Vector3(3.38, 0.98, -3.992), Vector2(1.05, 1.15), Vector3(0.0, 0.0, -8.0), crack_b],
		[Vector3(-3.992, 1.12, 0.72), Vector2(1.15, 1.20), Vector3(0.0, 90.0, 6.0), crack_a],
		[Vector3(-3.992, 0.85, -2.55), Vector2(0.95, 1.05), Vector3(0.0, 90.0, -18.0), crack_b],
		[Vector3(3.992, 1.10, -1.65), Vector2(1.10, 1.20), Vector3(0.0, -90.0, 11.0), crack_a],
		[Vector3(-1.45, 2.66, 3.992), Vector2(1.05, 0.78), Vector3(0.0, 180.0, 4.0), crack_b],
	]
	for c in placements:
		_add_decal_quad(parent, c[0], c[1], c[2], c[3])


static func _build_industrial_debris(
	parent: Node3D,
	pipe_galv: Material,
	pipe_dark: Material,
	pipe_rust: Material,
	concrete_mat: Material,
	puddle_mat: Material
) -> void:
	# 1. Ribbed 55-gallon industrial steel oil drum in SE corner (with subtle floor residue underneath)
	_add_steel_drum(parent, Vector3(3.32, 0.0, 3.05), pipe_dark, pipe_rust)
	_add_decal_quad(parent, Vector3(3.32, 0.005, 3.05), Vector2(1.1, 1.1), Vector3(-90.0, 22.0, 0.0), puddle_mat)

	# 2. Detached inspection access panel leaning naturally against West wall plinth (with raised steel frame rim)
	var panel := _add_box(parent, "InspectionPanel_W", Vector3(-3.78, 0.34, 0.55), Vector3(0.03, 0.68, 0.56), pipe_galv)
	panel.rotation_degrees = Vector3(0.0, 8.0, -15.0)
	_add_box(panel, "PanelHandle", Vector3(0.02, 0.14, 0.0), Vector3(0.02, 0.04, 0.12), pipe_dark)

	# 3. Fallen spare steel pipe section on SW corner beside crate (with end collar)
	var spare_pipe := _add_pipe_seg(parent, "FallenPipe_SW", Vector3(-3.15, 0.048, 2.10), Vector3(-2.35, 0.048, 2.02), 0.048, pipe_rust)
	spare_pipe.name = "FallenPipe_SW"
	_add_flange_coupling(parent, Vector3(-2.38, 0.048, 2.023), "x", 0.048, pipe_dark, false)

	# 4. Concrete spall chunks lying directly beneath wall crack regions
	for chunk in [
		[Vector3(3.45, 0.035, -3.65), Vector3(0.16, 0.07, 0.14), 18.0],
		[Vector3(3.25, 0.025, -3.50), Vector3(0.10, 0.05, 0.09), -42.0],
		[Vector3(-3.65, 0.030, 0.72), Vector3(0.14, 0.06, 0.12), 34.0],
		[Vector3(-3.52, 0.020, 0.88), Vector3(0.09, 0.04, 0.08), -15.0],
	]:
		var m := _add_box(parent, "SpallChunk", chunk[0], chunk[1], concrete_mat)
		m.rotation_degrees = Vector3(4.0, chunk[2], -3.0)

	# 5. Weathered stained manila inspection sheets near CryoDesk_NW
	var paper_mat := _make_solid_metal(Color("#8E8778"), 0.0, 0.94)
	for sheet in [
		[Vector3(-2.12, 0.006, -2.02), Vector3(0.28, 0.003, 0.21), 19.0],
		[Vector3(-1.82, 0.006, -2.28), Vector3(0.26, 0.003, 0.20), -28.0],
	]:
		var s := _add_box(parent, "LogSheet", sheet[0], sheet[1], paper_mat)
		s.rotation_degrees.y = sheet[2]


static func _upgrade_furniture_visuals(cage: Node3D, steel_mat: Material, iron_mat: Material) -> void:
	var panel_blue := _make_solid_metal(Color("#5C7B92"), 0.28, 0.64)
	var panel_white := _make_solid_metal(Color("#BDCAD4"), 0.20, 0.68)
	var dark_trim := _make_solid_metal(Color("#2B333C"), 0.52, 0.58)
	var wood_top := _make_solid_metal(Color("#5A5147"), 0.05, 0.82)
	var gauge_face := _make_solid_metal(Color("#DCE5EA"), 0.0, 0.55)

	# 1. CryoDesk_NW (-2.75, 0, -2.55) -> size 1.15 x 0.82 x 0.72
	var desk := cage.get_node_or_null("Furniture/CryoDesk_NW")
	if desk:
		(desk.get_node("Mesh") as MeshInstance3D).visible = false
		var vis := Node3D.new()
		vis.name = "DetailVisual"
		desk.add_child(vis)
		_add_box(vis, "Top", Vector3(0, 0.78, 0), Vector3(1.15, 0.05, 0.72), steel_mat)
		_add_box(vis, "Mat", Vector3(0.05, 0.808, 0), Vector3(0.75, 0.012, 0.52), wood_top)
		for lx in [-0.52, 0.52]:
			for lz in [-0.30, 0.30]:
				_add_box(vis, "Leg_%s_%s" % [lx, lz], Vector3(lx, 0.38, lz), Vector3(0.05, 0.76, 0.05), iron_mat)
		_add_box(vis, "Shelf", Vector3(0, 0.16, 0), Vector3(1.06, 0.03, 0.62), dark_trim)
		_add_box(vis, "DrawerCab", Vector3(-0.32, 0.50, 0), Vector3(0.40, 0.50, 0.64), panel_blue)
		_add_box(vis, "Pull1", Vector3(-0.32, 0.60, 0.33), Vector3(0.14, 0.02, 0.025), steel_mat)
		_add_box(vis, "Pull2", Vector3(-0.32, 0.40, 0.33), Vector3(0.14, 0.02, 0.025), steel_mat)
		_add_box(vis, "Clipboard", Vector3(0.18, 0.82, 0.08), Vector3(0.24, 0.014, 0.32), panel_white).rotation_degrees.y = 14.0

	# 2. ServerMonolith_NE (3.05, 0, -2.5) -> size 0.82 x 2.2 x 1.1
	var cab := cage.get_node_or_null("Furniture/ServerMonolith_NE")
	if cab:
		(cab.get_node("Mesh") as MeshInstance3D).visible = false
		var vis := Node3D.new()
		vis.name = "DetailVisual"
		cab.add_child(vis)
		_add_box(vis, "Plinth", Vector3(0, 0.06, 0), Vector3(0.80, 0.12, 1.08), dark_trim)
		_add_box(vis, "Body", Vector3(0, 1.12, 0), Vector3(0.78, 2.02, 1.06), panel_blue)
		_add_box(vis, "TopCap", Vector3(0, 2.16, 0), Vector3(0.82, 0.07, 1.10), iron_mat)
		_add_box(vis, "FrontDoor", Vector3(-0.395, 1.12, 0), Vector3(0.03, 1.84, 0.94), panel_white)
		_add_box(vis, "DoorSeam", Vector3(-0.41, 1.12, 0), Vector3(0.01, 1.86, 0.02), dark_trim)
		_add_box(vis, "Handle", Vector3(-0.42, 1.10, 0.38), Vector3(0.03, 0.18, 0.03), iron_mat)
		for vy in [0.45, 0.56, 0.67, 1.65, 1.76]:
			_add_box(vis, "Vent_%s" % vy, Vector3(-0.412, vy, -0.22), Vector3(0.015, 0.04, 0.36), dark_trim)
		_add_box(vis, "GaugeDial", Vector3(-0.415, 1.48, 0.24), Vector3(0.02, 0.14, 0.14), gauge_face)

	# 3. StorageCrate_West (-2.95, 0, 1.35) & LowCrate_SW (-2.65, 0, 2.75) -> size 0.95 x 0.85 x 0.95
	for crate_name in ["StorageCrate_West", "LowCrate_SW"]:
		var crate := cage.get_node_or_null("Furniture/%s" % crate_name)
		if crate:
			(crate.get_node("Mesh") as MeshInstance3D).visible = false
			var vis := Node3D.new()
			vis.name = "DetailVisual"
			crate.add_child(vis)
			_add_box(vis, "Core", Vector3(0, 0.39, 0), Vector3(0.90, 0.74, 0.90), panel_blue)
			_add_box(vis, "Lid", Vector3(0, 0.80, 0), Vector3(0.94, 0.09, 0.94), panel_white)
			_add_box(vis, "BaseRim", Vector3(0, 0.04, 0), Vector3(0.94, 0.08, 0.94), dark_trim)
			for side_z in [-0.46, 0.46]:
				_add_box(vis, "Rib_%s" % side_z, Vector3(0, 0.42, side_z), Vector3(0.84, 0.08, 0.03), iron_mat)
			for side_x in [-0.46, 0.46]:
				_add_box(vis, "RibX_%s" % side_x, Vector3(side_x, 0.42, 0), Vector3(0.03, 0.08, 0.84), iron_mat)
			_add_box(vis, "Latch", Vector3(0.47, 0.74, 0), Vector3(0.03, 0.11, 0.14), steel_mat)

	# 4. EquipmentBench_East (2.95, 0, 1.9) -> size 0.75 x 0.52 x 1.3
	var bench := cage.get_node_or_null("Furniture/EquipmentBench_East")
	if bench:
		(bench.get_node("Mesh") as MeshInstance3D).visible = false
		var vis := Node3D.new()
		vis.name = "DetailVisual"
		bench.add_child(vis)
		_add_box(vis, "TopDeck", Vector3(0, 0.49, 0), Vector3(0.75, 0.05, 1.30), steel_mat)
		_add_box(vis, "LowerShelf", Vector3(0, 0.14, 0), Vector3(0.68, 0.03, 1.22), dark_trim)
		for bx in [-0.33, 0.33]:
			for bz in [-0.60, 0.60]:
				_add_box(vis, "BLeg_%s_%s" % [bx, bz], Vector3(bx, 0.24, bz), Vector3(0.05, 0.48, 0.05), iron_mat)
		_add_box(vis, "ToolCase", Vector3(0.04, 0.56, -0.25), Vector3(0.32, 0.10, 0.44), panel_blue).rotation_degrees.y = -11.0


static func _make_water_drip(parent: Node, p_name: String, pos: Vector3) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = p_name
	p.amount = 5
	p.lifetime = 0.82
	p.one_shot = false
	p.emitting = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	proc.direction = Vector3(0, -1, 0)
	proc.spread = 1.5
	proc.initial_velocity_min = 0.05
	proc.initial_velocity_max = 0.14
	proc.gravity = Vector3(0, -9.8, 0)
	proc.scale_min = 0.8
	proc.scale_max = 1.15
	p.process_material = proc

	var drop := SphereMesh.new()
	drop.radius = 0.0085
	drop.height = 0.028
	drop.radial_segments = 6
	drop.rings = 4
	var dm := StandardMaterial3D.new()
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.72, 0.80, 0.86, 0.58)
	dm.roughness = 0.06
	dm.metallic = 0.10
	drop.material = dm
	p.draw_pass_1 = drop

	parent.add_child(p)
	p.global_position = pos
	return p


static func _make_dust_particles(parent: Node) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = "AbandonedDustMotes"
	p.amount = 18
	p.lifetime = 6.0
	p.emitting = true
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(3.2, 1.1, 3.2)
	proc.direction = Vector3(0.15, 0.08, 0.1)
	proc.spread = 180.0
	proc.initial_velocity_min = 0.02
	proc.initial_velocity_max = 0.07
	proc.gravity = Vector3(0.0, -0.01, 0.0)
	proc.scale_min = 0.4
	proc.scale_max = 0.8
	p.process_material = proc
	var q := QuadMesh.new()
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.albedo_color = Color(0.78, 0.84, 0.88, 0.15)
	q.material = qm
	q.size = Vector2(0.018, 0.018)
	p.draw_pass_1 = q
	parent.add_child(p)
	p.global_position = Vector3(0.0, 1.65, 0.0)
	return p


static func _add_pipe_seg(parent: Node, n: String, a: Vector3, b: Vector3, radius: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var diff := b - a
	var length := diff.length()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = maxf(length, 0.02)
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = (a + b) * 0.5
	var dir := diff.normalized()
	if absf(dir.dot(Vector3.UP)) > 0.999:
		mi.rotation_degrees = Vector3.ZERO
	elif absf(dir.x) > 0.99:
		mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	elif absf(dir.z) > 0.99:
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	else:
		mi.look_at(b, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	return mi


static func _add_elbow_hub(parent: Node, pos: Vector3, r: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = r * 1.18
	sph.height = r * 2.36
	sph.radial_segments = 14
	sph.rings = 10
	mi.mesh = sph
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos


static func _add_flange_coupling(parent: Node, pos: Vector3, axis: String, r: float, mat: Material, add_bolts: bool) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 1.48
	cyl.bottom_radius = r * 1.48
	cyl.height = 0.075
	cyl.radial_segments = 16
	mi.mesh = cyl
	mi.material_override = mat
	parent.add_child(mi)
	mi.global_position = pos
	if axis == "x":
		mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	elif axis == "z":
		mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	if add_bolts:
		for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
			var off := Vector3.ZERO
			var br := r * 1.24
			if axis == "x":
				off = Vector3(0.0, cos(ang) * br, sin(ang) * br)
			elif axis == "z":
				off = Vector3(cos(ang) * br, sin(ang) * br, 0.0)
			else:
				off = Vector3(cos(ang) * br, 0.0, sin(ang) * br)
			_add_box(parent, "Bolt", pos + off, Vector3(0.025, 0.025, 0.025), mat)


static func _add_mineral_crust(parent: Node, pos: Vector3, r: float, crust_mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 1.52
	cyl.bottom_radius = r * 1.38
	cyl.height = 0.03
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = crust_mat
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0.0, -r * 0.45, 0.0)


static func _add_ceiling_hanger(parent: Node, pipe_pos: Vector3, r: float, mat: Material) -> void:
	var rod_top := 3.20
	var h := maxf(rod_top - pipe_pos.y, 0.05)
	_add_box(parent, "DropRod", Vector3(pipe_pos.x, pipe_pos.y + h * 0.5, pipe_pos.z), Vector3(0.028, h, 0.028), mat)
	_add_box(parent, "CeilPlate", Vector3(pipe_pos.x, 3.19, pipe_pos.z), Vector3(0.14, 0.02, 0.14), mat)
	_add_box(parent, "Saddle", pipe_pos, Vector3(r * 2.3, r * 2.3, 0.06), mat)


static func _add_wall_bracket(parent: Node, pipe_pos: Vector3, normal_dir: Vector3, r: float, mat: Material) -> void:
	var plate_pos := Vector3(
		-3.99 if normal_dir.x > 0.5 else (3.99 if normal_dir.x < -0.5 else pipe_pos.x),
		pipe_pos.y,
		pipe_pos.z
	)
	_add_box(parent, "WallPlate", plate_pos, Vector3(0.025, 0.16, 0.24), mat)
	_add_box(parent, "StandOff", (plate_pos + pipe_pos) * 0.5, Vector3(0.20, 0.05, 0.06), mat)
	_add_box(parent, "Clamp", pipe_pos, Vector3(r * 2.25, 0.06, r * 2.25), mat)


static func _add_spoked_valve(parent: Node, pipe_pos: Vector3, dir_out: Vector3, brass_mat: Material, wheel_mat: Material) -> void:
	var hub := Node3D.new()
	hub.name = "GateValve"
	parent.add_child(hub)
	hub.global_position = pipe_pos

	# Valve stem extending out from pipe center
	var stem := MeshInstance3D.new()
	var stem_cyl := CylinderMesh.new()
	stem_cyl.top_radius = 0.024
	stem_cyl.bottom_radius = 0.032
	stem_cyl.height = 0.18
	stem_cyl.radial_segments = 10
	stem.mesh = stem_cyl
	stem.material_override = brass_mat
	hub.add_child(stem)
	stem.position = dir_out * 0.09
	stem.rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# Spoked wheel rim
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.115
	torus.outer_radius = 0.155
	torus.rings = 18
	torus.ring_segments = 8
	rim.mesh = torus
	rim.material_override = wheel_mat
	hub.add_child(rim)
	rim.position = dir_out * 0.18
	rim.rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# Cross spokes inside wheel
	for rot_x in [0.0, 90.0]:
		var spoke := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.02, 0.26, 0.022)
		spoke.mesh = box
		spoke.material_override = wheel_mat
		hub.add_child(spoke)
		spoke.position = dir_out * 0.18
		spoke.rotation_degrees = Vector3(rot_x, 0.0, 0.0)


static func _add_pressure_gauge(parent: Node, pos: Vector3, rot_y: float, brass_mat: Material) -> void:
	var gauge := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.07
	cyl.bottom_radius = 0.07
	cyl.height = 0.045
	cyl.radial_segments = 14
	gauge.mesh = cyl
	gauge.material_override = brass_mat
	parent.add_child(gauge)
	gauge.global_position = pos
	gauge.rotation_degrees = Vector3(0.0, rot_y, 90.0)


static func _add_steel_drum(parent: Node3D, pos: Vector3, dark_mat: Material, rust_mat: Material) -> void:
	var drum := Node3D.new()
	drum.name = "IndustrialOilDrum"
	parent.add_child(drum)
	drum.global_position = pos

	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.28
	cyl.height = 0.86
	cyl.radial_segments = 18
	body.mesh = cyl
	body.material_override = dark_mat
	drum.add_child(body)
	body.position = Vector3(0, 0.43, 0)

	# Faded blue-grey middle paint band & rolling ribs
	var band := MeshInstance3D.new()
	var band_cyl := CylinderMesh.new()
	band_cyl.top_radius = 0.283
	band_cyl.bottom_radius = 0.283
	band_cyl.height = 0.28
	band_cyl.radial_segments = 18
	band.mesh = band_cyl
	band.material_override = _make_solid_metal(Color("#5A758A"), 0.35, 0.72)
	drum.add_child(band)
	band.position = Vector3(0, 0.43, 0)

	for ry in [0.03, 0.28, 0.58, 0.83]:
		var hoop := MeshInstance3D.new()
		var h_cyl := CylinderMesh.new()
		h_cyl.top_radius = 0.292
		h_cyl.bottom_radius = 0.292
		h_cyl.height = 0.025
		h_cyl.radial_segments = 18
		hoop.mesh = h_cyl
		hoop.material_override = rust_mat
		drum.add_child(hoop)
		hoop.position = Vector3(0, ry, 0)


static func _add_box(parent: Node, n: String, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = n
	var box := BoxMesh.new()
	box.size = sz
	mi.mesh = box
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	return mi


static func _add_decal_quad(parent: Node, pos: Vector3, sz: Vector2, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = sz
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = pos
	mi.rotation_degrees = rot_deg
	return mi


static func _make_world_shader_mat(
	alb_path: String,
	nrm_path: String,
	rgh_path: String,
	tint: Color,
	is_horizontal: bool,
	horiz_scale: float,
	room_height: float,
	normal_strength: float,
	metallic: float
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(WORLD_SHADER_PATH) as Shader
	mat.set_shader_parameter("albedo_tex", _load_tex(alb_path))
	mat.set_shader_parameter("normal_tex", _load_tex(nrm_path))
	mat.set_shader_parameter("rough_tex", _load_tex(rgh_path))
	mat.set_shader_parameter("tint_color", tint)
	mat.set_shader_parameter("is_horizontal", is_horizontal)
	mat.set_shader_parameter("horiz_scale", horiz_scale)
	mat.set_shader_parameter("room_height", room_height)
	mat.set_shader_parameter("normal_strength", normal_strength)
	mat.set_shader_parameter("metallic_val", metallic)
	return mat


static func _make_pbr_mat(
	alb_path: String,
	nrm_path: String,
	rgh_path: String,
	tint: Color,
	metallic: float,
	roughness: float,
	uv_scale: Vector3,
	normal_scale: float
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_scale = uv_scale
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var alb := _load_tex(alb_path)
	if alb:
		mat.albedo_texture = alb
	var nrm := _load_tex(nrm_path)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = normal_scale
		mat.normal_texture = nrm
	var rgh := _load_tex(rgh_path)
	if rgh:
		mat.roughness_texture = rgh
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	return mat


static func _make_crack_mat(alb_path: String, nrm_path: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _load_tex(alb_path)
	var nrm := _load_tex(nrm_path)
	if nrm:
		mat.normal_enabled = true
		mat.normal_scale = 1.4
		mat.normal_texture = nrm
	mat.roughness = 0.94
	return mat


static func _make_solid_metal(col: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
