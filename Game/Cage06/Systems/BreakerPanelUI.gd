class_name BreakerPanelUI
extends CanvasLayer

signal routing_succeeded()
signal routing_failed_noise()
signal bus_changed(bus_idx: int, level_idx: int)
signal closed()

const OPTIONS_A := [0, 60, 90]
const OPTIONS_B := [0, 40, 80]
const OPTIONS_C := [0, 50, 70]

var idx_a: int = 0
var idx_b: int = 0
var idx_c: int = 0

var _panel: PanelContainer
var _volt_lbl: Label
var _volt_bar: ProgressBar
var _btn_a: Button
var _btn_b: Button
var _btn_c: Button
var _status_lbl: Label


func _ready() -> void:
	layer = 18
	visible = false
	var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(root)
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.02, 0.03, 0.05, 0.72); root.add_child(dim)

	_panel = PanelContainer.new(); _panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -260; _panel.offset_right = 260; _panel.offset_top = -180; _panel.offset_bottom = 180
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.09, 0.12, 0.96); sb.border_color = Color(0.96, 0.70, 0.24)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(18)
	_panel.add_theme_stylebox_override("panel", sb); root.add_child(_panel)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 10); _panel.add_child(vb)
	var t := Label.new(); t.text = "ELECTRICAL ROUTING PANEL — BALANCE TO 240V"; t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 17); t.add_theme_color_override("font_color", Color(0.98, 0.78, 0.32)); vb.add_child(t)

	_volt_lbl = Label.new(); _volt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _volt_lbl.add_theme_font_size_override("font_size", 16); vb.add_child(_volt_lbl)
	_volt_bar = ProgressBar.new(); _volt_bar.min_value = 0; _volt_bar.max_value = 260; _volt_bar.custom_minimum_size = Vector2(0, 18); vb.add_child(_volt_bar)

	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); vb.add_child(row)
	_btn_a = Button.new(); _btn_a.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _btn_a.custom_minimum_size = Vector2(0, 48); _btn_a.focus_mode = Control.FOCUS_NONE
	_btn_a.pressed.connect(func() -> void: idx_a = (idx_a + 1) % 3; _refresh(); bus_changed.emit(0, idx_a))
	row.add_child(_btn_a)
	_btn_b = Button.new(); _btn_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _btn_b.custom_minimum_size = Vector2(0, 48); _btn_b.focus_mode = Control.FOCUS_NONE
	_btn_b.pressed.connect(func() -> void: idx_b = (idx_b + 1) % 3; _refresh(); bus_changed.emit(1, idx_b))
	row.add_child(_btn_b)
	_btn_c = Button.new(); _btn_c.size_flags_horizontal = Control.SIZE_EXPAND_FILL; _btn_c.custom_minimum_size = Vector2(0, 48); _btn_c.focus_mode = Control.FOCUS_NONE
	_btn_c.pressed.connect(func() -> void: idx_c = (idx_c + 1) % 3; _refresh(); bus_changed.emit(2, idx_c))
	row.add_child(_btn_c)

	_status_lbl = Label.new(); _status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _status_lbl.text = "Cycle Bus A, B, C until total load equals 240V."; vb.add_child(_status_lbl)

	var act := HBoxContainer.new(); act.add_theme_constant_override("separation", 10); vb.add_child(act)
	var eng := Button.new(); eng.text = "ENGAGE LOAD"; eng.size_flags_horizontal = Control.SIZE_EXPAND_FILL; eng.custom_minimum_size = Vector2(0, 42); eng.focus_mode = Control.FOCUS_NONE
	eng.pressed.connect(_on_engage)
	act.add_child(eng)
	var cls := Button.new(); cls.text = "CANCEL [ESC]"; cls.size_flags_horizontal = Control.SIZE_EXPAND_FILL; cls.custom_minimum_size = Vector2(0, 42); cls.focus_mode = Control.FOCUS_NONE
	cls.pressed.connect(close_panel)
	act.add_child(cls)
	_refresh()


func open_panel() -> void:
	_refresh()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	visible = false
	closed.emit()


func _total_volts() -> int:
	return OPTIONS_A[idx_a] + OPTIONS_B[idx_b] + OPTIONS_C[idx_c]


func _refresh() -> void:
	_btn_a.text = "BUS A\n%dV" % OPTIONS_A[idx_a]
	_btn_b.text = "BUS B\n%dV" % OPTIONS_B[idx_b]
	_btn_c.text = "BUS C\n%dV" % OPTIONS_C[idx_c]
	var v := _total_volts()
	_volt_lbl.text = "TOTAL LOAD: %dV / TARGET: 240V" % v
	_volt_bar.value = v


func _on_engage() -> void:
	if _total_volts() == 240:
		_status_lbl.text = "240V BALANCED! ELECTRICAL ROUTING LOCKED."
		visible = false
		routing_succeeded.emit()
	else:
		_status_lbl.text = "LOAD MISMATCH (%dV)! SPARKING NOISE EMITTED!" % _total_volts()
		routing_failed_noise.emit()
