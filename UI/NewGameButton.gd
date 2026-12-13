extends Button

@export var confirm_dialog_path: NodePath

var _confirm_dialog: Control


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	pressed.connect(_on_pressed)
	if not confirm_dialog_path.is_empty():
		_confirm_dialog = get_node_or_null(confirm_dialog_path)
	if _confirm_dialog:
		if _confirm_dialog.has_signal("confirmed"):
			_confirm_dialog.confirmed.connect(_on_confirmed)
		if _confirm_dialog.has_signal("cancelled"):
			_confirm_dialog.cancelled.connect(_on_cancelled)


func _on_pressed() -> void:
	if _confirm_dialog and _confirm_dialog.has_method("open_dialog"):
		_confirm_dialog.open_dialog(
			"START NEW GAME?",
			"Reset coin balance to 100 COINS and restart from Cage 01?",
			"NEW GAME",
			"CANCEL"
		)
	else:
		_on_confirmed()


func _on_confirmed() -> void:
	GameState.new_game()
	GameState.is_transitioning = true
	var err := get_tree().change_scene_to_file(GameState.CAGE01_SCENE)
	if err != OK:
		GameState.is_transitioning = false
		push_error("NewGameButton: Failed to load Cage 01: %d" % err)


func _on_cancelled() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
