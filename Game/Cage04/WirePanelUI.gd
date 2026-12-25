extends CanvasLayer

signal power_restored
signal closed

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

const TOTAL_TIME: float = 45.0
const WIRE_COLORS := {
	"red": Color(0.92, 0.16, 0.22, 1.0),
	"blue": Color(0.22, 0.56, 0.96, 1.0),
	"yellow": Color(0.96, 0.80, 0.18, 1.0),
	"green": Color(0.20, 0.86, 0.42, 1.0),
}
const WIRE_ORDER := ["red", "blue", "yellow", "green"]

var _time_left: float = TOTAL_TIME
var _timer_active: bool = false
var _selected_wire: String = ""
var _connected: Dictionary = {}
var _terminal_order: Array[String] = []
var _is_solved: bool = false
var _is_timed_out: bool = false
var _spark_timer: float = 0.0
var _spark_pos: Vector2 = Vector2.ZERO

var _wire_buttons: Dictionary = {}
var _terminal_buttons: Dictionary = {}

@onready var timer_label: Label = $Panel/VBox/TopBar/TimerLabel
@onready var status_label: Label = $Panel/VBox/StatusLabel
@onready var wires_box: VBoxContainer = $Panel/VBox/Workspace/WiresCol
@onready var terminals_box: VBoxContainer = $Panel/VBox/Workspace/TerminalsCol
@onready var wire_canvas: Control = $Panel/VBox/Workspace/WireCanvas
@onready var retry_btn: Button = $Panel/VBox/Footer/RetryBtn
@onready var close_btn: Button = $Panel/VBox/Footer/CloseBtn
@onready var sfx_player: AudioStreamPlayer = $SFXPlayer


func _ready() -> void:
	visible = false
	retry_btn.pressed.connect(_on_retry_pressed)
	close_btn.pressed.connect(_on_close_pressed)
	wire_canvas.draw.connect(_on_wire_canvas_draw)
	_build_buttons()


func open_panel() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_reset_puzzle(true)


func close_panel() -> void:
	_timer_active = false
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible:
		return
	if _spark_timer > 0.0:
		_spark_timer = maxf(0.0, _spark_timer - delta)
		wire_canvas.queue_redraw()
	if _timer_active and not _is_solved and not _is_timed_out:
		_time_left = maxf(0.0, _time_left - delta)
		_update_timer_display()
		if _time_left <= 0.0:
			_handle_timeout()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_panel()


func _build_buttons() -> void:
	for color_key in WIRE_ORDER:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(180, 44)
		btn.text = "%s WIRE" % color_key.to_upper()
		btn.add_theme_font_size_override("font_size", 15)
		btn.pressed.connect(_on_wire_selected.bind(color_key))
		_apply_button_color(btn, WIRE_COLORS[color_key], false)
		wires_box.add_child(btn)
		_wire_buttons[color_key] = btn

	for color_key in WIRE_ORDER:
		var t_btn := Button.new()
		t_btn.custom_minimum_size = Vector2(190, 44)
		t_btn.text = "%s TERMINAL" % color_key.to_upper()
		t_btn.add_theme_font_size_override("font_size", 15)
		t_btn.pressed.connect(_on_terminal_selected.bind(color_key))
		_apply_button_color(t_btn, WIRE_COLORS[color_key], false)
		terminals_box.add_child(t_btn)
		_terminal_buttons[color_key] = t_btn


func _reset_puzzle(shuffle_terminals: bool) -> void:
	_time_left = TOTAL_TIME
	_timer_active = true
	_selected_wire = ""
	_connected.clear()
	_is_solved = false
	_is_timed_out = false
	_spark_timer = 0.0
	retry_btn.visible = false
	status_label.text = "SELECT A COLOURED WIRE, THEN CLICK ITS MATCHING TERMINAL"
	status_label.modulate = Color(0.86, 0.84, 0.92, 1.0)

	if shuffle_terminals or _terminal_order.is_empty():
		_terminal_order = ["blue", "green", "red", "yellow"]
		# Deterministic rotation combined with slight shuffle so terminals never mirror wires 1:1
		_terminal_order.shuffle()
		if _terminal_order == ["red", "blue", "yellow", "green"]:
			_terminal_order = ["yellow", "red", "green", "blue"]
		for c_key in _terminal_order:
			var t_btn: Button = _terminal_buttons[c_key]
			terminals_box.move_child(t_btn, terminals_box.get_child_count() - 1)

	for color_key in WIRE_ORDER:
		var w_btn: Button = _wire_buttons[color_key]
		w_btn.disabled = false
		w_btn.text = "%s WIRE" % color_key.to_upper()
		_apply_button_color(w_btn, WIRE_COLORS[color_key], false)

		var t_btn: Button = _terminal_buttons[color_key]
		t_btn.disabled = false
		t_btn.text = "%s TERMINAL" % color_key.to_upper()
		_apply_button_color(t_btn, WIRE_COLORS[color_key], false)

	_update_timer_display()
	wire_canvas.queue_redraw()


func _apply_button_color(btn: Button, accent: Color, active_or_locked: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent.darkened(0.55 if not active_or_locked else 0.25)
	sb.border_color = accent if active_or_locked else accent.darkened(0.15)
	sb.set_border_width_all(3 if active_or_locked else 2)
	sb.set_corner_radius_all(6)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb.duplicate())
	btn.add_theme_stylebox_override("disabled", sb.duplicate())
	btn.add_theme_color_override("font_color", Color(0.97, 0.97, 1.0, 1.0))
	btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.98, 0.95, 0.95))


func _on_wire_selected(color_key: String) -> void:
	if not _timer_active or _is_solved or _is_timed_out or _connected.has(color_key):
		return
	_selected_wire = color_key
	status_label.text = "SELECTED %s WIRE — CHOOSE MATCHING TERMINAL" % color_key.to_upper()
	status_label.modulate = WIRE_COLORS[color_key].lightened(0.3)
	for key in WIRE_ORDER:
		_apply_button_color(_wire_buttons[key], WIRE_COLORS[key], key == _selected_wire or _connected.has(key))


func _on_terminal_selected(terminal_color: String) -> void:
	if not _timer_active or _is_solved or _is_timed_out:
		return
	if _selected_wire.is_empty():
		status_label.text = "SELECT A WIRE ON THE LEFT FIRST"
		status_label.modulate = Color(0.95, 0.72, 0.35, 1.0)
		return
	if _connected.values().has(terminal_color):
		return

	if _selected_wire == terminal_color:
		connect_wire(_selected_wire, terminal_color)
	else:
		_trigger_mismatch_spark(terminal_color)


func connect_wire(wire_color: String, terminal_color: String) -> bool:
	if wire_color != terminal_color or _is_timed_out or _is_solved:
		_trigger_mismatch_spark(terminal_color)
		return false

	_connected[wire_color] = terminal_color
	var w_btn: Button = _wire_buttons[wire_color]
	var t_btn: Button = _terminal_buttons[terminal_color]
	w_btn.disabled = true
	t_btn.disabled = true
	w_btn.text = "%s [LOCKED]" % wire_color.to_upper()
	t_btn.text = "%s [CONNECTED]" % terminal_color.to_upper()
	_apply_button_color(w_btn, WIRE_COLORS[wire_color], true)
	_apply_button_color(t_btn, WIRE_COLORS[terminal_color], true)
	_selected_wire = ""

	sfx_player.stream = ProceduralAudio.create_wire_snap()
	sfx_player.play()
	wire_canvas.queue_redraw()

	if _connected.size() == WIRE_ORDER.size():
		_handle_solved()
	else:
		status_label.text = "%s CONNECTED (%d/4)" % [wire_color.to_upper(), _connected.size()]
		status_label.modulate = Color(0.45, 0.95, 0.55, 1.0)
	return true


func _trigger_mismatch_spark(terminal_color: String) -> void:
	status_label.text = "ELECTRICAL SPARK! %s WIRE DOES NOT MATCH %s TERMINAL" % [
		_selected_wire.to_upper() if not _selected_wire.is_empty() else "WIRE",
		terminal_color.to_upper()
	]
	status_label.modulate = Color(1.0, 0.35, 0.30, 1.0)
	_spark_timer = 0.45
	var t_btn: Button = _terminal_buttons[terminal_color]
	_spark_pos = Vector2(wire_canvas.size.x - 16.0, t_btn.position.y + t_btn.size.y * 0.5)
	_selected_wire = ""
	for key in WIRE_ORDER:
		_apply_button_color(_wire_buttons[key], WIRE_COLORS[key], _connected.has(key))
	sfx_player.stream = ProceduralAudio.create_spark_error()
	sfx_player.play()
	wire_canvas.queue_redraw()


func _handle_solved() -> void:
	_is_solved = true
	_timer_active = false
	status_label.text = "POWER RESTORED — METAL CABINET UNLOCKED"
	status_label.modulate = Color(0.32, 0.98, 0.48, 1.0)
	sfx_player.stream = ProceduralAudio.create_power_restore()
	sfx_player.play()
	power_restored.emit()
	var tw_close := create_tween()
	tw_close.tween_interval(0.85)
	tw_close.tween_callback(func():
		if visible and _is_solved:
			close_panel()
	)


func _handle_timeout() -> void:
	_is_timed_out = true
	_timer_active = false
	_selected_wire = ""
	status_label.text = "TIME UP – TRY AGAIN"
	status_label.modulate = Color(1.0, 0.28, 0.28, 1.0)
	retry_btn.visible = true
	for key in WIRE_ORDER:
		_wire_buttons[key].disabled = true
		_terminal_buttons[key].disabled = true
	sfx_player.stream = ProceduralAudio.create_spark_error()
	sfx_player.play()


func force_timeout_for_test() -> void:
	_time_left = 0.0
	_update_timer_display()
	_handle_timeout()


func _update_timer_display() -> void:
	var secs := ceili(_time_left)
	timer_label.text = "TIMER: %02ds" % secs
	timer_label.modulate = Color(1.0, 0.30, 0.30, 1.0) if secs <= 10 else Color(0.95, 0.82, 0.40, 1.0)


func _on_retry_pressed() -> void:
	_reset_puzzle(false)


func _on_close_pressed() -> void:
	close_panel()


func _on_wire_canvas_draw() -> void:
	var canvas_size := wire_canvas.size
	for wire_key in _connected.keys():
		var w_btn: Button = _wire_buttons[wire_key]
		var t_btn: Button = _terminal_buttons[_connected[wire_key]]
		var start_p := Vector2(6.0, w_btn.position.y + w_btn.size.y * 0.5)
		var end_p := Vector2(canvas_size.x - 6.0, t_btn.position.y + t_btn.size.y * 0.5)
		var mid_a := start_p + Vector2(canvas_size.x * 0.35, 0.0)
		var mid_b := end_p - Vector2(canvas_size.x * 0.35, 0.0)
		var col: Color = WIRE_COLORS[wire_key]
		wire_canvas.draw_line(start_p, mid_a, col, 6.0, true)
		wire_canvas.draw_line(mid_a, mid_b, col, 6.0, true)
		wire_canvas.draw_line(mid_b, end_p, col, 6.0, true)
		wire_canvas.draw_circle(start_p, 6.0, col)
		wire_canvas.draw_circle(end_p, 6.0, col)

	if _spark_timer > 0.0:
		var spark_col := Color(1.0, 0.78, 0.25, clampf(_spark_timer * 2.2, 0.0, 1.0))
		for i in range(6):
			var ang := float(i) * (TAU / 6.0) + _spark_timer * 18.0
			var tip := _spark_pos + Vector2(cos(ang), sin(ang)) * 18.0
			wire_canvas.draw_line(_spark_pos, tip, spark_col, 3.0, true)
