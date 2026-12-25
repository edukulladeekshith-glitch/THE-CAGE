extends Control

const SceneTransitionRef = preload("res://UI/SceneTransition.gd")
const SETTINGS_PATH := "user://the_cage_settings.cfg"

var _quality_idx: int = 1
var _music_vol: float = 0.8
var _sfx_vol: float = 0.8
var _orig_snapshot: Dictionary = {}

@onready var _master_slider: HSlider = $MainFrame/FrameVBox/Scroll/ContentBox/AudioCard/AudioBox/MasterVolume/MasterSlider
@onready var _music_slider: HSlider = $MainFrame/FrameVBox/Scroll/ContentBox/AudioCard/AudioBox/MusicBox/MusicSlider
@onready var _sfx_slider: HSlider = $MainFrame/FrameVBox/Scroll/ContentBox/AudioCard/AudioBox/SFXBox/SFXSlider
@onready var _quality_dd: OptionButton = $MainFrame/FrameVBox/Scroll/ContentBox/GraphicsCard/GraphicsBox/QualityPreset/QualityDropdown
@onready var _fullscreen_chk: CheckButton = $MainFrame/FrameVBox/Scroll/ContentBox/GraphicsCard/GraphicsBox/FullscreenBox/FullscreenToggle
@onready var _sens_slider: HSlider = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/MouseSensitivity/MouseSensitivitySlider
@onready var _touch_slider: HSlider = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/TouchLookSensitivity/TouchLookSlider
@onready var _invert_y_chk: CheckButton = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/InvertYBox/InvertYToggle
@onready var _cam_opt1: Button = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/CameraOptionsBox/CameraOption1
@onready var _cam_opt2: Button = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/CameraOptionsBox/CameraOption2
@onready var _cam_opt3: Button = $MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard/ControlsBox/CameraOptionsBox/CameraOption3
@onready var _status_lbl: Label = $MainFrame/FrameVBox/StatusLabel


func _ready() -> void:
	if _quality_dd and _quality_dd.item_count == 0:
		_quality_dd.add_item("Low")
		_quality_dd.add_item("Medium")
		_quality_dd.add_item("High")

	_apply_glass_theme()
	_load_settings_cfg()
	_snapshot_original()
	initialize_sliders()
	connect_slider_signals()


func _apply_glass_theme() -> void:
	_style_panel($MainFrame, Color(0.04, 0.06, 0.10, 0.88), Color(0.26, 0.50, 0.74, 0.55), 12, 22, 18)
	_style_panel($MainFrame/FrameVBox/Scroll/ContentBox/AudioCard, Color(0.05, 0.08, 0.14, 0.86), Color(0.22, 0.42, 0.62, 0.48), 8, 16, 12)
	_style_panel($MainFrame/FrameVBox/Scroll/ContentBox/GraphicsCard, Color(0.05, 0.08, 0.14, 0.86), Color(0.22, 0.42, 0.62, 0.48), 8, 16, 12)
	_style_panel($MainFrame/FrameVBox/Scroll/ContentBox/ControlsCard, Color(0.05, 0.08, 0.14, 0.86), Color(0.22, 0.42, 0.62, 0.48), 8, 16, 12)

	_style_btn($MainFrame/FrameVBox/ActionRow/ApplyBtn, Color(0.10, 0.46, 0.34, 0.94), Color(0.36, 0.90, 0.64, 0.95), Color(0.95, 1, 0.97, 1))
	_style_btn($MainFrame/FrameVBox/ActionRow/DefaultsBtn, Color(0.16, 0.13, 0.05, 0.90), Color(0.96, 0.78, 0.30, 0.80), Color(0.98, 0.84, 0.42, 1))
	_style_btn($MainFrame/FrameVBox/ActionRow/CancelBtn, Color(0.16, 0.06, 0.08, 0.90), Color(0.92, 0.40, 0.44, 0.80), Color(0.98, 0.62, 0.65, 1))


func _style_panel(panel: PanelContainer, bg: Color, border: Color, radius: int, px: int, py: int) -> void:
	if not panel:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	panel.add_theme_stylebox_override("panel", sb)


func _style_btn(btn: Button, bg: Color, border: Color, font_col: Color) -> void:
	if not btn:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	var hov := sb.duplicate()
	hov.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_color_override("font_color", font_col)


func _snapshot_original() -> void:
	_orig_snapshot = {
		"master": clampf(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.0, 1.0),
		"music": _music_vol,
		"sfx": _sfx_vol,
		"quality": _quality_idx,
		"fullscreen": (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN),
		"sens": GameState.mouse_sensitivity,
		"touch_sens": GameState.touch_look_sensitivity,
		"invert_y": GameState.invert_camera_y,
		"cam": GameState.get_camera_mode(),
	}


func _load_settings_cfg() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		var mv := float(cfg.get_value("audio", "master", 0.8))
		_music_vol = float(cfg.get_value("audio", "music", 0.8))
		_sfx_vol = float(cfg.get_value("audio", "sfx", 0.8))
		_quality_idx = clampi(int(cfg.get_value("graphics", "quality", 1)), 0, 2)
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(mv, 0.0001)))
		_apply_quality_index(_quality_idx)


func _save_settings_cfg() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", _master_slider.value if _master_slider else 0.8)
	cfg.set_value("audio", "music", _music_vol)
	cfg.set_value("audio", "sfx", _sfx_vol)
	cfg.set_value("graphics", "quality", _quality_idx)
	cfg.set_value("controls", "mouse_sensitivity", GameState.mouse_sensitivity)
	cfg.set_value("controls", "touch_look_sensitivity", GameState.touch_look_sensitivity)
	cfg.set_value("controls", "invert_camera_y", GameState.invert_camera_y)
	cfg.set_value("controls", "camera_mode", GameState.get_camera_mode())
	cfg.save(SETTINGS_PATH)


func initialize_sliders() -> void:
	if _master_slider:
		_master_slider.value = clampf(db_to_linear(AudioServer.get_bus_volume_db(0)), 0.0, 1.0)
	if _music_slider:
		_music_slider.value = _music_vol
	if _sfx_slider:
		_sfx_slider.value = _sfx_vol
	if _quality_dd:
		_quality_dd.select(_quality_idx)
	if _fullscreen_chk:
		_fullscreen_chk.button_pressed = (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN)
	if _sens_slider:
		_sens_slider.value = clampf(GameState.mouse_sensitivity, _sens_slider.min_value, _sens_slider.max_value)
	if _touch_slider:
		_touch_slider.value = clampf(GameState.touch_look_sensitivity, _touch_slider.min_value, _touch_slider.max_value)
	if _invert_y_chk:
		_invert_y_chk.button_pressed = GameState.invert_camera_y
	select_camera_mode(GameState.get_camera_mode())


func connect_slider_signals() -> void:
	if _master_slider: _master_slider.value_changed.connect(_on_master_volume_changed)
	if _music_slider: _music_slider.value_changed.connect(_on_music_volume_changed)
	if _sfx_slider: _sfx_slider.value_changed.connect(_on_sfx_volume_changed)
	if _quality_dd: _quality_dd.item_selected.connect(_on_quality_changed)
	if _fullscreen_chk: _fullscreen_chk.toggled.connect(_on_fullscreen_toggled)
	if _sens_slider: _sens_slider.value_changed.connect(_on_mouse_sensitivity_changed)
	if _touch_slider: _touch_slider.value_changed.connect(_on_touch_sensitivity_changed)
	if _invert_y_chk: _invert_y_chk.toggled.connect(_on_invert_y_toggled)

	_cam_opt1.pressed.connect(func() -> void: GameState.set_camera_mode("mode_a"); select_camera_mode("mode_a"))
	_cam_opt2.pressed.connect(func() -> void: GameState.set_camera_mode("mode_b"); select_camera_mode("mode_b"))
	_cam_opt3.pressed.connect(func() -> void: GameState.set_camera_mode("fpp"); select_camera_mode("fpp"))

	$MainFrame/FrameVBox/ActionRow/ApplyBtn.pressed.connect(_on_apply_pressed)
	$MainFrame/FrameVBox/ActionRow/DefaultsBtn.pressed.connect(_on_restore_defaults)
	$MainFrame/FrameVBox/ActionRow/CancelBtn.pressed.connect(_on_cancel_pressed)


func _on_master_volume_changed(val: float) -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(val, 0.0001)))


func _on_music_volume_changed(val: float) -> void:
	_music_vol = val
	if AudioServer.bus_count > 1:
		AudioServer.set_bus_volume_db(1, linear_to_db(maxf(val, 0.0001)))


func _on_sfx_volume_changed(val: float) -> void:
	_sfx_vol = val
	if AudioServer.bus_count > 2:
		AudioServer.set_bus_volume_db(2, linear_to_db(maxf(val, 0.0001)))


func _on_quality_changed(index: int) -> void:
	_quality_idx = clampi(index, 0, 2)
	_apply_quality_index(_quality_idx)


func _apply_quality_index(index: int) -> void:
	var vp := get_viewport()
	if not vp: return
	match index:
		0: vp.scaling_3d_scale = 0.75; vp.msaa_3d = Viewport.MSAA_DISABLED
		2: vp.scaling_3d_scale = 1.0; vp.msaa_3d = Viewport.MSAA_4X
		_: vp.scaling_3d_scale = 0.85; vp.msaa_3d = Viewport.MSAA_2X


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if toggled_on else DisplayServer.WINDOW_MODE_WINDOWED)


func _on_mouse_sensitivity_changed(val: float) -> void:
	GameState.set_controller_setting("mouse_sensitivity", val)


func _on_touch_sensitivity_changed(val: float) -> void:
	GameState.set_controller_setting("touch_look_sensitivity", val)


func _on_invert_y_toggled(toggled_on: bool) -> void:
	GameState.set_controller_setting("invert_camera_y", toggled_on)


func select_camera_mode(mode: String) -> void:
	for pair in [[_cam_opt1, "mode_a"], [_cam_opt2, "mode_b"], [_cam_opt3, "fpp"]]:
		var btn: Button = pair[0]
		var active: bool = (mode == pair[1])
		_style_btn(
			btn,
			Color(0.14, 0.34, 0.52, 0.94) if active else Color(0.07, 0.10, 0.16, 0.85),
			Color(0.45, 0.85, 1.0, 0.95) if active else Color(0.24, 0.36, 0.52, 0.55),
			Color(1, 1, 1, 1) if active else Color(0.70, 0.78, 0.88, 1)
		)


func _on_restore_defaults() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(0.8))
	_music_vol = 0.8
	_sfx_vol = 0.8
	_quality_idx = 1
	_apply_quality_index(1)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	GameState.set_controller_setting("mouse_sensitivity", 0.0025)
	GameState.set_controller_setting("touch_look_sensitivity", 0.0050)
	GameState.set_controller_setting("invert_camera_y", false)
	GameState.set_camera_mode("mode_a")
	initialize_sliders()
	_status_lbl.text = "Defaults restored. Click APPLY & SAVE to persist."


func _on_apply_pressed() -> void:
	_save_settings_cfg()
	GameState.save_progress()
	_status_lbl.text = "Settings applied & saved."
	SceneTransitionRef.go(get_tree(), GameState.DASHBOARD_SCENE, "RETURNING TO LOBBY...")


func _on_cancel_pressed() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(_orig_snapshot.get("master", 0.8)), 0.0001)))
	_music_vol = float(_orig_snapshot.get("music", 0.8))
	_sfx_vol = float(_orig_snapshot.get("sfx", 0.8))
	_quality_idx = int(_orig_snapshot.get("quality", 1))
	_apply_quality_index(_quality_idx)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if bool(_orig_snapshot.get("fullscreen", false)) else DisplayServer.WINDOW_MODE_WINDOWED)
	GameState.set_controller_setting("mouse_sensitivity", float(_orig_snapshot.get("sens", 0.0025)))
	GameState.set_controller_setting("touch_look_sensitivity", float(_orig_snapshot.get("touch_sens", 0.0050)))
	GameState.set_controller_setting("invert_camera_y", bool(_orig_snapshot.get("invert_y", false)))
	GameState.set_camera_mode(str(_orig_snapshot.get("cam", "mode_a")))
	SceneTransitionRef.go(get_tree(), GameState.DASHBOARD_SCENE, "RETURNING TO LOBBY...")
