extends Control

# Compact Mamak BAYAR POS overlay.
# Supports both key mode (1-6, Backspace, C, E/Enter, Esc) and mouse/gesture mode
# (clicking coins/notes, Undo/Clear/Confirm, or Scan QR). All mutations emit
# action_requested and are validated authoritatively on the host via service.gd.
signal action_requested(op: String, amount_sen: int)

const Service = preload("res://service.gd")
const DENOM_COLORS := {
	10: Color("5b6a72"),
	20: Color("5b6a72"),
	50: Color("a88636"),
	100: Color("2b5f96"),
	500: Color("2a7648"),
	1000: Color("aa3c34"),
}
const DENOM_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
const DENOM_KP_KEYS := [KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6]

var panel := PanelContainer.new()
var header_title := Label.new()
var queue_label := Label.new()
var timer_row := HBoxContainer.new()
var timer_bar := ProgressBar.new()
var timer_fill := StyleBoxFlat.new()
var timer_label := Label.new()
var bill_header := Label.new()
var items_label := Label.new()
var total_label := Label.new()
var method_label := Label.new()
var cash_box := VBoxContainer.new()
var change_summary := Label.new()
var feedback_label := Label.new()
var denom_buttons := {}
var undo_button := Button.new()
var clear_button := Button.new()
var confirm_button := Button.new()
var cancel_button := Button.new()
var ewallet_box := VBoxContainer.new()
var qr_amount_label := Label.new()
var scan_button := Button.new()
var ewallet_cancel_button := Button.new()
var tip_label := Label.new()
var current_method := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	hide()

func _style_label(parent: Control, lbl: Label, size: int, color := Color("f7f3df")) -> void:
	parent.add_child(lbl)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _style_button(btn: Button, bg: Color, text_size := 17) -> void:
	btn.add_theme_font_size_override("font_size", text_size)
	btn.add_theme_color_override("font_color", Color("fffaf0"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(10)
	normal.border_width_bottom = 2
	normal.border_color = bg.darkened(0.35)
	var hover := normal.duplicate()
	hover.bg_color = bg.lightened(0.12)
	var pressed := normal.duplicate()
	pressed.bg_color = bg.darkened(0.15)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.focus_mode = Control.FOCUS_NONE

func _build_ui() -> void:
	var dim := ColorRect.new()
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.06, 0.055, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(panel)
	panel.custom_minimum_size = Vector2(540, 0)

	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.055, 0.125, 0.11, 0.96)
	frame.set_corner_radius_all(8)
	frame.set_border_width_all(2)
	frame.border_color = Color("c2a36a")
	frame.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", frame)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 10)
	panel.add_child(root_col)

	# Header + queue
	var hdr_row := HBoxContainer.new()
	root_col.add_child(hdr_row)
	_style_label(hdr_row, header_title, 22, Color("fbe7ba"))
	header_title.text = "BAYAR · 收银台 POS"
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_label(hdr_row, queue_label, 15, Color("b9dec4"))
	queue_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Timer row (cash only)
	root_col.add_child(timer_row)
	timer_row.add_theme_constant_override("separation", 10)
	timer_row.add_child(timer_bar)
	timer_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_bar.custom_minimum_size.y = 14
	timer_bar.show_percentage = false
	timer_fill.bg_color = Color("57d176")
	timer_fill.set_corner_radius_all(3)
	timer_bar.add_theme_stylebox_override("fill", timer_fill)
	_style_label(timer_row, timer_label, 14, Color("e8e2c9"))

	# Bill card
	var bill_card := PanelContainer.new()
	root_col.add_child(bill_card)
	var bill_style := StyleBoxFlat.new()
	bill_style.bg_color = Color("10221d")
	bill_style.set_corner_radius_all(6)
	bill_style.set_content_margin_all(12)
	bill_card.add_theme_stylebox_override("panel", bill_style)
	var bill_col := VBoxContainer.new()
	bill_col.add_theme_constant_override("separation", 4)
	bill_card.add_child(bill_col)
	_style_label(bill_col, bill_header, 17, Color("fbe7ba"))
	_style_label(bill_col, items_label, 16, Color("dcefe0"))
	_style_label(bill_col, total_label, 20, Color("fff7dc"))
	_style_label(bill_col, method_label, 16, Color("a9e5c0"))

	# Cash change tray
	root_col.add_child(cash_box)
	cash_box.add_theme_constant_override("separation", 8)
	_style_label(cash_box, change_summary, 18, Color("fff6d6"))
	_style_label(cash_box, feedback_label, 16, Color("f2c14e"))
	feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	cash_box.add_child(grid)
	for i in range(Service.CHANGE_DENOMS.size()):
		var denom: int = Service.CHANGE_DENOMS[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(140, 46)
		btn.text = "[%d]  RM %.2f" % [i + 1, denom / 100.0]
		_style_button(btn, DENOM_COLORS.get(denom, Color("31564b")), 17)
		btn.pressed.connect(func(): action_requested.emit("give_change", denom))
		grid.add_child(btn)
		denom_buttons[denom] = btn

	var cash_actions := HBoxContainer.new()
	cash_actions.add_theme_constant_override("separation", 8)
	cash_box.add_child(cash_actions)
	undo_button.text = "撤回 [BS]"
	clear_button.text = "清零 [C]"
	confirm_button.text = "确认结账 [E]"
	cancel_button.text = "取消 [Esc]"
	_style_button(undo_button, Color("485652"), 15)
	_style_button(clear_button, Color("5a4c3e"), 15)
	_style_button(confirm_button, Color("2d7c49"), 16)
	_style_button(cancel_button, Color("573836"), 15)
	confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	undo_button.pressed.connect(func(): action_requested.emit("undo_change", 0))
	clear_button.pressed.connect(func(): action_requested.emit("clear_change", 0))
	confirm_button.pressed.connect(func(): action_requested.emit("complete_sale", 0))
	cancel_button.pressed.connect(func(): action_requested.emit("cancel_sale", 0))
	for b in [undo_button, clear_button, confirm_button, cancel_button]:
		cash_actions.add_child(b)

	# E-Wallet QR section
	root_col.add_child(ewallet_box)
	ewallet_box.add_theme_constant_override("separation", 10)
	var qr_card := PanelContainer.new()
	ewallet_box.add_child(qr_card)
	var qr_style := StyleBoxFlat.new()
	qr_style.bg_color = Color("2b1725")
	qr_style.set_corner_radius_all(6)
	qr_style.set_border_width_all(2)
	qr_style.border_color = Color("d12b6b")
	qr_style.set_content_margin_all(14)
	qr_card.add_theme_stylebox_override("panel", qr_style)
	var qr_col := VBoxContainer.new()
	qr_card.add_child(qr_col)
	_style_label(qr_col, qr_amount_label, 18, Color("ffe8f2"))
	qr_amount_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ew_actions := HBoxContainer.new()
	ew_actions.add_theme_constant_override("separation", 8)
	ewallet_box.add_child(ew_actions)
	scan_button.text = "扫码收款 · 立即入账 [E]"
	scan_button.custom_minimum_size.y = 48
	scan_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_style_button(scan_button, Color("c42865"), 18)
	scan_button.pressed.connect(func(): action_requested.emit("scan_qr", 0))
	ewallet_cancel_button.text = "取消 [Esc]"
	_style_button(ewallet_cancel_button, Color("573836"), 15)
	ewallet_cancel_button.pressed.connect(func(): action_requested.emit("cancel_sale", 0))
	ew_actions.add_child(scan_button)
	ew_actions.add_child(ewallet_cancel_button)

	# Once-per-control-mode tutorial tip
	_style_label(root_col, tip_label, 14, Color("e5d5a3"))
	tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_label.hide()

func is_open() -> bool:
	return visible

func sync(service, local_station: int, gestures: bool, tip_text: String) -> bool:
	if service == null or service.closed or service.bankrupt or not service.is_sale_active() or service.sale_owner_station() != local_station:
		if visible:
			hide()
		current_method = ""
		return false

	var sale: Dictionary = service.active_sale
	current_method = str(sale.get("method", "cash"))
	if not visible:
		show()

	# Queue info
	var waiting: int = service.waiting_at_till_count()
	var next_names := PackedStringArray()
	var front_uid := int(sale.get("guest_uid", -1))
	for qg in service.till_queue():
		if qg.uid == front_uid:
			continue
		next_names.append("#%03d(%02d桌)" % [qg.number, qg.table])
		if next_names.size() >= 3:
			break
	if next_names.is_empty():
		queue_label.text = "排队 %d 人" % waiting
	else:
		queue_label.text = "排队 %d 人 · 下一位：%s" % [waiting, "、".join(next_names)]

	# Bill card
	bill_header.text = "单号 #%03d　·　%02d 桌" % [int(sale.get("ticket_no", 0)), int(sale.get("table", 0))]
	var item_lines := PackedStringArray()
	for it in sale.get("items", []):
		item_lines.append("%s ×%d　　RM %.2f" % [str(it.name), int(it.qty), int(it.unit_sen) * int(it.qty) / 100.0])
	items_label.text = "\n".join(item_lines)
	var total_sen := int(sale.get("total_sen", Service.PRICE_SEN))
	total_label.text = "应收 Total　　RM %.2f" % (total_sen / 100.0)

	var is_cash := current_method == "cash"
	cash_box.visible = is_cash
	ewallet_box.visible = not is_cash
	timer_row.visible = is_cash and float(sale.get("time_limit", 0.0)) > 0.0

	if is_cash:
		var tendered := int(sale.get("tendered_sen", total_sen))
		var due := int(sale.get("change_due_sen", 0))
		var given := int(sale.get("change_given_sen", 0))
		var diff := given - due
		method_label.text = "现金付款 (Cash)　·　客人递来 RM %.2f" % (tendered / 100.0)
		change_summary.text = "应找 Change: RM %.2f　｜　已选: RM %.2f" % [due / 100.0, given / 100.0]
		feedback_label.text = str(sale.get("feedback", ""))
		if diff == 0:
			feedback_label.add_theme_color_override("font_color", Color("57d176"))
		elif diff > 0:
			feedback_label.add_theme_color_override("font_color", Color("f2685b"))
		else:
			feedback_label.add_theme_color_override("font_color", Color("f2c14e"))
		var limit := float(sale.get("time_limit", Service.SALE_TIME_LIMIT))
		var rem := maxf(0.0, limit - float(sale.get("elapsed", 0.0)))
		timer_bar.max_value = limit
		timer_bar.value = rem
		timer_label.text = "剩余 %ds" % ceili(rem)
		if rem <= 5.0:
			timer_fill.bg_color = Color("e04c3e")
		elif rem <= 10.0:
			timer_fill.bg_color = Color("e5b552")
		else:
			timer_fill.bg_color = Color("57d176")
		for i in range(Service.CHANGE_DENOMS.size()):
			var denom: int = Service.CHANGE_DENOMS[i]
			var btn: Button = denom_buttons[denom]
			btn.text = ("RM %.2f" % (denom / 100.0)) if gestures else ("[%d] RM %.2f" % [i + 1, denom / 100.0])
		confirm_button.text = "确认结账" if gestures else "确认结账 [E]"
		undo_button.text = "撤回" if gestures else "撤回 [BS]"
		clear_button.text = "清零" if gestures else "清零 [C]"
		cancel_button.text = "取消" if gestures else "取消 [Esc]"
	else:
		method_label.text = "电子钱包 (DuitNow QR)　·　即时扫码入账"
		qr_amount_label.text = "DuitNow QR 立牌已就绪\n应收金额：RM %.2f" % (total_sen / 100.0)
		scan_button.text = "点击扫码收款 · 立即入账" if gestures else "扫码收款 · 立即入账 [E]"
		ewallet_cancel_button.text = "取消" if gestures else "取消 [Esc]"

	if tip_text != "":
		tip_label.text = tip_text
		tip_label.show()
	else:
		tip_label.hide()
	return true

func handle_key(event: InputEventKey) -> bool:
	if not visible:
		return false
	if event.keycode == KEY_ESCAPE:
		action_requested.emit("cancel_sale", 0)
		return true
	if current_method == "cash":
		for i in range(DENOM_KEYS.size()):
			if event.keycode == DENOM_KEYS[i] or event.keycode == DENOM_KP_KEYS[i]:
				action_requested.emit("give_change", Service.CHANGE_DENOMS[i])
				return true
		if event.keycode == KEY_BACKSPACE:
			action_requested.emit("undo_change", 0)
			return true
		if event.keycode == KEY_C or event.keycode == KEY_0 or event.keycode == KEY_KP_0:
			action_requested.emit("clear_change", 0)
			return true
		if event.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			action_requested.emit("complete_sale", 0)
			return true
	elif current_method == "ewallet":
		if event.keycode in [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			action_requested.emit("scan_qr", 0)
			return true
	return true
