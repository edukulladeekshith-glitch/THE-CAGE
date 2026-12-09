extends Control

signal clue_purchased
signal clue_declined
signal closed

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

@export var cage_number: int = 2
@export_multiline var clue_text: String = "The walls remember what the darkness hides. Count the illuminated lights on panels A, B, C and D. Their sequence reveals the exit code."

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
	if GameState.is_clue_purchased(cage_number):
		_show_clue_content()
	else:
		_show_purchase_confirmation()


func _show_purchase_confirmation() -> void:
	var current := GameState.credits
	var cost := GameState.get_clue_cost()
	var remaining := maxi(0, current - cost)

	title_label.text = "OPTIONAL CLUE"
	balance_box.visible = true
	current_credits_label.text = "Current balance: %d COINS" % current
	clue_cost_label.text = "Clue price: %d COINS" % cost
	remaining_credits_label.text = "Balance after purchase: %d COINS" % remaining

	accept_button.visible = true
	decline_button.visible = true
	decline_button.text = "CANCEL"
	close_button.visible = false

	if current <= 0:
		body_label.text = "You have 0 COINS. You need coins to purchase this clue."
		accept_button.disabled = true
		accept_button.text = "PURCHASE"
		decline_button.grab_focus()
	elif cost <= 0:
		body_label.text = "Clue price calculates to 0 COINS. Free purchases are not allowed — you need at least 2 COINS to purchase this clue."
		accept_button.disabled = true
		accept_button.text = "PURCHASE"
		decline_button.grab_focus()
	else:
		body_label.text = "Purchase this clue for 50% of your current coins?"
		accept_button.disabled = false
		accept_button.text = "PURCHASE"
		accept_button.grab_focus()


func _show_clue_content() -> void:
	title_label.text = "OPTIONAL CLUE"
	body_label.text = clue_text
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
			if GameState.is_clue_purchased(cage_number):
				_on_close_pressed()
			else:
				_on_decline_pressed()


func _on_accept_pressed() -> void:
	if GameState.purchase_clue(cage_number):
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
