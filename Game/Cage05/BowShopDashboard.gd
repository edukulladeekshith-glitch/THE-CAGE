extends Control
class_name Cage05BowShopDashboard

signal package_purchased(package_id: String, arrows: int, price: int)
signal dashboard_closed

const PACKAGES: Array[Dictionary] = [
	{"id": "bow_5", "name": "Bow + 5 arrows", "arrows": 5, "price": 80, "desc": "Balanced recurve bow with a 5-arrow quiver."},
	{"id": "bow_8", "name": "Bow + 8 arrows", "arrows": 8, "price": 150, "desc": "Hunter recurve bow with an 8-arrow quiver."},
	{"id": "bow_10", "name": "Bow + 10 arrows", "arrows": 10, "price": 200, "desc": "Master recurve bow with a full 10-arrow quiver."},
]

var _selected_idx: int = -1
var _balance_label: Label
var _status_label: Label
var _cards: Array[Dictionary] = []
var _confirm_panel: PanelContainer
var _confirm_title: Label
var _confirm_body: Label
var _confirm_ok_btn: Button
var _confirm_cancel_btn: Button
var _close_btn: Button
var _main_panel: PanelContainer


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	if not GameState.credits_changed.is_connected(_on_credits_changed):
		GameState.credits_changed.connect(_on_credits_changed)


func open_dashboard() -> void:
	if GameState.cage05_bow_purchased:
		return
	_selected_idx = -1
	if _confirm_panel:
		_confirm_panel.visible = false
	_refresh_cards()
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_dashboard() -> void:
	if _confirm_panel:
		_confirm_panel.visible = false
	visible = false
	dashboard_closed.emit()


func get_packages() -> Array[Dictionary]:
	return PACKAGES.duplicate(true)


func select_package_by_id(pkg_id: String) -> bool:
	for i in range(PACKAGES.size()):
		if PACKAGES[i]["id"] == pkg_id:
			_on_package_clicked(i)
			return true
	return false


func confirm_selected_purchase() -> bool:
	return _execute_confirmed_purchase()


func _on_credits_changed(_new_balance: int) -> void:
	_refresh_cards()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.04, 0.03, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(center)

	_main_panel = PanelContainer.new()
	_main_panel.custom_minimum_size = Vector2(820, 470)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.07, 0.96)
	sb.border_color = Color(0.42, 0.68, 0.36, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	_main_panel.add_theme_stylebox_override("panel", sb)
	center.add_child(_main_panel)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	_main_panel.add_child(root_vbox)

	var header := HBoxContainer.new()
	root_vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)

	var title := Label.new()
	title.text = "FOREST ARMORY  //  CHOOSE ONE BOW PACKAGE"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.86, 0.95, 0.80))
	title_box.add_child(title)

	var sub := Label.new()
	sub.text = "Select exactly one bow-and-arrow package using your game coin balance."
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.68, 0.78, 0.64))
	title_box.add_child(sub)

	_balance_label = Label.new()
	_balance_label.name = "TotalBalanceLabel"
	_balance_label.text = "TOTAL COINS: 100"
	_balance_label.add_theme_font_size_override("font_size", 18)
	_balance_label.add_theme_color_override("font_color", Color(0.98, 0.84, 0.36))
	_balance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_balance_label)

	var cards_row := HBoxContainer.new()
	cards_row.name = "PackageRow"
	cards_row.add_theme_constant_override("separation", 16)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(cards_row)

	_cards.clear()
	for i in range(PACKAGES.size()):
		var pkg: Dictionary = PACKAGES[i]
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.09, 0.13, 0.10, 0.96)
		csb.border_color = Color(0.30, 0.45, 0.28, 0.9)
		csb.set_border_width_all(2)
		csb.set_corner_radius_all(8)
		csb.content_margin_left = 14
		csb.content_margin_right = 14
		csb.content_margin_top = 14
		csb.content_margin_bottom = 14
		card.add_theme_stylebox_override("panel", csb)
		cards_row.add_child(card)

		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		card.add_child(cv)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(160, 112)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture = _create_package_texture(int(pkg["arrows"]))
		cv.add_child(tex_rect)

		var name_lbl := Label.new()
		name_lbl.text = str(pkg["name"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.97, 0.92))
		cv.add_child(name_lbl)

		var qty_lbl := Label.new()
		qty_lbl.text = "%d ARROWS" % int(pkg["arrows"])
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		qty_lbl.add_theme_font_size_override("font_size", 14)
		qty_lbl.add_theme_color_override("font_color", Color(0.62, 0.88, 0.58))
		cv.add_child(qty_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "%d COINS" % int(pkg["price"])
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price_lbl.add_theme_font_size_override("font_size", 16)
		price_lbl.add_theme_color_override("font_color", Color(0.98, 0.82, 0.34))
		cv.add_child(price_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = str(pkg["desc"])
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 11)
		desc_lbl.add_theme_color_override("font_color", Color(0.70, 0.76, 0.68))
		cv.add_child(desc_lbl)

		var btn := Button.new()
		btn.name = "PurchaseBtn_%s" % str(pkg["id"])
		btn.text = "PURCHASE (%d COINS)" % int(pkg["price"])
		btn.custom_minimum_size = Vector2(0, 40)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): _on_package_clicked(i))
		cv.add_child(btn)

		_cards.append({
			"panel": card,
			"style": csb,
			"button": btn,
			"price_label": price_lbl,
			"pkg": pkg,
		})

	var footer := HBoxContainer.new()
	root_vbox.add_child(footer)

	_status_label = Label.new()
	_status_label.name = "ShopStatusLabel"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.text = "Select one package above to prepare for the Dragon hunt."
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.78))
	footer.add_child(_status_label)

	_close_btn = Button.new()
	_close_btn.name = "ShopCancelBtn"
	_close_btn.text = "CANCEL"
	_close_btn.custom_minimum_size = Vector2(120, 38)
	_close_btn.focus_mode = Control.FOCUS_NONE
	_close_btn.pressed.connect(close_dashboard)
	footer.add_child(_close_btn)

	# Confirmation modal
	_confirm_panel = PanelContainer.new()
	_confirm_panel.name = "ConfirmPurchasePanel"
	_confirm_panel.visible = false
	_confirm_panel.custom_minimum_size = Vector2(460, 210)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.08, 0.06, 0.99)
	psb.border_color = Color(0.95, 0.80, 0.34, 0.98)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(10)
	psb.content_margin_left = 24
	psb.content_margin_right = 24
	psb.content_margin_top = 20
	psb.content_margin_bottom = 20
	_confirm_panel.add_theme_stylebox_override("panel", psb)
	center.add_child(_confirm_panel)

	var c_vbox := VBoxContainer.new()
	c_vbox.add_theme_constant_override("separation", 14)
	_confirm_panel.add_child(c_vbox)

	_confirm_title = Label.new()
	_confirm_title.text = "CONFIRM WEAPON PURCHASE"
	_confirm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_title.add_theme_font_size_override("font_size", 19)
	_confirm_title.add_theme_color_override("font_color", Color(0.98, 0.84, 0.40))
	c_vbox.add_child(_confirm_title)

	_confirm_body = Label.new()
	_confirm_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.add_theme_font_size_override("font_size", 14)
	_confirm_body.add_theme_color_override("font_color", Color(0.92, 0.95, 0.90))
	c_vbox.add_child(_confirm_body)

	var c_btns := HBoxContainer.new()
	c_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	c_btns.add_theme_constant_override("separation", 18)
	c_vbox.add_child(c_btns)

	_confirm_ok_btn = Button.new()
	_confirm_ok_btn.name = "ConfirmBuyBtn"
	_confirm_ok_btn.text = "CONFIRM PURCHASE"
	_confirm_ok_btn.custom_minimum_size = Vector2(180, 42)
	_confirm_ok_btn.focus_mode = Control.FOCUS_NONE
	_confirm_ok_btn.pressed.connect(_execute_confirmed_purchase)
	c_btns.add_child(_confirm_ok_btn)

	_confirm_cancel_btn = Button.new()
	_confirm_cancel_btn.name = "CancelBuyBtn"
	_confirm_cancel_btn.text = "CANCEL"
	_confirm_cancel_btn.custom_minimum_size = Vector2(120, 42)
	_confirm_cancel_btn.focus_mode = Control.FOCUS_NONE
	_confirm_cancel_btn.pressed.connect(func(): _confirm_panel.visible = false)
	c_btns.add_child(_confirm_cancel_btn)


func _refresh_cards() -> void:
	if _balance_label:
		_balance_label.text = "TOTAL COINS: %d" % GameState.credits
	for i in range(_cards.size()):
		var c: Dictionary = _cards[i]
		var pkg: Dictionary = c["pkg"]
		var price := int(pkg["price"])
		var affordable := GameState.credits >= price and not GameState.cage05_bow_purchased
		var btn: Button = c["button"]
		var csb: StyleBoxFlat = c["style"]
		if GameState.cage05_bow_purchased:
			var bought_this := (GameState.cage05_bow_package == str(pkg["id"]))
			btn.disabled = true
			btn.text = "OWNED" if bought_this else "UNAVAILABLE"
			csb.border_color = Color(0.45, 0.95, 0.55) if bought_this else Color(0.25, 0.28, 0.25)
		elif affordable:
			btn.disabled = false
			btn.text = "PURCHASE (%d COINS)" % price
			csb.border_color = Color(0.95, 0.80, 0.35) if _selected_idx == i else Color(0.36, 0.62, 0.34)
		else:
			btn.disabled = false
			btn.text = "NEED %d COINS" % price
			csb.border_color = Color(0.65, 0.22, 0.22, 0.85)


func _on_package_clicked(idx: int) -> void:
	if GameState.cage05_bow_purchased:
		_status_label.text = "A weapon package has already been purchased."
		return
	var pkg: Dictionary = PACKAGES[idx]
	var price := int(pkg["price"])
	if GameState.credits < price:
		_status_label.text = "INSUFFICIENT COINS FOR %s (HAVE %d, NEED %d)" % [str(pkg["name"]).to_upper(), GameState.credits, price]
		_status_label.add_theme_color_override("font_color", Color(0.96, 0.38, 0.34))
		return
	_selected_idx = idx
	_refresh_cards()
	var after_bal := GameState.credits - price
	_confirm_body.text = "%s\nPrice: %d COINS\nCurrent Balance: %d COINS  ->  Remaining: %d COINS" % [
		str(pkg["name"]), price, GameState.credits, after_bal
	]
	_confirm_panel.visible = true


func _execute_confirmed_purchase() -> bool:
	if _selected_idx < 0 or _selected_idx >= PACKAGES.size():
		return false
	if GameState.cage05_bow_purchased:
		return false
	var pkg: Dictionary = PACKAGES[_selected_idx]
	var pkg_id := str(pkg["id"])
	var price := int(pkg["price"])
	var arrows := int(pkg["arrows"])
	if not GameState.purchase_cage05_bow(pkg_id, price, arrows):
		_status_label.text = "PURCHASE FAILED: INSUFFICIENT COINS OR ALREADY OWNED"
		_confirm_panel.visible = false
		return false
	_confirm_panel.visible = false
	_refresh_cards()
	visible = false
	package_purchased.emit(pkg_id, arrows, price)
	return true


func _create_package_texture(arrow_count: int) -> ImageTexture:
	var w := 180
	var h := 120
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.06, 0.09, 0.07, 1.0))

	# Draw recurve bow arc on left
	for t_i in range(180):
		var t := -1.0 + 2.0 * (float(t_i) / 179.0)
		var bx := int(44.0 + (1.0 - t * t) * 24.0)
		var by := int(60.0 + t * 42.0)
		for ox in range(-2, 3):
			for oy in range(-1, 2):
				if bx + ox >= 0 and bx + ox < w and by + oy >= 0 and by + oy < h:
					img.set_pixel(bx + ox, by + oy, Color(0.62, 0.42, 0.22, 1.0))
	# Bowstring
	for y in range(18, 102):
		img.set_pixel(44, y, Color(0.84, 0.82, 0.74, 1.0))

	# Draw exact count of arrows cleanly stacked on right
	var top_y := 60 - ((arrow_count - 1) * 4)
	for ai in range(arrow_count):
		var ay := clampi(top_y + ai * 8, 10, h - 10)
		for ax in range(74, 152):
			img.set_pixel(ax, ay, Color(0.55, 0.39, 0.24, 1.0))
		# Broadhead tip
		for dx in range(6):
			for dy in range(-dx / 2, dx / 2 + 1):
				if 158 - dx >= 0 and ay + dy >= 0 and ay + dy < h:
					img.set_pixel(158 - dx, ay + dy, Color(0.78, 0.84, 0.88, 1.0))
		# Red fletching feathers
		for fx in range(74, 83):
			for fy in [-1, 1]:
				if ay + fy >= 0 and ay + fy < h:
					img.set_pixel(fx, ay + fy, Color(0.82, 0.24, 0.20, 1.0))

	return ImageTexture.create_from_image(img)
