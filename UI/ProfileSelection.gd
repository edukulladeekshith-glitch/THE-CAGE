extends Control

const SceneTransitionRef = preload("res://UI/SceneTransition.gd")
const ProfileManager = preload("res://Scripts/Core/ProfileManager.gd")

var _profiles: Array[Dictionary] = []
var _selected_id: String = ""

var _list_vbox: VBoxContainer
var _detail_title: Label
var _detail_sub: Label
var _status_lbl: Label
var _continue_btn: Button
var _new_game_btn: Button
var _rename_btn: Button
var _delete_btn: Button
var _create_btn: Button
var _import_legacy_btn: Button
var _quit_btn: Button

# Dialogs
var _name_dialog: AcceptDialog
var _name_input: LineEdit
var _name_err_lbl: Label
var _name_mode: String = "create" # "create" | "rename" | "import_legacy"
var _confirm_delete: ConfirmationDialog
var _confirm_new_game: ConfirmationDialog
var _confirm_quit: ConfirmationDialog
var _error_dialog: AcceptDialog


func _ready() -> void:
	GameState.is_transitioning = false
	GameState.set_mobile_gameplay_active(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_ui()
	_refresh_profiles()


func _make_panel_style(bg: Color, border: Color, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _style_button(btn: Button, bg: Color, border: Color, txt_col: Color = Color(0.92, 0.96, 1.0)) -> void:
	var n := _make_panel_style(bg, border, 6)
	n.content_margin_top = 10
	n.content_margin_bottom = 10
	var h := _make_panel_style(bg.lightened(0.10), border.lightened(0.20), 6)
	h.content_margin_top = 10
	h.content_margin_bottom = 10
	var d := _make_panel_style(Color(0.10, 0.12, 0.16, 0.65), Color(0.22, 0.26, 0.34, 0.5), 6)
	d.content_margin_top = 10
	d.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("disabled", d)
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.58))


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.04, 0.06, 0.09, 1.0)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 18)
	margin.add_child(root_vbox)

	# Header
	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var brand := Label.new()
	brand.text = "THE CAGE  //  SUBJECT PROFILES"
	brand.add_theme_font_size_override("font_size", 28)
	brand.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	title_box.add_child(brand)

	var sub := Label.new()
	sub.text = "Select an operator profile or create a new isolated save slot."
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.58, 0.68, 0.80))
	title_box.add_child(sub)

	_quit_btn = Button.new()
	_quit_btn.text = "QUIT"
	_quit_btn.custom_minimum_size = Vector2(110, 42)
	_style_button(_quit_btn, Color(0.16, 0.10, 0.12), Color(0.75, 0.28, 0.32))
	_quit_btn.pressed.connect(func(): _confirm_quit.popup_centered())
	header.add_child(_quit_btn)

	# Main Split
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 24)
	root_vbox.add_child(body)

	# Left: Profile List
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.45
	left_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.15, 0.95), Color(0.22, 0.35, 0.48, 0.75)))
	body.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 12)
	left_panel.add_child(left_vbox)

	var list_hdr := HBoxContainer.new()
	left_vbox.add_child(list_hdr)

	var list_title := Label.new()
	list_title.text = "SAVED PROFILES"
	list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_title.add_theme_font_size_override("font_size", 16)
	list_title.add_theme_color_override("font_color", Color(0.42, 0.82, 0.98))
	list_hdr.add_child(list_title)

	_create_btn = Button.new()
	_create_btn.text = "+ CREATE NEW PROFILE"
	_style_button(_create_btn, Color(0.08, 0.22, 0.30), Color(0.32, 0.78, 0.96))
	_create_btn.pressed.connect(func(): _open_name_dialog("create"))
	list_hdr.add_child(_create_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 10)
	scroll.add_child(_list_vbox)

	# Right: Actions & Details
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.07, 0.10, 0.15, 0.95), Color(0.22, 0.35, 0.48, 0.75)))
	body.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 12)
	right_panel.add_child(right_vbox)

	_detail_title = Label.new()
	_detail_title.text = "NO PROFILE SELECTED"
	_detail_title.add_theme_font_size_override("font_size", 22)
	_detail_title.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0))
	right_vbox.add_child(_detail_title)

	_detail_sub = Label.new()
	_detail_sub.text = "Create a new profile or select one from the list."
	_detail_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_sub.add_theme_font_size_override("font_size", 14)
	_detail_sub.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
	right_vbox.add_child(_detail_sub)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(spacer)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE GAME"
	_style_button(_continue_btn, Color(0.10, 0.28, 0.22), Color(0.28, 0.88, 0.64))
	_continue_btn.pressed.connect(_on_continue_pressed)
	right_vbox.add_child(_continue_btn)

	_new_game_btn = Button.new()
	_new_game_btn.text = "NEW GAME (RESET PROFILE)"
	_style_button(_new_game_btn, Color(0.22, 0.18, 0.10), Color(0.92, 0.68, 0.24))
	_new_game_btn.pressed.connect(func(): _confirm_new_game.popup_centered())
	right_vbox.add_child(_new_game_btn)

	_rename_btn = Button.new()
	_rename_btn.text = "RENAME PROFILE"
	_style_button(_rename_btn, Color(0.12, 0.17, 0.26), Color(0.38, 0.62, 0.88))
	_rename_btn.pressed.connect(func(): _open_name_dialog("rename"))
	right_vbox.add_child(_rename_btn)

	_delete_btn = Button.new()
	_delete_btn.text = "DELETE PROFILE"
	_style_button(_delete_btn, Color(0.24, 0.09, 0.11), Color(0.88, 0.30, 0.34))
	_delete_btn.pressed.connect(func(): _confirm_delete.popup_centered())
	right_vbox.add_child(_delete_btn)

	_import_legacy_btn = Button.new()
	_import_legacy_btn.text = "IMPORT LEGACY SAVE AS NEW PROFILE"
	_style_button(_import_legacy_btn, Color(0.16, 0.14, 0.28), Color(0.65, 0.52, 0.96))
	_import_legacy_btn.pressed.connect(func(): _open_name_dialog("import_legacy"))
	right_vbox.add_child(_import_legacy_btn)

	_status_lbl = Label.new()
	_status_lbl.text = ""
	_status_lbl.add_theme_font_size_override("font_size", 13)
	_status_lbl.add_theme_color_override("font_color", Color(0.55, 0.88, 0.72))
	root_vbox.add_child(_status_lbl)

	# Name Dialog
	_name_dialog = AcceptDialog.new()
	_name_dialog.title = "Profile Username"
	_name_dialog.min_size = Vector2i(400, 170)
	var d_vbox := VBoxContainer.new()
	d_vbox.add_theme_constant_override("separation", 8)
	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter username (1-24 chars)"
	_name_input.max_length = 24
	d_vbox.add_child(_name_input)
	_name_err_lbl = Label.new()
	_name_err_lbl.add_theme_color_override("font_color", Color(0.95, 0.38, 0.40))
	d_vbox.add_child(_name_err_lbl)
	_name_dialog.add_child(d_vbox)
	_name_dialog.confirmed.connect(_on_name_confirmed)
	add_child(_name_dialog)

	_confirm_delete = ConfirmationDialog.new()
	_confirm_delete.title = "Delete Profile"
	_confirm_delete.dialog_text = "Permanently delete the selected profile and all its saves?"
	_confirm_delete.confirmed.connect(_on_delete_confirmed)
	add_child(_confirm_delete)

	_confirm_new_game = ConfirmationDialog.new()
	_confirm_new_game.title = "New Game"
	_confirm_new_game.dialog_text = "Reset progress, coins, and checkpoints for the selected profile?"
	_confirm_new_game.confirmed.connect(_on_new_game_confirmed)
	add_child(_confirm_new_game)

	_confirm_quit = ConfirmationDialog.new()
	_confirm_quit.title = "Quit THE CAGE"
	_confirm_quit.dialog_text = "Exit the game?"
	_confirm_quit.confirmed.connect(func(): get_tree().quit())
	add_child(_confirm_quit)

	_error_dialog = AcceptDialog.new()
	_error_dialog.title = "Profile Recovery Error"
	add_child(_error_dialog)


func _refresh_profiles() -> void:
	for ch in _list_vbox.get_children():
		ch.queue_free()
	_profiles = ProfileManager.list_profiles()
	var legacy_info := ProfileManager.check_and_backup_legacy_saves()
	_import_legacy_btn.visible = bool(legacy_info.get("legacy_available", false)) and not bool(legacy_info.get("legacy_imported", false))

	if _selected_id.is_empty():
		var last_id := ProfileManager.get_last_active_profile_id()
		if not last_id.is_empty():
			_selected_id = last_id

	var found_selected := false
	for p in _profiles:
		if str(p.get("id", "")) == _selected_id:
			found_selected = true
			break
	if not found_selected:
		_selected_id = str(_profiles[0].get("id", "")) if _profiles.size() > 0 else ""

	if _profiles.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "No profiles found. Click '+ CREATE NEW PROFILE' to begin."
		empty_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.80))
		_list_vbox.add_child(empty_lbl)
	else:
		for p in _profiles:
			var pid := str(p.get("id", ""))
			var is_sel := (pid == _selected_id)
			var btn := Button.new()
			btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var ep := int(p.get("current_episode", 1))
			var pct := int(p.get("progress_pct", 0))
			var coins := int(p.get("coins", 100))
			var uname := str(p.get("username", pid))
			btn.text = "%s   |   Cage %02d   |   %d%%   |   %d COINS" % [uname, ep, pct, coins]
			var border := Color(0.32, 0.85, 0.98) if is_sel else Color(0.20, 0.28, 0.38)
			var bg := Color(0.11, 0.19, 0.28) if is_sel else Color(0.09, 0.12, 0.18)
			_style_button(btn, bg, border)
			btn.pressed.connect(_select_profile.bind(pid))
			_list_vbox.add_child(btn)

	_update_detail_panel()


func _select_profile(profile_id: String) -> void:
	_selected_id = profile_id
	_refresh_profiles()


func _update_detail_panel() -> void:
	var has_sel := not _selected_id.is_empty()
	_continue_btn.disabled = not has_sel
	_new_game_btn.disabled = not has_sel
	_rename_btn.disabled = not has_sel
	_delete_btn.disabled = not has_sel
	if not has_sel:
		_detail_title.text = "NO PROFILE SELECTED"
		_detail_sub.text = "Create a new profile to start playing THE CAGE."
		return
	for p in _profiles:
		if str(p.get("id", "")) == _selected_id:
			_detail_title.text = str(p.get("username", _selected_id))
			var corr := " (Corrupted metadata — will reset safely)" if bool(p.get("corrupted", false)) else ""
			_detail_sub.text = "Profile ID: %s%s\nCurrent Episode: Cage %02d\nCompletion: %d%%\nCoins: %d\nLast Played: %s" % [
				_selected_id, corr, int(p.get("current_episode", 1)), int(p.get("progress_pct", 0)), int(p.get("coins", 100)), str(p.get("last_played_at", "-"))
			]
			break


func _open_name_dialog(mode: String) -> void:
	_name_mode = mode
	_name_err_lbl.text = ""
	if mode == "rename":
		_name_dialog.title = "Rename Profile"
		_name_input.text = _detail_title.text
	elif mode == "import_legacy":
		_name_dialog.title = "Import Legacy Save"
		_name_input.text = "LegacyPlayer"
	else:
		_name_dialog.title = "Create New Profile"
		_name_input.text = ""
	_name_dialog.popup_centered()
	_name_input.grab_focus()


func _on_name_confirmed() -> void:
	var raw := _name_input.text
	var res := {}
	if _name_mode == "rename":
		res = ProfileManager.rename_profile(_selected_id, raw)
	elif _name_mode == "import_legacy":
		res = ProfileManager.import_legacy_save_to_new_profile(raw)
	else:
		res = ProfileManager.create_profile(raw)

	if not bool(res.get("ok", false)):
		_name_err_lbl.text = str(res.get("error", "Invalid username."))
		_name_dialog.popup_centered()
		return

	if res.has("profile_id"):
		_selected_id = str(res["profile_id"])
		GameState.activate_profile(_selected_id)
	elif _name_mode == "rename" and GameState.active_profile_id == _selected_id:
		GameState.active_profile_username = str(res["profile"]["username"])
	_status_lbl.text = "Profile saved."
	_refresh_profiles()


func _on_delete_confirmed() -> void:
	if _selected_id.is_empty():
		return
	var deleted_id := _selected_id
	ProfileManager.delete_profile(deleted_id)
	if GameState.active_profile_id == deleted_id:
		GameState.active_profile_id = ""
		GameState.active_profile_username = ""
		GameState.reset_progress(false)
	_selected_id = ""
	_status_lbl.text = "Profile %s deleted." % deleted_id
	_refresh_profiles()


func _on_continue_pressed() -> void:
	if _selected_id.is_empty():
		return
	if GameState.activate_profile(_selected_id):
		if GameState.last_profile_recovered:
			_status_lbl.text = "Recovered profile from backup (.bak)."
		SceneTransitionRef.go(get_tree(), GameState.DASHBOARD_SCENE)
	else:
		_error_dialog.dialog_text = GameState.last_profile_error if not GameState.last_profile_error.is_empty() else "Failed to load profile save data."
		_error_dialog.popup_centered()


func _on_new_game_confirmed() -> void:
	if _selected_id.is_empty():
		return
	if GameState.activate_profile(_selected_id):
		GameState.new_game_for_active_profile()
		SceneTransitionRef.go(get_tree(), GameState.DASHBOARD_SCENE)
