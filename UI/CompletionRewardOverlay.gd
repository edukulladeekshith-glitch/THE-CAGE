extends Control

const ProceduralAudio = preload("res://Scripts/ProceduralAudio.gd")

var _cage_number: int = 1
var _current_scene_path: String = ""
var _next_scene_path: String = ""
var _final_message: String = ""
var _active: bool = false

@onready var title_label: Label = $CenterBox/Complete_Title
@onready var sub_label: Label = $CenterBox/Complete_Sub
@onready var reward_label: Label = $CenterBox/RewardPanel/RewardLabel
@onready var final_label: Label = $CenterBox/Final_Label
@onready var claim_button: Button = $CenterBox/ActionButtons/Claim_Button
@onready var replay_button: Button = $CenterBox/ActionButtons/Replay_Button
@onready var continue_button: Button = $CenterBox/ActionButtons/Continue_Button
@onready var confirm_dialog: Control = $Confirm_Dialog
@onready var claim_sound: AudioStreamPlayer = $ClaimSound


func _ready() -> void:
	visible = false
	modulate.a = 0.0
	confirm_dialog.visible = false
	claim_sound.stream = ProceduralAudio.create_clue_chime()

	claim_button.pressed.connect(_on_claim_pressed)
	replay_button.pressed.connect(_on_replay_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	confirm_dialog.confirmed.connect(_on_confirm_next)
	confirm_dialog.cancelled.connect(_on_confirm_cancelled)


func show_completion(
	cage_num: int,
	current_scene_path: String,
	next_scene_path: String = "",
	final_message: String = ""
) -> void:
	_cage_number = cage_num
	_current_scene_path = current_scene_path
	_next_scene_path = next_scene_path
	if _next_scene_path.is_empty() and _cage_number == 3 and ResourceLoader.exists(GameState.CAGE04_SCENE):
		_next_scene_path = GameState.CAGE04_SCENE
	_final_message = final_message
	_active = true

	GameState.mark_cage_completed(_cage_number)
	GameState.is_transitioning = false

	title_label.text = "CAGE %02d COMPLETED" % _cage_number
	sub_label.text = "You have successfully escaped Cage %02d." % _cage_number
	_refresh_reward_state()

	visible = true
	modulate.a = 0.0
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner:
		focus_owner.release_focus()
	claim_button.focus_mode = Control.FOCUS_NONE
	continue_button.focus_mode = Control.FOCUS_NONE
	replay_button.focus_mode = Control.FOCUS_NONE

	if claim_button.visible and not claim_button.disabled:
		claim_button.disabled = true
		var ready_tween := create_tween()
		ready_tween.tween_interval(0.35)
		ready_tween.tween_callback(func() -> void:
			if _active and claim_button.visible and not GameState.is_reward_claimed(_cage_number):
				claim_button.disabled = false
		)

	var tween := create_tween()
	tween.set_ease(Tween.EASE_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(self, "modulate:a", 1.0, 0.75)


func _refresh_reward_state() -> void:
	var reward := GameState.get_cage_reward(_cage_number)
	var claimed := GameState.is_reward_claimed(_cage_number)

	replay_button.disabled = false
	replay_button.visible = true

	if not claimed:
		reward_label.text = "Reward available: %d COINS" % reward
		reward_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.42))
		claim_button.visible = true
		claim_button.disabled = false
		continue_button.visible = false
		final_label.visible = false
	else:
		reward_label.text = "Reward claimed (%d COINS)" % reward
		reward_label.add_theme_color_override("font_color", Color(0.48, 0.88, 0.68))
		claim_button.visible = false
		_show_post_claim_options()


func _show_post_claim_options() -> void:
	if not _next_scene_path.is_empty():
		continue_button.visible = true
		continue_button.disabled = false
		continue_button.text = "CONTINUE TO CAGE %02d" % (_cage_number + 1)
		final_label.visible = false
	else:
		continue_button.visible = false
		final_label.visible = true
		if _final_message.is_empty():
			final_label.text = "ALL THREE CAGES COMPLETED  ·  FINAL BALANCE: %d COINS" % GameState.credits
		else:
			final_label.text = "%s  ·  FINAL BALANCE: %d COINS" % [_final_message, GameState.credits]


func _on_claim_pressed() -> void:
	if not _active or GameState.is_reward_claimed(_cage_number):
		return
	var earned := GameState.claim_cage_reward(_cage_number)
	if earned > 0:
		claim_sound.play()
		reward_label.text = "REWARD CLAIMED: +%d COINS RECEIVED  (BALANCE: %d COINS)" % [earned, GameState.credits]
		reward_label.add_theme_color_override("font_color", Color(0.48, 0.92, 0.68))
		claim_button.visible = false
		_show_post_claim_options()


func _on_continue_pressed() -> void:
	if not _active or GameState.is_transitioning or confirm_dialog.visible:
		return
	if not GameState.is_reward_claimed(_cage_number):
		return
	var next_num := _cage_number + 1
	confirm_dialog.open_dialog(
		"PROCEED TO NEXT CAGE?",
		"Are you ready to enter Cage %02d?" % next_num,
		"NEXT",
		"CANCEL"
	)


func _on_confirm_next() -> void:
	if GameState.is_transitioning or _next_scene_path.is_empty():
		return
	var next_num := _cage_number + 1
	if not GameState.is_cage_unlocked(next_num):
		_on_confirm_cancelled()
		return
	continue_button.disabled = true
	replay_button.disabled = true
	if not GameState.prepare_cage_entry(next_num):
		_on_confirm_cancelled()
		return
	GameState.transition_to_scene(_next_scene_path)


func _on_confirm_cancelled() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	continue_button.disabled = false
	replay_button.disabled = false
	continue_button.grab_focus()


func _on_replay_pressed() -> void:
	if not _active or GameState.is_transitioning or confirm_dialog.visible:
		return
	claim_button.disabled = true
	continue_button.disabled = true
	replay_button.disabled = true
	if _cage_number == 4:
		GameState.reset_cage4_for_replay()
	GameState.prepare_cage_entry(_cage_number)
	GameState.transition_to_scene(_current_scene_path)
