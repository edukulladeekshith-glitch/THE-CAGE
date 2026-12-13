extends Node

signal credits_changed(new_balance: int)
signal reward_claimed(cage_number: int, amount: int, new_balance: int)
signal cage_completed(cage_number: int)
signal mobile_action_triggered(action_name: String)
signal mobile_context_changed(config: Dictionary)
signal mobile_mode_changed(visible_now: bool)
signal camera_mode_changed(mode: String)

const STARTING_CREDITS: int = 100
const CAGE01_SCENE: String = "res://Game/Cage01/Main.tscn"
const CAGE02_SCENE: String = "res://Game/Cage02/Main.tscn"
const CAGE03_SCENE: String = "res://Game/Cage03/Main.tscn"
const CAGE04_SCENE: String = "res://Game/Cage04/Main.tscn"
const CAGE05_SCENE: String = "res://Game/Cage05/Main.tscn"
const SAVE_PATH: String = "user://the_cage_save.json"
const MOBILE_CONTROLS_SCENE: String = "res://UI/MobileControls.tscn"

var save_file_path: String = SAVE_PATH

# Global mobile / touch control shared state
var mobile_mode_override: String = "auto" # "auto" | "force_on" | "force_off"
var camera_mode: String = "mode_a" # "mode_a" (Free Fire wide 3P) | "mode_b" (RE4 over-shoulder)
var touch_detected: bool = false
var touch_look_sensitivity: float = 0.0048
var virtual_move_vector: Vector2 = Vector2.ZERO
var _pending_touch_look_delta: Vector2 = Vector2.ZERO
var _held_mobile_actions: Dictionary = {}
var _action_last_msec: Dictionary = {}
var _mobile_context: Dictionary = {
	"cage": 0,
	"gameplay_active": false,
	"interact_visible": false,
	"interact_label": "USE",
	"interact_highlighted": false,
	"flashlight_visible": false,
	"flashlight_on": false,
	"combat_visible": false,
	"custom_actions": [],
}
var mobile_controls_node: CanvasLayer = null

# Configurable completion rewards (in COINS)
const CAGE_REWARDS: Dictionary = {
	1: 50,
	2: 100,
	3: 150,
	4: 200,
}

var credits: int = STARTING_CREDITS
var current_cage: int = 1
var highest_unlocked_cage: int = 1
var cage01_completed: bool = false
var cage02_completed: bool = false
var cage03_completed: bool = false
var cage04_completed: bool = false
var unlocked_cages: Dictionary = {
	1: true,
	2: false,
	3: false,
	4: false,
}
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
var cage04_flashlight_on: bool = false


func _ready() -> void:
	var env_save := OS.get_environment("THE_CAGE_SAVE_PATH")
	if not env_save.is_empty():
		save_file_path = env_save
	ensure_input_actions()
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		touch_detected = true
	load_progress()
	call_deferred("_mount_mobile_controls")


func ensure_input_actions() -> void:
	_ensure_key_action("move_forward", [KEY_W, KEY_UP])
	_ensure_key_action("move_backward", [KEY_S, KEY_DOWN])
	_ensure_key_action("move_left", [KEY_A, KEY_LEFT])
	_ensure_key_action("move_right", [KEY_D, KEY_RIGHT])
	_ensure_key_action("interact", [KEY_E])
	_ensure_key_action("toggle_flashlight", [KEY_F])
	_ensure_key_action("dodge", [KEY_SPACE])
	_ensure_key_action("block", [KEY_SHIFT])
	_ensure_key_action("toggle_camera", [KEY_C])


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


func is_cage_unlocked(cage_num: int) -> bool:
	if cage_num <= 1:
		return true
	if cage_num > 4:
		return false
	return bool(unlocked_cages.get(cage_num, false)) and cage_num <= highest_unlocked_cage


func unlock_cage(cage_num: int) -> void:
	if cage_num < 1 or cage_num > 4:
		return
	unlocked_cages[cage_num] = true
	highest_unlocked_cage = maxi(highest_unlocked_cage, cage_num)


func get_cage_number_for_scene(scene_path: String) -> int:
	if scene_path == CAGE01_SCENE:
		return 1
	if scene_path == CAGE02_SCENE:
		return 2
	if scene_path == CAGE03_SCENE:
		return 3
	if scene_path == CAGE04_SCENE:
		return 4
	return 0


func is_cage_completed(cage_num: int) -> bool:
	if cage_num == 1:
		return cage01_completed
	if cage_num == 2:
		return cage02_completed
	if cage_num == 3:
		return cage03_completed
	if cage_num == 4:
		return cage04_completed
	return false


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
		if cage_num >= 1 and cage_num < 4 and is_cage_completed(cage_num):
			unlock_cage(cage_num + 1)
		return 0
	var amount := get_cage_reward(cage_num)
	if amount <= 0:
		return 0
	rewards_claimed[cage_num] = true
	credits += amount
	if cage_num >= 1 and cage_num < 4:
		unlock_cage(cage_num + 1)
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


func ensure_cage4_defaults() -> void:
	if cage04_password.is_empty():
		cage04_password = "8416"
	cage04_health = cage04_max_health


func prepare_cage_entry(cage_num: int) -> bool:
	if cage_num > 1 and not is_cage_unlocked(cage_num):
		push_warning("GameState: Blocked premature entry to Cage %02d" % cage_num)
		return false
	current_cage = clampi(cage_num, 1, 4)
	if cage_num == 2:
		cage02_clue_purchased = false
	elif cage_num == 3:
		cage03_clue_purchased = false
	elif cage_num == 4:
		reset_cage4_for_replay(false)
		if cage04_password.is_empty():
			cage04_password = "8416"
	save_progress()
	return true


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
	cage04_flashlight_on = false
	if persist:
		save_progress()


func save_progress() -> void:
	var claimed_dict := {}
	for k in rewards_claimed.keys():
		claimed_dict[str(k)] = bool(rewards_claimed[k])
	var unlocked_dict := {}
	for k in unlocked_cages.keys():
		unlocked_dict[str(k)] = bool(unlocked_cages[k])
	var data := {
		"credits": credits,
		"current_cage": current_cage,
		"highest_unlocked_cage": highest_unlocked_cage,
		"unlocked_cages": unlocked_dict,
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
		"cage04_flashlight_on": cage04_flashlight_on,
		"camera_mode": camera_mode,
	}
	var f := FileAccess.open(save_file_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func load_progress() -> bool:
	if not FileAccess.file_exists(save_file_path):
		return false
	var f := FileAccess.open(save_file_path, FileAccess.READ)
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
	_sync_unlocked_cages_from_progress(int(data.get("current_cage", 1)), int(data.get("highest_unlocked_cage", 1)))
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
	cage04_flashlight_on = bool(data.get("cage04_flashlight_on", false))
	var saved_cam := str(data.get("camera_mode", "mode_a"))
	camera_mode = saved_cam if saved_cam in ["mode_a", "mode_b", "fpp"] else "mode_a"
	if not cage04_zombie_completed:
		cage04_electrical_completed = false
		cage04_has_hammer = false
		cage04_hammer_equipped = false
		cage04_box_strikes = 0
		cage04_box_destroyed = false
		cage04_password_discovered = false
		cage04_exit_unlocked = false
	cage04_health = cage04_max_health
	credits_changed.emit(credits)
	return true


func _sync_unlocked_cages_from_progress(saved_current: int = 1, _saved_highest: int = 1) -> void:
	unlocked_cages = {1: true, 2: false, 3: false, 4: false}
	highest_unlocked_cage = 1
	if cage01_completed and is_reward_claimed(1):
		unlock_cage(2)
		if cage02_completed and is_reward_claimed(2):
			unlock_cage(3)
			if cage03_completed and is_reward_claimed(3):
				unlock_cage(4)
	current_cage = clampi(saved_current, 1, highest_unlocked_cage)


func reset_progress(delete_save_file: bool = false) -> void:
	credits = 100
	current_cage = 1
	highest_unlocked_cage = 1
	unlocked_cages = {1: true, 2: false, 3: false, 4: false}
	rewards_claimed = {1: false, 2: false, 3: false, 4: false}
	cage01_completed = false
	cage02_completed = false
	cage03_completed = false
	cage04_completed = false
	cage02_clue_purchased = false
	cage03_clue_purchased = false
	cage04_password = "8416"
	reset_cage4_for_replay(false)
	if delete_save_file and FileAccess.file_exists(save_file_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file_path))
	credits_changed.emit(credits)


func new_game() -> void:
	reset_progress(true)
	credits = STARTING_CREDITS
	current_cage = 1
	highest_unlocked_cage = 1
	unlocked_cages = {1: true, 2: false, 3: false, 4: false}
	rewards_claimed = {1: false, 2: false, 3: false, 4: false}
	cage01_completed = false
	cage02_completed = false
	cage03_completed = false
	cage04_completed = false
	cage02_clue_purchased = false
	cage03_clue_purchased = false
	save_progress()
	credits_changed.emit(credits)


func prepare_cage02_entry() -> void:
	prepare_cage_entry(2)


func transition_to_cage(cage_num: int) -> bool:
	var scene_map := {
		1: CAGE01_SCENE,
		2: CAGE02_SCENE,
		3: CAGE03_SCENE,
		4: CAGE04_SCENE,
	}
	if not scene_map.has(cage_num):
		return false
	if cage_num > 1 and not is_cage_unlocked(cage_num):
		push_warning("GameState: Cage %02d is locked; complete preceding cage and claim reward first." % cage_num)
		return false
	prepare_cage_entry(cage_num)
	return transition_to_scene(scene_map[cage_num])


func transition_to_scene(scene_path: String) -> bool:
	if is_transitioning:
		return false
	var target_cage := get_cage_number_for_scene(scene_path)
	if target_cage > 1 and not is_cage_unlocked(target_cage):
		push_warning("GameState: Refused transition to locked Cage %02d" % target_cage)
		return false
	if not ResourceLoader.exists(scene_path):
		push_error("GameState: Target scene does not exist: %s" % scene_path)
		return false
	if target_cage >= 1:
		current_cage = target_cage
		save_progress()
	is_transitioning = true
	call_deferred("_deferred_change_scene", scene_path)
	return true


func _deferred_change_scene(scene_path: String) -> void:
	reset_mobile_transient_inputs()
	var err := get_tree().change_scene_to_file(scene_path)
	if err != OK:
		push_error("GameState: Failed to load scene '%s' (err=%d)" % [scene_path, err])
	is_transitioning = false


# --- Global Mobile Control API ---

func _mount_mobile_controls() -> void:
	if mobile_controls_node != null and is_instance_valid(mobile_controls_node):
		return
	if not ResourceLoader.exists(MOBILE_CONTROLS_SCENE):
		return
	var packed := load(MOBILE_CONTROLS_SCENE) as PackedScene
	if packed:
		mobile_controls_node = packed.instantiate() as CanvasLayer
		if mobile_controls_node:
			add_child(mobile_controls_node)
			mobile_controls_node.apply_context(_mobile_context)


func is_mobile_controls_active() -> bool:
	if mobile_mode_override == "force_off":
		return false
	if mobile_mode_override == "force_on":
		return true
	return touch_detected or DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func set_mobile_mode(mode: String) -> void:
	if mode not in ["auto", "force_on", "force_off"]:
		return
	mobile_mode_override = mode
	if not is_mobile_controls_active():
		reset_mobile_transient_inputs()
	mobile_mode_changed.emit(is_mobile_controls_active())


func toggle_mobile_preview() -> void:
	if is_mobile_controls_active():
		set_mobile_mode("force_off")
	else:
		set_mobile_mode("force_on")


func notify_touch_input_detected() -> void:
	if not touch_detected:
		touch_detected = true
		mobile_mode_changed.emit(is_mobile_controls_active())


func configure_mobile_controls(config: Dictionary) -> void:
	for k in config.keys():
		_mobile_context[k] = config[k]
	if not bool(_mobile_context.get("gameplay_active", false)):
		reset_mobile_transient_inputs()
	mobile_context_changed.emit(_mobile_context.duplicate(true))


func set_mobile_interact_state(visible_now: bool, label_text: String = "USE", highlighted: bool = false) -> void:
	var changed := (
		bool(_mobile_context.get("interact_visible", false)) != visible_now
		or str(_mobile_context.get("interact_label", "USE")) != label_text
		or bool(_mobile_context.get("interact_highlighted", false)) != highlighted
	)
	if not changed:
		return
	_mobile_context["interact_visible"] = visible_now
	_mobile_context["interact_label"] = label_text
	_mobile_context["interact_highlighted"] = highlighted
	mobile_context_changed.emit(_mobile_context.duplicate(true))


func set_mobile_flashlight_state(is_on: bool) -> void:
	if bool(_mobile_context.get("flashlight_on", false)) == is_on:
		return
	_mobile_context["flashlight_on"] = is_on
	mobile_context_changed.emit(_mobile_context.duplicate(true))


func set_mobile_gameplay_active(active: bool) -> void:
	if bool(_mobile_context.get("gameplay_active", false)) == active:
		return
	_mobile_context["gameplay_active"] = active
	if not active:
		reset_mobile_transient_inputs()
	mobile_context_changed.emit(_mobile_context.duplicate(true))


func get_mobile_context() -> Dictionary:
	return _mobile_context.duplicate(true)


func set_virtual_move(vec: Vector2) -> void:
	virtual_move_vector = vec.limit_length(1.0)


func add_touch_look_delta(delta_px: Vector2) -> void:
	_pending_touch_look_delta += delta_px * touch_look_sensitivity


func consume_touch_look_delta() -> Vector2:
	var out := _pending_touch_look_delta
	_pending_touch_look_delta = Vector2.ZERO
	return out


func get_combined_move_vector(combat_override_asd: bool = false) -> Vector2:
	var kb := Vector2.ZERO
	if combat_override_asd:
		var fwd := 0.0
		var side := 0.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			fwd -= 1.0
		if Input.is_key_pressed(KEY_DOWN):
			fwd += 1.0
		if Input.is_key_pressed(KEY_LEFT):
			side -= 1.0
		if Input.is_key_pressed(KEY_RIGHT):
			side += 1.0
		kb = Vector2(side, fwd).limit_length(1.0)
	else:
		kb = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var combined := kb + virtual_move_vector
	if combined.length() > 1.0:
		combined = combined.normalized()
	return combined


func trigger_mobile_action(action_name: String, debounce_msec: int = 140) -> bool:
	var now := Time.get_ticks_msec()
	var prev := int(_action_last_msec.get(action_name, -10000))
	if now - prev < debounce_msec:
		return false
	_action_last_msec[action_name] = now
	mobile_action_triggered.emit(action_name)
	return true


func set_mobile_action_held(action_name: String, held: bool) -> void:
	_held_mobile_actions[action_name] = held


func is_mobile_action_held(action_name: String) -> bool:
	return bool(_held_mobile_actions.get(action_name, false))


func reset_mobile_transient_inputs() -> void:
	virtual_move_vector = Vector2.ZERO
	_pending_touch_look_delta = Vector2.ZERO
	_held_mobile_actions.clear()
	if mobile_controls_node and is_instance_valid(mobile_controls_node) and mobile_controls_node.has_method("reset_touches"):
		mobile_controls_node.reset_touches()


func get_camera_mode() -> String:
	return camera_mode


func set_camera_mode(mode: String, persist: bool = true) -> void:
	if mode not in ["mode_a", "mode_b", "fpp"]:
		return
	if camera_mode == mode:
		return
	camera_mode = mode
	camera_mode_changed.emit(camera_mode)
	if persist:
		save_progress()


func toggle_camera_mode(persist: bool = true) -> String:
	var next_mode := "mode_b"
	if camera_mode == "mode_b":
		next_mode = "fpp"
	elif camera_mode == "fpp":
		next_mode = "mode_a"
	set_camera_mode(next_mode, persist)
	return camera_mode
