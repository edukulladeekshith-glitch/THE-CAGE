extends Control

signal back_requested

const DossierDataRef = preload("res://Scripts/Narrative/SubjectDossierData.gd")

const CAGE_NAMES := {
	1: "CAGE 01 — THE CHAMBER",
	2: "CAGE 02 — THE DARKNESS",
	3: "CAGE 03 — THE PHOSPHOR",
	4: "CAGE 04 — CRIMSON NIGHTMARE",
	5: "CAGE 05 — THE DRAGON",
	6: "CAGE 06 — THE LOCKDOWN",
	7: "CAGE 07 — THE COPY",
}

@onready var _balance_lbl: Label = $Margin/MainVBox/SummaryRow/BalanceCard/VBox/BalanceValue
@onready var _claimed_lbl: Label = $Margin/MainVBox/SummaryRow/ClaimedCard/VBox/ClaimedValue
@onready var _deductions_lbl: Label = $Margin/MainVBox/SummaryRow/DeductionsCard/VBox/DeductionsValue
@onready var _formula_lbl: Label = $Margin/MainVBox/FormulaLabel
@onready var _grid: GridContainer = $Margin/MainVBox/CardsScroll/RewardGrid
@onready var _cards_scroll: ScrollContainer = $Margin/MainVBox/CardsScroll
@onready var _dossier_scroll: ScrollContainer = $Margin/MainVBox/DossierScroll
@onready var _dossier_list: VBoxContainer = $Margin/MainVBox/DossierScroll/DossierList
@onready var _dossier_btn: Button = $Margin/MainVBox/HeaderRow/DossierBtn
@onready var _back_btn: Button = $Margin/MainVBox/HeaderRow/BackBtn

var _card_pool: Dictionary = {}
var _dossier_pool: Array[Dictionary] = []
var _showing_dossier: bool = false


func _ready() -> void:
	if _back_btn:
		_back_btn.pressed.connect(func() -> void: back_requested.emit())
	if _dossier_btn:
		_dossier_btn.pressed.connect(_toggle_dossier)
	_style_summary_card($Margin/MainVBox/SummaryRow/BalanceCard, Color(0.14, 0.10, 0.03, 0.90), Color(0.95, 0.75, 0.25, 0.70))
	_style_summary_card($Margin/MainVBox/SummaryRow/ClaimedCard, Color(0.06, 0.14, 0.10, 0.90), Color(0.35, 0.85, 0.58, 0.65))
	_style_summary_card($Margin/MainVBox/SummaryRow/DeductionsCard, Color(0.06, 0.10, 0.16, 0.90), Color(0.35, 0.65, 0.92, 0.60))
	_ensure_reward_cards()
	_ensure_dossier_cards()
	refresh()


func _toggle_dossier() -> void:
	_showing_dossier = not _showing_dossier
	if _cards_scroll: _cards_scroll.visible = not _showing_dossier
	if _dossier_scroll: _dossier_scroll.visible = _showing_dossier
	if _dossier_btn:
		_dossier_btn.text = "REWARD LEDGER" if _showing_dossier else "SUBJECT DOSSIER"
	refresh()


func _ensure_dossier_cards() -> void:
	if not _dossier_list or not _dossier_pool.is_empty():
		return
	for i in range(7):
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.08, 0.13, 0.88)
		sb.border_color = Color(0.28, 0.54, 0.78, 0.55)
		sb.set_border_width_all(1); sb.set_corner_radius_all(8)
		sb.content_margin_left = 14; sb.content_margin_right = 14
		sb.content_margin_top = 10; sb.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", sb)
		var vb := VBoxContainer.new(); vb.add_theme_constant_override("separation", 4); card.add_child(vb)
		var hdr := Label.new(); hdr.add_theme_font_size_override("font_size", 14); vb.add_child(hdr)
		var body := Label.new(); body.add_theme_font_size_override("font_size", 12); body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; vb.add_child(body)
		var meta := Label.new(); meta.add_theme_font_size_override("font_size", 11); vb.add_child(meta)
		_dossier_list.add_child(card)
		_dossier_pool.append({"style": sb, "hdr": hdr, "body": body, "meta": meta})


func _style_summary_card(panel: PanelContainer, bg: Color, border: Color) -> void:
	if not panel:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)


func _ensure_reward_cards() -> void:
	if not _grid or not _card_pool.is_empty():
		return
	for i in range(1, 8):
		var card := PanelContainer.new()
		card.name = "RewardCard%02d" % i
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := StyleBoxFlat.new()
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", sb)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var left := VBoxContainer.new()
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left.add_theme_constant_override("separation", 2)
		row.add_child(left)

		var name_lbl := Label.new()
		name_lbl.text = str(CAGE_NAMES.get(i, "CAGE %02d" % i))
		name_lbl.add_theme_font_size_override("font_size", 15)
		left.add_child(name_lbl)

		var state_lbl := Label.new()
		state_lbl.add_theme_font_size_override("font_size", 12)
		left.add_child(state_lbl)

		var rw_lbl := Label.new()
		rw_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rw_lbl.add_theme_font_size_override("font_size", 16)
		row.add_child(rw_lbl)

		_grid.add_child(card)
		_card_pool[i] = {
			"card": card,
			"style": sb,
			"name_lbl": name_lbl,
			"state_lbl": state_lbl,
			"rw_lbl": rw_lbl,
		}


func refresh() -> void:
	_ensure_reward_cards()
	var claimed_total := 0
	var max_total := 0
	for i in range(1, 8):
		var rw := GameState.get_cage_reward(i)
		max_total += rw
		if GameState.is_reward_claimed(i):
			claimed_total += rw

	var balance := GameState.credits
	var start_credits := GameState.STARTING_CREDITS
	var gross := start_credits + claimed_total
	var net_deductions := maxi(0, gross - balance)

	if _balance_lbl:
		_balance_lbl.text = "%d COINS" % balance
	if _claimed_lbl:
		_claimed_lbl.text = "%d / %d COINS" % [claimed_total, max_total]
	if _deductions_lbl:
		_deductions_lbl.text = "%d COINS" % net_deductions
	if _formula_lbl:
		if _showing_dossier:
			_formula_lbl.text = DossierDataRef.get_subject_rating(GameState)
		else:
			_formula_lbl.text = "LEDGER: %d START + %d CLAIMED - %d DEDUCTIONS (CLUES / BOW) = %d COINS" % [
				start_credits, claimed_total, net_deductions, balance
			]

	if _showing_dossier:
		_ensure_dossier_cards()
		var entries := DossierDataRef.build_entries(GameState)
		for idx in range(mini(entries.size(), _dossier_pool.size())):
			var e: Dictionary = entries[idx]
			var slot: Dictionary = _dossier_pool[idx]
			var sb: StyleBoxFlat = slot["style"]
			var hdr: Label = slot["hdr"]
			var body: Label = slot["body"]
			var meta: Label = slot["meta"]
			var unl: bool = bool(e["unlocked"])
			var cmp: bool = bool(e["completed"])
			sb.border_color = Color(0.36, 0.86, 0.58, 0.75) if cmp else (Color(0.35, 0.70, 0.96, 0.70) if unl else Color(0.22, 0.25, 0.30, 0.40))
			hdr.text = "%s  —  %s" % [e["code"], e["title"]]
			hdr.add_theme_color_override("font_color", Color(0.95, 0.97, 1, 1) if unl else Color(0.55, 0.58, 0.64, 0.85))
			body.text = str(e["text"])
			body.add_theme_color_override("font_color", Color(0.76, 0.86, 0.95, 1) if unl else Color(0.50, 0.53, 0.58, 0.85))
			meta.text = str(e["telemetry"])
			meta.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36, 0.95) if unl else Color(0.45, 0.48, 0.52, 0.8))
		return

	if not _grid:
		return

	for i in range(1, 8):
		var entry: Dictionary = _card_pool.get(i, {})
		if entry.is_empty():
			continue
		var claimed := GameState.is_reward_claimed(i)
		var completed := GameState.is_cage_completed(i)
		var unlocked := GameState.is_cage_unlocked(i)
		var reward := GameState.get_cage_reward(i)

		var sb: StyleBoxFlat = entry["style"]
		var name_lbl: Label = entry["name_lbl"]
		var state_lbl: Label = entry["state_lbl"]
		var rw_lbl: Label = entry["rw_lbl"]

		if claimed:
			sb.bg_color = Color(0.06, 0.14, 0.10, 0.88)
			sb.border_color = Color(0.36, 0.86, 0.58, 0.72)
		elif completed:
			sb.bg_color = Color(0.16, 0.12, 0.04, 0.90)
			sb.border_color = Color(0.98, 0.80, 0.30, 0.85)
		elif unlocked:
			sb.bg_color = Color(0.07, 0.10, 0.16, 0.86)
			sb.border_color = Color(0.32, 0.58, 0.84, 0.60)
		else:
			sb.bg_color = Color(0.05, 0.06, 0.09, 0.75)
			sb.border_color = Color(0.22, 0.25, 0.30, 0.40)

		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 1, 1) if unlocked else Color(0.55, 0.58, 0.64, 0.85))
		if claimed:
			state_lbl.text = "STATUS: REWARD CLAIMED"
			state_lbl.add_theme_color_override("font_color", Color(0.48, 0.92, 0.68, 1))
		elif completed:
			state_lbl.text = "STATUS: COMPLETED — READY TO CLAIM"
			state_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36, 1))
		elif unlocked:
			state_lbl.text = "STATUS: UNLOCKED — COMPLETE CAGE TO EARN"
			state_lbl.add_theme_color_override("font_color", Color(0.55, 0.78, 0.98, 1))
		else:
			state_lbl.text = "STATUS: LOCKED"
			state_lbl.add_theme_color_override("font_color", Color(0.50, 0.53, 0.58, 0.85))

		rw_lbl.text = "+%d COINS" % reward
		rw_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.36, 1) if unlocked else Color(0.50, 0.52, 0.56, 0.75))
