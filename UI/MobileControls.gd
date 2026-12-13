extends CanvasLayer

const JOYSTICK_RADIUS: float = 64.0
const JOYSTICK_DEADZONE: float = 0.16
const SENS_STEPS: Array[float] = [0.0028, 0.0038, 0.0048, 0.0062, 0.0078, 0.0096]
const SENS_LABELS: Array[String] = ["0.6x", "0.8x", "1.0x", "1.3x", "1.6x", "2.0x"]

var _context: Dictionary = {}
var _sens_index: int = 2
var _joy_finger_id: int = -1
var _joy_origin: Vector2 = Vector2.ZERO
var _look_finger_id: int = -1
var _mouse_joy_active: bool = false
var _mouse_look_active: bool = false
var _custom_buttons: Array[Button] = []

@onready var root_control: Control = $SafeRoot
@onready var look_zone: Control = $SafeRoot/LookZone
@onready var joy_zone: Control = $SafeRoot/JoystickZone
@onready var joy_base: Panel = $SafeRoot/JoystickZone/JoystickBase
@onready var joy_knob: Panel = $SafeRoot/JoystickZone/JoystickBase/JoystickKnob
@onready var interact_btn: Button = $SafeRoot/RightAnchor/InteractBtn
@onready var camera_btn: Button = $SafeRoot/TopRightAnchor/CameraBtn
@onready var flashlight_btn: Button = $SafeRoot/TopRightAnchor/FlashlightBtn
@onready var combat_cluster: Control = $SafeRoot/RightAnchor/CombatCluster
@onready var punch_btn: Button = $SafeRoot/RightAnchor/CombatCluster/PunchBtn
@onready var kick_btn: Button = $SafeRoot/RightAnchor/CombatCluster/KickBtn
@onready var double_btn: Button = $SafeRoot/RightAnchor/CombatCluster/DoubleBtn
@onready var dodge_btn: Button = $SafeRoot/RightAnchor/CombatCluster/DodgeBtn
@onready var block_btn: Button = $SafeRoot/RightAnchor/CombatCluster/BlockBtn
@onready var custom_box: HBoxContainer = $SafeRoot/RightAnchor/CustomBox
@onready var sens_panel: PanelContainer = $SafeRoot/SensBar
@onready var sens_value_label: Label = $SafeRoot/SensBar/HBox/SensValue
@onready var sens_down_btn: Button = $SafeRoot/SensBar/HBox/SensDownBtn
@onready var sens_up_btn: Button = $SafeRoot/SensBar/HBox/SensUpBtn

var _joy_default_center: Vector2 = Vector2.ZERO


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_joy_default_center = joy_base.position + joy_base.size * 0.5
	_reset_knob_visual()

	GameState.mobile_context_changed.connect(apply_context)
	GameState.mobile_mode_changed.connect(_on_mobile_mode_changed)
	GameState.camera_mode_changed.connect(_on_camera_mode_changed)
	get_viewport().size_changed.connect(_apply_safe_area)

	interact_btn.pressed.connect(func(): GameState.trigger_mobile_action("interact", 160))
	camera_btn.pressed.connect(_on_camera_button_pressed)
	flashlight_btn.pressed.connect(func(): GameState.trigger_mobile_action("toggle_flashlight", 150))
	punch_btn.pressed.connect(func(): GameState.trigger_mobile_action("punch", 90))
	kick_btn.pressed.connect(func(): GameState.trigger_mobile_action("kick", 90))
	double_btn.pressed.connect(func(): GameState.trigger_mobile_action("double_punch", 90))
	dodge_btn.pressed.connect(func(): GameState.trigger_mobile_action("dodge", 140))

	block_btn.button_down.connect(func(): GameState.set_mobile_action_held("block", true))
	block_btn.button_up.connect(func(): GameState.set_mobile_action_held("block", false))
	block_btn.mouse_exited.connect(func():
		if not block_btn.button_pressed:
			GameState.set_mobile_action_held("block", false)
	)

	sens_down_btn.pressed.connect(func(): _step_sensitivity(-1))
	sens_up_btn.pressed.connect(func(): _step_sensitivity(1))
	_sync_sensitivity_label()
	_sync_camera_button(GameState.get_camera_mode())
	_apply_safe_area()
	_refresh_visibility()


func _on_camera_button_pressed() -> void:
	if GameState.trigger_mobile_action("toggle_camera", 180):
		GameState.toggle_camera_mode()


func _on_camera_mode_changed(mode: String) -> void:
	_sync_camera_button(mode)


func _sync_camera_button(mode: String) -> void:
	if not camera_btn:
		return
	if mode == "mode_b":
		camera_btn.text = "CAMERA\nOTS"
		_set_button_accent(camera_btn, Color(0.95, 0.56, 0.28, 0.95))
	elif mode == "fpp":
		camera_btn.text = "CAMERA\nFPP"
		_set_button_accent(camera_btn, Color(0.32, 0.94, 0.62, 0.95))
	else:
		camera_btn.text = "CAMERA\nTPP"
		_set_button_accent(camera_btn, Color(0.32, 0.82, 0.98, 0.92))


func _apply_safe_area() -> void:
	if not is_inside_tree():
		return
	var win_size: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	var vp_rect: Rect2 = get_viewport().get_visible_rect()
	if win_size.x <= 0 or win_size.y <= 0 or vp_rect.size.x <= 0.0 or vp_rect.size.y <= 0.0:
		return

	var scale_x: float = vp_rect.size.x / float(win_size.x)
	var scale_y: float = vp_rect.size.y / float(win_size.y)
	var pad_left: float = maxf(14.0, float(safe.position.x) * scale_x + 8.0)
	var pad_top: float = maxf(8.0, float(safe.position.y) * scale_y + 4.0)
	var pad_right: float = maxf(14.0, float(win_size.x - safe.end.x) * scale_x + 8.0)
	var pad_bottom: float = maxf(14.0, float(win_size.y - safe.end.y) * scale_y + 8.0)

	root_control.offset_left = pad_left
	root_control.offset_top = pad_top
	root_control.offset_right = -pad_right
	root_control.offset_bottom = -pad_bottom


func apply_context(config: Dictionary) -> void:
	_context = config.duplicate(true)
	_refresh_visibility()


func _on_mobile_mode_changed(_active_now: bool) -> void:
	_refresh_visibility()


func _refresh_visibility() -> void:
	var mode_active: bool = GameState.is_mobile_controls_active()
	var gameplay_active: bool = bool(_context.get("gameplay_active", false))
	var show_all: bool = mode_active and gameplay_active
	visible = show_all
	if not show_all:
		reset_touches()
		return

	var show_combat: bool = bool(_context.get("combat_visible", false))
	var show_interact: bool = bool(_context.get("interact_visible", false)) and not show_combat
	var show_flashlight: bool = bool(_context.get("flashlight_visible", false))

	combat_cluster.visible = show_combat
	interact_btn.visible = show_interact
	flashlight_btn.visible = show_flashlight
	camera_btn.visible = show_all
	_sync_camera_button(GameState.get_camera_mode())

	if show_interact:
		var lbl: String = str(_context.get("interact_label", "USE"))
		var hl: bool = bool(_context.get("interact_highlighted", false))
		interact_btn.text = "%s\n[E]" % lbl
		interact_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if hl else Color(0.84, 0.88, 0.94, 0.72)
		_set_button_accent(interact_btn, Color(0.28, 0.84, 1.0, 0.96) if hl else Color(0.45, 0.56, 0.70, 0.65))

	if show_flashlight:
		var fl_on: bool = bool(_context.get("flashlight_on", false))
		flashlight_btn.text = "TORCH\nON" if fl_on else "TORCH\nBAG"
		_set_button_accent(flashlight_btn, Color(0.96, 0.82, 0.28, 0.95) if fl_on else Color(0.42, 0.56, 0.74, 0.75))

	_rebuild_custom_actions(_context.get("custom_actions", []))


func _set_button_accent(btn: Button, border_col: Color) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.13, 0.74)
	sb.border_color = border_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	btn.add_theme_stylebox_override("normal", sb)
	var sb_pressed := sb.duplicate() as StyleBoxFlat
	sb_pressed.bg_color = border_col.darkened(0.45)
	btn.add_theme_stylebox_override("pressed", sb_pressed)
	btn.add_theme_stylebox_override("hover", sb)


func _rebuild_custom_actions(raw_list: Variant) -> void:
	for b in _custom_buttons:
		if is_instance_valid(b):
			b.queue_free()
	_custom_buttons.clear()
	if typeof(raw_list) != TYPE_ARRAY:
		custom_box.visible = false
		return
	var arr: Array = raw_list
	if arr.is_empty():
		custom_box.visible = false
		return
	custom_box.visible = true
	for item in arr:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var d: Dictionary = item
		var action_id: String = str(d.get("id", ""))
		if action_id.is_empty():
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(72, 64)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = str(d.get("label", action_id.to_upper()))
		btn.add_theme_font_size_override("font_size", 13)
		var col: Color = d.get("color", Color(0.38, 0.78, 0.98, 0.9))
		_set_button_accent(btn, col)
		if bool(d.get("hold", false)):
			btn.button_down.connect(func(): GameState.set_mobile_action_held(action_id, true))
			btn.button_up.connect(func(): GameState.set_mobile_action_held(action_id, false))
		else:
			btn.pressed.connect(func(): GameState.trigger_mobile_action(action_id, 140))
		custom_box.add_child(btn)
		_custom_buttons.append(btn)


func _step_sensitivity(dir: int) -> void:
	_sens_index = clampi(_sens_index + dir, 0, SENS_STEPS.size() - 1)
	GameState.touch_look_sensitivity = SENS_STEPS[_sens_index]
	_sync_sensitivity_label()


func _sync_sensitivity_label() -> void:
	if sens_value_label:
		sens_value_label.text = "SENS " + SENS_LABELS[_sens_index]


func reset_touches() -> void:
	_joy_finger_id = -1
	_look_finger_id = -1
	_mouse_joy_active = false
	_mouse_look_active = false
	GameState.set_virtual_move(Vector2.ZERO)
	GameState.set_mobile_action_held("block", false)
	_reset_knob_visual()


func _reset_knob_visual() -> void:
	if joy_base and joy_knob:
		joy_knob.position = (joy_base.size - joy_knob.size) * 0.5


func _update_joystick_from_pos(screen_pos: Vector2) -> void:
	var delta := screen_pos - _joy_origin
	var dist := delta.length()
	var clamped_delta := delta if dist <= JOYSTICK_RADIUS else delta.normalized() * JOYSTICK_RADIUS
	var knob_center := (joy_base.size - joy_knob.size) * 0.5 + clamped_delta
	joy_knob.position = knob_center

	var norm := clamped_delta / JOYSTICK_RADIUS
	var mag := norm.length()
	if mag < JOYSTICK_DEADZONE:
		GameState.set_virtual_move(Vector2.ZERO)
	else:
		var scaled_mag := (mag - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE)
		GameState.set_virtual_move(norm.normalized() * minf(scaled_mag, 1.0))


func _is_point_over_action_button(pt: Vector2) -> bool:
	for ctrl in [interact_btn, camera_btn, flashlight_btn, punch_btn, kick_btn, double_btn, dodge_btn, block_btn, sens_panel]:
		if ctrl and ctrl.visible and ctrl.is_visible_in_tree():
			if ctrl.get_global_rect().has_point(pt):
				return true
	for cb in _custom_buttons:
		if is_instance_valid(cb) and cb.is_visible_in_tree() and cb.get_global_rect().has_point(pt):
			return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		GameState.toggle_mobile_preview()
		if bool(_context.get("gameplay_active", false)):
			if GameState.mobile_mode_override == "force_on":
				Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
			elif GameState.mobile_mode_override == "force_off":
				Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		GameState.notify_touch_input_detected()
		if not visible:
			return
		var st := event as InputEventScreenTouch
		if st.pressed:
			if _is_point_over_action_button(st.position):
				return
			if _joy_finger_id == -1 and joy_zone.get_global_rect().has_point(st.position):
				_joy_finger_id = st.index
				_joy_origin = joy_base.get_global_rect().get_center()
				_update_joystick_from_pos(st.position)
				get_viewport().set_input_as_handled()
			elif _look_finger_id == -1 and look_zone.get_global_rect().has_point(st.position):
				_look_finger_id = st.index
		else:
			if st.index == _joy_finger_id:
				_joy_finger_id = -1
				GameState.set_virtual_move(Vector2.ZERO)
				_reset_knob_visual()
			elif st.index == _look_finger_id:
				_look_finger_id = -1

	elif event is InputEventScreenDrag:
		if not visible:
			return
		var sd := event as InputEventScreenDrag
		if sd.index == _joy_finger_id:
			_update_joystick_from_pos(sd.position)
			get_viewport().set_input_as_handled()
		elif sd.index == _look_finger_id:
			GameState.add_touch_look_delta(sd.relative)
			get_viewport().set_input_as_handled()

	# Desktop preview mouse-drag support when [M] preview is toggled ON
	elif visible and GameState.mobile_mode_override == "force_on" and Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				if _is_point_over_action_button(mb.position):
					return
				if joy_zone.get_global_rect().has_point(mb.position):
					_mouse_joy_active = true
					_joy_origin = joy_base.get_global_rect().get_center()
					_update_joystick_from_pos(mb.position)
					get_viewport().set_input_as_handled()
				elif look_zone.get_global_rect().has_point(mb.position):
					_mouse_look_active = true
			else:
				if _mouse_joy_active:
					_mouse_joy_active = false
					GameState.set_virtual_move(Vector2.ZERO)
					_reset_knob_visual()
				_mouse_look_active = false
		elif event is InputEventMouseMotion:
			var mm := event as InputEventMouseMotion
			if _mouse_joy_active:
				_update_joystick_from_pos(mm.position)
				get_viewport().set_input_as_handled()
			elif _mouse_look_active:
				GameState.add_touch_look_delta(mm.relative)
				get_viewport().set_input_as_handled()
