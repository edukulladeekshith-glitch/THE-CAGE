extends CharacterBody3D

signal flashlight_toggled(is_active: bool)
signal camera_mode_changed(mode: String)
signal spear_thrown(spear_node: Node)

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
# Lazy-loaded so the game still loads when spear.glb asset is not yet provided.
const SPEAR_FPP_PATH: String = "res://Assets/Models/Tools/spear.glb"
var _spear_fpp_model: PackedScene = null

@export var move_speed: float = 4.8
@export var mouse_sensitivity: float = 0.0025
@export var allow_flashlight: bool = true
@export var combat_override_asd: bool = false
@export var allow_jump: bool = false
@export var allow_crouch: bool = false
@export var jump_velocity: float = 4.6
@export var crouch_speed_mult: float = 0.54

var camera_pitch: float = 0.0
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var input_locked: bool = false
var is_flashlight_equipped: bool = false
var is_flashlight_on: bool = false
var is_blocking: bool = false
var is_crouching: bool = false
var _crouch_blend: float = 0.0
var _dodge_vel: Vector3 = Vector3.ZERO
var _dodge_timer: float = 0.0
var _dodge_invuln_timer: float = 0.0
var _capsule_shape: CapsuleShape3D = null
var _cage06_weapon_id: String = "none"

var _target_arm_offset: Vector3 = MODE_A_OFFSET
var _target_arm_dist: float = MODE_A_DIST
var _target_fov: float = MODE_A_FOV
var _body_yaw_offset: float = 0.0
var _camera_toggle_msec: int = -10000
var _fpp_spot: SpotLight3D
var _fpp_hammer: Node3D
var _fpp_spear: Node3D
var _has_hammer: bool = false
var _has_spear: bool = false
var _spear_throw_cooldown: float = 0.0
const SPEAR_THROW_COOLDOWN: float = 1.2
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
	var cap_col := get_node_or_null("CapsuleCollider") as CollisionShape3D
	if cap_col and cap_col.shape is CapsuleShape3D:
		_capsule_shape = (cap_col.shape as CapsuleShape3D).duplicate() as CapsuleShape3D
		cap_col.shape = _capsule_shape
	if interact_ray:
		interact_ray.add_exception(self)
	if spring_arm:
		spring_arm.add_excluded_object(get_rid())

	set_flashlight_active(false, true)
	apply_camera_mode(GameState.get_camera_mode(), true)
	camera.current = true
	call_deferred("_capture_mouse_if_gameplay")
	if not GameState.mobile_action_triggered.is_connected(_on_mobile_action_triggered):
		GameState.mobile_action_triggered.connect(_on_mobile_action_triggered)
	if not GameState.camera_mode_changed.is_connected(_on_global_camera_mode_changed):
		GameState.camera_mode_changed.connect(_on_global_camera_mode_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		call_deferred("_capture_mouse_if_gameplay")
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		velocity.x = 0.0
		velocity.z = 0.0
		is_blocking = false


func _capture_mouse_if_gameplay() -> void:
	if not is_inside_tree() or input_locked or get_tree().paused:
		return
	if GameState.is_mobile_controls_active():
		return
	var mc := GameState.get("mobile_controls_node") as CanvasLayer
	if mc and mc.has_method("is_pause_open") and mc.is_pause_open():
		return
	if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _on_mobile_action_triggered(action_name: String) -> void:
	if action_name == "toggle_flashlight":
		toggle_flashlight()
	elif action_name == "toggle_crouch" and allow_crouch and not input_locked:
		set_crouching(not is_crouching)
	elif action_name == "jump" and allow_jump and is_on_floor() and not input_locked and not combat_override_asd:
		_trigger_jump()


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

		_fpp_spear = Node3D.new()
		_fpp_spear.name = "FppSpearMount"
		_fpp_spear.position = Vector3(0.28, -0.18, -0.35)
		_fpp_spear.rotation_degrees = Vector3(-10.0, -15.0, 5.0)
		if ResourceLoader.exists(SPEAR_FPP_PATH):
			_spear_fpp_model = load(SPEAR_FPP_PATH) as PackedScene
		if _spear_fpp_model:
			var s_model := _spear_fpp_model.instantiate() as Node3D
			if s_model:
				s_model.scale = Vector3(0.15, 0.15, 0.15)
				_fpp_spear.add_child(s_model)
		else:
			var shaft_m := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.015
			cyl.bottom_radius = 0.018
			cyl.height = 1.2
			cyl.radial_segments = 10
			shaft_m.mesh = cyl
			shaft_m.rotation_degrees = Vector3(90, 0, 0)
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color("#3D2B1F")
			shaft_m.material_override = sm
			_fpp_spear.add_child(shaft_m)
		_fpp_spear.visible = false
		aim_origin.add_child(_fpp_spear)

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
	if _fpp_spear:
		_fpp_spear.visible = is_fpp and _has_spear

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


func equip_spear(spear_scene: PackedScene) -> void:
	_has_spear = true
	if protagonist_rig and protagonist_rig.has_method("set_spear_equipped"):
		protagonist_rig.set_spear_equipped(true)
	if _fpp_spear:
		_fpp_spear.visible = _has_spear and GameState.get_camera_mode() == "fpp"


func throw_spear() -> void:
	if not _has_spear or _spear_throw_cooldown > 0.0 or input_locked:
		return

	# Play spear throw animation on protagonist rig
	if protagonist_rig and protagonist_rig.has_method("play_spear_throw"):
		protagonist_rig.play_spear_throw()

	# FPP spear throw animation
	if _fpp_spear and _fpp_spear.visible:
		play_fpp_spear_throw()

	# Spawn spear projectile
	var spear_scene := preload("res://Assets/Models/Tools/spear.tscn") as PackedScene
	var spear := spear_scene.instantiate() as RigidBody3D
	if spear:
		var parent_node := get_tree().current_scene if get_tree().current_scene != null else get_tree().root
		parent_node.add_child(spear)
		var cam_fwd: Vector3 = -camera.global_transform.basis.z
		var arm_len: float = spring_arm.get_hit_length() if (spring_arm and GameState.get_camera_mode() != "fpp") else 0.0
		var launch_pos: Vector3 = camera.global_position + cam_fwd * (arm_len + 0.65) + Vector3(0.0, 0.06, 0.0)
		var launch_dir: Vector3 = cam_fwd
		if get_world_3d():
			var aim_query := PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position + cam_fwd * 45.0)
			aim_query.collide_with_areas = true
			aim_query.collide_with_bodies = true
			aim_query.exclude = [get_rid()]
			var aim_res := get_world_3d().direct_space_state.intersect_ray(aim_query)
			if aim_res.has("position"):
				var to_hit: Vector3 = (aim_res["position"] as Vector3) - launch_pos
				if to_hit.length() > 1.2:
					launch_dir = to_hit.normalized()
		spear.launch(launch_pos, launch_dir, self)
		spear_thrown.emit(spear)

	_has_spear = false
	_spear_throw_cooldown = SPEAR_THROW_COOLDOWN

	if protagonist_rig and protagonist_rig.has_method("set_spear_equipped"):
		protagonist_rig.set_spear_equipped(false)
	if _fpp_spear:
		_fpp_spear.visible = false

	# Update HUD
	GameState.cage05_spear_obtained = false
	GameState.save_progress()


func play_fpp_spear_throw() -> void:
	if not _fpp_spear or not _fpp_spear.visible:
		return
	var tw := create_tween()
	# Wind up
	tw.tween_property(_fpp_spear, "rotation_degrees", Vector3(30.0, -10.0, 10.0), 0.15).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_fpp_spear, "position", Vector3(0.25, -0.10, -0.30), 0.15)
	# Throw forward
	tw.tween_property(_fpp_spear, "rotation_degrees", Vector3(-45.0, -20.0, 0.0), 0.12).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_fpp_spear, "position", Vector3(0.20, -0.25, -0.60), 0.12)
	# Release spear (hide it)
	tw.tween_callback(func():
		_fpp_spear.visible = false
	)
	# Recovery
	tw.tween_property(_fpp_spear, "rotation_degrees", Vector3(-10.0, -15.0, 5.0), 0.25).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_fpp_spear, "position", Vector3(0.28, -0.18, -0.35), 0.25)
	tw.tween_callback(func():
		_fpp_spear.visible = _has_spear and GameState.get_camera_mode() == "fpp"
	)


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
		if event.is_action_pressed("toggle_flashlight"):
			toggle_flashlight()
			return
		if event.is_action_pressed("throw_spear"):
			throw_spear()
			return
		if allow_crouch and event.is_action_pressed("crouch"):
			set_crouching(not is_crouching)
			get_viewport().set_input_as_handled()
			return
		if allow_jump and not combat_override_asd and event.is_action_pressed("jump") and is_on_floor():
			_trigger_jump()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.device != -1:
			if GameState.has_method("clear_touch_for_desktop_mouse"):
				GameState.clear_touch_for_desktop_mouse()
			if not GameState.is_mobile_controls_active() and Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion and not input_locked and not get_tree().paused and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var y_sign: float = -1.0 if GameState.invert_camera_y else 1.0
		var active_sens: float = GameState.mouse_sensitivity if GameState.mouse_sensitivity > 0.0 else mouse_sensitivity
		rotate_y(-event.relative.x * active_sens)
		var pitch_lim := deg_to_rad(78.0 if GameState.get_camera_mode() == "fpp" else 65.0)
		camera_pitch = clampf(
			camera_pitch - event.relative.y * active_sens * y_sign,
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
			var touch_y_sign: float = -1.0 if GameState.invert_camera_y else 1.0
			rotate_y(-touch_look.x)
			var touch_lim := deg_to_rad(78.0 if GameState.get_camera_mode() == "fpp" else 65.0)
			camera_pitch = clampf(
				camera_pitch - touch_look.y * touch_y_sign,
				-touch_lim,
				touch_lim
			)
			_sync_camera_pitch()

	if allow_crouch:
		_crouch_blend = lerpf(_crouch_blend, 1.0 if is_crouching else 0.0, clampf(delta * 10.0, 0.0, 1.0))
		if _capsule_shape:
			_capsule_shape.height = lerpf(1.8, 1.12, _crouch_blend)
		var cap_col := get_node_or_null("CapsuleCollider") as CollisionShape3D
		if cap_col:
			cap_col.position.y = lerpf(0.9, 0.56, _crouch_blend)
		if camera_pivot:
			camera_pivot.position.y = lerpf(1.48, 0.96, _crouch_blend)
		if protagonist_rig and protagonist_rig.has_method("set_crouch_factor"):
			protagonist_rig.set_crouch_factor(_crouch_blend)

	if protagonist_rig and aim_origin:
		var aim_dir := -aim_origin.global_transform.basis.z
		protagonist_rig.aim_flashlight_toward(aim_dir, camera_pitch)
		protagonist_rig.set_look_offsets(camera_pitch, -_body_yaw_offset)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= gravity * delta
	else:
		velocity.y = 0.0

	# Spear throw cooldown
	if _spear_throw_cooldown > 0.0:
		_spear_throw_cooldown = maxf(0.0, _spear_throw_cooldown - delta)

	if input_locked:
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		if protagonist_rig and protagonist_rig.has_method("update_state"):
			protagonist_rig.update_state(Vector2.ZERO, combat_override_asd, false, delta, 0.0)
		return

	if _dodge_invuln_timer > 0.0:
		_dodge_invuln_timer = maxf(0.0, _dodge_invuln_timer - delta)
	if _dodge_timer > 0.0:
		_dodge_timer = maxf(0.0, _dodge_timer - delta)
		velocity.x = _dodge_vel.x
		velocity.z = _dodge_vel.z
		move_and_slide()
		if protagonist_rig and protagonist_rig.has_method("update_state"):
			protagonist_rig.update_state(Vector2.ZERO, combat_override_asd, false, delta, 1.2)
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
		# Outside combat, Shift (or mobile SPRINT hold) acts as Sprint; Alt or crouch slows walk
		var shift_held := Input.is_action_pressed("block") or Input.is_key_pressed(KEY_SHIFT) or GameState.is_mobile_action_held("sprint")
		var alt_held := Input.is_key_pressed(KEY_ALT)
		if shift_held and (input_vec.y < -0.25 or GameState.is_mobile_action_held("sprint")):
			is_sprinting = true
			if is_crouching:
				set_crouching(false)
		elif is_crouching or alt_held or input_mag < 0.55:
			is_slow_walk = true

	var target_speed := move_speed
	if combat_override_asd:
		target_speed = move_speed * (BLOCK_SPEED_MULT if is_blocking else 0.86)
	elif is_crouching:
		target_speed = move_speed * crouch_speed_mult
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


func set_crouching(active: bool) -> void:
	is_crouching = active and allow_crouch


func is_crouched() -> bool:
	return is_crouching


func _trigger_jump() -> void:
	if is_crouching:
		set_crouching(false)
	velocity.y = jump_velocity


func apply_dodge_dash(world_dir: Vector3, speed: float = 9.4, duration: float = 0.24) -> void:
	var flat := Vector3(world_dir.x, 0.0, world_dir.z)
	if flat.length_squared() < 0.001:
		flat = -global_transform.basis.z
	flat = flat.normalized()
	if is_crouching:
		set_crouching(false)
	_dodge_vel = flat * speed
	_dodge_timer = duration
	_dodge_invuln_timer = duration + 0.14
	if protagonist_rig and protagonist_rig.has_method("play_action"):
		var local_d := global_transform.basis.inverse() * flat
		var dodge_clip := "Dodge_Back"
		if absf(local_d.x) > absf(local_d.z):
			dodge_clip = "Dodge_Right" if local_d.x > 0.0 else "Dodge_Left"
		protagonist_rig.play_action(dodge_clip, duration + 0.08, 1.35)


func is_dodging() -> bool:
	return _dodge_invuln_timer > 0.0


func get_noise_level() -> float:
	var hspd := Vector2(velocity.x, velocity.z).length()
	if hspd < 0.25:
		return 0.15 if is_crouching else 0.28
	if is_crouching:
		return 0.36
	if hspd > move_speed * 1.15:
		return 1.65
	return 0.92


func set_cage06_weapon(w_id: String, aiming: bool = false, recoil: float = 0.0) -> void:
	_cage06_weapon_id = w_id
	if protagonist_rig and protagonist_rig.has_method("set_cage06_weapon"):
		protagonist_rig.set_cage06_weapon(w_id, aiming, recoil)
