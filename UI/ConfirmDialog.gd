extends Control

signal confirmed
signal cancelled

@onready var title_label: Label = $Backdrop/Card/Margin/VBox/TitleLabel
@onready var message_label: Label = $Backdrop/Card/Margin/VBox/MessageLabel
@onready var next_button: Button = $Backdrop/Card/Margin/VBox/Buttons/NextButton
@onready var cancel_button: Button = $Backdrop/Card/Margin/VBox/Buttons/CancelButton

var _action_locked: bool = false


func _ready() -> void:
	visible = false
	next_button.pressed.connect(_on_next_pressed)
	cancel_button.pressed.connect(_on_cancel_pressed)


func open_dialog(
	title_text: String = "PROCEED TO NEXT CAGE?",
	message_text: String = "Are you ready to enter Cage 02?",
	confirm_text: String = "NEXT",
	cancel_text: String = "CANCEL"
) -> void:
	_action_locked = false
	next_button.disabled = false
	cancel_button.disabled = false
	title_label.text = title_text
	message_label.text = message_text
	next_button.text = confirm_text
	cancel_button.text = cancel_text
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	next_button.grab_focus()


func close_dialog() -> void:
	visible = false
	_action_locked = false


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_on_cancel_pressed()


func _on_next_pressed() -> void:
	if _action_locked:
		return
	_action_locked = true
	next_button.disabled = true
	cancel_button.disabled = true
	visible = false
	confirmed.emit()


func _on_cancel_pressed() -> void:
	if _action_locked:
		return
	_action_locked = true
	visible = false
	cancelled.emit()
