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
var _held_custom_actions: Array[String] = []
var _pause_overlay: PanelContainer = null
var _dashboard_confirm: ConfirmationDialog = null
var _restart_confirm: ConfirmationDialog = null
var _pause_main_box: VBoxContainer = null
var _pause_settings_box: VBoxContainer = null
var _pause_sens_label: Label = null
var _pause_title_label: Label = null
var _settings_labels: Dictionary = {}
var _rebinding_action: String = ""
var _tactical_box: Control = null
var _sprint_btn: Button = null
var _crouch_btn: Button = null
var _jump_btn: Button = null
var _dodge_action_btn: Button = null
var _attack_btn: Button = null
var _aim_btn: Button = null
var _reload_btn: Button = null
var _weapon_btn: Button = null

@onready var root_control: Control = $SafeRoot
@onready var look_zone: Control = $SafeRoot/LookZone
@onready var joy_zone: Control = $SafeRoot/JoystickZone
@onready var joy_base: Panel = $SafeRoot/JoystickZone/JoystickBase
@onready var joy_knob: Panel = $SafeRoot/JoystickZone/JoystickBase/JoystickKnob
@onready var interact_btn: Button = $SafeRoot/RightAnchor/InteractBtn
@onready var pause_btn: Button = $SafeRoot/TopRightAnchor/PauseBtn
@onready var camera_btn: Button = $SafeRoot/TopRightAnchor/CameraBtn
@onready var flashlight_btn: Button = $SafeRoot/TopRightAnchor/FlashlightBtn
@onready var combat_cluster: Control = $SafeRoot/RightAnchor/CombatCluster
@onready var jab_btn: Button = $SafeRoot/RightAnchor/CombatCluster/JabBtn
@onready var cross_btn: Button = $SafeRoot/RightAnchor/CombatCluster/CrossBtn
@onready var hook_btn: Button = $SafeRoot/RightAnchor/CombatCluster/HookBtn
@onready var uppercut_btn: Button = $SafeRoot/RightAnchor/CombatCluster/UppercutBtn
@onready var kick_btn: Button = $SafeRoot/RightAnchor/CombatCluster/KickBtn
@onready var block_btn: Button = $SafeRoot/RightAnchor/CombatCluster/BlockBtn
@onready var dodge_btn: Button = $SafeRoot/RightAnchor/CombatCluster/DodgeBtn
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
	if GameState.has_signal("controller_settings_changed"):
		GameState.controller_settings_changed.connect(_apply_controller_layout)
	get_viewport().size_changed.connect(_apply_safe_area)

	interact_btn.pressed.connect(func(): GameState.trigger_mobile_action("interact", 160))
	if pause_btn:
		pause_btn.pressed.connect(_toggle_pause_menu)
		_set_button_accent(pause_btn, Color(0.95, 0.72, 0.28, 0.92))
	camera_btn.pressed.connect(_on_camera_button_pressed)
	_build_tactical_controls()
	_build_pause_overlay()
	flashlight_btn.pressed.connect(func(): GameState.trigger_mobile_action("toggle_flashlight", 150))
	jab_btn.pressed.connect(func(): GameState.trigger_mobile_action("jab", 90))
	cross_btn.pressed.connect(func(): GameState.trigger_mobile_action("cross", 90))
	hook_btn.pressed.connect(func(): GameState.trigger_mobile_action("hook", 90))
	uppercut_btn.pressed.connect(func(): GameState.trigger_mobile_action("uppercut", 90))
	kick_btn.pressed.connect(func(): GameState.trigger_mobile_action("kick", 90))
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
	var pause_open: bool = is_pause_open()
	var show_all: bool = mode_active and gameplay_active
	visible = show_all or pause_open

	for child in root_control.get_children():
		if child is CanvasItem:
			(child as CanvasItem).visible = show_all

	if not show_all:
		reset_touches()
		if _tactical_box:
			_tactical_box.visible = false
		if _sprint_btn:
			_sprint_btn.visible = false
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

	if pause_btn:
		pause_btn.visible = show_all

	if show_flashlight:
		var fl_on: bool = bool(_context.get("flashlight_on", false))
		flashlight_btn.text = "TORCH\nON" if fl_on else "TORCH\nBAG"
		_set_button_accent(flashlight_btn, Color(0.96, 0.82, 0.28, 0.95) if fl_on else Color(0.42, 0.56, 0.74, 0.75))

	_update_tactical_controls(show_all, show_combat)
	_apply_controller_layout()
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
			btn.button_down.connect(func():
				if not _held_custom_actions.has(action_id):
					_held_custom_actions.append(action_id)
				GameState.set_mobile_action_held(action_id, true)
			)
			btn.button_up.connect(func():
				_held_custom_actions.erase(action_id)
				GameState.set_mobile_action_held(action_id, false)
			)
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
	_refresh_settings_labels()


func _build_tactical_controls() -> void:
	# Left-side Sprint button above JoystickZone (only visible when sprint_visible=true)
	_sprint_btn = Button.new()
	_sprint_btn.name = "SprintBtn"
	_sprint_btn.text = "SPRINT"
	_sprint_btn.focus_mode = Control.FOCUS_NONE
	_sprint_btn.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sprint_btn.anchor_top = 1.0
	_sprint_btn.anchor_bottom = 1.0
	_sprint_btn.offset_left = 72.0
	_sprint_btn.offset_top = -286.0
	_sprint_btn.offset_right = 160.0
	_sprint_btn.offset_bottom = -238.0
	_sprint_btn.visible = false
	_sprint_btn.add_theme_font_size_override("font_size", 12)
	_set_button_accent(_sprint_btn, Color(0.38, 0.85, 0.96, 0.90))
	_sprint_btn.button_down.connect(func():
		if not _held_custom_actions.has("sprint"):
			_held_custom_actions.append("sprint")
		GameState.set_mobile_action_held("sprint", true)
	)
	_sprint_btn.button_up.connect(func():
		_held_custom_actions.erase("sprint")
		GameState.set_mobile_action_held("sprint", false)
	)
	root_control.add_child(_sprint_btn)

	# Right-side context-sensitive Cage 06 tactical buttons (compact non-overlapping arc clear of InteractBtn/CustomBox)
	_tactical_box = Control.new()
	_tactical_box.name = "TacticalBox"
	_tactical_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_tactical_box.anchor_left = 1.0
	_tactical_box.anchor_top = 1.0
	_tactical_box.anchor_right = 1.0
	_tactical_box.anchor_bottom = 1.0
	_tactical_box.offset_left = -360.0
	_tactical_box.offset_top = -260.0
	_tactical_box.offset_right = -10.0
	_tactical_box.offset_bottom = -10.0
	_tactical_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tactical_box.visible = false
	root_control.add_child(_tactical_box)

	_attack_btn = _make_tac_btn("AttackBtn", "ATTACK", Rect2(146, 86, 90, 74), Color(0.95, 0.34, 0.28, 0.95), 13)
	_attack_btn.pressed.connect(func(): GameState.trigger_mobile_action("c6_attack", 110))

	_aim_btn = _make_tac_btn("AimBtn", "AIM", Rect2(146, 12, 74, 58), Color(0.32, 0.84, 0.98, 0.94), 12)
	_aim_btn.pressed.connect(func(): GameState.trigger_mobile_action("c6_aim", 140))

	_reload_btn = _make_tac_btn("ReloadBtn", "RELOAD", Rect2(64, 12, 74, 58), Color(0.96, 0.76, 0.32, 0.94), 12)
	_reload_btn.pressed.connect(func(): GameState.trigger_mobile_action("c6_reload", 160))

	_dodge_action_btn = _make_tac_btn("DodgeActionBtn", "DODGE", Rect2(60, 170, 82, 62), Color(0.36, 0.92, 0.76, 0.94), 12)
	_dodge_action_btn.pressed.connect(func(): GameState.trigger_mobile_action("dodge_roll", 160))

	_crouch_btn = _make_tac_btn("CrouchBtn", "CROUCH", Rect2(150, 170, 82, 62), Color(0.76, 0.64, 0.96, 0.92), 12)
	_crouch_btn.pressed.connect(func(): GameState.trigger_mobile_action("toggle_crouch", 160))

	_jump_btn = _make_tac_btn("JumpBtn", "JUMP", Rect2(246, 12, 74, 58), Color(0.55, 0.88, 0.98, 0.92), 12)
	_jump_btn.pressed.connect(func(): GameState.trigger_mobile_action("jump", 180))

	_weapon_btn = _make_tac_btn("WeaponBtn", "WEAPON", Rect2(60, 88, 76, 66), Color(0.92, 0.66, 0.30, 0.94), 12)
	_weapon_btn.pressed.connect(func(): GameState.trigger_mobile_action("c6_weapon_next", 160))


func _make_tac_btn(bname: String, label_txt: String, rect: Rect2, accent: Color, fsize: int) -> Button:
	var btn := Button.new()
	btn.name = bname
	btn.text = label_txt
	btn.position = rect.position
	btn.size = rect.size
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", fsize)
	_set_button_accent(btn, accent)
	_tactical_box.add_child(btn)
	return btn


func _update_tactical_controls(show_all: bool, show_combat: bool) -> void:
	if not _tactical_box or not _sprint_btn:
		return
	var show_tac: bool = show_all and not show_combat and bool(_context.get("tactical_enabled", false))
	_sprint_btn.visible = show_all and bool(_context.get("sprint_visible", false))
	_tactical_box.visible = show_tac
	if not show_tac:
		return
	var show_atk: bool = bool(_context.get("attack_visible", false))
	var has_ranged: bool = bool(_context.get("has_ranged", false))
	var can_reload: bool = has_ranged and bool(_context.get("can_reload", false))
	_attack_btn.visible = show_atk
	_attack_btn.text = str(_context.get("attack_label", "ATTACK"))
	_aim_btn.visible = has_ranged and bool(_context.get("aim_visible", true))
	var aiming_now: bool = bool(_context.get("aiming_now", false))
	_set_button_accent(_aim_btn, Color(0.98, 0.78, 0.25, 0.98) if aiming_now else Color(0.32, 0.84, 0.98, 0.94))
	_reload_btn.visible = can_reload
	_dodge_action_btn.visible = bool(_context.get("dodge_visible", false))
	_crouch_btn.visible = bool(_context.get("crouch_visible", false))
	var crouching_now: bool = bool(_context.get("crouching_now", false))
	_set_button_accent(_crouch_btn, Color(0.36, 0.95, 0.65, 0.96) if crouching_now else Color(0.76, 0.64, 0.96, 0.92))
	_jump_btn.visible = bool(_context.get("jump_visible", false))
	_weapon_btn.visible = bool(_context.get("weapon_switch_visible", false))
	var w_lbl: String = str(_context.get("weapon_label", "WEAPON"))
	_weapon_btn.text = w_lbl


func _apply_controller_layout() -> void:
	var btn_scale: float = GameState.mobile_button_scale
	var preset: String = GameState.mobile_layout_preset
	if preset == "compact":
		btn_scale = minf(btn_scale, 0.90)
	if joy_base:
		joy_base.scale = Vector2(btn_scale, btn_scale)
		joy_base.pivot_offset = joy_base.size * 0.5
	var right_anchor := get_node_or_null("SafeRoot/RightAnchor") as Control
	if preset == "left_handed":
		if joy_zone:
			joy_zone.anchor_left = 1.0; joy_zone.anchor_right = 1.0
			joy_zone.offset_left = -260.0; joy_zone.offset_right = -10.0
		if look_zone:
			look_zone.anchor_left = 0.0; look_zone.anchor_right = 0.65
			look_zone.offset_left = 0.0; look_zone.offset_right = 0.0
		if right_anchor:
			right_anchor.anchor_left = 0.0; right_anchor.anchor_right = 0.0
			right_anchor.offset_left = 340.0; right_anchor.offset_right = 10.0
		if _tactical_box:
			_tactical_box.anchor_left = 0.0; _tactical_box.anchor_right = 0.0
			_tactical_box.offset_left = 10.0; _tactical_box.offset_right = 360.0
		if _sprint_btn:
			_sprint_btn.anchor_left = 1.0; _sprint_btn.anchor_right = 1.0
			_sprint_btn.offset_left = -160.0; _sprint_btn.offset_right = -72.0
	else:
		if joy_zone:
			joy_zone.anchor_left = 0.0; joy_zone.anchor_right = 0.0
			joy_zone.offset_left = 10.0; joy_zone.offset_right = 260.0
		if look_zone:
			look_zone.anchor_left = 0.35; look_zone.anchor_right = 1.0
			look_zone.offset_left = 0.0; look_zone.offset_right = 0.0
		if right_anchor:
			right_anchor.anchor_left = 1.0; right_anchor.anchor_right = 1.0
			right_anchor.offset_left = -350.0; right_anchor.offset_right = -10.0
		if _tactical_box:
			_tactical_box.anchor_left = 1.0; _tactical_box.anchor_right = 1.0
			_tactical_box.offset_left = -360.0; _tactical_box.offset_right = -10.0
		if _sprint_btn:
			_sprint_btn.anchor_left = 0.0; _sprint_btn.anchor_right = 0.0
			_sprint_btn.offset_left = 72.0; _sprint_btn.offset_right = 160.0
	if _tactical_box:
		_tactical_box.scale = Vector2(btn_scale, btn_scale)
		_tactical_box.pivot_offset = _tactical_box.size
	if right_anchor:
		right_anchor.scale = Vector2(btn_scale, btn_scale)
		right_anchor.pivot_offset = Vector2(340.0, 320.0)


func _build_pause_overlay() -> void:
	if _pause_overlay:
		return
	var panel := PanelContainer.new()
	panel.name = "PauseOverlay"
	panel.visible = false
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -245.0
	panel.offset_top = -230.0
	panel.offset_right = 245.0
	panel.offset_bottom = 230.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.10, 0.96)
	sb.border_color = Color(0.95, 0.72, 0.28, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 22.0
	sb.content_margin_right = 22.0
	sb.content_margin_top = 18.0
	sb.content_margin_bottom = 18.0
	panel.add_theme_stylebox_override("panel", sb)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	_pause_title_label = Label.new()
	_pause_title_label.text = "GAME PAUSED"
	_pause_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_title_label.add_theme_font_size_override("font_size", 20)
	_pause_title_label.add_theme_color_override("font_color", Color(0.96, 0.76, 0.30))
	root_vb.add_child(_pause_title_label)

	var vbox := VBoxContainer.new()
	vbox.name = "PauseMainBox"
	vbox.add_theme_constant_override("separation", 10)
	root_vb.add_child(vbox)
	_pause_main_box = vbox

	var resume_btn := Button.new()
	resume_btn.name = "ResumeButton"
	resume_btn.text = "RESUME GAME"
	resume_btn.custom_minimum_size = Vector2(280, 42)
	resume_btn.focus_mode = Control.FOCUS_NONE
	_set_button_accent(resume_btn, Color(0.32, 0.90, 0.62, 0.95))
	resume_btn.pressed.connect(func(): set_paused(false))
	vbox.add_child(resume_btn)

	var settings_btn := Button.new()
	settings_btn.name = "SettingsButton"
	settings_btn.text = "CONTROLLER & INPUT SETTINGS"
	settings_btn.custom_minimum_size = Vector2(280, 40)
	settings_btn.focus_mode = Control.FOCUS_NONE
	_set_button_accent(settings_btn, Color(0.38, 0.80, 0.98, 0.92))
	settings_btn.pressed.connect(func(): _show_pause_settings(true))
	vbox.add_child(settings_btn)

	var restart_btn := Button.new()
	restart_btn.name = "RestartCageButton"
	restart_btn.text = "RESTART THIS CAGE"
	restart_btn.custom_minimum_size = Vector2(280, 40)
	restart_btn.focus_mode = Control.FOCUS_NONE
	_set_button_accent(restart_btn, Color(0.94, 0.56, 0.28, 0.92))
	restart_btn.pressed.connect(_on_restart_cage_pressed)
	vbox.add_child(restart_btn)

	var dash_btn := Button.new()
	dash_btn.name = "ReturnDashboardButton"
	dash_btn.text = "RETURN TO DASHBOARD"
	dash_btn.custom_minimum_size = Vector2(280, 40)
	dash_btn.focus_mode = Control.FOCUS_NONE
	_set_button_accent(dash_btn, Color(0.95, 0.36, 0.36, 0.94))
	dash_btn.pressed.connect(_on_return_dashboard_pressed)
	vbox.add_child(dash_btn)

	_dashboard_confirm = ConfirmationDialog.new()
	_dashboard_confirm.name = "ConfirmReturnDashboard"
	_dashboard_confirm.process_mode = Node.PROCESS_MODE_ALWAYS
	_dashboard_confirm.title = "RETURN TO DASHBOARD"
	_dashboard_confirm.dialog_text = "Return to the Main Dashboard?\nUnsaved progress since your last checkpoint will be lost."
	_dashboard_confirm.ok_button_text = "RETURN"
	_dashboard_confirm.cancel_button_text = "CANCEL"
	_dashboard_confirm.confirmed.connect(_on_return_dashboard_confirmed)
	add_child(_dashboard_confirm)

	_restart_confirm = ConfirmationDialog.new()
	_restart_confirm.name = "ConfirmRestartCage"
	_restart_confirm.process_mode = Node.PROCESS_MODE_ALWAYS
	_restart_confirm.title = "RESTART THIS CAGE"
	_restart_confirm.dialog_text = "Restart the current cage from the beginning?\nUnsaved progress in this run will be reset."
	_restart_confirm.ok_button_text = "RESTART"
	_restart_confirm.cancel_button_text = "CANCEL"
	_restart_confirm.confirmed.connect(_on_restart_cage_confirmed)
	add_child(_restart_confirm)

	var sbox := VBoxContainer.new()
	sbox.name = "SettingsBox"
	sbox.visible = false
	sbox.add_theme_constant_override("separation", 7)
	root_vb.add_child(sbox)
	_pause_settings_box = sbox

	_add_setting_stepper(sbox, "mouse_sens", "Mouse Sensitivity", func(d): GameState.set_controller_setting("mouse_sensitivity", GameState.mouse_sensitivity + d * 0.0005), func(): return "%.4f" % GameState.mouse_sensitivity)
	_add_setting_stepper(sbox, "touch_sens", "Camera Sensitivity", func(d): _step_sensitivity(d), func(): return SENS_LABELS[_sens_index])
	_add_setting_stepper(sbox, "joy_sens", "Joystick Sensitivity", func(d): GameState.set_controller_setting("joystick_sensitivity", GameState.joystick_sensitivity + d * 0.15), func(): return "%.2fx" % GameState.joystick_sensitivity)
	_add_setting_stepper(sbox, "btn_scale", "Button Size", func(d): GameState.set_controller_setting("mobile_button_scale", GameState.mobile_button_scale + d * 0.05), func(): return "%d%%" % int(round(GameState.mobile_button_scale * 100.0)))

	var layout_row := HBoxContainer.new()
	layout_row.add_theme_constant_override("separation", 8)
	sbox.add_child(layout_row)
	var layout_btn := Button.new()
	layout_btn.name = "LayoutPresetBtn"
	layout_btn.custom_minimum_size = Vector2(210, 32)
	layout_btn.focus_mode = Control.FOCUS_NONE
	layout_btn.pressed.connect(func():
		var order := ["standard", "compact", "left_handed"]
		var next_p: String = str(order[(order.find(GameState.mobile_layout_preset) + 1) % order.size()])
		GameState.set_controller_setting("mobile_layout_preset", next_p)
		_refresh_settings_labels()
	)
	layout_row.add_child(layout_btn)
	_settings_labels["layout_btn"] = layout_btn

	var inv_btn := Button.new()
	inv_btn.name = "InvertYBtn"
	inv_btn.custom_minimum_size = Vector2(120, 32)
	inv_btn.focus_mode = Control.FOCUS_NONE
	inv_btn.pressed.connect(func():
		GameState.set_controller_setting("invert_camera_y", not GameState.invert_camera_y)
		_refresh_settings_labels()
	)
	layout_row.add_child(inv_btn)
	_settings_labels["inv_btn"] = inv_btn

	var vis_btn := Button.new()
	vis_btn.name = "MobileVisBtn"
	vis_btn.custom_minimum_size = Vector2(100, 32)
	vis_btn.focus_mode = Control.FOCUS_NONE
	vis_btn.pressed.connect(func():
		var modes := ["auto", "force_on", "force_off"]
		var nxt: String = str(modes[(modes.find(GameState.mobile_mode_override) + 1) % modes.size()])
		GameState.set_mobile_mode(nxt)
		_refresh_settings_labels()
	)
	layout_row.add_child(vis_btn)
	_settings_labels["vis_btn"] = vis_btn

	# Configurable keybindings row
	var bind_lbl := Label.new()
	bind_lbl.text = "Key Bindings (Click then press key):"
	bind_lbl.add_theme_font_size_override("font_size", 12)
	bind_lbl.add_theme_color_override("font_color", Color(0.75, 0.86, 0.96))
	sbox.add_child(bind_lbl)

	var bind_grid := HBoxContainer.new()
	bind_grid.add_theme_constant_override("separation", 6)
	sbox.add_child(bind_grid)
	for act_pair in [["dodge_roll", "Dodge"], ["crouch", "Crouch"], ["reload", "Reload"], ["toggle_camera", "Cam"]]:
		var act_id: String = act_pair[0]
		var act_title: String = act_pair[1]
		var kb := Button.new()
		kb.custom_minimum_size = Vector2(105, 30)
		kb.focus_mode = Control.FOCUS_NONE
		kb.add_theme_font_size_override("font_size", 11)
		kb.pressed.connect(func():
			_rebinding_action = act_id
			_refresh_settings_labels()
		)
		bind_grid.add_child(kb)
		_settings_labels["bind_" + act_id] = [kb, act_title]

	var back_btn := Button.new()
	back_btn.name = "SettingsBackBtn"
	back_btn.text = "BACK TO PAUSE MENU"
	back_btn.custom_minimum_size = Vector2(280, 36)
	back_btn.focus_mode = Control.FOCUS_NONE
	_set_button_accent(back_btn, Color(0.32, 0.90, 0.62, 0.95))
	back_btn.pressed.connect(func(): _show_pause_settings(false))
	sbox.add_child(back_btn)

	_pause_sens_label = null
	add_child(panel)
	_pause_overlay = panel
	_refresh_settings_labels()


func _add_setting_stepper(parent: VBoxContainer, key_id: String, title_txt: String, on_step: Callable, fmt_val: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	row.add_child(lbl)
	var dm := Button.new()
	dm.text = " - "
	dm.custom_minimum_size = Vector2(36, 28)
	dm.focus_mode = Control.FOCUS_NONE
	dm.pressed.connect(func():
		on_step.call(-1)
		_refresh_settings_labels()
	)
	row.add_child(dm)
	var dp := Button.new()
	dp.text = " + "
	dp.custom_minimum_size = Vector2(36, 28)
	dp.focus_mode = Control.FOCUS_NONE
	dp.pressed.connect(func():
		on_step.call(1)
		_refresh_settings_labels()
	)
	row.add_child(dp)
	_settings_labels[key_id] = [lbl, title_txt, fmt_val]


func _show_pause_settings(show_settings: bool) -> void:
	_rebinding_action = ""
	if _pause_main_box:
		_pause_main_box.visible = not show_settings
	if _pause_settings_box:
		_pause_settings_box.visible = show_settings
	if _pause_title_label:
		_pause_title_label.text = "CONTROLLER & INPUT SETTINGS" if show_settings else ("PAUSED — CAGE %02d" % int(_context.get("cage", GameState.current_cage)))
	_refresh_settings_labels()


func _refresh_settings_labels() -> void:
	for k in ["mouse_sens", "touch_sens", "joy_sens", "btn_scale"]:
		var entry = _settings_labels.get(k)
		if entry is Array and entry.size() == 3:
			var l: Label = entry[0]
			var t: String = entry[1]
			var fn: Callable = entry[2]
			l.text = "%s: %s" % [t, str(fn.call())]
	var lb := _settings_labels.get("layout_btn") as Button
	if lb:
		lb.text = "Layout: %s" % GameState.mobile_layout_preset.to_upper()
	var ib := _settings_labels.get("inv_btn") as Button
	if ib:
		ib.text = "Invert Y: %s" % ("ON" if GameState.invert_camera_y else "OFF")
	var vb := _settings_labels.get("vis_btn") as Button
	if vb:
		vb.text = "HUD: %s" % GameState.mobile_mode_override.to_upper()
	for k in _settings_labels.keys():
		if str(k).begins_with("bind_"):
			var act_id: String = str(k).substr(5)
			var arr: Array = _settings_labels[k]
			var b: Button = arr[0]
			var ttl: String = arr[1]
			b.text = "%s: [...]" % ttl if _rebinding_action == act_id else "%s: %s" % [ttl, GameState.get_action_key_label(act_id)]


func _toggle_pause_menu() -> void:
	var paused_now := _pause_overlay != null and _pause_overlay.visible
	set_paused(not paused_now)


func set_paused(pause_now: bool) -> void:
	if not _pause_overlay:
		_build_pause_overlay()
	get_tree().paused = pause_now
	if _pause_overlay:
		_pause_overlay.visible = pause_now
	if not pause_now:
		_show_pause_settings(false)
	elif _pause_title_label:
		_pause_title_label.text = "PAUSED — CAGE %02d" % int(_context.get("cage", GameState.current_cage))
	if pause_now:
		reset_touches()
		visible = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		GameState.trigger_mobile_action("pause_opened", 100)
	else:
		_refresh_visibility()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if GameState.is_mobile_controls_active() else Input.MOUSE_MODE_CAPTURED)
		GameState.trigger_mobile_action("pause_resumed", 100)


func is_pause_open() -> bool:
	return _pause_overlay != null and _pause_overlay.visible


func _on_restart_cage_pressed() -> void:
	if _restart_confirm:
		_restart_confirm.popup_centered()


func _on_restart_cage_confirmed() -> void:
	if GameState.is_transitioning:
		return
	var scene_path := ""
	if get_tree().current_scene:
		scene_path = get_tree().current_scene.scene_file_path
	if _restart_confirm and _restart_confirm.visible:
		_restart_confirm.hide()
	set_paused(false)
	if not scene_path.is_empty():
		GameState.is_transitioning = true
		get_tree().change_scene_to_file(scene_path)


func _on_return_dashboard_pressed() -> void:
	if _dashboard_confirm:
		_dashboard_confirm.popup_centered()


func _on_return_dashboard_confirmed() -> void:
	if GameState.is_transitioning:
		return
	reset_touches()
	if _dashboard_confirm and _dashboard_confirm.visible:
		_dashboard_confirm.hide()
	if _pause_overlay:
		_pause_overlay.visible = false
	get_tree().paused = false
	GameState.set_mobile_gameplay_active(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	GameState.is_transitioning = true
	get_tree().change_scene_to_file(GameState.DASHBOARD_SCENE)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_handle_back_navigation()


func _handle_back_navigation() -> void:
	if _restart_confirm and _restart_confirm.visible:
		_restart_confirm.hide()
		return
	if _dashboard_confirm and _dashboard_confirm.visible:
		_dashboard_confirm.hide()
		return
	if _pause_settings_box and _pause_settings_box.visible:
		_show_pause_settings(false)
		return
	if bool(_context.get("gameplay_active", false)) or is_pause_open():
		_toggle_pause_menu()


func reset_touches() -> void:
	_joy_finger_id = -1
	_look_finger_id = -1
	_mouse_joy_active = false
	_mouse_look_active = false
	GameState.set_virtual_move(Vector2.ZERO)
	GameState.set_mobile_action_held("block", false)
	for act_id in _held_custom_actions:
		GameState.set_mobile_action_held(act_id, false)
	_held_custom_actions.clear()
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
		var scaled_mag := ((mag - JOYSTICK_DEADZONE) / (1.0 - JOYSTICK_DEADZONE)) * GameState.joystick_sensitivity
		GameState.set_virtual_move(norm.normalized() * minf(scaled_mag, 1.0))


func _is_point_over_action_button(pt: Vector2) -> bool:
	for ctrl in [interact_btn, pause_btn, camera_btn, flashlight_btn, jab_btn, cross_btn, hook_btn, uppercut_btn, kick_btn, dodge_btn, block_btn, sens_panel, _pause_overlay, _sprint_btn, _attack_btn, _aim_btn, _reload_btn, _dodge_action_btn, _crouch_btn, _jump_btn, _weapon_btn]:
		if ctrl and ctrl.visible and ctrl.is_visible_in_tree():
			if ctrl.get_global_rect().has_point(pt):
				return true
	for cb in _custom_buttons:
		if is_instance_valid(cb) and cb.is_visible_in_tree() and cb.get_global_rect().has_point(pt):
			return true
	return false


func _input(event: InputEvent) -> void:
	if not _rebinding_action.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		if event.keycode != KEY_ESCAPE:
			GameState.rebind_action_key(_rebinding_action, event.keycode)
		_rebinding_action = ""
		_refresh_settings_labels()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		if bool(_context.get("gameplay_active", false)) or is_pause_open():
			_toggle_pause_menu()
			get_viewport().set_input_as_handled()
			return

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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if bool(_context.get("gameplay_active", false)) or is_pause_open():
			_handle_back_navigation()
			get_viewport().set_input_as_handled()
