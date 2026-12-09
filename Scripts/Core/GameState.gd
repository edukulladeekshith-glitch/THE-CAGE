extends Node

signal credits_changed(new_balance: int)
signal cage_completed(cage_number: int)

const STARTING_CREDITS: int = 100
const CAGE01_SCENE: String = "res://Game/Cage01/Main.tscn"
const CAGE02_SCENE: String = "res://Game/Cage02/Main.tscn"

var credits: int = STARTING_CREDITS
var cage01_completed: bool = false
var cage02_completed: bool = false
var cage02_clue_purchased: bool = false
var has_flashlight: bool = true
var is_transitioning: bool = false


func _ready() -> void:
	ensure_input_actions()


func ensure_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("interact", [KEY_E])
	_ensure_key_action("toggle_flashlight", [KEY_F])


func _ensure_key_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for keycode in keys:
		var already_bound := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey and ev.physical_keycode == keycode:
				already_bound = true
				break
		if not already_bound:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			InputMap.action_add_event(action_name, key_event)


func get_clue_cost() -> int:
	if credits <= 0:
		return 0
	return int(floor(float(credits) * 0.5))


func can_purchase_cage02_clue() -> bool:
	return (not cage02_clue_purchased) and credits > 0


func purchase_cage02_clue() -> bool:
	if not can_purchase_cage02_clue():
		return false
	var cost := get_clue_cost()
	credits = maxi(0, credits - cost)
	cage02_clue_purchased = true
	credits_changed.emit(credits)
	return true


func prepare_cage02_entry() -> void:
	cage02_completed = false
	cage02_clue_purchased = false


func transition_to_scene(scene_path: String) -> void:
	if is_transitioning:
		return
	if not ResourceLoader.exists(scene_path):
		push_error("GameState: Target scene does not exist: %s" % scene_path)
		return
	is_transitioning = true
	call_deferred("_deferred_change_scene", scene_path)


func _deferred_change_scene(scene_path: String) -> void:
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("GameState: Failed to load scene '%s' (err=%d)" % [scene_path, err])
	is_transitioning = false
