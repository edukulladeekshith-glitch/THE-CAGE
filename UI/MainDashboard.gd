extends Control

const SceneTransitionRef = preload("res://UI/SceneTransition.gd")

signal continue_to_cage(cage_num: int)
signal cage_selected(cage_num: int)
signal settings_pressed
signal quit_pressed
signal quit_confirmed

const SCENE_TRANSITION_PATH := "res://UI/SceneTransition.tscn"

const CAGE_TITLES := {
	1: "CAGE 01 — THE CHAMBER",
	2: "CAGE 02 — THE DARKNESS",
	3: "CAGE 03 — THE PHOSPHOR",
	4: "CAGE 04 — CRIMSON NIGHTMARE",
	5: "CAGE 05 — THE DRAGON",
	6: "CAGE 06 — THE LOCKDOWN",
	7: "CAGE 07 — THE COPY",
}

const CAGE_SUBTITLES := {
	1: "Awakening & First Escape",
	2: "Blackout Survival",
	3: "Industrial Flood & Pipes",
	4: "Zombie Arena & Breaker",
	5: "Forest & Dragon Boss",
	6: "Containment Breach",
	7: "The Duplication Facility",
}

var _selected_cage: int = 1
var _current_tab: String = "home" # "home" | "episodes" | "vault"
var _displayed_coins: float = 0.0
var _target_coins: int = 100
var _is_loading: bool = false
var _sfx_player: AudioStreamPlayer = null
var _sfx_gen: AudioStreamGenerator = null

@onready var _showcase = $CharacterShowcase
@onready var _brand_card: PanelContainer = $BrandCard
@onready var _status_cluster: HBoxContainer = $StatusCluster
@onready var _left_nav: PanelContainer = $LeftNavPanel
@onready var _home_mission_card: PanelContainer = $HomeMissionCard
@onready var _vault_overlay: PanelContainer = $VaultOverlay
@onready var _vault = $VaultOverlay/Vault
@onready var _right_panel: PanelContainer = $RightPanel
@onready var _episode_list: VBoxContainer = $RightPanel/RightVBox/EpisodeScroll/EpisodeList
@onready var _progress_lbl: Label = $StatusCluster/ProgressPill/ProgressLabel
@onready var _coin_lbl: Label = $StatusCluster/CoinPill/CoinHBox/CoinValue
@onready var _ep_title: Label = $RightPanel/RightVBox/SelectedDetailCard/DetailVBox/EpisodeTitle
@onready var _ep_status: Label = $RightPanel/RightVBox/SelectedDetailCard/DetailVBox/EpisodeStatus
@onready var _launch_btn: Button = $RightPanel/RightVBox/SelectedDetailCard/DetailVBox/LaunchEpisodeButton
@onready var _continue_btn: Button = $BottomBar/ContinueButton
@onready var _feedback_lbl: Label = $BottomBar/FeedbackLabel
@onready var _rotate_hint: Label = $BottomBar/RotateHint
@onready var _back_btn: Button = $LeftNavPanel/LeftNavVBox/BackButton
@onready var _home_btn: Button = $LeftNavPanel/LeftNavVBox/HomeButton
@onready var _episodes_btn: Button = $LeftNavPanel/LeftNavVBox/EpisodesButton
@onready var _vault_btn: Button = $LeftNavPanel/LeftNavVBox/VaultButton
@onready var _settings_btn: Button = $LeftNavPanel/LeftNavVBox/SettingsButton
@onready var _quit_btn: Button = $StatusCluster/QuitButton
@onready var _confirm_quit: ConfirmationDialog = $ConfirmQuit


func _ready() -> void:
	GameState.set_mobile_gameplay_active(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	_setup_audio()
	_apply_safe_area_margins()

	_home_btn.pressed.connect(func() -> void: _play_ui_tone(520.0, 0.045); _switch_tab("home"))
	_episodes_btn.pressed.connect(func() -> void: _play_ui_tone(620.0, 0.055); _switch_tab("episodes"))
	_vault_btn.pressed.connect(func() -> void: _play_ui_tone(680.0, 0.06); _switch_tab("vault"))
	_settings_btn.pressed.connect(_on_settings_pressed)
	_back_btn.pressed.connect(func() -> void: _play_ui_tone(460.0, 0.045); _switch_tab("home"))
	_quit_btn.pressed.connect(_on_quit_pressed)

	if _vault and _vault.has_signal("back_requested"):
		_vault.back_requested.connect(func() -> void: _play_ui_tone(460.0, 0.045); _switch_tab("home"))

	_launch_btn.pressed.connect(func() -> void: _play_ui_tone(780.0, 0.08); _launch_cage(_selected_cage))
	_continue_btn.pressed.connect(_on_continue_pressed)

	if _confirm_quit:
		_confirm_quit.confirmed.connect(_on_quit_confirmed)
		_confirm_quit.canceled.connect(_on_quit_cancelled)

	if not GameState.credits_changed.is_connected(_on_credits_changed):
		GameState.credits_changed.connect(_on_credits_changed)

	_apply_hud_styles()
	_mount_profile_switch_button()
	_refresh_all()
	_switch_tab("home")
	_play_entrance_motion()


func _mount_profile_switch_button() -> void:
	var nav_vbox := _left_nav.get_node_or_null("LeftNavVBox") as VBoxContainer
	if nav_vbox == null or nav_vbox.get_node_or_null("SwitchProfileButton") != null:
		return
	var prof_btn := Button.new()
	prof_btn.name = "SwitchProfileButton"
	var uname := GameState.active_profile_username if not GameState.active_profile_username.is_empty() else "PROFILES"
	prof_btn.text = "PROFILE: %s" % uname
	prof_btn.custom_minimum_size = _settings_btn.custom_minimum_size
	for st in ["normal", "hover", "pressed", "disabled"]:
		if _settings_btn.has_theme_stylebox_override(st):
			prof_btn.add_theme_stylebox_override(st, _settings_btn.get_theme_stylebox(st))
	if _settings_btn.has_theme_color_override("font_color"):
		prof_btn.add_theme_color_override("font_color", _settings_btn.get_theme_color("font_color"))
	prof_btn.pressed.connect(func() -> void:
		_play_ui_tone(540.0, 0.05)
		SceneTransitionRef.go(get_tree(), GameState.PROFILE_SELECTION_SCENE)
	)
	nav_vbox.add_child(prof_btn)


func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_sfx_player.volume_db = -16.0
	_sfx_gen = AudioStreamGenerator.new()
	_sfx_gen.mix_rate = 22050.0
	_sfx_gen.buffer_length = 0.12
	_sfx_player.stream = _sfx_gen
	add_child(_sfx_player)


func _play_ui_tone(freq: float, dur: float = 0.05) -> void:
	if not _sfx_player or not _sfx_gen or AudioServer.is_bus_mute(0):
		return
	if not _sfx_player.playing:
		_sfx_player.play()
	var pb := _sfx_player.get_stream_playback() as AudioStreamGeneratorPlayback
	if not pb:
		return
	var samples := int(_sfx_gen.mix_rate * dur)
	var avail := pb.get_frames_available()
	var count := mini(samples, avail)
	for i in range(count):
		var env := 1.0 - (float(i) / float(maxi(1, count)))
		var v := sin(TAU * freq * float(i) / _sfx_gen.mix_rate) * 0.22 * env
		pb.push_frame(Vector2(v, v))


func _apply_safe_area_margins() -> void:
	var safe := DisplayServer.get_display_safe_area()
	var win_sz := DisplayServer.window_get_size()
	if safe.size.x > 0 and win_sz.x > 0:
		var left_pad := maxi(24, safe.position.x + 12)
		if _brand_card:
			_brand_card.offset_left = float(left_pad)
		if _left_nav:
			_left_nav.offset_left = float(left_pad)


func _play_entrance_motion() -> void:
	for ctrl in [_brand_card, _status_cluster, _left_nav, _home_mission_card]:
		if ctrl:
			ctrl.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_property(ctrl, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _apply_hud_styles() -> void:
	_style_glass_panel(_brand_card, Color(0.04, 0.06, 0.10, 0.78), Color(0.24, 0.46, 0.68, 0.55), 10, 16, 8)
	_style_glass_panel($StatusCluster/ProgressPill, Color(0.05, 0.08, 0.14, 0.82), Color(0.28, 0.56, 0.80, 0.50), 8, 14, 8)
	_style_glass_panel($StatusCluster/CoinPill, Color(0.14, 0.10, 0.03, 0.88), Color(0.95, 0.75, 0.25, 0.80), 8, 14, 8)
	_style_glass_panel(_left_nav, Color(0.04, 0.06, 0.10, 0.74), Color(0.22, 0.42, 0.62, 0.48), 10, 12, 14)
	_style_glass_panel(_home_mission_card, Color(0.04, 0.06, 0.10, 0.80), Color(0.32, 0.65, 0.90, 0.58), 10, 16, 12)
	_style_glass_panel(_right_panel, Color(0.04, 0.06, 0.10, 0.82), Color(0.24, 0.46, 0.68, 0.52), 10, 14, 14)
	_style_glass_panel($RightPanel/RightVBox/SelectedDetailCard, Color(0.06, 0.09, 0.15, 0.90), Color(0.32, 0.65, 0.90, 0.58), 8, 12, 10)
	_style_glass_panel(_vault_overlay, Color(0.04, 0.06, 0.10, 0.90), Color(0.30, 0.55, 0.80, 0.58), 12, 18, 18)

	for b in [_home_btn, _episodes_btn, _vault_btn, _settings_btn, _back_btn, _quit_btn]:
		_style_nav_button(b, false)

	_style_cta_button(_continue_btn, Color(0.92, 0.62, 0.10, 0.96), Color(1.0, 0.80, 0.30, 1.0))
	_style_cta_button(_launch_btn, Color(0.12, 0.44, 0.68, 0.94), Color(0.35, 0.78, 1.0, 1.0))


func _style_glass_panel(panel: PanelContainer, bg: Color, border: Color, radius: int, pad_x: int, pad_y: int) -> void:
	if not panel:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	panel.add_theme_stylebox_override("panel", sb)


func _style_nav_button(btn: Button, active: bool) -> void:
	if not btn:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.36, 0.56, 0.94) if active else Color(0.08, 0.11, 0.17, 0.78)
	sb.border_color = Color(0.45, 0.85, 1.0, 0.95) if active else Color(0.24, 0.36, 0.52, 0.50)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	var hov := sb.duplicate()
	hov.bg_color = Color(0.20, 0.44, 0.68, 0.96)
	hov.border_color = Color(0.55, 0.90, 1.0, 1.0)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 1) if active else Color(0.84, 0.90, 0.98, 1))


func _style_cta_button(btn: Button, bg: Color, border: Color) -> void:
	if not btn:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	var hov := sb.duplicate()
	hov.bg_color = bg.lightened(0.14)
	var dis := sb.duplicate()
	dis.bg_color = Color(0.14, 0.16, 0.20, 0.70)
	dis.border_color = Color(0.30, 0.34, 0.40, 0.45)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))


func _process(delta: float) -> void:
	if absf(_displayed_coins - float(_target_coins)) > 0.5:
		_displayed_coins = lerpf(_displayed_coins, float(_target_coins), clampf(delta * 12.0, 0.0, 1.0))
		if _coin_lbl:
			_coin_lbl.text = "%d" % int(round(_displayed_coins))


func _on_credits_changed(new_amount: int) -> void:
	_target_coins = new_amount
	if _vault and _vault.has_method("refresh"):
		_vault.refresh()


func _get_continue_target() -> int:
	for i in range(1, 8):
		if GameState.is_cage_unlocked(i) and not GameState.is_cage_completed(i):
			return i
	var highest := 1
	for i in range(1, 8):
		if GameState.is_cage_unlocked(i):
			highest = i
	return highest


func _refresh_all() -> void:
	_target_coins = GameState.credits
	_displayed_coins = float(_target_coins)
	if _coin_lbl:
		_coin_lbl.text = "%d" % _target_coins

	var completed_count := 0
	for i in range(1, 8):
		if GameState.is_cage_completed(i):
			completed_count += 1

	if _progress_lbl:
		_progress_lbl.text = "PROGRESS: %d / 7 CAGES" % completed_count

	_selected_cage = _get_continue_target()
	_rebuild_episode_cards()
	_update_selected_info()

	if _continue_btn:
		var verb := "REPLAY" if GameState.is_cage_completed(_selected_cage) else ("CONTINUE" if _selected_cage > 1 else "ENTER")
		_continue_btn.text = "%s — CAGE %02d" % [verb, _selected_cage]


func _rebuild_episode_cards() -> void:
	for ch in _episode_list.get_children():
		_episode_list.remove_child(ch)
		ch.queue_free()

	for i in range(1, 8):
		var unlocked := GameState.is_cage_unlocked(i)
		var completed := GameState.is_cage_completed(i)
		var claimed := GameState.is_reward_claimed(i)
		var selected := (i == _selected_cage)
		var reward := GameState.get_cage_reward(i)

		var btn := Button.new()
		btn.name = "CageCard%02d" % i
		btn.custom_minimum_size = Vector2(0, 64)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT

		var state_txt := "LOCKED"
		if completed:
			state_txt = "COMPLETED"
		elif unlocked:
			state_txt = "UNLOCKED"
		var reward_txt := "CLAIMED" if claimed else "+%d COINS" % reward
		var title_only := str(CAGE_TITLES.get(i, "CAGE %02d" % i))
		var sub_only := str(CAGE_SUBTITLES.get(i, ""))
		btn.text = " %s  [%s]\n %s  •  %s" % [title_only, state_txt, sub_only, reward_txt]

		var sb := StyleBoxFlat.new()
		if selected:
			sb.bg_color = Color(0.14, 0.28, 0.44, 0.94)
			sb.border_color = Color(0.42, 0.85, 1.0, 1.0)
			sb.set_border_width_all(2)
		elif completed:
			sb.bg_color = Color(0.08, 0.16, 0.12, 0.85)
			sb.border_color = Color(0.35, 0.82, 0.55, 0.65)
			sb.set_border_width_all(1)
		elif unlocked:
			sb.bg_color = Color(0.08, 0.11, 0.17, 0.84)
			sb.border_color = Color(0.30, 0.52, 0.74, 0.55)
			sb.set_border_width_all(1)
		else:
			sb.bg_color = Color(0.05, 0.06, 0.09, 0.72)
			sb.border_color = Color(0.22, 0.24, 0.28, 0.35)
			sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6

		var hov := sb.duplicate()
		hov.bg_color = sb.bg_color.lightened(0.10)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", hov)
		btn.add_theme_stylebox_override("pressed", hov)

		if not unlocked:
			btn.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64, 0.85))
		elif completed:
			btn.add_theme_color_override("font_color", Color(0.74, 0.96, 0.82, 1))
		else:
			btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1, 1))

		btn.pressed.connect(_on_card_pressed.bind(i))
		_episode_list.add_child(btn)


func _on_card_pressed(cage_num: int) -> void:
	_play_ui_tone(700.0, 0.04)
	_selected_cage = cage_num
	cage_selected.emit(cage_num)
	_rebuild_episode_cards()
	_update_selected_info()
	if _showcase and _showcase.has_method("pulse_response"):
		_showcase.pulse_response()
	if not GameState.is_cage_unlocked(cage_num) and _feedback_lbl:
		_feedback_lbl.text = "CAGE %02d IS LOCKED — COMPLETE CAGE %02d FIRST." % [cage_num, maxi(1, cage_num - 1)]
	elif _feedback_lbl:
		_feedback_lbl.text = ""


func _update_selected_info() -> void:
	var unlocked := GameState.is_cage_unlocked(_selected_cage)
	var completed := GameState.is_cage_completed(_selected_cage)
	var reward := GameState.get_cage_reward(_selected_cage)
	var title_txt := str(CAGE_TITLES.get(_selected_cage, "CAGE %02d" % _selected_cage))
	var sub_txt := str(CAGE_SUBTITLES.get(_selected_cage, ""))
	var st := "COMPLETED" if completed else ("UNLOCKED" if unlocked else "LOCKED")
	var rw := "CLAIMED" if GameState.is_reward_claimed(_selected_cage) else ("+%d COINS" % reward)

	if _ep_title:
		_ep_title.text = title_txt
	if _ep_status:
		_ep_status.text = "STATUS: %s  |  REWARD: %s" % [st, rw]
	if _launch_btn:
		_launch_btn.disabled = not unlocked
		_launch_btn.text = ("REPLAY CAGE %02d" if completed else "ENTER CAGE %02d") % _selected_cage if unlocked else "LOCKED"

	if _home_mission_card:
		$HomeMissionCard/MissionVBox/Title.text = title_txt
		$HomeMissionCard/MissionVBox/Desc.text = "%s — %s" % [sub_txt, st]
		$HomeMissionCard/MissionVBox/Reward.text = "REWARD: %s" % rw


func _switch_tab(tab: String) -> void:
	_current_tab = tab
	var in_vault := (tab == "vault")
	var in_episodes := (tab == "episodes")
	var in_home := (tab == "home")

	if _vault_overlay:
		_vault_overlay.visible = in_vault
		if in_vault:
			_vault_overlay.modulate.a = 0.0
			create_tween().tween_property(_vault_overlay, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _right_panel:
		_right_panel.visible = in_episodes
		if in_episodes:
			_right_panel.modulate.a = 0.0
			create_tween().tween_property(_right_panel, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if _home_mission_card:
		_home_mission_card.visible = in_home
	if _back_btn:
		_back_btn.visible = not in_home
	if _rotate_hint:
		_rotate_hint.visible = not in_vault

	_style_nav_button(_home_btn, in_home)
	_style_nav_button(_episodes_btn, in_episodes)
	_style_nav_button(_vault_btn, in_vault)

	if in_vault and _vault and _vault.has_method("refresh"):
		_vault.refresh()

	if _showcase:
		if _showcase.has_method("set_paused_render"):
			_showcase.set_paused_render(in_vault)
		if _showcase.has_method("set_camera_framing"):
			_showcase.set_camera_framing(tab)


func _on_continue_pressed() -> void:
	_play_ui_tone(820.0, 0.08)
	var target := _get_continue_target()
	continue_to_cage.emit(target)
	_launch_cage(target)


func _launch_cage(cage_num: int) -> void:
	if _is_loading:
		return
	if not GameState.is_cage_unlocked(cage_num):
		if _feedback_lbl:
			_feedback_lbl.text = "CAGE %02d IS LOCKED." % cage_num
		return
	var scene_path := _get_cage_scene_path(cage_num)
	if scene_path == "" or not ResourceLoader.exists(scene_path):
		if _feedback_lbl:
			_feedback_lbl.text = "SCENE NOT FOUND FOR CAGE %02d." % cage_num
		return
	_is_loading = true
	if _feedback_lbl:
		_feedback_lbl.text = "ENTERING CAGE %02d..." % cage_num
	GameState.current_cage = cage_num
	_transition_to_scene(scene_path, "ENTERING CAGE %02d..." % cage_num)


func _transition_to_scene(scene_path: String, label_text: String) -> void:
	if not SceneTransitionRef.go(get_tree(), scene_path, label_text):
		_is_loading = false


func _on_transition_finished() -> void:
	_is_loading = false


func _get_cage_scene_path(cage_num: int) -> String:
	match cage_num:
		1: return GameState.CAGE01_SCENE
		2: return GameState.CAGE02_SCENE
		3: return GameState.CAGE03_SCENE
		4: return GameState.CAGE04_SCENE
		5: return GameState.CAGE05_SCENE
		6: return GameState.CAGE06_SCENE
		7: return GameState.CAGE07_SCENE
	return ""


func _on_settings_pressed() -> void:
	_play_ui_tone(640.0, 0.05)
	settings_pressed.emit()
	_transition_to_scene("res://UI/Settings.tscn", "OPENING SETTINGS...")


func _on_quit_pressed() -> void:
	_play_ui_tone(420.0, 0.05)
	quit_pressed.emit()
	if _confirm_quit:
		_confirm_quit.popup_centered()


func _on_quit_confirmed() -> void:
	quit_confirmed.emit()
	get_tree().quit()


func _on_quit_cancelled() -> void:
	pass
