extends CharacterBody3D

signal flashlight_toggled(is_active: bool)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")
const ProceduralMaterials = preload("res://Scripts/ProceduralMaterials.gd")

@export var move_speed: float = 4.8
@export var mouse_sensitivity: float = 0.0025
@export var allow_flashlight: bool = true
@export var combat_override_asd: bool = false

var camera_pitch: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var input_locked: bool = false
var is_flashlight_equipped: bool = false
var is_flashlight_on: bool = false

var _flashlight_tween: Tween
var _equipped_pos := Vector3(0.28, -0.22, -0.44)
var _stowed_pos := Vector3(0.28, -0.52, -0.24)
var _lens_mat: StandardMaterial3D

@onready var camera: Camera3D = $FP_Camera
@onready var interact_ray: RayCast3D = $FP_Camera/InteractRay
@onready var flashlight_rig: Node3D = $FP_Camera/FlashlightRig
@onready var flashlight_spot: SpotLight3D = $FP_Camera/FlashlightRig/FlashlightSpot
@onready var flashlight_lens: MeshInstance3D = $FP_Camera/FlashlightRig/FlashlightLens
@onready var flashlight_click: AudioStreamPlayer3D = $FP_Camera/FlashlightRig/FlashlightClick


func _ready() -> void:
	GameState.ensure_input_actions()
	flashlight_click.stream = ProceduralAudio.create_flashlight_click()

	$FP_Camera/FlashlightRig/FlashlightHandle.material_override = ProceduralMaterials.create_brushed_metal(Color(0.08, 0.09, 0.11), 0.85, 0.35)
	$FP_Camera/FlashlightRig/FlashlightHead.material_override = ProceduralMaterials.create_brushed_metal(Color(0.22, 0.25, 0.29), 0.9, 0.26)

	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color(0.18, 0.2, 0.22)
	_lens_mat.roughness = 0.25
	_lens_mat.emission_enabled = true
	_lens_mat.emission = Color(0.85, 0.92, 1.0)
	_lens_mat.emission_energy_multiplier = 0.0
	flashlight_lens.material_override = _lens_mat

	set_flashlight_active(false, true)
	camera.current = true


func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		velocity = Vector3.ZERO


func set_flashlight_active(active: bool, instant: bool = false) -> void:
	if not allow_flashlight:
		active = false

	is_flashlight_equipped = active
	is_flashlight_on = active
	flashlight_spot.visible = active
	_lens_mat.emission_energy_multiplier = 2.6 if active else 0.0

	if _flashlight_tween and _flashlight_tween.is_valid():
		_flashlight_tween.kill()

	if instant:
		flashlight_rig.position = _equipped_pos if active else _stowed_pos
		flashlight_rig.visible = active
	else:
		flashlight_click.play()
		if active:
			flashlight_rig.position = _stowed_pos
			flashlight_rig.visible = true
			_flashlight_tween = create_tween()
			_flashlight_tween.set_ease(Tween.EASE_OUT)
			_flashlight_tween.set_trans(Tween.TRANS_CUBIC)
			_flashlight_tween.tween_property(flashlight_rig, "position", _equipped_pos, 0.16)
		else:
			_flashlight_tween = create_tween()
			_flashlight_tween.set_ease(Tween.EASE_IN)
			_flashlight_tween.set_trans(Tween.TRANS_CUBIC)
			_flashlight_tween.tween_property(flashlight_rig, "position", _stowed_pos, 0.14)
			_flashlight_tween.finished.connect(func():
				if not is_flashlight_equipped:
					flashlight_rig.visible = false
			)

	flashlight_toggled.emit(active)


func toggle_flashlight() -> void:
	if not allow_flashlight or input_locked:
		return
	set_flashlight_active(not is_flashlight_equipped)


func get_raycast_collider() -> Object:
	if interact_ray.is_colliding():
		return interact_ray.get_collider()
	return null


func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			else:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return
		if event.is_action_pressed("toggle_flashlight"):
			toggle_flashlight()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		camera_pitch = clampf(
			camera_pitch - event.relative.y * mouse_sensitivity,
			deg_to_rad(-80.0),
			deg_to_rad(80.0)
		)
		camera.rotation.x = camera_pitch


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if input_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var input_vec := Vector2.ZERO
	if combat_override_asd:
		var fwd := 0.0
		var side := 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			fwd -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			fwd += 1.0
		if Input.is_key_pressed(KEY_LEFT):
			side -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			side += 1.0
		input_vec = Vector2(side, fwd)
		if input_vec.length() > 1.0:
			input_vec = input_vec.normalized()
	else:
		input_vec = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	direction.y = 0.0
	if direction.length() > 0.0:
		direction = direction.normalized()

	velocity.x = direction.x * move_speed
	velocity.z = direction.z * move_speed
	move_and_slide()
