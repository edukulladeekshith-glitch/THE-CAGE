extends Control

signal code_accepted
signal code_rejected(entered_code: String)
signal closed

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@export var target_code: String = "2398"
@export var max_digits: int = 4
@export var terminal_title: String = "EXIT LOCK KEYPAD"

var entered_digits: String = ""
var _unlocked: bool = false

@onready var title_label: Label = $Backdrop/Card/Margin/VBox/TitleLabel

@onready var display_label: Label = $Backdrop/Card/Margin/VBox/DisplayPanel/DisplayLabel
@onready var feedback_label: Label = $Backdrop/Card/Margin/VBox/FeedbackLabel
@onready var grid: GridContainer = $Backdrop/Card/Margin/VBox/KeysGrid
@onready var clear_button: Button = $Backdrop/Card/Margin/VBox/ActionRow/ClearButton
@onready var enter_button: Button = $Backdrop/Card/Margin/VBox/ActionRow/EnterButton
@onready var close_button: Button = $Backdrop/Card/Margin/VBox/CloseButton
@onready var beep_player: AudioStreamPlayer = $BeepPlayer
@onready var error_player: AudioStreamPlayer = $ErrorPlayer


func _ready() -> void:
	visible = false
	beep_player.stream = ProceduralAudio.create_keypad_beep(true)
	error_player.stream = ProceduralAudio.create_keypad_error()

	for child in grid.get_children():
		var btn := child as Button
		if btn and btn.name.begins_with("Key_"):
			var digit := btn.text.strip_edges()
			btn.pressed.connect(func(): append_digit(digit))

	clear_button.pressed.connect(clear_digits)
	enter_button.pressed.connect(submit_code)
	close_button.pressed.connect(close_keypad)
	_refresh_display()


func open_keypad() -> void:
	if _unlocked:
		return
	if title_label:
		title_label.text = terminal_title
	entered_digits = ""
	_set_feedback("ENTER 4-DIGIT ACCESS CODE", Color(0.65, 0.72, 0.8))
	_refresh_display()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	enter_button.grab_focus()


func close_keypad() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func append_digit(digit: String) -> void:
	if _unlocked or entered_digits.length() >= max_digits:
		return
	entered_digits += digit
	beep_player.play()
	_set_feedback("ENTERING CODE...", Color(0.75, 0.82, 0.9))
	_refresh_display()


func remove_last_digit() -> void:
	if _unlocked or entered_digits.is_empty():
		return
	entered_digits = entered_digits.substr(0, entered_digits.length() - 1)
	beep_player.play()
	_set_feedback("ENTER 4-DIGIT ACCESS CODE", Color(0.65, 0.72, 0.8))
	_refresh_display()


func clear_digits() -> void:
	if _unlocked:
		return
	entered_digits = ""
	beep_player.play()
	_set_feedback("CODE CLEARED — ENTER 4 DIGITS", Color(0.65, 0.72, 0.8))
	_refresh_display()


func submit_code() -> void:
	if _unlocked:
		return
	if entered_digits.length() < max_digits:
		error_player.play()
		_set_feedback("INCORRECT CODE — ENTER 4 DIGITS", Color(0.92, 0.34, 0.3))
		code_rejected.emit(entered_digits)
		return

	if entered_digits == target_code:
		_unlocked = true
		beep_player.play()
		_set_feedback("ACCESS GRANTED — DOOR UNLOCKED", Color(0.32, 0.88, 0.56))
		_refresh_display()
		visible = false
		code_accepted.emit()
	else:
		error_player.play()
		var bad := entered_digits
		entered_digits = ""
		_refresh_display()
		_set_feedback("INCORRECT CODE (%s) — ACCESS DENIED" % bad, Color(0.92, 0.34, 0.3))
		code_rejected.emit(bad)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		if event.keycode == KEY_ESCAPE:
			close_keypad()
			return
		if event.keycode == KEY_BACKSPACE:
			remove_last_digit()
			return
		if event.keycode == KEY_DELETE or event.keycode == KEY_C:
			clear_digits()
			return
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			submit_code()
			return
		var key_digit := _keycode_to_digit(event.keycode)
		if not key_digit.is_empty():
			append_digit(key_digit)


func _keycode_to_digit(keycode: Key) -> String:
	if keycode >= KEY_0 and keycode <= KEY_9:
		return str(keycode - KEY_0)
	if keycode >= KEY_KP_0 and keycode <= KEY_KP_9:
		return str(keycode - KEY_KP_0)
	return ""


func _refresh_display() -> void:
	var slots: Array[String] = []
	for i in range(max_digits):
		if i < entered_digits.length():
			slots.append(entered_digits[i])
		else:
			slots.append("_")
	display_label.text = "  ".join(slots)


func _set_feedback(msg: String, color: Color) -> void:
	feedback_label.text = msg
	feedback_label.add_theme_color_override("font_color", color)
