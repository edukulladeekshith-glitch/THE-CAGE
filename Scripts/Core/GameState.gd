extends Node

signal credits_changed(new_balance: int)
signal reward_claimed(cage_number: int, amount: int, new_balance: int)
signal cage_completed(cage_number: int)

const STARTING_CREDITS: int = 100
const CAGE01_SCENE: String = "res://Game/Cage01/Main.tscn"
const CAGE02_SCENE: String = "res://Game/Cage02/Main.tscn"
const CAGE03_SCENE: String = "res://Game/Cage03/Main.tscn"
const CAGE04_SCENE: String = "res://Game/Cage04/Main.tscn"
const CAGE05_SCENE: String = "res://Game/Cage05/Main.tscn"
const SAVE_PATH: String = "user://the_cage_save.json"

# Configurable completion rewards (in COINS)
const CAGE_REWARDS: Dictionary = {
	1: 50,
	2: 100,
	3: 150,
	4: 200,
}

var credits: int = STARTING_CREDITS
var cage01_completed: bool = false
var cage02_completed: bool = false
var cage03_completed: bool = false
var cage04_completed: bool = false
var rewards_claimed: Dictionary = {
	1: false,
	2: false,
	3: false,
	4: false,
}
var cage02_clue_purchased: bool = false
var cage03_clue_purchased: bool = false
var has_flashlight: bool = true
var is_transitioning: bool = false

# Cage 4 persistent state
var cage04_health: int = 100
var cage04_max_health: int = 100
var cage04_zombie_completed: bool = false
var cage04_electrical_completed: bool = false
var cage04_has_hammer: bool = false
var cage04_hammer_equipped: bool = false
var cage04_clue_found: bool = false
var cage04_box_strikes: int = 0
var cage04_box_destroyed: bool = false
var cage04_password: String = ""
var cage04_password_discovered: bool = false
var cage04_exit_unlocked: bool = false
var cage04_return_position: Vector3 = Vector3(0.0, 0.0, 3.0)
var cage04_return_rotation_y: float = 0.0
var cage04_has_return_transform: bool = false


func _ready() -> void:
	ensure_input_actions()
	load_progress()


func ensure_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("interact", [KEY_E])
	_ensure_key_action("toggle_flashlight", [KEY_F])
	_ensure_key_action("heavy_kick", [KEY_G])
	_ensure_key_action("dodge", [KEY_SPACE])
	_ensure_key_action("block", [KEY_SHIFT])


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


func get_coins() -> int:
	return credits


func get_cage_reward(cage_num: int) -> int:
	return int(CAGE_REWARDS.get(cage_num, 0))


func is_reward_claimed(cage_num: int) -> bool:
	return bool(rewards_claimed.get(cage_num, false))


func mark_cage_completed(cage_num: int) -> void:
	if cage_num == 1:
		cage01_completed = true
	elif cage_num == 2:
		cage02_completed = true
	elif cage_num == 3:
		cage03_completed = true
	elif cage_num == 4:
		cage04_completed = true
	cage_completed.emit(cage_num)
	save_progress()


func claim_cage_reward(cage_num: int) -> int:
	if is_reward_claimed(cage_num):
		return 0
	var amount := get_cage_reward(cage_num)
	if amount <= 0:
		return 0
	rewards_claimed[cage_num] = true
	credits += amount
	credits_changed.emit(credits)
	reward_claimed.emit(cage_num, amount, credits)
	save_progress()
	return amount


func get_clue_cost() -> int:
	if credits <= 0:
		return 0
	return int(floor(float(credits) * 0.5))


func is_clue_purchased(cage_num: int) -> bool:
	if cage_num == 2:
		return cage02_clue_purchased
	if cage_num == 3:
		return cage03_clue_purchased
	return false


func can_purchase_clue(cage_num: int) -> bool:
	if is_clue_purchased(cage_num):
		return false
	if credits <= 0:
		return false
	return get_clue_cost() > 0


func purchase_clue(cage_num: int) -> bool:
	if not can_purchase_clue(cage_num):
		return false
	var cost := get_clue_cost()
	credits = maxi(0, credits - cost)
	if cage_num == 2:
		cage02_clue_purchased = true
	elif cage_num == 3:
		cage03_clue_purchased = true
	credits_changed.emit(credits)
	save_progress()
	return true


func can_purchase_cage02_clue() -> bool:
	return can_purchase_clue(2)


func purchase_cage02_clue() -> bool:
	return purchase_clue(2)


func prepare_cage_entry(cage_num: int) -> void:
	if cage_num == 2:
		cage02_clue_purchased = false
	elif cage_num == 3:
		cage03_clue_purchased = false
	elif cage_num == 4:
		if cage04_password.is_empty():
			cage04_password = "8416"
		cage04_health = cage04_max_health
		save_progress()


func save_cage4_return_transform(pos: Vector3, rot_y: float) -> void:
	cage04_return_position = pos
	cage04_return_rotation_y = rot_y
	cage04_has_return_transform = true
	save_progress()


func reset_cage4_for_replay(persist: bool = true) -> void:
	cage04_health = cage04_max_health
	cage04_zombie_completed = false
	cage04_electrical_completed = false
	cage04_has_hammer = false
	cage04_hammer_equipped = false
	cage04_clue_found = false
	cage04_box_strikes = 0
	cage04_box_destroyed = false
	cage04_password_discovered = false
	cage04_exit_unlocked = false
	cage04_return_position = Vector3(0.0, 0.0, 3.0)
	cage04_return_rotation_y = 0.0
	cage04_has_return_transform = false
	if persist:
		save_progress()


func save_progress() -> void:
	var claimed_dict := {}
	for k in rewards_claimed.keys():
		claimed_dict[str(k)] = bool(rewards_claimed[k])
	var data := {
		"credits": credits,
		"rewards_claimed": claimed_dict,
		"cage01_completed": cage01_completed,
		"cage02_completed": cage02_completed,
		"cage03_completed": cage03_completed,
		"cage04_completed": cage04_completed,
		"cage02_clue_purchased": cage02_clue_purchased,
		"cage03_clue_purchased": cage03_clue_purchased,
		"cage04_zombie_completed": cage04_zombie_completed,
		"cage04_electrical_completed": cage04_electrical_completed,
		"cage04_has_hammer": cage04_has_hammer,
		"cage04_hammer_equipped": cage04_hammer_equipped,
		"cage04_clue_found": cage04_clue_found,
		"cage04_box_strikes": cage04_box_strikes,
		"cage04_box_destroyed": cage04_box_destroyed,
		"cage04_password": cage04_password,
		"cage04_password_discovered": cage04_password_discovered,
		"cage04_exit_unlocked": cage04_exit_unlocked,
		"cage04_return_position": [cage04_return_position.x, cage04_return_position.y, cage04_return_position.z],
		"cage04_return_rotation_y": cage04_return_rotation_y,
		"cage04_has_return_transform": cage04_has_return_transform,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = parsed
	credits = int(data.get("credits", 100))
	var claimed_raw: Variant = data.get("rewards_claimed", {})
	if typeof(claimed_raw) == TYPE_DICTIONARY:
		var c_dict: Dictionary = claimed_raw
		for key in rewards_claimed.keys():
			rewards_claimed[key] = bool(c_dict.get(str(key), rewards_claimed[key]))
	cage01_completed = bool(data.get("cage01_completed", false))
	cage02_completed = bool(data.get("cage02_completed", false))
	cage03_completed = bool(data.get("cage03_completed", false))
	cage04_completed = bool(data.get("cage04_completed", false))
	cage02_clue_purchased = bool(data.get("cage02_clue_purchased", false))
	cage03_clue_purchased = bool(data.get("cage03_clue_purchased", false))
	cage04_zombie_completed = bool(data.get("cage04_zombie_completed", false))
	cage04_electrical_completed = bool(data.get("cage04_electrical_completed", false))
	cage04_has_hammer = bool(data.get("cage04_has_hammer", false))
	cage04_hammer_equipped = bool(data.get("cage04_hammer_equipped", false))
	cage04_clue_found = bool(data.get("cage04_clue_found", false))
	cage04_box_strikes = clampi(int(data.get("cage04_box_strikes", 0)), 0, 3)
	cage04_box_destroyed = bool(data.get("cage04_box_destroyed", false))
	cage04_password = str(data.get("cage04_password", "8416"))
	if cage04_password.is_empty():
		cage04_password = "8416"
	cage04_password_discovered = bool(data.get("cage04_password_discovered", false))
	cage04_exit_unlocked = bool(data.get("cage04_exit_unlocked", false))
	var rpos: Variant = data.get("cage04_return_position", [0.0, 0.0, 3.0])
	if typeof(rpos) == TYPE_ARRAY and (rpos as Array).size() == 3:
		var arr: Array = rpos
		cage04_return_position = Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	cage04_return_rotation_y = float(data.get("cage04_return_rotation_y", 0.0))
	cage04_has_return_transform = bool(data.get("cage04_has_return_transform", false))
	cage04_health = cage04_max_health
	credits_changed.emit(credits)
	return true


func reset_progress(delete_save_file: bool = false) -> void:
	credits = 100
	rewards_claimed = {1: false, 2: false, 3: false, 4: false}
	cage01_completed = false
	cage02_completed = false
	cage03_completed = false
	cage04_completed = false
	cage02_clue_purchased = false
	cage03_clue_purchased = false
	cage04_password = "8416"
	reset_cage4_for_replay(false)
	if delete_save_file and FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	credits_changed.emit(credits)


func prepare_cage02_entry() -> void:
	prepare_cage_entry(2)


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
