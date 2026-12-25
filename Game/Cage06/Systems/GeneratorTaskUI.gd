class_name GeneratorTaskUI
extends CanvasLayer

signal generator_started()
signal closed()

var primed: bool = false
var rpm: float = 0.0
var _crank_held: bool = false
var _prime_btn: Button
var _crank_btn: Button
var _rpm_bar: ProgressBar
var _status_lbl: Label


func _ready() -> void:
	layer = 18
	visible = false
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.02, 0.03, 0.05, 0.72); root.add_child(dim)

	var p := PanelContainer.new(); p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -240; p.offset_right = 240; p.offset_top = -165; p.offset_bottom = 165
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.09, 0.12, 0.96); sb.border_color = Color(0.96, 0.56, 0.22)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb); root.add_child(p)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); p.add_child(vb)
	var t := Label.new(); t.text = "BACKUP GENERATOR STARTUP"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 18); t.add_theme_color_override("font_color", Color(0.98, 0.72, 0.28)); vb.add_child(t)

	_status_lbl = Label.new(); _status_lbl.text = "1. Prime fuel valve.  2. Hold CRANK until 100% RPM."; _status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; vb.add_child(_status_lbl)
	_rpm_bar = ProgressBar.new(); _rpm_bar.min_value = 0; _rpm_bar.max_value = 100; _rpm_bar.custom_minimum_size = Vector2(0, 22); vb.add_child(_rpm_bar)

	_prime_btn = Button.new(); _prime_btn.text = "1. PRIME FUEL VALVE"; _prime_btn.custom_minimum_size = Vector2(0, 42); _prime_btn.focus_mode = Control.FOCUS_NONE
	_prime_btn.pressed.connect(func() -> void:
		primed = true; _prime_btn.disabled = true; _prime_btn.text = "FUEL PRIMED"; _crank_btn.disabled = false
		_status_lbl.text = "Now HOLD CRANK (button or SPACE) to ignite turbine!"
	)
	vb.add_child(_prime_btn)

	_crank_btn = Button.new(); _crank_btn.text = "2. HOLD TO CRANK TURBINE"; _crank_btn.custom_minimum_size = Vector2(0, 46); _crank_btn.disabled = true; _crank_btn.focus_mode = Control.FOCUS_NONE
	_crank_btn.button_down.connect(func() -> void: _crank_held = true)
	_crank_btn.button_up.connect(func() -> void: _crank_held = false)
	vb.add_child(_crank_btn)

	var cls := Button.new(); cls.text = "STEP BACK [ESC]"; cls.custom_minimum_size = Vector2(0, 36); cls.focus_mode = Control.FOCUS_NONE
	cls.pressed.connect(close_panel); vb.add_child(cls)


func open_panel() -> void:
	_crank_held = false
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	_crank_held = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible or not primed:
		return
	var holding := _crank_held or Input.is_key_pressed(KEY_SPACE)
	if holding:
		rpm = minf(100.0, rpm + delta * 58.0)
	else:
		rpm = maxf(0.0, rpm - delta * 32.0)
	_rpm_bar.value = rpm
	if rpm >= 100.0:
		_crank_held = false
		visible = false
		generator_started.emit()
