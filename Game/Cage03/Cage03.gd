extends Node3D

signal lighting_phase_changed(lights_on: bool, elapsed_seconds: float)

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const LIGHTS_ON_DURATION: float = 5.0
const LIGHTS_OFF_DURATION: float = 2.0
const CYCLE_TOTAL_DURATION: float = LIGHTS_ON_DURATION + LIGHTS_OFF_DURATION

const VALID_CLUE_POSITIONS: Array[Vector3] = [
	Vector3(-1.35, 0.015, -2.35),
	Vector3(1.35, 0.015, -2.15),
	Vector3(-1.45, 0.015, -0.35),
	Vector3(1.45, 0.015, -0.35),
	Vector3(0.15, 0.015, -1.25),
	Vector3(-1.35, 0.015, 1.35),
	Vector3(1.45, 0.015, 1.35),
	Vector3(-1.05, 0.015, 2.85),
	Vector3(0.45, 0.015, -2.95),
]

@export var keypad_interact_distance: float = 2.15
@export var clue_interact_distance: float = 2.0
@export var door_open_offset: float = 1.25
@export var door_open_duration: float = 1.1

var is_lights_on: bool = true
var is_door_unlocked: bool = false
var cage_completed: bool = false
var player_near_keypad: bool = false
var player_near_clue: bool = false
var active_clue_position: Vector3 = Vector3.ZERO

var _cycle_elapsed: float = 0.0
var _door_strip_mat: StandardMaterial3D
var _keypad_led_mat: StandardMaterial3D
var _ceiling_strip_mat: StandardMaterial3D
var _accent_trim_mat: StandardMaterial3D
var _plaque_board_mat: StandardMaterial3D
var _clue_glint_mat: StandardMaterial3D
var _hidden_markings: Array[Node] = []
var _plaque_marks: Array[Node] = []

# Decay overlay materials (leaking pipes, wet patches, stains, debris)
var _pipe_mat: StandardMaterial3D
var _wet_patch_mat: StandardMaterial3D
var _puddle_mat: StandardMaterial3D
var _stain_mat: StandardMaterial3D
var _debris_mat: StandardMaterial3D

# Decay nodes (created at runtime)
var _ceiling_pipes: Array[MeshInstance3D] = []
var _wall_pipes: Array[MeshInstance3D] = []
var _drip_particles_left: GPUParticles3D
var _drip_particles_right: GPUParticles3D
var _drip_emitters: Array[GPUParticles3D] = []
var _puddles: Array[MeshInstance3D] = []
var _stains: Array[MeshInstance3D] = []
var _debris_props: Array[MeshInstance3D] = []
var _drip_audio: AudioStreamPlayer

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var main_spot_light: SpotLight3D = $Main_Spot_Light
@onready var chamber_fill_light: OmniLight3D = $Chamber_Fill_Light
@onready var chamber_bounce_light: OmniLight3D = $Chamber_Bounce_Light
@onready var plaque_light: OmniLight3D = $ReferencePlaque/PlaqueLight
@onready var plaque_board: MeshInstance3D = $ReferencePlaque/Board
@onready var cycle_click_sound: AudioStreamPlayer = $Cycle_Click_Sound
@onready var mission_poster: Node3D = $MissionPoster

@onready var player: CharacterBody3D = $Player
@onready var keypad_area: Area3D = $KeypadUnit/KeypadArea
@onready var keypad_led: MeshInstance3D = $KeypadUnit/KeypadLED
@onready var keypad_light: OmniLight3D = $KeypadUnit/KeypadLight
@onready var floor_clue: Area3D = $FloorClue
@onready var floor_clue_glint: MeshInstance3D = $FloorClue/SlateGlint
@onready var left_door: MeshInstance3D = $Door/LeftDoor
@onready var right_door: MeshInstance3D = $Door/RightDoor
@onready var door_status_bar: MeshInstance3D = $Chamber/DoorFrame/Door_Status_Bar
@onready var door_status_light: OmniLight3D = $Door/Door_Status_Light
@onready var door_sound: AudioStreamPlayer3D = $Door/Door_Sound
@onready var exit_zone: Area3D = $ExitZone
@onready var ambient_audio: AudioStreamPlayer = $Ambient_Audio
@onready var complete_sound: AudioStreamPlayer = $Complete_Sound

@onready var status_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/Status_Label
@onready var info_row_phase_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/InfoRow/Phase_Label
@onready var flashlight_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/InfoRow/Flashlight_Label
@onready var interact_prompt: Control = $UI/HUD/Interact_Prompt
@onready var prompt_label: Label = $UI/HUD/Interact_Prompt/Prompt_Label
@onready var reticle: Control = $UI/HUD/Reticle
@onready var keypad_ui: Control = $UI/KeypadUI
@onready var clue_ui: Control = $UI/ClueUI
@onready var completion_overlay: Control = $UI/Completion_Overlay


func _ready() -> void:
	GameState.ensure_input_actions()
	GameState.is_transitioning = false
	_apply_cage03_materials()
	_build_industrial_decay()
	_setup_audio()
	_collect_puzzle_marks()

	is_door_unlocked = false
	cage_completed = false
	_cycle_elapsed = 0.0
	interact_prompt.visible = false
	completion_overlay.visible = false

	player.position = Vector3(0.0, 0.0, 2.0)
	player.rotation = Vector3.ZERO
	player.set_input_locked(false)
	player.allow_flashlight = true
	player.set_flashlight_active(false, true)
	_update_flashlight_display(false)

	keypad_ui.target_code = "4719"
	keypad_ui.terminal_title = "CAGE 03 EXIT TERMINAL"
	clue_ui.cage_number = 3
	clue_ui.clue_text = "Not everything is visible at once. Read the symbol sequence beside the exit while the lights are ON, then check the dark walls during each 2-second blackout to match each symbol to its digit."

	status_label.text = "OBJECTIVE: OBSERVE LIGHT CYCLE  ·  UNLOCK SOUTH EXIT"

	keypad_area.body_entered.connect(_on_keypad_body_entered)
	keypad_area.body_exited.connect(_on_keypad_body_exited)
	floor_clue.body_entered.connect(_on_clue_body_entered)
	floor_clue.body_exited.connect(_on_clue_body_exited)
	exit_zone.body_entered.connect(_on_exit_zone_entered)
	player.flashlight_toggled.connect(_on_player_flashlight_toggled)

	keypad_ui.code_accepted.connect(_on_keypad_code_accepted)
	keypad_ui.closed.connect(_on_modal_closed)
	clue_ui.closed.connect(_on_modal_closed)

	call_deferred("_place_random_floor_clue")
	set_lighting_phase(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _apply_cage03_materials() -> void:
	# Abandoned underground industrial theme (damp grime-stained light-blue/slate concrete + corroded steel)
	var floor_mat := ProceduralMaterials.create_floor_surface(Color("#5C7082"), 0.22, 0.54)
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#7B92A6"), 0.06, 0.86)
	var ceiling_mat := ProceduralMaterials.create_concrete_wall(Color("#64798C"), 0.06, 0.88)
	var pillar_mat := ProceduralMaterials.create_brushed_metal(Color("#365B82"), 0.62, 0.44)
	var furniture_mat := ProceduralMaterials.create_brushed_metal(Color("#4E6E92"), 0.48, 0.52)
	var door_mat := ProceduralMaterials.create_brushed_metal(Color("#496D91"), 0.68, 0.38)
	var slate_mat := ProceduralMaterials.create_brushed_metal(Color("#1A222C"), 0.72, 0.42)

	$Chamber/Floor/FloorMesh.material_override = floor_mat
	$Chamber/Ceiling.material_override = ceiling_mat
	for wall_name in ["NorthWall", "WestWall", "EastWall", "SouthWall_Left", "SouthWall_Right", "SouthWall_Top"]:
		(get_node("Chamber/%s/Mesh" % wall_name) as MeshInstance3D).material_override = wall_mat

	_accent_trim_mat = ProceduralMaterials.create_emissive_trim(Color("#38BDF8"), 1.1)
	for child in $Chamber/Pillars.get_children():
		if child is MeshInstance3D:
			if child.name.begins_with("Strip_"):
				child.material_override = _accent_trim_mat
			else:
				child.material_override = pillar_mat

	_ceiling_strip_mat = ProceduralMaterials.create_emissive_trim(Color("#E0F4FF"), 2.2)
	$Chamber/CeilingLightDiffuser.material_override = _ceiling_strip_mat

	for item in $Furniture.get_children():
		for sub in item.get_children():
			if sub is MeshInstance3D:
				sub.material_override = furniture_mat

	$Chamber/DoorFrame/Jamb_Left.material_override = pillar_mat
	$Chamber/DoorFrame/Jamb_Right.material_override = pillar_mat
	$Chamber/DoorFrame/Header.material_override = pillar_mat
	$Chamber/AirlockCorridor/Airlock_Left/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Right/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Back/Mesh.material_override = wall_mat
	$Chamber/AirlockCorridor/Airlock_Ceiling.material_override = ceiling_mat

	left_door.material_override = door_mat
	right_door.material_override = door_mat

	_door_strip_mat = ProceduralMaterials.create_emissive_trim(Color("#E74C3C"), 1.5)
	$Door/LeftDoor/LeftDoor_Strip.material_override = _door_strip_mat
	$Door/RightDoor/RightDoor_Strip.material_override = _door_strip_mat
	door_status_bar.material_override = _door_strip_mat

	_keypad_led_mat = ProceduralMaterials.create_emissive_trim(Color("#E74C3C"), 1.8)
	keypad_led.material_override = _keypad_led_mat
	$KeypadUnit/KeypadBody.material_override = pillar_mat
	$FloorClue/SlateMesh.material_override = slate_mat

	_plaque_board_mat = ProceduralMaterials.create_paper_surface(Color("#E8F3FC"), 0.78)
	plaque_board.material_override = _plaque_board_mat

	_clue_glint_mat = StandardMaterial3D.new()
	_clue_glint_mat.albedo_color = Color("#38BDF8")
	_clue_glint_mat.emission_enabled = true
	_clue_glint_mat.emission = Color("#38BDF8")
	_clue_glint_mat.emission_energy_multiplier = 0.65
	floor_clue_glint.material_override = _clue_glint_mat


func _build_industrial_decay() -> void:
	_pipe_mat = ProceduralMaterials.create_rusted_pipe_material(Color("#5E4132"), 0.58, 0.54)
	var dark_iron_mat := ProceduralMaterials.create_rusted_pipe_material(Color("#38363A"), 0.65, 0.48)
	_wet_patch_mat = ProceduralMaterials.create_wet_concrete_material(Color("#2D3D4A"), 0.14, 0.30)
	_puddle_mat = ProceduralMaterials.create_puddle_material(Color("#1A2A35"))
	_stain_mat = ProceduralMaterials.create_stain_material(Color("#263038"))
	var mould_stain_mat := ProceduralMaterials.create_stain_material(Color("#243326"))
	_debris_mat = ProceduralMaterials.create_cardboard_material(Color("#6E5942"), 0.02, 0.88)

	var pipes_root := Node3D.new()
	pipes_root.name = "PipesAndDecay"
	add_child(pipes_root)

	# ===== CEILING CYLINDRICAL DRAINAGE NETWORK =====
	_add_pipe(pipes_root, "CeilingPipe_North", Vector3(0.0, 2.86, -2.8), Vector3(8.0, 0.16, 0.16), _pipe_mat)
	_add_pipe(pipes_root, "CeilingPipe_Mid", Vector3(0.0, 2.92, 0.25), Vector3(8.0, 0.12, 0.12), dark_iron_mat)
	_add_pipe(pipes_root, "CeilingPipe_South", Vector3(0.0, 2.86, 2.2), Vector3(8.0, 0.15, 0.15), _pipe_mat)
	_add_pipe(pipes_root, "CeilingPipe_CrossW", Vector3(-2.6, 2.84, -0.3), Vector3(0.13, 0.13, 5.2), _pipe_mat)
	_add_pipe(pipes_root, "CeilingPipe_CrossE", Vector3(2.6, 2.84, -0.3), Vector3(0.13, 0.13, 5.2), dark_iron_mat)

	# Flanged collars & brackets along ceiling runs
	for bx in [-3.2, -1.6, 0.0, 1.6, 3.2]:
		_add_pipe(pipes_root, "CeilingBracketN_%s" % str(bx), Vector3(bx, 2.97, -2.8), Vector3(0.09, 0.22, 0.09), dark_iron_mat, true)
		_add_pipe(pipes_root, "CeilingBracketS_%s" % str(bx), Vector3(bx, 2.97, 2.2), Vector3(0.09, 0.22, 0.09), dark_iron_mat, true)

	# ===== WALL DRAINAGE PIPES (positioned clear of HiddenMarkings, Poster, Plaque & Keypad) =====
	_add_pipe(pipes_root, "NorthWallPipe_L", Vector3(-3.35, 1.48, -3.90), Vector3(0.14, 2.96, 0.14), _pipe_mat)
	_add_pipe(pipes_root, "NorthWallPipe_R", Vector3(3.35, 1.48, -3.90), Vector3(0.14, 2.96, 0.14), dark_iron_mat)
	_add_pipe(pipes_root, "NorthWallPipe_Top", Vector3(0.0, 2.66, -3.90), Vector3(6.8, 0.12, 0.12), _pipe_mat)

	_add_pipe(pipes_root, "WestWallPipe_N", Vector3(-3.90, 1.48, -2.65), Vector3(0.15, 2.96, 0.15), _pipe_mat)
	_add_pipe(pipes_root, "WestWallPipe_S", Vector3(-3.90, 1.48, 2.25), Vector3(0.13, 2.96, 0.13), dark_iron_mat)
	_add_pipe(pipes_root, "WestWallPipe_High", Vector3(-3.90, 2.58, -0.2), Vector3(0.12, 0.12, 5.2), _pipe_mat)

	_add_pipe(pipes_root, "EastWallPipe_N", Vector3(3.90, 1.48, -2.45), Vector3(0.14, 2.96, 0.14), dark_iron_mat)
	_add_pipe(pipes_root, "EastWallPipe_S", Vector3(3.90, 1.48, 1.75), Vector3(0.16, 2.96, 0.16), _pipe_mat)
	_add_pipe(pipes_root, "EastWallPipe_High", Vector3(3.90, 2.40, -0.35), Vector3(0.13, 0.13, 4.4), _pipe_mat)

	_add_pipe(pipes_root, "SouthWallPipe_W", Vector3(-3.45, 1.48, 3.90), Vector3(0.13, 2.96, 0.13), dark_iron_mat)
	_add_pipe(pipes_root, "SouthWallPipe_E", Vector3(3.45, 1.48, 3.90), Vector3(0.13, 2.96, 0.13), _pipe_mat)

	# Flanged leak joints & rusted valve wheels
	_add_pipe(pipes_root, "LeakJoint_1", Vector3(2.2, 2.86, -2.8), Vector3(0.28, 0.24, 0.24), dark_iron_mat)
	_add_pipe(pipes_root, "LeakJoint_2", Vector3(-1.8, 2.86, 2.2), Vector3(0.28, 0.24, 0.24), dark_iron_mat)
	_add_pipe(pipes_root, "LeakJoint_3", Vector3(3.84, 2.40, 0.65), Vector3(0.22, 0.22, 0.30), dark_iron_mat)
	_add_pipe(pipes_root, "LeakJoint_4", Vector3(-3.84, 2.58, -1.8), Vector3(0.22, 0.22, 0.30), dark_iron_mat)

	var valve_e := _add_pipe(pipes_root, "ValveWheel_E", Vector3(3.75, 1.48, 1.75), Vector3(0.05, 0.32, 0.32), _pipe_mat)
	valve_e.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	var valve_w := _add_pipe(pipes_root, "ValveWheel_W", Vector3(-3.75, 1.42, 2.25), Vector3(0.05, 0.28, 0.28), _pipe_mat)
	valve_w.rotation_degrees = Vector3(0.0, 0.0, 90.0)

	# ===== 4 WATER LEAKS (drip emitters, organic wet patches, shiny oil puddles) =====
	_drip_particles_left = _make_drip_particles(pipes_root, "DripParticles_1", Vector3(2.2, 2.75, -2.8))
	_drip_particles_right = _make_drip_particles(pipes_root, "DripParticles_2", Vector3(-1.8, 2.75, 2.2))
	var drip_3 := _make_drip_particles(pipes_root, "DripParticles_3", Vector3(3.72, 2.30, 0.65))
	var drip_4 := _make_drip_particles(pipes_root, "DripParticles_4", Vector3(-3.72, 2.48, -1.8))
	_drip_emitters = [_drip_particles_left, _drip_particles_right, drip_3, drip_4]

	var leak_floor_pts: Array[Vector3] = [
		Vector3(2.2, 0.011, -2.8),
		Vector3(-1.8, 0.011, 2.2),
		Vector3(3.45, 0.011, 0.65),
		Vector3(-3.45, 0.011, -1.8),
	]
	var puddle_radii := [0.95, 0.85, 0.72, 0.78]
	for idx in range(leak_floor_pts.size()):
		var pt: Vector3 = leak_floor_pts[idx]
		var r: float = puddle_radii[idx]
		_add_wet_patch(pipes_root, Vector3(pt.x, 0.005, pt.z), r * 1.45)
		_puddles.append(_add_puddle(pipes_root, pt, r))

	# ===== OIL, GRIME & MOULD WALL STAINS (avoiding HiddenMarkings & Poster/Plaque) =====
	_stains = [
		_add_stain_plane(pipes_root, Vector3(-3.35, 1.55, -3.88), Vector2(1.05, 2.8), Vector3(0.0, 0.0, 0.0), _stain_mat),
		_add_stain_plane(pipes_root, Vector3(3.35, 1.55, -3.88), Vector2(1.05, 2.8), Vector3(0.0, 0.0, 0.0), mould_stain_mat),
		_add_stain_plane(pipes_root, Vector3(0.2, 1.45, -3.88), Vector2(1.4, 2.5), Vector3(0.0, 0.0, 0.0), _stain_mat),
		_add_stain_plane(pipes_root, Vector3(3.88, 1.45, 0.85), Vector2(1.3, 2.6), Vector3(0.0, -90.0, 0.0), _stain_mat),
		_add_stain_plane(pipes_root, Vector3(3.88, 1.35, -2.45), Vector2(1.1, 2.4), Vector3(0.0, -90.0, 0.0), mould_stain_mat),
		_add_stain_plane(pipes_root, Vector3(-3.88, 1.45, -2.35), Vector2(1.2, 2.6), Vector3(0.0, 90.0, 0.0), _stain_mat),
		_add_stain_plane(pipes_root, Vector3(-3.88, 1.35, 2.25), Vector2(1.1, 2.5), Vector3(0.0, 90.0, 0.0), mould_stain_mat),
		_add_stain_plane(pipes_root, Vector3(3.35, 1.35, 3.88), Vector2(1.0, 2.4), Vector3(0.0, 180.0, 0.0), _stain_mat),
	]

	# ===== ABANDONED INDUSTRIAL DEBRIS & FLOOR CLUTTER =====
	_add_debris_prop(pipes_root, "PaperSheet_1", Vector3(-2.3, 0.012, -1.3), Vector3(0.42, 0.005, 0.3), _debris_mat, 18.0)
	_add_debris_prop(pipes_root, "PaperSheet_2", Vector3(2.5, 0.012, 2.7), Vector3(0.38, 0.005, 0.28), _debris_mat, -34.0)
	_add_debris_prop(pipes_root, "PaperSheet_3", Vector3(-0.7, 0.012, 3.15), Vector3(0.4, 0.005, 0.32), _debris_mat, 42.0)

	_add_debris_prop(pipes_root, "CardboardBox_1", Vector3(-3.45, 0.18, -3.35), Vector3(0.5, 0.36, 0.5), _debris_mat, 14.0)
	_add_debris_prop(pipes_root, "CardboardBox_2", Vector3(-3.42, 0.5, -3.35), Vector3(0.34, 0.28, 0.34), _debris_mat, -22.0)
	_add_debris_prop(pipes_root, "RubblePlate_NW", Vector3(-3.3, 0.025, -3.3), Vector3(0.95, 0.05, 0.8), dark_iron_mat, 12.0)
	_add_debris_prop(pipes_root, "RubblePlate_SE", Vector3(3.25, 0.025, 2.65), Vector3(0.9, 0.05, 0.95), dark_iron_mat, -19.0)
	_add_debris_prop(pipes_root, "FallenPipe_SW", Vector3(-2.95, 0.05, 2.95), Vector3(0.10, 0.10, 1.15), _pipe_mat, 38.0)
	_add_debris_prop(pipes_root, "OilDrum_SE", Vector3(3.32, 0.28, 2.95), Vector3(0.34, 0.56, 0.34), _pipe_mat, 0.0)
	_add_debris_prop(pipes_root, "Can_1", Vector3(-2.9, 0.06, 1.9), Vector3(0.09, 0.12, 0.09), dark_iron_mat, 0.0)
	_add_debris_prop(pipes_root, "Can_2", Vector3(3.15, 0.06, -1.65), Vector3(0.09, 0.12, 0.09), _pipe_mat, 0.0)
	_add_debris_prop(pipes_root, "ConcreteChunk_1", Vector3(1.15, 0.045, -3.45), Vector3(0.18, 0.09, 0.16), _wet_patch_mat, 25.0)
	_add_debris_prop(pipes_root, "ConcreteChunk_2", Vector3(-0.95, 0.04, 1.65), Vector3(0.16, 0.08, 0.15), _wet_patch_mat, -40.0)

	var panel_1 := _add_debris_prop(pipes_root, "BrokenPanel_1", Vector3(-3.78, 0.35, 0.85), Vector3(0.04, 0.7, 0.55), dark_iron_mat, 78.0)
	panel_1.rotation.x = deg_to_rad(-18.0)


func _add_pipe(parent: Node, pipe_name: String, pos: Vector3, size: Vector3, mat: Material, is_box_bracket: bool = false) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = pipe_name
	var rot_deg := Vector3.ZERO
	if is_box_bracket:
		var box := BoxMesh.new()
		box.size = size
		mesh_inst.mesh = box
	else:
		var cyl := CylinderMesh.new()
		cyl.radial_segments = 12
		if size.x >= size.y and size.x >= size.z and size.x > size.y * 1.4:
			var r := maxf(size.y, size.z) * 0.5
			cyl.top_radius = r
			cyl.bottom_radius = r
			cyl.height = size.x
			rot_deg = Vector3(0.0, 0.0, 90.0)
		elif size.z >= size.y and size.z >= size.x and size.z > size.y * 1.4:
			var r2 := maxf(size.x, size.y) * 0.5
			cyl.top_radius = r2
			cyl.bottom_radius = r2
			cyl.height = size.z
			rot_deg = Vector3(90.0, 0.0, 0.0)
		else:
			var r3 := maxf(size.x, size.z) * 0.5
			cyl.top_radius = r3
			cyl.bottom_radius = r3
			cyl.height = size.y
		mesh_inst.mesh = cyl

	mesh_inst.material_override = mat
	parent.add_child(mesh_inst)
	mesh_inst.global_position = pos
	mesh_inst.rotation_degrees = rot_deg
	return mesh_inst


func _make_drip_particles(parent: Node, particle_name: String, pos: Vector3) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = particle_name
	particles.amount = 10
	particles.lifetime = 0.85
	particles.one_shot = false
	particles.emitting = true

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINT
	process.direction = Vector3(0, -1, 0)
	process.spread = 2.0
	process.initial_velocity_min = 0.08
	process.initial_velocity_max = 0.22
	process.gravity = Vector3(0, -9.8, 0)
	process.scale_min = 0.35
	process.scale_max = 0.65

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(0.55, 0.80, 0.96, 0.0),
		Color(0.65, 0.88, 1.0, 0.85),
		Color(0.65, 0.88, 1.0, 0.85),
		Color(0.55, 0.80, 0.96, 0.0)
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	process.color_ramp = grad_tex
	particles.process_material = process

	var quad := QuadMesh.new()
	var quad_mat := StandardMaterial3D.new()
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	quad_mat.vertex_color_use_as_albedo = true
	quad.material = quad_mat
	quad.size = Vector2(0.012, 0.065)
	particles.draw_pass_1 = quad

	parent.add_child(particles)
	particles.global_position = pos
	return particles


func _add_puddle(parent: Node, pos: Vector3, radius: float) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 2.0)
	mesh_inst.mesh = mesh
	mesh_inst.material_override = _puddle_mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	mesh_inst.global_position = pos
	mesh_inst.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	return mesh_inst


func _add_wet_patch(parent: Node, pos: Vector3, radius: float) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(radius * 2.0, radius * 2.0)
	mesh_inst.mesh = mesh
	mesh_inst.material_override = _wet_patch_mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	mesh_inst.global_position = pos
	mesh_inst.rotation_degrees = Vector3(-90.0, randf_range(0.0, 360.0), 0.0)
	return mesh_inst


func _add_stain_plane(parent: Node, pos: Vector3, size: Vector2, rotation_deg: Vector3, stain_material: Material = null) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	mesh_inst.mesh = mesh
	mesh_inst.material_override = stain_material if stain_material != null else _stain_mat
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh_inst)
	mesh_inst.global_position = pos
	mesh_inst.rotation_degrees = rotation_deg
	return mesh_inst


func _add_debris_prop(parent: Node, prop_name: String, pos: Vector3, size: Vector3, mat: Material, rot_y_deg: float) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var mesh: Mesh
	if size.x == size.y and size.y == size.z and size.x < 0.15:
		var sphere := SphereMesh.new()
		sphere.radius = size.x * 0.5
		sphere.height = size.x
		sphere.radial_segments = 8
		sphere.rings = 6
		mesh = sphere
	elif size.x == size.z and size.y > size.x * 1.2 and size.x < 0.45:
		var cyl := CylinderMesh.new()
		cyl.top_radius = size.x * 0.5
		cyl.bottom_radius = size.x * 0.5
		cyl.height = size.y
		cyl.radial_segments = 10
		mesh = cyl
	else:
		var box := BoxMesh.new()
		box.size = size
		mesh = box

	mesh_inst.mesh = mesh
	mesh_inst.material_override = mat
	mesh_inst.name = prop_name
	parent.add_child(mesh_inst)
	mesh_inst.global_position = pos
	mesh_inst.rotation_degrees.y = rot_y_deg
	_debris_props.append(mesh_inst)
	return mesh_inst


func _update_decay_visibility(lights_on: bool) -> void:
	var particle_alpha := 0.25 if not lights_on else 0.9
	for emitter in _drip_emitters:
		if is_instance_valid(emitter):
			emitter.modulate = Color(1, 1, 1, particle_alpha)

	if _puddle_mat:
		_puddle_mat.emission_enabled = false


func _setup_audio() -> void:
	ambient_audio.stream = ProceduralAudio.create_dark_ambient_hum()
	ambient_audio.play()
	_drip_audio = AudioStreamPlayer.new()
	_drip_audio.name = "Drip_Audio"
	_drip_audio.stream = ProceduralAudio.create_industrial_drip_ambience()
	_drip_audio.volume_db = -8.0
	_drip_audio.bus = &"Master"
	add_child(_drip_audio)
	_drip_audio.play()
	door_sound.stream = ProceduralAudio.create_door_mechanism()
	complete_sound.stream = ProceduralAudio.create_completion_chord()
	cycle_click_sound.stream = ProceduralAudio.create_flashlight_click()


func _collect_puzzle_marks() -> void:
	_hidden_markings.clear()
	for child in $HiddenMarkings.get_children():
		_hidden_markings.append(child)

	_plaque_marks.clear()
	for child in $ReferencePlaque/Marks.get_children():
		_plaque_marks.append(child)


func set_lighting_phase(lights_on: bool) -> void:
	is_lights_on = lights_on

	if world_env and world_env.environment:
		world_env.environment.background_color = Color(0.68, 0.84, 0.96) if lights_on else Color(0.005, 0.008, 0.015)
		world_env.environment.ambient_light_color = Color(0.84, 0.92, 1.0) if lights_on else Color(0.0, 0.0, 0.0)
		world_env.environment.ambient_light_energy = 0.28 if lights_on else 0.0

	main_spot_light.visible = lights_on
	chamber_fill_light.visible = lights_on
	chamber_bounce_light.visible = lights_on
	plaque_light.visible = lights_on
	door_status_light.visible = lights_on
	keypad_light.visible = lights_on

	if _ceiling_strip_mat:
		_ceiling_strip_mat.emission_energy_multiplier = 2.2 if lights_on else 0.0
	if _accent_trim_mat:
		_accent_trim_mat.emission_energy_multiplier = 1.1 if lights_on else 0.0
	if _door_strip_mat:
		var door_em := 2.4 if is_door_unlocked else 1.5
		_door_strip_mat.emission_energy_multiplier = door_em if lights_on else 0.0
	if _keypad_led_mat:
		_keypad_led_mat.emission_energy_multiplier = 1.8 if lights_on else 0.0
	if _plaque_board_mat:
		_plaque_board_mat.albedo_color = Color("#E8F3FC") if lights_on else Color("#0A0D12")
	if _clue_glint_mat:
		_clue_glint_mat.emission_energy_multiplier = 0.65 if lights_on else 0.0

	if mission_poster and mission_poster.has_method("set_illuminated"):
		mission_poster.set_illuminated(lights_on)

	for pm in _plaque_marks:
		if pm and pm.has_method("set_mark_visible"):
			pm.set_mark_visible(lights_on)

	for hm in _hidden_markings:
		if hm and hm.has_method("set_mark_visible"):
			hm.set_mark_visible(not lights_on)

	if info_row_phase_label:
		if lights_on:
			info_row_phase_label.text = "LIGHTS: ON (5s)"
			info_row_phase_label.add_theme_color_override("font_color", Color(0.65, 0.92, 1.0))
		else:
			info_row_phase_label.text = "LIGHTS: OFF (2s)"
			info_row_phase_label.add_theme_color_override("font_color", Color(0.42, 0.72, 0.9))

	lighting_phase_changed.emit(lights_on, _cycle_elapsed)


func _process(delta: float) -> void:
	# Single authoritative cycle clock (5s ON / 2s OFF, zero accumulated drift)
	_cycle_elapsed += delta
	var cycle_pos := fmod(_cycle_elapsed, CYCLE_TOTAL_DURATION)
	var should_be_on := cycle_pos < LIGHTS_ON_DURATION
	if should_be_on != is_lights_on:
		cycle_click_sound.play()
		set_lighting_phase(should_be_on)

	if cage_completed or keypad_ui.visible or clue_ui.visible:
		interact_prompt.visible = false
		return

	var target := _get_current_interact_target()
	if target == "keypad":
		interact_prompt.visible = true
		prompt_label.text = "[ E ]  USE EXIT TERMINAL"
		reticle.modulate = Color(0.42, 0.85, 1.0, 1.0)
	elif target == "clue":
		interact_prompt.visible = true
		if GameState.is_clue_purchased(3):
			prompt_label.text = "[ E ]  READ OPTIONAL CLUE (UNLOCKED)"
		else:
			prompt_label.text = "[ E ]  INSPECT OPTIONAL CLUE"
		reticle.modulate = Color(0.42, 0.85, 1.0, 1.0)
	else:
		interact_prompt.visible = false
		reticle.modulate = Color(0.65, 0.84, 0.96, 0.6)


func _place_random_floor_clue(rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var candidates: Array[Vector3] = VALID_CLUE_POSITIONS.duplicate()
	for i in range(candidates.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Vector3 = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var chosen: Vector3 = candidates[0]
	for pos in candidates:
		if is_floor_position_clear(pos):
			chosen = pos
			break

	active_clue_position = chosen
	floor_clue.position = chosen
	floor_clue.rotation.y = rng.randf_range(0.0, TAU)


func is_floor_position_clear(pos: Vector3) -> bool:
	if absf(pos.x) > 3.55 or absf(pos.z) > 3.55:
		return false
	var space_state := get_world_3d().direct_space_state
	if space_state == null:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.35
	shape.height = 0.4
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.25, pos.z))
	query.collision_mask = 1
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hits := space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider: Variant = hit.get("collider")
		if collider is Node and (collider as Node).name != "Floor":
			return false
	return true


func _unhandled_input(event: InputEvent) -> void:
	if cage_completed or keypad_ui.visible or clue_ui.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("interact"):
			var target := _get_current_interact_target()
			if target == "keypad":
				open_keypad_modal()
				get_viewport().set_input_as_handled()
			elif target == "clue":
				open_clue_modal()
				get_viewport().set_input_as_handled()


func _get_current_interact_target() -> String:
	var collider: Object = player.get_raycast_collider()
	if not is_door_unlocked:
		if collider == keypad_area or (collider is Node and keypad_area.is_ancestor_of(collider as Node)):
			return "keypad"
	if collider == floor_clue or (collider is Node and floor_clue.is_ancestor_of(collider as Node)):
		return "clue"

	if not is_door_unlocked:
		if player_near_keypad or player.global_position.distance_to(keypad_area.global_position) <= keypad_interact_distance:
			return "keypad"
	if player_near_clue or player.global_position.distance_to(floor_clue.global_position) <= clue_interact_distance:
		return "clue"

	return ""


func open_keypad_modal() -> void:
	if is_door_unlocked or cage_completed:
		return
	player.set_input_locked(true)
	interact_prompt.visible = false
	keypad_ui.open_keypad()


func open_clue_modal() -> void:
	if cage_completed:
		return
	player.set_input_locked(true)
	interact_prompt.visible = false
	clue_ui.open_clue_dialog()


func _on_modal_closed() -> void:
	if cage_completed:
		return
	player.set_input_locked(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_player_flashlight_toggled(is_active: bool) -> void:
	_update_flashlight_display(is_active)


func _update_flashlight_display(is_active: bool) -> void:
	if flashlight_label:
		flashlight_label.text = "FLASHLIGHT: ON [F]" if is_active else "FLASHLIGHT: IN BAG [F]"


func _on_keypad_code_accepted() -> void:
	if is_door_unlocked:
		return
	is_door_unlocked = true
	player.set_input_locked(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	status_label.text = "DOOR UNLOCKED  //  PROCEED THROUGH SOUTH EXIT"

	var tween := create_tween()
	tween.set_parallel(true)
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(_door_strip_mat, "emission", Color("#38BDF8"), 0.4)
	tween.tween_property(_door_strip_mat, "emission_energy_multiplier", 2.4 if is_lights_on else 0.0, 0.4)
	tween.tween_property(_keypad_led_mat, "emission", Color("#38BDF8"), 0.35)
	tween.tween_property(door_status_light, "light_color", Color("#38BDF8"), 0.4)
	tween.tween_property(keypad_light, "light_color", Color("#38BDF8"), 0.4)
	tween.tween_property(left_door, "position:x", -0.6 - door_open_offset, door_open_duration)
	tween.tween_property(right_door, "position:x", 0.6 + door_open_offset, door_open_duration)
	door_sound.play()


func _on_keypad_body_entered(body: Node3D) -> void:
	if body == player:
		player_near_keypad = true


func _on_keypad_body_exited(body: Node3D) -> void:
	if body == player:
		player_near_keypad = false


func _on_clue_body_entered(body: Node3D) -> void:
	if body == player:
		player_near_clue = true


func _on_clue_body_exited(body: Node3D) -> void:
	if body == player:
		player_near_clue = false


func _on_exit_zone_entered(body: Node3D) -> void:
	if body == player and is_door_unlocked and not cage_completed:
		cage_completed = true
		player.set_input_locked(true)
		interact_prompt.visible = false
		$UI/HUD/HeaderPanel.visible = false
		$UI/HUD/Controls_Hint.visible = false
		reticle.visible = false
		complete_sound.play()

		var cine := create_tween()
		cine.set_ease(Tween.EASE_OUT)
		cine.set_trans(Tween.TRANS_CUBIC)
		cine.tween_property(ambient_audio, "volume_db", -24.0, 0.9)

		completion_overlay.show_completion(3, GameState.CAGE03_SCENE, "", "ALL THREE CAGES COMPLETED")
