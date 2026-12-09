extends Control

signal clue_purchased
signal clue_declined
signal closed

const CLUE_TEXT := "The walls remember what the darkness hides. Count the illuminated lights on panels A, B, C and D. Their sequence reveals the exit code."
const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@onready var title_label: Label = $Backdrop/Card/Margin/VBox/TitleLabel
@onready var body_label: Label = $Backdrop/Card/Margin/VBox/BodyLabel
@onready var balance_box: VBoxContainer = $Backdrop/Card/Margin/VBox/BalanceBox
@onready var current_credits_label: Label = $Backdrop/Card/Margin/VBox/BalanceBox/CurrentCreditsLabel
@onready var clue_cost_label: Label = $Backdrop/Card/Margin/VBox/BalanceBox/ClueCostLabel
@onready var remaining_credits_label: Label = $Backdrop/Card/Margin/VBox/BalanceBox/RemainingCreditsLabel
@onready var accept_button: Button = $Backdrop/Card/Margin/VBox/Buttons/AcceptButton
@onready var decline_button: Button = $Backdrop/Card/Margin/VBox/Buttons/DeclineButton
@onready var close_button: Button = $Backdrop/Card/Margin/VBox/Buttons/CloseButton
@onready var chime_player: AudioStreamPlayer = $ChimePlayer


func _ready() -> void:
	visible = false
	chime_player.stream = ProceduralAudio.create_clue_chime()
	accept_button.pressed.connect(_on_accept_pressed)
	decline_button.pressed.connect(_on_decline_pressed)
	close_button.pressed.connect(_on_close_pressed)


func open_clue_dialog() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if GameState.cage02_clue_purchased:
		_show_clue_content()
	else:
		_show_purchase_confirmation()


func _show_purchase_confirmation() -> void:
	var current := GameState.credits
	var cost := GameState.get_clue_cost()
	var remaining := maxi(0, current - cost)

	title_label.text = "ENCRYPTED FLOOR CLUE"
	balance_box.visible = true
	current_credits_label.text = "Current Balance: %d Credits" % current
	clue_cost_label.text = "Clue Price (50%%): %d Credits" % cost
	remaining_credits_label.text = "Remaining After Purchase: %d Credits" % remaining

	accept_button.visible = true
	decline_button.visible = true
	close_button.visible = false

	if current <= 0:
		body_label.text = "You have 0 credits remaining. This clue cannot be purchased."
		accept_button.disabled = true
		accept_button.text = "INSUFFICIENT CREDITS"
		decline_button.grab_focus()
	else:
		body_label.text = "Decrypt this floor clue? Accepting will deduct 50% of your current remaining credits."
		accept_button.disabled = false
		accept_button.text = "USE CLUE (-%d)" % cost
		accept_button.grab_focus()


func _show_clue_content() -> void:
	title_label.text = "FLOOR CLUE DECODED"
	body_label.text = CLUE_TEXT
	balance_box.visible = false
	accept_button.visible = false
	decline_button.visible = false
	close_button.visible = true
	close_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if GameState.cage02_clue_purchased:
				_on_close_pressed()
			else:
				_on_decline_pressed()


func _on_accept_pressed() -> void:
	if GameState.purchase_cage02_clue():
		chime_player.play()
		clue_purchased.emit()
		_show_clue_content()


func _on_decline_pressed() -> void:
	visible = false
	clue_declined.emit()
	closed.emit()


func _on_close_pressed() -> void:
	visible = false
	closed.emit()
