extends Node3D

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@export var player_speed: float = 5.0
@export var mouse_sensitivity: float = 0.0025
@export var console_activation_distance: float = 1.85
@export var door_open_offset: float = 2.0
@export var door_open_duration: float = 1.0

var is_door_open: bool = false
var console_activated: bool = false
var cage_completed: bool = false
var player_in_console_zone: bool = false
var camera_pitch: float = 0.0
var holo_time: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)

var _holo_screen_mat: ShaderMaterial
var _holo_ring_mat: ShaderMaterial
var _conduit_mat: ShaderMaterial
var _door_strip_mat: StandardMaterial3D

@onready var player: CharacterBody3D = $Player
@onready var camera: Camera3D = $Player/FP_Camera
@onready var console: Area3D = $Console
@onready var console_screen: MeshInstance3D = $Console/ConsoleScreen
@onready var console_sound: AudioStreamPlayer3D = $Console/Console_Sound
@onready var console_particles: GPUParticles3D = $Console/Console_Particles
@onready var console_burst_particles: GPUParticles3D = $Console/Console_Burst_Particles
@onready var console_glow_light: OmniLight3D = $Console/Console_Glow_Light
@onready var holo_outer: MeshInstance3D = $Console/Holo_Projection/Holo_Ring_Outer
@onready var holo_inner: MeshInstance3D = $Console/Holo_Projection/Holo_Ring_Inner
@onready var holo_core: MeshInstance3D = $Console/Holo_Projection/Holo_Core
@onready var door: Node3D = $Door
@onready var left_door: MeshInstance3D = $Door/LeftDoor
@onready var right_door: MeshInstance3D = $Door/RightDoor
@onready var left_door_strip: MeshInstance3D = $Door/LeftDoor/LeftDoor_Strip
@onready var right_door_strip: MeshInstance3D = $Door/RightDoor/RightDoor_Strip
@onready var door_status_bar: MeshInstance3D = $Chamber/DoorFrame/Door_Status_Bar
@onready var door_anim: AnimationPlayer = $Door/Door_AnimationPlayer
@onready var door_sound: AudioStreamPlayer3D = $Door/Door_Sound
@onready var door_steam_particles: GPUParticles3D = $Door/Door_Steam_Particles
@onready var door_status_light: OmniLight3D = $Door/Door_Status_Light
@onready var conduit_x: MeshInstance3D = $Chamber/FloorDeck/Conduit_X
@onready var conduit_z: MeshInstance3D = $Chamber/FloorDeck/Conduit_Z
@onready var exit_zone: Area3D = $ExitZone
@onready var ambient_audio: AudioStreamPlayer = $Ambient_Audio
@onready var complete_sound: AudioStreamPlayer = $Complete_Sound
@onready var interact_prompt: Control = $UI/HUD/Interact_Prompt
@onready var status_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/Status_Label
@onready var reticle: Control = $UI/HUD/Reticle
@onready var completion_overlay: Control = $UI/HUD/Completion_Overlay
@onready var continue_button: Button = $UI/HUD/Completion_Overlay/CenterBox/ActionButtons/Continue_Button
@onready var replay_button: Button = $UI/HUD/Completion_Overlay/CenterBox/ActionButtons/Replay_Button
@onready var confirm_dialog: Control = $UI/Confirm_Dialog


func _ready() -> void:
	_setup_input_actions()
	_apply_procedural_materials()
	_setup_procedural_audio()

	is_door_open = false
	console_activated = false
	cage_completed = false
	interact_prompt.visible = false
	$UI/HUD/HeaderPanel.visible = true
	$UI/HUD/Controls_Hint.visible = true
	reticle.visible = true
	completion_overlay.visible = false
	completion_overlay.modulate.a = 0.0
	console_particles.emitting = false
	console_burst_particles.emitting = false
	door_steam_particles.emitting = false
	console_glow_light.light_color = Color("#F59E0B")
	console_glow_light.light_energy = 0.45
	door_status_light.light_color = Color("#E74C3C")
	door_status_light.light_energy = 1.0
	status_label.text = "OBJECTIVE: ACTIVATE NORTH HOLO-TERMINAL"

	player.position = Vector3(0.0, 0.0, 0.0)
	player.rotation = Vector3.ZERO
	camera_pitch = 0.0
	camera.rotation = Vector3.ZERO
	camera.fov = 75.0
	camera.current = true

	console.body_entered.connect(_on_player_near_console)
	console.body_exited.connect(_on_player_left_console)
	door_anim.animation_finished.connect(_on_door_animation_finished)
	exit_zone.body_entered.connect(_on_exit_zone_entered)
	continue_button.pressed.connect(_on_continue_pressed)
	replay_button.pressed.connect(_on_replay_pressed)
	confirm_dialog.confirmed.connect(_on_confirm_next_cage)
	confirm_dialog.cancelled.connect(_on_confirm_cancelled)
	confirm_dialog.visible = false
	GameState.is_transitioning = false

	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	print("Cage 01: The Intro Chamber - Ready!")


func _apply_procedural_materials() -> void:
	var gunmetal_mat := ProceduralMaterials.create_brushed_metal(Color("#121821"), 0.82, 0.34, Vector3(2.0, 2.0, 2.0), 0.25)
	var floor_mat := ProceduralMaterials.create_brushed_metal(Color("#1B2430"), 0.65, 0.38, Vector3(1.8, 1.8, 1.8), 0.22)
	var panel_mat := ProceduralMaterials.create_panel_armor(Color("#1F2A38"), 0.35, 0.54)
	var door_slab_mat := ProceduralMaterials.create_brushed_metal(Color("#253242"), 0.72, 0.36, Vector3(2.0, 2.0, 2.0), 0.22)

	for child in $Chamber/FloorDeck.get_children():
		if child is MeshInstance3D and child.name.begins_with("Tile_"):
			child.material_override = floor_mat

	for child in $Chamber/WallPanels.get_children():
		if child is MeshInstance3D:
			if child.name.ends_with("_Trim"):
				continue
			elif child.name.ends_with("_Dado"):
				child.material_override = gunmetal_mat
			else:
				child.material_override = panel_mat

	for child in $Chamber/Pillars.get_children():
		if child is MeshInstance3D and child.name.begins_with("Pillar_"):
			child.material_override = gunmetal_mat

	$Chamber/CeilingDetails/Beam_North.material_override = gunmetal_mat
	$Chamber/CeilingDetails/Beam_South.material_override = gunmetal_mat
	$Chamber/DoorFrame/Jamb_Left.material_override = gunmetal_mat
	$Chamber/DoorFrame/Jamb_Right.material_override = gunmetal_mat
	$Chamber/DoorFrame/Header.material_override = gunmetal_mat
	$Chamber/AirlockCorridor/Airlock_Left/Mesh.material_override = panel_mat
	$Chamber/AirlockCorridor/Airlock_Right/Mesh.material_override = panel_mat
	$Chamber/AirlockCorridor/Airlock_Back/Mesh.material_override = gunmetal_mat

	$Console/ConsolePlinth.material_override = gunmetal_mat
	$Console/ConsoleBase.material_override = gunmetal_mat
	$Console/ConsoleCollar.material_override = gunmetal_mat

	_holo_screen_mat = ProceduralMaterials.create_holo_screen_material()
	console_screen.material_override = _holo_screen_mat

	_holo_ring_mat = ProceduralMaterials.create_holo_ring_material()
	holo_outer.material_override = _holo_ring_mat
	holo_inner.material_override = _holo_ring_mat
	holo_core.material_override = _holo_ring_mat

	_conduit_mat = ProceduralMaterials.create_conduit_material()
	conduit_x.material_override = _conduit_mat
	conduit_z.material_override = _conduit_mat

	left_door.material_override = door_slab_mat
	right_door.material_override = door_slab_mat
	$Door/LeftDoor/LeftDoor_Inlay.material_override = gunmetal_mat
	$Door/RightDoor/RightDoor_Inlay.material_override = gunmetal_mat
	$Door/LeftDoor/LeftDoor_Rib.material_override = door_slab_mat
	$Door/RightDoor/RightDoor_Rib.material_override = door_slab_mat

	_door_strip_mat = ProceduralMaterials.create_emissive_trim(Color("#E74C3C"), 2.0)
	left_door_strip.material_override = _door_strip_mat
	right_door_strip.material_override = _door_strip_mat
	door_status_bar.material_override = _door_strip_mat


func _setup_procedural_audio() -> void:
	ambient_audio.stream = ProceduralAudio.create_ambient_hum()
	ambient_audio.play()

	console_sound.stream = ProceduralAudio.create_console_chime()
	door_sound.stream = ProceduralAudio.create_door_mechanism()
	complete_sound.stream = ProceduralAudio.create_completion_chord()


func _setup_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("interact", [KEY_E])


func _ensure_key_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var already_bound := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey and ev.physical_keycode == keycode:
				already_bound = true
				break
		if not already_bound:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			InputMap.action_add_event(action_name, key_event)


func _unhandled_input(event: InputEvent) -> void:
	if cage_completed:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and not cage_completed:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if not cage_completed and event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pitch = clampf(
			camera_pitch - event.relative.y * mouse_sensitivity,
			deg_to_rad(-80.0),
			deg_to_rad(80.0)
		)
		camera.rotation.x = camera_pitch

	if not console_activated and _is_player_near_console():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_on_console_activated()


func _process(delta: float) -> void:
	holo_time += delta
	var spin_mult := 2.4 if console_activated else 0.75
	holo_outer.rotate_z(delta * 0.85 * spin_mult)
	holo_inner.rotate_y(-delta * 1.25 * spin_mult)
	holo_core.rotate_y(delta * 1.5 * spin_mult)
	holo_core.position.y = sin(holo_time * 2.2) * 0.03

	if console_activated or cage_completed:
		interact_prompt.visible = false
		reticle.modulate = Color(0.88, 0.95, 1.0, 0.7)
		return

	var near := _is_player_near_console()
	interact_prompt.visible = near
	if near:
		var pulse := 0.85 + 0.15 * sin(holo_time * 5.0)
		interact_prompt.modulate = Color(1.0, 1.0, 1.0, pulse)
		reticle.modulate = Color(0.25, 0.78, 1.0, 1.0)
	else:
		reticle.modulate = Color(0.88, 0.95, 1.0, 0.65)


func _physics_process(delta: float) -> void:
	if cage_completed:
		return

	if not player.is_on_floor():
		player.velocity.y -= gravity * delta
	else:
		player.velocity.y = 0.0

	var input_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := player.global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	direction.y = 0.0
	if direction.length() > 0.0:
		direction = direction.normalized()

	player.velocity.x = direction.x * player_speed
	player.velocity.z = direction.z * player_speed
	player.move_and_slide()


func _is_player_near_console() -> bool:
	if player_in_console_zone:
		return true
	return console.global_position.distance_to(player.global_position) < console_activation_distance


func _on_player_near_console(body: Node3D) -> void:
	if body == player:
		player_in_console_zone = true


func _on_player_left_console(body: Node3D) -> void:
	if body == player:
		player_in_console_zone = false
		interact_prompt.visible = false


func _on_console_activated() -> void:
	if console_activated:
		return
	console_activated = true
	interact_prompt.visible = false

	# 1. Holographic terminal & shader activation (#3498DB)
	var vfx_tween := create_tween()
	vfx_tween.set_parallel(true)
	vfx_tween.tween_method(
		func(val: float):
			_holo_screen_mat.set_shader_parameter("u_active", val)
			_holo_ring_mat.set_shader_parameter("u_active", val),
		0.0, 1.0, 0.45
	)
	vfx_tween.tween_property(console_glow_light, "light_color", Color("#3498DB"), 0.35)
	vfx_tween.tween_property(console_glow_light, "light_energy", 2.8, 0.4)

	# 2. Floor power conduit surge from console to door
	_conduit_mat.set_shader_parameter("u_active", 1.0)
	var conduit_tween := create_tween()
	conduit_tween.tween_method(
		func(val: float): _conduit_mat.set_shader_parameter("u_flow_progress", val),
		0.0, 1.0, 0.65
	)

	# 3. Layered console particle effects & uplink chime
	console_particles.emitting = true
	console_burst_particles.restart()
	console_sound.play()

	# 4. Unlock & animate blast door after brief 0.25s conduit charge feel
	if not is_door_open:
		_trigger_door_open()


func _trigger_door_open() -> void:
	is_door_open = true
	status_label.text = "DOOR UNLOCKED  //  PROCEED TO SOUTH AIRLOCK"

	var door_tween := create_tween()
	door_tween.set_parallel(true)
	door_tween.tween_property(_door_strip_mat, "emission", Color("#3498DB"), 0.4)
	door_tween.tween_property(_door_strip_mat, "emission_energy_multiplier", 2.8, 0.4)
	door_tween.tween_property(door_status_light, "light_color", Color("#3498DB"), 0.4)
	door_tween.tween_property(door_status_light, "light_energy", 1.8, 0.4)

	door_steam_particles.restart()
	door_sound.play()

	if door_anim.has_animation("door_open"):
		door_anim.play("door_open")
	else:
		var slide_tween := create_tween()
		slide_tween.set_parallel(true)
		slide_tween.set_ease(Tween.EASE_OUT)
		slide_tween.set_trans(Tween.TRANS_CUBIC)
		slide_tween.tween_property(left_door, "position:x", -door_open_offset, door_open_duration)
		slide_tween.tween_property(right_door, "position:x", door_open_offset, door_open_duration)
		slide_tween.finished.connect(func(): _on_door_animation_finished("door_open"))

	print("Cage 01: Door opened - Console activated!")


func _on_door_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"door_open":
		print("Cage 01: Door animation complete.")


func _on_exit_zone_entered(body: Node3D) -> void:
	if body == player and is_door_open and not cage_completed:
		cage_completed = true
		GameState.cage01_completed = true
		interact_prompt.visible = false
		$UI/HUD/HeaderPanel.visible = false
		$UI/HUD/Controls_Hint.visible = false
		reticle.visible = false
		status_label.text = "CAGE 01 COMPLETED"
		complete_sound.play()

		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		continue_button.disabled = false
		replay_button.disabled = false
		completion_overlay.visible = true
		completion_overlay.modulate.a = 0.0
		var cine_tween := create_tween()
		cine_tween.set_parallel(true)
		cine_tween.set_ease(Tween.EASE_OUT)
		cine_tween.set_trans(Tween.TRANS_CUBIC)
		cine_tween.tween_property(completion_overlay, "modulate:a", 1.0, 0.85)
		cine_tween.tween_property(camera, "fov", 66.0, 1.1)
		cine_tween.tween_property(ambient_audio, "volume_db", -24.0, 1.0)
		continue_button.grab_focus()

		print("Cage 01: Complete!")


func _on_continue_pressed() -> void:
	if not cage_completed or GameState.is_transitioning or confirm_dialog.visible:
		return
	confirm_dialog.open_dialog(
		"PROCEED TO NEXT CAGE?",
		"Are you ready to enter Cage 02?",
		"NEXT",
		"CANCEL"
	)


func _on_confirm_next_cage() -> void:
	if GameState.is_transitioning:
		return
	continue_button.disabled = true
	replay_button.disabled = true
	GameState.prepare_cage02_entry()
	GameState.transition_to_scene(GameState.CAGE02_SCENE)


func _on_confirm_cancelled() -> void:
	completion_overlay.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	continue_button.disabled = false
	replay_button.disabled = false
	continue_button.grab_focus()


func _on_replay_pressed() -> void:
	if GameState.is_transitioning or confirm_dialog.visible:
		return
	continue_button.disabled = true
	replay_button.disabled = true
	GameState.transition_to_scene(GameState.CAGE01_SCENE)
