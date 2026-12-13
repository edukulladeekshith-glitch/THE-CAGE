extends CharacterBody3D

signal flashlight_toggled(is_active: bool)
signal camera_mode_changed(mode: String)

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const MODE_A_OFFSET: Vector3 = Vector3(0.32, 0.24, 0.0)
const MODE_A_DIST: float = 2.10
const MODE_A_FOV: float = 68.0

const MODE_B_OFFSET: Vector3 = Vector3(0.46, 0.08, 0.0)
const MODE_B_DIST: float = 1.25
const MODE_B_FOV: float = 52.0

const MODE_FPP_OFFSET: Vector3 = Vector3(0.0, 0.07, 0.0)
const MODE_FPP_DIST: float = 0.0
const MODE_FPP_FOV: float = 74.0

const ACCEL_GROUND: float = 18.0
const DECEL_GROUND: float = 22.0
const WALK_SPEED_MULT: float = 0.46
const SPRINT_SPEED_MULT: float = 1.38
const BLOCK_SPEED_MULT: float = 0.56

const HAMMER_FPP_GLB: PackedScene = preload("res://Assets/Models/Tools/claw_hammer.glb")

@export var move_speed: float = 4.8
@export var mouse_sensitivity: float = 0.0025
@export var allow_flashlight: bool = true
@export var combat_override_asd: bool = false

var camera_pitch: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var input_locked: bool = false
var is_flashlight_equipped: bool = false
var is_flashlight_on: bool = false
var is_blocking: bool = false

var _target_arm_offset: Vector3 = MODE_A_OFFSET
var _target_arm_dist: float = MODE_A_DIST
var _target_fov: float = MODE_A_FOV
var _body_yaw_offset: float = 0.0
var _camera_toggle_msec: int = -10000
var _fpp_spot: SpotLight3D
var _fpp_hammer: Node3D
var _has_hammer: bool = false
var _step_audio: AudioStreamPlayer3D
var _step_timer: float = 0.0

@onready var body_pivot: Node3D = $BodyPivot
@onready var protagonist_rig: Node3D = $BodyPivot/ProtagonistRig
@onready var camera_pivot: Node3D = $CameraPivot
@onready var aim_origin: Node3D = $CameraPivot/AimOrigin
@onready var interact_ray: RayCast3D = $CameraPivot/AimOrigin/InteractRay
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/FP_Camera
@onready var flashlight_click: AudioStreamPlayer3D = $FlashlightClick


func _ready() -> void:
	GameState.ensure_input_actions()
	flashlight_click.stream = ProceduralAudio.create_flashlight_click()
	_setup_fpp_rig_and_audio()
	if interact_ray:
		interact_ray.add_exception(self)
	if spring_arm:
		spring_arm.add_excluded_object(get_rid())

	set_flashlight_active(false, true)
	apply_camera_mode(GameState.get_camera_mode(), true)
	camera.current = true
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action_triggered):
		GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)
	if not GameState.camera_mode_changed.is_connected(_on_global_camera_mode_changed):
		GameState.camera_mode_changed.connect(_on_global_camera_mode_changed)


func _on_mobile_action_triggered(action_name: String) -> void:
	if action_name == "toggle_flashlight":
		toggle_flashlight()


func _on_global_camera_mode_changed(mode: String) -> void:
	apply_camera_mode(mode, false)
	camera_mode_changed.emit(mode)


func _setup_fpp_rig_and_audio() -> void:
	if aim_origin:
		_fpp_spot = SpotLight3D.new()
		_fpp_spot.name = "FppFlashlightSpot"
		_fpp_spot.position = Vector3(-0.18, -0.14, -0.25)
		_fpp_spot.light_color = Color(0.95, 0.97, 1.0)
		_fpp_spot.light_energy = 4.4
		_fpp_spot.shadow_enabled = false
		_fpp_spot.spot_range = 18.0
		_fpp_spot.spot_attenuation = 1.05
		_fpp_spot.spot_angle = 36.0
		_fpp_spot.visible = false
		aim_origin.add_child(_fpp_spot)

		_fpp_hammer = Node3D.new()
		_fpp_hammer.name = "FppHammerMount"
		_fpp_hammer.position = Vector3(0.32, -0.24, -0.44)
		_fpp_hammer.rotation_degrees = Vector3(-16.0, -18.0, 10.0)
		var h_model := HAMMER_FPP_GLB.instantiate() as Node3D
		if h_model:
			h_model.scale = Vector3(0.18, 0.18, 0.18)
			_fpp_hammer.add_child(h_model)
		_fpp_hammer.visible = false
		aim_origin.add_child(_fpp_hammer)

	_step_audio = AudioStreamPlayer3D.new()
	_step_audio.name = "FootstepPlayer"
	_step_audio.stream = ProceduralAudio.create_footstep_thud()
	_step_audio.volume_db = -14.0
	_step_audio.max_db = -8.0
	add_child(_step_audio)


func apply_camera_mode(mode: String, instant: bool = false) -> void:
	var is_fpp := (mode == "fpp")
	if is_fpp:
		_target_arm_offset = MODE_FPP_OFFSET
		_target_arm_dist = MODE_FPP_DIST
		_target_fov = MODE_FPP_FOV
	elif mode == "mode_b":
		_target_arm_offset = MODE_B_OFFSET
		_target_arm_dist = MODE_B_DIST
		_target_fov = MODE_B_FOV
	else:
		_target_arm_offset = MODE_A_OFFSET
		_target_arm_dist = MODE_A_DIST
		_target_fov = MODE_A_FOV

	if spring_arm:
		spring_arm.collision_mask = 0 if is_fpp else 1
	if protagonist_rig and protagonist_rig.has_method("set_first_person_mode"):
		protagonist_rig.set_first_person_mode(is_fpp)
	if _fpp_spot:
		_fpp_spot.visible = is_fpp and is_flashlight_on
	if _fpp_hammer:
		_fpp_hammer.visible = is_fpp and _has_hammer

	if instant and spring_arm and camera:
		spring_arm.position = _target_arm_offset
		spring_arm.spring_length = _target_arm_dist
		camera.fov = _target_fov


func toggle_camera_mode() -> String:
	var now := Time.get_ticks_msec()
	if now - _camera_toggle_msec < 160:
		return GameState.get_camera_mode()
	_camera_toggle_msec = now
	return GameState.toggle_camera_mode()


func get_camera() -> Camera3D:
	return camera


func get_protagonist_rig() -> Node3D:
	return protagonist_rig


func set_hammer_equipped(equipped: bool) -> void:
	_has_hammer = equipped
	if protagonist_rig and protagonist_rig.has_method("set_hammer_equipped"):
		protagonist_rig.set_hammer_equipped(equipped)
	if _fpp_hammer:
		_fpp_hammer.visible = equipped and GameState.get_camera_mode() == "fpp"


func play_fpp_hammer_swing() -> void:
	if not _fpp_hammer or not _fpp_hammer.visible:
		return
	var tw := create_tween()
	tw.tween_property(_fpp_hammer, "rotation_degrees", Vector3(24.0, -14.0, -8.0), 0.14).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_fpp_hammer, "position", Vector3(0.30, -0.14, -0.40), 0.14)
	tw.tween_property(_fpp_hammer, "rotation_degrees", Vector3(-68.0, -20.0, 18.0), 0.14).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_fpp_hammer, "position", Vector3(0.24, -0.32, -0.58), 0.14)
	tw.tween_property(_fpp_hammer, "rotation_degrees", Vector3(-16.0, -18.0, 10.0), 0.28).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_fpp_hammer, "position", Vector3(0.32, -0.24, -0.44), 0.28)


func set_input_locked(locked: bool) -> void:
	input_locked = locked
	if locked:
		velocity = Vector3.ZERO


func set_flashlight_active(active: bool, instant: bool = false) -> void:
	if not allow_flashlight:
		active = false

	is_flashlight_equipped = active
	is_flashlight_on = active
	if not instant:
		flashlight_click.play()
	if protagonist_rig and protagonist_rig.has_method("set_flashlight_active"):
		protagonist_rig.set_flashlight_active(active)
	if _fpp_spot:
		_fpp_spot.visible = active and GameState.get_camera_mode() == "fpp"

	flashlight_toggled.emit(active)
	GameState.set_mobile_flashlight_state(active)


func toggle_flashlight() -> void:
	if not allow_flashlight or input_locked:
		return
	set_flashlight_active(not is_flashlight_equipped)


func get_raycast_collider() -> Object:
	if interact_ray and interact_ray.is_colliding():
		return interact_ray.get_collider()
	# Fallback check along camera screen center for close over-shoulder targets
	if camera and get_world_3d():
		var origin: Vector3 = camera.global_position
		var cam_fwd: Vector3 = -camera.global_transform.basis.z
		var arm_len: float = spring_arm.get_hit_length() if spring_arm else 2.0
		var query := PhysicsRayQueryParameters3D.create(origin, origin + cam_fwd * (arm_len + 3.0))
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = [get_rid()]
		var res := get_world_3d().direct_space_state.intersect_ray(query)
		if res.has("collider"):
			return res["collider"]
	return null


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if not input_locked and event.is_action_pressed("toggle_camera"):
			toggle_camera_mode()
			get_viewport().set_input_as_handled()
			return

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
		if event.device != -1 and not GameState.is_mobile_controls_active() and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
			return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		rotate_y(-event.relative.x * mouse_sensitivity)
		var pitch_lim := deg_to_rad(78.0 if GameState.get_camera_mode() == "fpp" else 65.0)
		camera_pitch = clampf(
			camera_pitch - event.relative.y * mouse_sensitivity,
			-pitch_lim,
			pitch_lim
		)
		_sync_camera_pitch()


func _sync_camera_pitch() -> void:
	if camera_pivot:
		camera_pivot.rotation.x = camera_pitch
	if aim_origin:
		aim_origin.rotation.x = 0.0


func _process(delta: float) -> void:
	# Smooth Dual Camera transition (Free Fire Mode A <-> RE4 Mode B)
	if spring_arm and camera:
		var t := clampf(delta * 10.0, 0.0, 1.0)
		spring_arm.position = spring_arm.position.lerp(_target_arm_offset, t)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, _target_arm_dist, t)
		camera.fov = lerpf(camera.fov, _target_fov, t)

	if not input_locked:
		var touch_look := GameState.consume_touch_look_delta()
		if touch_look != Vector2.ZERO:
			rotate_y(-touch_look.x)
			var touch_lim := deg_to_rad(78.0 if GameState.get_camera_mode() == "fpp" else 65.0)
			camera_pitch = clampf(
				camera_pitch - touch_look.y,
				-touch_lim,
				touch_lim
			)
			_sync_camera_pitch()

	if protagonist_rig and aim_origin:
		var aim_dir := -aim_origin.global_transform.basis.z
		protagonist_rig.aim_flashlight_toward(aim_dir, camera_pitch)
		protagonist_rig.set_look_offsets(camera_pitch, -_body_yaw_offset)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	if input_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if protagonist_rig and protagonist_rig.has_method("update_state"):
			protagonist_rig.update_state(Vector2.ZERO, combat_override_asd, false, delta, 0.0)
		return

	var input_vec := GameState.get_combined_move_vector(combat_override_asd)
	var input_mag := clampf(input_vec.length(), 0.0, 1.0)
	var direction := global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	direction.y = 0.0
	if direction.length() > 0.001:
		direction = direction.normalized()

	var is_sprinting := false
	var is_slow_walk := false
	if input_mag > 0.12 and not combat_override_asd:
		# Outside combat, Shift acts as Sprint when advancing forward; Alt or partial stick acts as Walk
		var shift_held := Input.is_action_pressed("block") or Input.is_key_pressed(KEY_SHIFT)
		var alt_held := Input.is_key_pressed(KEY_ALT)
		if shift_held and input_vec.y < -0.25:
			is_sprinting = true
		elif alt_held or input_mag < 0.55:
			is_slow_walk = true

	var target_speed := move_speed
	if combat_override_asd:
		target_speed = move_speed * (BLOCK_SPEED_MULT if is_blocking else 0.86)
	elif is_sprinting:
		target_speed = move_speed * SPRINT_SPEED_MULT
	elif is_slow_walk:
		target_speed = move_speed * WALK_SPEED_MULT

	var desired_speed := target_speed * input_mag
	if is_sprinting or is_slow_walk:
		desired_speed = target_speed
	var desired_vx := direction.x * desired_speed
	var desired_vz := direction.z * desired_speed
	var accel_rate := ACCEL_GROUND if input_mag > 0.05 else DECEL_GROUND
	velocity.x = move_toward(velocity.x, desired_vx, accel_rate * delta)
	velocity.z = move_toward(velocity.z, desired_vz, accel_rate * delta)
	move_and_slide()

	# Character body orientation:
	# - Mode B (RE4 OTS) / Combat / Flashlight Aim / Stationary: align smoothly with camera forward (-Z)
	# - Mode A (Free Fire) free exploration: face movement direction naturally when running/walking
	var target_yaw := 0.0
	var mode_a_free_move := (
		GameState.get_camera_mode() == "mode_a"
		and not combat_override_asd
		and not is_flashlight_on
		and input_mag > 0.15
		and input_vec.y <= 0.35
	)
	if mode_a_free_move:
		target_yaw = clampf(atan2(-input_vec.x, -input_vec.y), deg_to_rad(-70.0), deg_to_rad(70.0))

	_body_yaw_offset = lerp_angle(_body_yaw_offset, target_yaw, clampf(delta * 10.5, 0.0, 1.0))
	if body_pivot:
		body_pivot.rotation.y = _body_yaw_offset

	var horiz_spd := Vector2(velocity.x, velocity.z).length()
	var speed_norm := clampf(horiz_spd / maxf(move_speed, 0.1), 0.0, 1.45)

	# Compute local animation blend vector scaled to Walk(0.45) / Jog(0.90) / Sprint(1.40)
	var local_anim_vec := Vector2.ZERO
	if input_mag > 0.08:
		var dir_norm := input_vec.normalized()
		if mode_a_free_move:
			dir_norm = Vector2(0.0, -1.0)
		var gait_scale := 0.90
		if is_sprinting:
			gait_scale = 1.40
		elif is_slow_walk:
			gait_scale = 0.45
		elif dir_norm.y > 0.35:
			gait_scale = 0.60 # backward walk
		local_anim_vec = dir_norm * gait_scale

	if protagonist_rig and protagonist_rig.has_method("update_state"):
		protagonist_rig.update_state(local_anim_vec, combat_override_asd, is_blocking, delta, speed_norm)

	# Synchronized footstep cadence with subtle per-cage surface pitch variation
	if is_on_floor() and horiz_spd > 0.45:
		_step_timer -= delta * clampf(horiz_spd / 4.2, 0.65, 1.45)
		if _step_timer <= 0.0:
			_step_timer = 0.40
			if _step_audio:
				var base_pitch := 1.0
				if GameState.current_cage == 3:
					base_pitch = 1.18 # damp concrete/puddle tap
				elif GameState.current_cage == 4:
					base_pitch = 0.86 # heavy gritty concrete thud
				elif GameState.current_cage == 2:
					base_pitch = 0.94
				_step_audio.pitch_scale = base_pitch * randf_range(0.94, 1.06)
				_step_audio.play()
	else:
		_step_timer = 0.08
