class_name LockdownClueUI
extends Control

signal clue_selected(clue_id: String)
signal closed()

const CLUES := [
	{"id": "power", "title": "CLUE 1 — POWER", "text": "Grab the High-Voltage Fuse in the East Security Office, install it in the West Maintenance Fuse Box, balance the Breaker Panel to 240V (90+80+70), then Prime & Crank the NW Generator."},
	{"id": "card", "title": "CLUE 2 — ACCESS CARD", "text": "The printed Security Access Card rests on the Security Office desk (East Wing). Both Power 3/3 and the Card are needed at the North Exit Reader."},
	{"id": "stealth", "title": "CLUE 3 — CREATURE", "text": "Crouch [CTRL] behind corridor pillars and overturned carts to break sightlines. Hide inside Lockers [E], but exit before Suspicion peaks."},
]

var _status_lbl: Label
var _text_lbl: Label


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new(); dim.set_anchors_preset(Control.PRESET_FULL_RECT); dim.color = Color(0.02, 0.03, 0.05, 0.74); add_child(dim)

	var p := PanelContainer.new(); p.set_anchors_preset(Control.PRESET_CENTER)
	p.offset_left = -310; p.offset_right = 310; p.offset_top = -205; p.offset_bottom = 205
	var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.07, 0.09, 0.12, 0.96); sb.border_color = Color(0.90, 0.36, 0.24)
	sb.set_border_width_all(2); sb.set_corner_radius_all(8); sb.set_content_margin_all(20); p.add_theme_stylebox_override("panel", sb); add_child(p)

	var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 12); p.add_child(vb)
	var t := Label.new(); t.text = "OPTIONAL CLUES — CAGE 06: THE LOCKDOWN"; t.add_theme_font_size_override("font_size", 19); t.add_theme_color_override("font_color", Color(0.98, 0.76, 0.36)); vb.add_child(t)
	_status_lbl = Label.new(); _status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _status_lbl.add_theme_font_size_override("font_size", 14); vb.add_child(_status_lbl)

	var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 8); vb.add_child(row)
	for c in CLUES:
		var b := Button.new(); b.text = c["title"]; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.custom_minimum_size = Vector2(0, 40); b.focus_mode = Control.FOCUS_NONE
		var cid: String = c["id"]; var txt: String = c["text"]
		b.pressed.connect(func() -> void: _select(cid, txt))
		row.add_child(b)

	_text_lbl = Label.new(); _text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; _text_lbl.custom_minimum_size = Vector2(0, 150)
	_text_lbl.add_theme_font_size_override("font_size", 16); _text_lbl.text = "Opening this panel incurs NO penalty.\nSelecting a clue halves reward ONCE (300 -> 150 COINS)."
	vb.add_child(_text_lbl)

	var cls := Button.new(); cls.text = "CLOSE [H / ESC]"; cls.custom_minimum_size = Vector2(180, 40); cls.size_flags_horizontal = Control.SIZE_SHRINK_CENTER; cls.focus_mode = Control.FOCUS_NONE
	cls.pressed.connect(close_panel); vb.add_child(cls)


func open_panel() -> void:
	_refresh()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_panel() -> void:
	visible = false
	closed.emit()


func _refresh() -> void:
	if GameState.is_episode_clue_used(6):
		_status_lbl.text = "CLUE PENALTY ACTIVE (Non-stacking): Reward = 150 COINS."
		_status_lbl.add_theme_color_override("font_color", Color(0.98, 0.56, 0.34))
	else:
		_status_lbl.text = "NO CLUE USED: Reward = 300 COINS. Selecting a clue sets reward to 150 COINS."
		_status_lbl.add_theme_color_override("font_color", Color(0.46, 0.92, 0.68))


func _select(cid: String, txt: String) -> void:
	if not GameState.is_episode_clue_used(6):
		GameState.mark_episode_clue_used(6)
	_text_lbl.text = txt
	_refresh()
	clue_selected.emit(cid)
