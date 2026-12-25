class_name CopyClueUI
extends Control

signal clue_selected(clue_id: String)
signal closed()

const CLUES := [
	{
		"id": "records",
		"title": "CLUE 1 — THREE EXPERIMENT RECORDS",
		"text": "Search the Experiment Laboratory (East), Records Archive (NW), and Duplication Chamber (NE) for the three glowing Research Records.",
	},
	{
		"id": "shutdown",
		"title": "CLUE 2 — EMERGENCY SHUTDOWN & EXIT",
		"text": "Once all 3 Experiment Records are collected, enter the North Emergency Shutdown Room and pull the Shutdown Lever to unseal the Exit Corridor.",
	},
	{
		"id": "copy",
		"title": "CLUE 3 — AVOIDING THE COPY",
		"text": "The duplicate mirrors your path with a slight delay and watches from behind glass. Crouch [CTRL] or step into Lockers [E] when it closes in.",
	},
]

var _panel: PanelContainer
var _status_lbl: Label
var _clue_text_lbl: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.08, 0.72)
	add_child(dim)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(640, 420)
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -320
	_panel.offset_top = -210
	_panel.offset_right = 320
	_panel.offset_bottom = 210
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.13, 0.96)
	sb.border_color = Color(0.32, 0.84, 0.96, 0.88)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)

	var title := Label.new()
	title.text = "OPTIONAL CLUES — CAGE 07: THE COPY"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	vb.add_child(title)

	_status_lbl = Label.new()
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 14)
	vb.add_child(_status_lbl)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	vb.add_child(row)

	for c in CLUES:
		var b := Button.new()
		b.text = c["title"]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 42)
		b.focus_mode = Control.FOCUS_NONE
		var cid: String = c["id"]
		var ctxt: String = c["text"]
		b.pressed.connect(func() -> void: _select_clue(cid, ctxt))
		row.add_child(b)

	_clue_text_lbl = Label.new()
	_clue_text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_clue_text_lbl.custom_minimum_size = Vector2(0, 150)
	_clue_text_lbl.add_theme_font_size_override("font_size", 16)
	_clue_text_lbl.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	_clue_text_lbl.text = "Opening this panel incurs NO coin penalty.\nSelecting a clue halves Cage 07 completion reward ONCE (400 -> 200 COINS)."
	vb.add_child(_clue_text_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE [H / ESC]"
	close_btn.custom_minimum_size = Vector2(180, 42)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(close_panel)
	vb.add_child(close_btn)


func open_panel() -> void:
	_refresh_status()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	visible = false
	closed.emit()


func _refresh_status() -> void:
	if GameState.is_episode_clue_used(7):
		_status_lbl.text = "CLUE PENALTY ACTIVE (Non-stacking): Cage 07 completion reward is 200 COINS. All clues unlocked."
		_status_lbl.add_theme_color_override("font_color", Color(0.98, 0.56, 0.34))
	else:
		_status_lbl.text = "NO CLUE USED YET: Current Cage 07 reward = 400 COINS. Selecting any clue sets reward to 200 COINS (once per run)."
		_status_lbl.add_theme_color_override("font_color", Color(0.46, 0.92, 0.68))


func _select_clue(cid: String, txt: String) -> void:
	if not GameState.is_episode_clue_used(7):
		GameState.mark_episode_clue_used(7)
	_clue_text_lbl.text = txt
	_refresh_status()
	clue_selected.emit(cid)
