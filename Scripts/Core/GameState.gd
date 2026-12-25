extends Node

signal credits_changed(new_balance: int)
signal reward_claimed(cage_number: int, amount: int, new_balance: int)
signal cage_completed(cage_number: int)
signal mobile_action_triggered(action_name: String)
signal mobile_context_changed(config: Dictionary)
signal mobile_mode_changed(visible_now: bool)
signal camera_mode_changed(mode: String)
signal controller_settings_changed()
signal profile_changed(profile_id: String, username: String)

const ProfileManager = preload("res://Scripts/Core/ProfileManager.gd")

const STARTING_CREDITS: int = 100
const TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH: bool = false
const PROFILE_SELECTION_SCENE: String = "res://UI/ProfileSelection.tscn"
const CAGE01_SCENE: String = "res://Game/Cage01/Main.tscn"
const CAGE02_SCENE: String = "res://Game/Cage02/Main.tscn"
const CAGE03_SCENE: String = "res://Game/Cage03/Main.tscn"
const CAGE04_SCENE: String = "res://Game/Cage04/Main.tscn"
const CAGE05_SCENE: String = "res://Game/Cage05/Main.tscn"
const CAGE06_SCENE: String = "res://Game/Cage06/Main.tscn"
const CAGE07_SCENE: String = "res://Game/Cage07/Main.tscn"
const DASHBOARD_SCENE: String = "res://UI/MainDashboard.tscn"
const SAVE_PATH: String = "user://the_cage_save.json"
const MOBILE_CONTROLS_SCENE: String = "res://UI/MobileControls.tscn"

var save_file_path: String = SAVE_PATH
var active_profile_id: String = ""
var active_profile_username: String = ""
var last_profile_error: String = ""
var last_profile_recovered: bool = false

# Global mobile / touch control shared state
var mobile_mode_override: String = "auto" # "auto" | "force_on" | "force_off"
var camera_mode: String = "mode_a" # "mode_a" (Free Fire wide 3P) | "mode_b" (RE4 over-shoulder)
var touch_detected: bool = false
var mouse_sensitivity: float = 0.0025
var touch_look_sensitivity: float = 0.0048
var joystick_sensitivity: float = 1.0
var invert_camera_y: bool = false
var mobile_button_scale: float = 1.0
var mobile_layout_preset: String = "standard" # "standard" | "compact" | "left_handed"
var custom_keybinds: Dictionary = {
	"crouch": KEY_CTRL,
	"jump": KEY_SPACE,
	"dodge_roll": KEY_V,
	"reload": KEY_R,
	"interact": KEY_E,
	"toggle_camera": KEY_C,
}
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
	5: 250,
	6: 300,
	7: 400,
}

var credits: int = STARTING_CREDITS
var current_cage: int = 1
var highest_unlocked_cage: int = 1
var cage01_completed: bool = false
var cage02_completed: bool = false
var cage03_completed: bool = false
var cage04_completed: bool = false
var cage06_completed: bool = false
var cage07_completed: bool = false
var unlocked_cages: Dictionary = {
	1: true,
	2: false,
	3: false,
	4: false,
	5: false,
	6: false,
	7: false,
}
var rewards_claimed: Dictionary = {
	1: false,
	2: false,
	3: false,
	4: false,
	5: false,
	6: false,
	7: false,
}
var cage02_clue_purchased: bool = false
var cage03_clue_purchased: bool = false
var cage06_clue_used: bool = false
var cage07_clue_used: bool = false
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

# Cage 5 persistent state
var cage05_completed: bool = false
var cage05_spear_obtained: bool = false
var cage05_gate_closed: bool = false
var cage05_dragon_defeated: bool = false
var cage05_bow_purchased: bool = false
var cage05_bow_package: String = ""
var cage05_arrows_remaining: int = 0


func _ready() -> void:
	var env_save := OS.get_environment("THE_CAGE_SAVE_PATH")
	if not env_save.is_empty():
		save_file_path = env_save
	ensure_input_actions()
	if OS.has_feature("mobile") or OS.get_name() == "Android" or OS.get_name() == "iOS":
		touch_detected = true
	if TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH:
		reset_progress(false)
	elif not env_save.is_empty():
		if not load_progress():
			reset_progress(false)
			save_progress()
	else:
		ProfileManager.check_and_backup_legacy_saves()
		var last_pid := ProfileManager.get_last_active_profile_id()
		if not last_pid.is_empty() and DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(ProfileManager.get_profile_dir(last_pid))):
			# F6 direct-scene convenience: bind to last active profile without auto-entering dashboard
			activate_profile(last_pid)
		else:
			reset_progress(false)
	call_deferred("_mount_mobile_controls")


func _exit_tree() -> void:
	var pm := load("res://Scripts/ProceduralMaterials.gd")
	if pm and pm.has_method("clear_cache"):
		pm.clear_cache()


func open_dashboard() -> void:
	if is_transitioning:
		return
	if ResourceLoader.exists(DASHBOARD_SCENE):
		is_transitioning = true
		call_deferred("_deferred_change_scene", DASHBOARD_SCENE)


func open_profile_selection() -> void:
	if is_transitioning:
		return
	if ResourceLoader.exists(PROFILE_SELECTION_SCENE):
		is_transitioning = true
		call_deferred("_deferred_change_scene", PROFILE_SELECTION_SCENE)


func get_active_profile_cage06_save_path() -> String:
	if not active_profile_id.is_empty():
		return ProfileManager.get_cage06_save_path(active_profile_id)
	return "user://the_cage06_checkpoint.json"


func get_active_profile_cage07_save_path() -> String:
	if not active_profile_id.is_empty():
		return ProfileManager.get_cage07_save_path(active_profile_id)
	return "user://the_cage07_checkpoint.json"


func activate_profile(profile_id: String) -> bool:
	last_profile_error = ""
	last_profile_recovered = false
	if profile_id.is_empty():
		last_profile_error = "No profile ID specified."
		return false
	var meta := {}
	for p in ProfileManager.list_profiles():
		if str(p.get("id", "")) == profile_id:
			meta = p
			break
	if meta.is_empty():
		last_profile_error = "Profile '%s' not found." % profile_id
		return false
	# Always clear in-memory state first so no previous profile's data can bleed over
	reset_progress(false)
	active_profile_id = profile_id
	active_profile_username = str(meta.get("username", profile_id))
	save_file_path = ProfileManager.get_progress_save_path(profile_id)
	ProfileManager.set_last_active_profile_id(profile_id)
	var loaded := load_progress()
	if loaded:
		ProfileManager.sync_profile_snapshot(active_profile_id, self)
	elif not last_profile_error.is_empty():
		# Both primary and backup are corrupted: never silently initialize as a new player
		active_profile_id = ""
		active_profile_username = ""
		return false
	else:
		# Genuinely new profile (neither primary nor .bak exists)
		reset_progress(false)
		save_progress()
	credits_changed.emit(credits)
	profile_changed.emit(active_profile_id, active_profile_username)
	return true


func new_game_for_active_profile() -> void:
	reset_progress(false)
	if not active_profile_id.is_empty():
		for cp in [
			ProfileManager.get_progress_save_path(active_profile_id),
			ProfileManager.get_progress_save_path(active_profile_id) + ".bak",
			ProfileManager.get_cage06_save_path(active_profile_id),
			ProfileManager.get_cage06_save_path(active_profile_id) + ".bak",
			ProfileManager.get_cage07_save_path(active_profile_id),
			ProfileManager.get_cage07_save_path(active_profile_id) + ".bak",
		]:
			if FileAccess.file_exists(cp):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(cp))
	save_progress()
	credits_changed.emit(credits)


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
	_ensure_key_action("throw_spear", [KEY_Q])
	_ensure_key_action("crouch", [KEY_CTRL])
	_ensure_key_action("jump", [KEY_SPACE])
	_ensure_key_action("dodge_roll", [KEY_V, KEY_ALT])
	_ensure_key_action("reload", [KEY_R])
	_ensure_key_action("weapon_1", [KEY_1])
	_ensure_key_action("weapon_2", [KEY_2])
	_ensure_key_action("weapon_3", [KEY_3])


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
	var base := int(CAGE_REWARDS.get(cage_num, 0))
	if cage_num == 6 and cage06_clue_used:
		return int(base / 2)
	if cage_num == 7 and cage07_clue_used:
		return int(base / 2)
	return base


func mark_episode_clue_used(cage_num: int) -> void:
	if cage_num == 6:
		cage06_clue_used = true
	elif cage_num == 7:
		cage07_clue_used = true
	save_progress()


func is_episode_clue_used(cage_num: int) -> bool:
	if cage_num == 6:
		return cage06_clue_used
	if cage_num == 7:
		return cage07_clue_used
	return false


func is_reward_claimed(cage_num: int) -> bool:
	return bool(rewards_claimed.get(cage_num, false))


func is_cage_unlocked(cage_num: int) -> bool:
	if cage_num <= 1:
		return true
	if cage_num > 7:
		return false
	return bool(unlocked_cages.get(cage_num, false)) and cage_num <= highest_unlocked_cage


func unlock_cage(cage_num: int) -> void:
	if cage_num < 1 or cage_num > 7:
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
	if scene_path == CAGE05_SCENE:
		return 5
	if scene_path == CAGE06_SCENE:
		return 6
	if scene_path == CAGE07_SCENE:
		return 7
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
	if cage_num == 5:
		return cage05_completed
	if cage_num == 6:
		return cage06_completed
	if cage_num == 7:
		return cage07_completed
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
	elif cage_num == 5:
		cage05_completed = true
	elif cage_num == 6:
		cage06_completed = true
	elif cage_num == 7:
		cage07_completed = true
	cage_completed.emit(cage_num)
	save_progress()


func claim_cage_reward(cage_num: int) -> int:
	if is_reward_claimed(cage_num):
		if cage_num >= 1 and cage_num < 7 and is_cage_completed(cage_num):
			if not is_cage_unlocked(cage_num + 1):
				unlock_cage(cage_num + 1)
				save_progress()
		return 0
	var amount := get_cage_reward(cage_num)
	if amount <= 0:
		return 0
	rewards_claimed[cage_num] = true
	credits += amount
	if cage_num >= 1 and cage_num < 7:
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


func spend_coins(amount: int) -> bool:
	if amount <= 0 or credits < amount:
		return false
	credits -= amount
	credits_changed.emit(credits)
	save_progress()
	return true


func purchase_cage05_bow(package_id: String, price: int, arrows: int) -> bool:
	if cage05_bow_purchased:
		return false
	if package_id.is_empty() or price <= 0 or arrows <= 0:
		return false
	if credits < price:
		return false
	if not spend_coins(price):
		return false
	cage05_bow_purchased = true
	cage05_bow_package = package_id
	cage05_arrows_remaining = arrows
	save_progress()
	return true


func consume_cage05_arrow() -> bool:
	if cage05_arrows_remaining <= 0:
		return false
	cage05_arrows_remaining -= 1
	save_progress()
	return true


func retrieve_cage05_arrow() -> void:
	cage05_arrows_remaining += 1
	save_progress()


func ensure_cage4_defaults() -> void:
	if cage04_password.is_empty():
		cage04_password = "8416"
	cage04_health = cage04_max_health


func prepare_cage_entry(cage_num: int) -> bool:
	if cage_num > 1 and not is_cage_unlocked(cage_num):
		push_warning("GameState: Blocked premature entry to Cage %02d" % cage_num)
		return false
	current_cage = clampi(cage_num, 1, 7)
	if cage_num == 2:
		cage02_clue_purchased = false
	elif cage_num == 3:
		cage03_clue_purchased = false
	elif cage_num == 6:
		cage06_clue_used = false
	elif cage_num == 7:
		cage07_clue_used = false
	elif cage_num == 4:
		reset_cage4_for_replay(false)
		if cage04_password.is_empty():
			cage04_password = "8416"
	elif cage_num == 5:
		reset_cage5_for_replay(false)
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


func reset_cage5_for_replay(persist: bool = true) -> void:
	cage05_spear_obtained = false
	cage05_gate_closed = false
	cage05_dragon_defeated = false
	cage05_bow_purchased = false
	cage05_bow_package = ""
	cage05_arrows_remaining = 0
	if persist:
		save_progress()


func save_progress() -> void:
	if TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH:
		return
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
		"cage05_completed": cage05_completed,
		"cage06_completed": cage06_completed,
		"cage07_completed": cage07_completed,
		"cage02_clue_purchased": cage02_clue_purchased,
		"cage03_clue_purchased": cage03_clue_purchased,
		"cage06_clue_used": cage06_clue_used,
		"cage07_clue_used": cage07_clue_used,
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
		"cage05_spear_obtained": cage05_spear_obtained,
		"cage05_gate_closed": cage05_gate_closed,
		"cage05_dragon_defeated": cage05_dragon_defeated,
		"cage05_bow_purchased": cage05_bow_purchased,
		"cage05_bow_package": cage05_bow_package,
		"cage05_arrows_remaining": cage05_arrows_remaining,
		"camera_mode": camera_mode,
	}
	if ProfileManager.atomic_write_json(save_file_path, data):
		if not active_profile_id.is_empty():
			ProfileManager.sync_profile_snapshot(active_profile_id, self)


func load_progress() -> bool:
	last_profile_error = ""
	last_profile_recovered = false
	if TEMPORARY_SESSION_ONLY_RESET_ON_LAUNCH:
		reset_progress(false)
		return false
	var res := ProfileManager.read_json_dict_with_recovery(save_file_path)
	if not bool(res.get("ok", false)):
		if bool(res.get("corrupted", false)):
			last_profile_error = "Save file and backup are both corrupted for this profile. Use New Game to reset or restore a backup."
		return false
	last_profile_recovered = bool(res.get("recovered_from_bak", false))
	var data: Dictionary = res["data"]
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
	cage05_completed = bool(data.get("cage05_completed", false))
	cage06_completed = bool(data.get("cage06_completed", false))
	cage07_completed = bool(data.get("cage07_completed", false))
	_sync_unlocked_cages_from_progress(int(data.get("current_cage", 1)), int(data.get("highest_unlocked_cage", 1)))
	cage02_clue_purchased = bool(data.get("cage02_clue_purchased", false))
	cage03_clue_purchased = bool(data.get("cage03_clue_purchased", false))
	cage06_clue_used = bool(data.get("cage06_clue_used", false))
	cage07_clue_used = bool(data.get("cage07_clue_used", false))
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
	cage05_spear_obtained = bool(data.get("cage05_spear_obtained", false))
	cage05_gate_closed = bool(data.get("cage05_gate_closed", false))
	cage05_dragon_defeated = bool(data.get("cage05_dragon_defeated", false))
	cage05_bow_purchased = bool(data.get("cage05_bow_purchased", false))
	cage05_bow_package = str(data.get("cage05_bow_package", ""))
	cage05_arrows_remaining = maxi(0, int(data.get("cage05_arrows_remaining", 0)))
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
	unlocked_cages = {1: true, 2: false, 3: false, 4: false, 5: false, 6: false, 7: false}
	highest_unlocked_cage = 1
	for c_num in range(1, 7):
		if is_cage_completed(c_num) and is_reward_claimed(c_num):
			unlock_cage(c_num + 1)
	current_cage = clampi(saved_current, 1, highest_unlocked_cage)


func reset_progress(delete_save_file: bool = false) -> void:
	credits = 100
	current_cage = 1
	highest_unlocked_cage = 1
	unlocked_cages = {1: true, 2: false, 3: false, 4: false, 5: false, 6: false, 7: false}
	rewards_claimed = {1: false, 2: false, 3: false, 4: false, 5: false, 6: false, 7: false}
	cage01_completed = false
	cage02_completed = false
	cage03_completed = false
	cage04_completed = false
	cage05_completed = false
	cage06_completed = false
	cage07_completed = false
	cage02_clue_purchased = false
	cage03_clue_purchased = false
	cage06_clue_used = false
	cage07_clue_used = false
	cage04_password = "8416"
	reset_cage4_for_replay(false)
	reset_cage5_for_replay(false)
	if delete_save_file and FileAccess.file_exists(save_file_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file_path))
	credits_changed.emit(credits)


func new_game() -> void:
	reset_progress(true)
	reset_mobile_transient_inputs()
	credits = STARTING_CREDITS
	current_cage = 1
	highest_unlocked_cage = 1
	unlocked_cages = {1: true, 2: false, 3: false, 4: false, 5: false, 6: false, 7: false}
	rewards_claimed = {1: false, 2: false, 3: false, 4: false, 5: false, 6: false, 7: false}
	cage01_completed = false
	cage02_completed = false
	cage03_completed = false
	cage04_completed = false
	cage05_completed = false
	cage06_completed = false
	cage07_completed = false
	cage02_clue_purchased = false
	cage03_clue_purchased = false
	cage06_clue_used = false
	cage07_clue_used = false
	save_progress()
	credits_changed.emit(credits)


func prepare_cage02_entry() -> void:
	prepare_cage_entry(2)


func get_next_playable_cage() -> int:
	var next_cage := 1
	for c in range(1, 8):
		if is_cage_unlocked(c) and not is_cage_completed(c):
			next_cage = c
			break
	if next_cage == 1 and is_cage_completed(1) and not is_cage_unlocked(2):
		next_cage = 1
	return next_cage


func transition_to_cage(cage_num: int) -> bool:
	var scene_map := {
		1: CAGE01_SCENE,
		2: CAGE02_SCENE,
		3: CAGE03_SCENE,
		4: CAGE04_SCENE,
		5: CAGE05_SCENE,
		6: CAGE06_SCENE,
		7: CAGE07_SCENE,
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
	var native_touch_os := OS.has_feature("mobile") or (DisplayServer.is_touchscreen_available() and OS.get_name() in ["Android", "iOS"])
	return touch_detected or native_touch_os


func clear_touch_for_desktop_mouse() -> void:
	if mobile_mode_override == "auto" and touch_detected:
		touch_detected = false
		reset_mobile_transient_inputs()
		mobile_mode_changed.emit(is_mobile_controls_active())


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


func set_controller_setting(key_name: String, val: Variant) -> void:
	match key_name:
		"mouse_sensitivity":
			mouse_sensitivity = clampf(float(val), 0.0008, 0.0080)
		"touch_look_sensitivity":
			touch_look_sensitivity = clampf(float(val), 0.0020, 0.0110)
		"joystick_sensitivity":
			joystick_sensitivity = clampf(float(val), 0.65, 1.75)
		"invert_camera_y":
			invert_camera_y = bool(val)
		"mobile_button_scale":
			mobile_button_scale = clampf(float(val), 0.80, 1.25)
		"mobile_layout_preset":
			if str(val) in ["standard", "compact", "left_handed"]:
				mobile_layout_preset = str(val)
	controller_settings_changed.emit()


func rebind_action_key(action_name: String, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.action_get_events(action_name).duplicate():
		if ev is InputEventKey:
			InputMap.action_erase_event(action_name, ev)
	var kev := InputEventKey.new()
	kev.physical_keycode = keycode
	InputMap.action_add_event(action_name, kev)
	custom_keybinds[action_name] = keycode
	controller_settings_changed.emit()


func get_action_key_label(action_name: String) -> String:
	var kc := int(custom_keybinds.get(action_name, 0))
	if kc <= 0 and InputMap.has_action(action_name):
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				kc = int((ev as InputEventKey).physical_keycode)
				break
	if kc <= 0:
		return "?"
	return OS.get_keycode_string(kc as Key)
