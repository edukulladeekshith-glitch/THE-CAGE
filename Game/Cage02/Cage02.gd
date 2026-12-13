extends Node3D

const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const VALID_CLUE_POSITIONS: Array[Vector3] = [
	Vector3(-1.35, 0.015, -2.35),
	Vector3(1.35, 0.015, -2.25),
	Vector3(-1.25, 0.015, -0.45),
	Vector3(1.55, 0.015, -0.35),
	Vector3(0.15, 0.015, -1.35),
	Vector3(-1.45, 0.015, 1.35),
	Vector3(1.55, 0.015, 1.45),
	Vector3(-1.15, 0.015, 2.95),
	Vector3(1.25, 0.015, -3.15),
]

@export var keypad_interact_distance: float = 2.15
@export var clue_interact_distance: float = 2.0
@export var door_open_offset: float = 1.25
@export var door_open_duration: float = 1.1

var is_door_unlocked: bool = false
var cage_completed: bool = false
var player_near_keypad: bool = false
var player_near_clue: bool = false
var active_clue_position: Vector3 = Vector3.ZERO

var _door_strip_mat: StandardMaterial3D
var _keypad_led_mat: StandardMaterial3D

@onready var player: CharacterBody3D = $Player
@onready var keypad_area: Area3D = $KeypadUnit/KeypadArea
@onready var keypad_led: MeshInstance3D = $KeypadUnit/KeypadLED
@onready var keypad_light: OmniLight3D = $KeypadUnit/KeypadLight
@onready var floor_clue: Area3D = $FloorClue
@onready var left_door: MeshInstance3D = $Door/LeftDoor
@onready var right_door: MeshInstance3D = $Door/RightDoor
@onready var door_status_bar: MeshInstance3D = $Chamber/DoorFrame/Door_Status_Bar
@onready var door_status_light: OmniLight3D = $Door/Door_Status_Light
@onready var door_sound: AudioStreamPlayer3D = $Door/Door_Sound
@onready var exit_zone: Area3D = $ExitZone
@onready var ambient_audio: AudioStreamPlayer = $Ambient_Audio
@onready var complete_sound: AudioStreamPlayer = $Complete_Sound

@onready var panel_a: Node3D = $Panels/Panel_A
@onready var panel_b: Node3D = $Panels/Panel_B
@onready var panel_c: Node3D = $Panels/Panel_C
@onready var panel_d: Node3D = $Panels/Panel_D

@onready var status_label: Label = $UI/HUD/HeaderPanel/HeaderVBox/Status_Label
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
	GameState.current_cage = 2
	_apply_dark_materials()
	_setup_audio()
	_setup_panels()

	is_door_unlocked = false
	cage_completed = false
	interact_prompt.visible = false
	completion_overlay.visible = false

	player.position = Vector3(0.0, 0.0, 1.8)
	player.rotation = Vector3.ZERO
	player.set_input_locked(false)
	player.set_flashlight_active(false, true)

	_update_flashlight_display(false)
	status_label.text = "OBJECTIVE: EXPLORE CHAMBER  ·  UNLOCK SOUTH EXIT"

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
	GameState.configure_mobile_controls({
		"cage": 2,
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


func _apply_dark_materials() -> void:
	var floor_mat := ProceduralMaterials.create_floor_surface(Color("#101216"), 0.18, 0.78)
	var wall_mat := ProceduralMaterials.create_concrete_wall(Color("#0D0F13"), 0.06, 0.84)
	var pillar_mat := ProceduralMaterials.create_brushed_metal(Color("#1A1E24"), 0.72, 0.38)
	var furniture_mat := ProceduralMaterials.create_brushed_metal(Color("#1D2128"), 0.58, 0.46)
	var door_mat := ProceduralMaterials.create_brushed_metal(Color("#171B21"), 0.8, 0.34)
	var slate_mat := ProceduralMaterials.create_brushed_metal(Color("#23272E"), 0.75, 0.36)

	$Chamber/Floor/FloorMesh.material_override = floor_mat
	$Chamber/Ceiling.material_override = wall_mat
	for wall_name in ["NorthWall", "WestWall", "EastWall", "SouthWall_Left", "SouthWall_Right", "SouthWall_Top"]:
		get_node("Chamber/%s/Mesh" % wall_name).material_override = wall_mat

	for child in $Chamber/Pillars.get_children():
		if child is MeshInstance3D:
			child.material_override = pillar_mat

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
	$Chamber/AirlockCorridor/Airlock_Ceiling.material_override = wall_mat

	left_door.material_override = door_mat
	right_door.material_override = door_mat

	_door_strip_mat = ProceduralMaterials.create_emissive_trim(Color("#C0392B"), 1.6)
	$Door/LeftDoor/LeftDoor_Strip.material_override = _door_strip_mat
	$Door/RightDoor/RightDoor_Strip.material_override = _door_strip_mat
	door_status_bar.material_override = _door_strip_mat

	_keypad_led_mat = ProceduralMaterials.create_emissive_trim(Color("#C0392B"), 2.0)
	keypad_led.material_override = _keypad_led_mat
	$KeypadUnit/KeypadBody.material_override = pillar_mat
	$FloorClue/SlateMesh.material_override = slate_mat


func _setup_audio() -> void:
	ambient_audio.stream = ProceduralAudio.create_dark_ambient_hum()
	ambient_audio.play()
	door_sound.stream = ProceduralAudio.create_door_mechanism()
	complete_sound.stream = ProceduralAudio.create_completion_chord()


func _setup_panels() -> void:
	panel_a.configure("A", 2)
	panel_b.configure("B", 3)
	panel_c.configure("C", 9)
	panel_d.configure("D", 8)


func _place_random_floor_clue(rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	var candidates: Array[Vector3] = VALID_CLUE_POSITIONS.duplicate()
	# Fisher-Yates shuffle with provided RNG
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


func _process(_delta: float) -> void:
	if cage_completed or keypad_ui.visible or clue_ui.visible:
		interact_prompt.visible = false
		GameState.set_mobile_gameplay_active(false)
		return

	GameState.set_mobile_gameplay_active(true)
	var target := _get_current_interact_target()
	if target == "keypad":
		interact_prompt.visible = true
		prompt_label.text = "[ E ]  USE KEYPAD"
		reticle.modulate = Color(0.42, 0.82, 1.0, 1.0)
		GameState.set_mobile_interact_state(true, "KEYPAD", true)
	elif target == "clue":
		interact_prompt.visible = true
		if GameState.cage02_clue_purchased:
			prompt_label.text = "[ E ]  READ FLOOR CLUE (UNLOCKED)"
		else:
			prompt_label.text = "[ E ]  INSPECT FLOOR CLUE"
		reticle.modulate = Color(0.42, 0.82, 1.0, 1.0)
		GameState.set_mobile_interact_state(true, "CLUE", true)
	else:
		interact_prompt.visible = false
		reticle.modulate = Color(0.75, 0.82, 0.9, 0.55)
		GameState.set_mobile_interact_state(true, "USE", false)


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
	tween.tween_property(_door_strip_mat, "emission", Color("#2ECC71"), 0.4)
	tween.tween_property(_door_strip_mat, "emission_energy_multiplier", 2.4, 0.4)
	tween.tween_property(_keypad_led_mat, "emission", Color("#2ECC71"), 0.35)
	tween.tween_property(door_status_light, "light_color", Color("#2ECC71"), 0.4)
	tween.tween_property(keypad_light, "light_color", Color("#2ECC71"), 0.4)
	tween.tween_property(left_door, "position:x", -0.6 - door_open_offset, door_open_duration)
	tween.tween_property(right_door, "position:x", 0.6 + door_open_offset, door_open_duration)
	door_sound.play()


func _on_player_flashlight_toggled(is_active: bool) -> void:
	_update_flashlight_display(is_active)


func _update_flashlight_display(is_active: bool) -> void:
	if flashlight_label:
		flashlight_label.text = "FLASHLIGHT: ON [F]" if is_active else "FLASHLIGHT: IN BAG [F]"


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

		completion_overlay.show_completion(2, GameState.CAGE02_SCENE, GameState.CAGE03_SCENE)
