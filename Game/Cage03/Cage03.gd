extends Node3D

signal lighting_phase_changed(lights_on: bool, elapsed_seconds: float)

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const Cage03Env = preload("res://Game/Cage03/Cage03Environment.gd")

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
var _grease_mat: StandardMaterial3D
var _cobweb_mat: StandardMaterial3D
var _dust_particles: GPUParticles3D
var _env_mats: Dictionary = {}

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
	var vp := get_viewport()
	if vp:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.scaling_3d_scale = 0.85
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
	GameState.current_cage = 3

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
	GameState.configure_mobile_controls({
		"cage": 3,
		"gameplay_active": true,
		"interact_visible": true,
		"interact_label": "USE",
		"interact_highlighted": false,
		"flashlight_visible": true,
		"flashlight_on": false,
		"combat_visible": false,
		"custom_actions": [],
	})
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action_triggered):
		GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)


func _apply_cage03_materials() -> void:
	_env_mats = Cage03Env.apply_materials(self)
	_accent_trim_mat = _env_mats.get("accent_trim_mat")
	_ceiling_strip_mat = _env_mats.get("ceiling_strip_mat")
	_door_strip_mat = _env_mats.get("door_strip_mat")
	_keypad_led_mat = _env_mats.get("keypad_led_mat")
	_plaque_board_mat = _env_mats.get("plaque_board_mat")
	_clue_glint_mat = _env_mats.get("clue_glint_mat")


func _build_industrial_decay() -> void:
	var built: Dictionary = Cage03Env.build_interior(self, _env_mats)
	_drip_emitters = built.get("drip_emitters", [])
	if _drip_emitters.size() >= 2:
		_drip_particles_left = _drip_emitters[0]
		_drip_particles_right = _drip_emitters[1]
	_dust_particles = built.get("dust_particles")
	_puddle_mat = built.get("puddle_mat")


func _update_decay_visibility(lights_on: bool) -> void:
	for emitter in _drip_emitters:
		if is_instance_valid(emitter):
			emitter.visible = lights_on
	if _dust_particles and is_instance_valid(_dust_particles):
		_dust_particles.visible = lights_on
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

	_update_decay_visibility(lights_on)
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
		GameState.set_mobile_gameplay_active(false)
		return

	GameState.set_mobile_gameplay_active(true)
	var target := _get_current_interact_target()
	if target == "keypad":
		interact_prompt.visible = true
		prompt_label.text = "[ E ]  USE EXIT TERMINAL"
		reticle.modulate = Color(0.42, 0.85, 1.0, 1.0)
		GameState.set_mobile_interact_state(true, "KEYPAD", true)
	elif target == "clue":
		interact_prompt.visible = true
		if GameState.is_clue_purchased(3):
			prompt_label.text = "[ E ]  READ OPTIONAL CLUE (UNLOCKED)"
		else:
			prompt_label.text = "[ E ]  INSPECT OPTIONAL CLUE"
		reticle.modulate = Color(0.42, 0.85, 1.0, 1.0)
		GameState.set_mobile_interact_state(true, "CLUE", true)
	else:
		interact_prompt.visible = false
		reticle.modulate = Color(0.65, 0.84, 0.96, 0.6)
		GameState.set_mobile_interact_state(true, "USE", false)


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


func _trigger_interact() -> bool:
	if cage_completed or keypad_ui.visible or clue_ui.visible:
		return false
	var target := _get_current_interact_target()
	if target == "keypad":
		open_keypad_modal()
		return true
	elif target == "clue":
		open_clue_modal()
		return true
	return false


func _on_mobile_action_triggered(action_name: String) -> void:
	if action_name == "interact":
		_trigger_interact()


func _unhandled_input(event: InputEvent) -> void:
	if cage_completed or keypad_ui.visible or clue_ui.visible:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("interact"):
			if _trigger_interact():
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
	GameState.set_mobile_gameplay_active(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)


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
	GameState.set_mobile_gameplay_active(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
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
		exit_zone.set_deferred("monitoring", false)
		player.set_input_locked(true)
		GameState.set_mobile_gameplay_active(false)
		interact_prompt.visible = false
		$UI/HUD/HeaderPanel.visible = false
		$UI/HUD/Controls_Hint.visible = false
		reticle.visible = false
		complete_sound.play()

		var cine := create_tween()
		cine.set_ease(Tween.EASE_OUT)
		cine.set_trans(Tween.TRANS_CUBIC)
		cine.tween_property(ambient_audio, "volume_db", -24.0, 0.9)

		completion_overlay.show_completion(3, GameState.CAGE03_SCENE, GameState.CAGE04_SCENE)
