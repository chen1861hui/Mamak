extends Control

signal command(action: String, key: String, value: int)
signal close_requested

const DARK := Color("192e27")
const GREEN := Color("234b3e")
const LEAF := Color("30634e")
const CREAM := Color("f4edd9")
const PAPER := Color("fff9ea")
const INK := Color("21372e")
const MUTED := Color("52665a")
const AMBER := Color("f5cf79")
const LINE := Color("dbd1b8")
const APPS := {
	"shop":["采购", "Bekalan"],
	"staff":["员工", "Pekerja"],
	"expansion":["扩建", "Perluasan"],
	"ledger":["账本", "Buku kira-kira"],
}
const Service = preload("res://service.gd")

var app_buttons := {}
var add_buttons := {}
var remove_buttons := {}
var hire_buttons := {}
var pages := {}
var quantities := {}
var wage_labels := {}
var screen := ""
var revision := 0
var clock: Label
var balance: Label
var title: Label
var status: Label
var desktop: Button
var close_button: Button
var checkout: Button
var cart_items: Label
var cart_total: Label
var cart_balance: Label
var transit: Label
var plate_space: Label
var staff_status: Label
var awning_status: Label
var buy_awning: Button
var ledger_body: VBoxContainer
var ledger_wages: Label
var ledger_rows: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = GREEN
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 0)
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bar := _panel(layout, DARK, 0, 36, 14)
	var bar_row := _row(bar, 16)
	title = _label(bar_row, "Kedai Mamak", 25, CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock = _label(bar_row, "", 20, CREAM)
	balance = _label(bar_row, "", 20, AMBER)
	balance.custom_minimum_size.x = 172
	balance.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	desktop = _button(bar_row, "桌面", false, 96)
	desktop.pressed.connect(_open_page.bind(""))
	close_button = _button(bar_row, "关闭 Esc", false, 108)
	close_button.pressed.connect(func(): close_requested.emit())

	var work_area := MarginContainer.new()
	work_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	work_area.add_theme_constant_override("margin_left", 44)
	work_area.add_theme_constant_override("margin_right", 44)
	work_area.add_theme_constant_override("margin_top", 30)
	work_area.add_theme_constant_override("margin_bottom", 22)
	layout.add_child(work_area)
	var pages_root := Control.new()
	work_area.add_child(pages_root)
	_build_desktop(pages_root)
	_build_shop(_page(pages_root, "shop"))
	_build_staff(_page(pages_root, "staff"))
	_build_expansion(_page(pages_root, "expansion"))
	_build_ledger(_page(pages_root, "ledger"))
	var footer := _panel(layout, DARK, 0, 36, 10)
	status = _label(footer, "", 17, AMBER)
	status.custom_minimum_size.y = 25
	hide()

func open_desktop() -> void:
	_open_page("")
	show()

func _open_page(key: String) -> void:
	screen = key
	for page in pages:
		pages[page].visible = page == key
	title.text = "Kedai Mamak" if key == "" else "Kedai Mamak / " + APPS[key][0]
	desktop.visible = key != ""
	report("")

func report(message: String) -> void:
	status.text = message

func _build_desktop(parent: Control) -> void:
	var home := _page(parent, "")
	home.alignment = BoxContainer.ALIGNMENT_CENTER
	var brand := _label(home, "Sistem Kedai", 54, CREAM)
	brand.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var launchers := _row(home, 18)
	launchers.alignment = BoxContainer.ALIGNMENT_CENTER
	for app in APPS:
		var app_button := _button(launchers, "", false, 218)
		app_button.custom_minimum_size.y = 152
		app_button.pressed.connect(_open_page.bind(app))
		app_buttons[app] = app_button
		var contents := VBoxContainer.new()
		app_button.add_child(contents)
		contents.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		contents.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.alignment = BoxContainer.ALIGNMENT_CENTER
		var icon := Control.new()
		icon.custom_minimum_size.y = 47
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		contents.add_child(icon)
		icon.draw.connect(_draw_icon.bind(icon, app))
		for line in range(2):
			var caption := _label(contents, APPS[app][line], 23 if line == 0 else 16, CREAM)
			caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _draw_icon(icon: Control, app: String) -> void:
	var o := Vector2(icon.size.x / 2.0, 23)
	match app:
		"shop":
			icon.draw_rect(Rect2(o + Vector2(-17,-12), Vector2(34,26)), AMBER, false, 2)
			icon.draw_line(o + Vector2(-17,-5), o + Vector2(17,-5), AMBER, 2)
			icon.draw_line(o + Vector2(0,-12), o + Vector2(0,2), AMBER, 2)
		"staff":
			icon.draw_circle(o + Vector2(0,-10), 6, AMBER, false, 2, true)
			icon.draw_arc(o + Vector2(0,12), 14, PI, TAU, 20, AMBER, 2, true)
			icon.draw_line(o + Vector2(-14,12), o + Vector2(14,12), AMBER, 2)
		"expansion":
			icon.draw_polyline(PackedVector2Array([o+Vector2(-17,13),o+Vector2(-17,-3),o+Vector2(17,-3),o+Vector2(17,13)]),AMBER,2,true)
			icon.draw_polyline(PackedVector2Array([o+Vector2(-20,-3),o+Vector2(-14,-13),o+Vector2(14,-13),o+Vector2(20,-3),o+Vector2(-20,-3)]),AMBER,2,true)
			for x in [-7, 0, 7]:
				icon.draw_line(o+Vector2(x,-13),o+Vector2(x,-3),AMBER,2)
		"ledger":
			icon.draw_rect(Rect2(o + Vector2(-13,-15), Vector2(26,30)), AMBER, false, 2)
			icon.draw_line(o+Vector2(-7,-15),o+Vector2(-7,15),AMBER,2)
			for y in [-7,0,7]:
				icon.draw_line(o+Vector2(-2,y),o+Vector2(8,y),AMBER,2)

func _build_shop(page: VBoxContainer) -> void:
	var split := _row(page, 22)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var catalog := _panel(split, CREAM)
	catalog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	catalog.size_flags_stretch_ratio = 1.65
	var listing := _column(catalog, 12)
	_label(listing, "采购 / Bekalan", 28)
	plate_space = _label(listing, "", 16, MUTED)
	var descriptions := {
		"crate":"%d份 · 需揉" % Service.CRATE_PORTIONS,
		"premade":"%d份 · 免揉" % Service.CRATE_PORTIONS,
		"plates":"+1盘",
	}
	for sku in Service.CATALOG:
		var row := _row(_panel(listing, PAPER, 7, 14, 10), 8)
		var words := _column(row, 2)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var entry: Dictionary = Service.CATALOG[sku]
		_label(words, entry.name, 20)
		_label(words, "%s · %s/%s" % [descriptions[sku],_money(entry.price),entry.unit], 15, MUTED)
		remove_buttons[sku] = _button(row, "−", true, 40)
		remove_buttons[sku].pressed.connect(_change_quantity.bind(sku,false))
		quantities[sku] = _label(row, "0", 19)
		quantities[sku].custom_minimum_size.x = 28
		quantities[sku].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_buttons[sku] = _button(row, "+", true, 40)
		add_buttons[sku].pressed.connect(_change_quantity.bind(sku,true))

	var details := _panel(split, CREAM)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.custom_minimum_size.x = 375
	var order := _column(details, 12)
	_label(order, "购物车 / Troli", 23)
	cart_items = _label(order, "", 17, MUTED)
	cart_items.custom_minimum_size.y = 70
	var total := _row(order)
	_label(total, "合计", 19).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cart_total = _label(total, "", 20)
	cart_balance = _label(order, "", 15, MUTED)
	checkout = _button(order, "结账 BAYAR", true)
	checkout.pressed.connect(func(): command.emit("checkout","",revision))
	_label(order, "在途 / Lori", 20)
	transit = _label(order, "", 16, MUTED)
	transit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _change_quantity(sku: String, increase: bool) -> void:
	command.emit("add" if increase else "remove", sku, 0)

func _build_staff(page: VBoxContainer) -> void:
	var main := _column(_panel(page, CREAM), 18)
	_label(main, "员工 / Pekerja", 28)
	staff_status = _label(main, "", 17, MUTED)
	for role in ["cashier","dishwasher"]:
		var row := _row(_panel(main, PAPER, 7, 18, 15))
		var words := _column(row, 4)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(words, "收银员 · Juruwang" if role == "cashier" else "洗碗工 · Pencuci", 22)
		_label(words, "BAYAR 自动收银" if role == "cashier" else "自动收盘洗盘", 16, MUTED)
		wage_labels[role] = _label(words, "", 16, MUTED)
		hire_buttons[role] = _button(row, "聘用", true, 144)
		hire_buttons[role].pressed.connect(_staff_click.bind(role))

func _staff_click(role: String) -> void:
	command.emit("fire" if hire_buttons[role].get_meta("hired",false) else "hire",role,0)

func _build_expansion(page: VBoxContainer) -> void:
	var main := _column(_panel(page, CREAM), 18)
	_label(main, "扩建 / Perluasan", 28)
	var card := _column(_panel(main, PAPER, 7, 22, 18), 14)
	_label(card, "支街雨棚 · Kanopi", 24)
	awning_status = _label(card, "", 19, MUTED)
	var tables := _row(card, 12)
	for n in [9,10,11]:
		var table := _label(_panel(tables, CREAM, 6, 26, 12), "%02d 桌" % n, 21)
		table.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	buy_awning = _button(card, "", true, 232)
	buy_awning.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	buy_awning.pressed.connect(func(): command.emit("awning","",0))

func _build_ledger(page: VBoxContainer) -> void:
	var panel := _panel(page, CREAM)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var main := _column(panel, 13)
	_label(main, "账本 / Buku kira-kira", 28)
	ledger_wages = _label(main, "", 16, MUTED)
	_ledger_row(main, ["日","营业额","采购","工资","流失","开档","结余"], true)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(scroll)
	ledger_body = _column(scroll, 6)
	ledger_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _ledger_row(parent: Control, cells: Array, header: bool) -> void:
	var row := _row(_panel(parent, GREEN if header else PAPER, 5, 14, 10), 12)
	for cell in cells:
		var entry := _label(row, cell, 18, CREAM if header else INK)
		entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.custom_minimum_size.x = 112

func update_display(service, time: String) -> void:
	clock.text = "第%d天 %s" % [service.day,time]
	balance.text = _money(service.wallet_sen)
	match screen:
		"shop":
			_update_shop(service)
		"staff":
			_update_staff(service)
		"expansion":
			awning_status.text = "已开放 · 09–11桌" if service.awning_open else "未开放 · 解锁 09–11桌"
			buy_awning.text = "已购" if service.awning_open else "购买 " + _money(service.AWNING_PRICE_SEN)
			buy_awning.disabled = service.awning_open
		"ledger":
			_update_ledger(service)

func _update_shop(service) -> void:
	var cart := PackedStringArray()
	var space: int = service.available_plate_space()
	revision = service.cart_revision
	var lorry_left: int = maxi(0, service.MAX_IN_TRANSIT - service.delivery.in_transit())
	plate_space.text = "碗 %d · 盘 %d/%d · 货位 %d/%d" % [service.bowl_stock, service.plate_capacity, service.MAX_PLATE_COUNT, lorry_left, service.MAX_IN_TRANSIT]
	for sku in service.CATALOG:
		var entry: Dictionary = service.CATALOG[sku]
		var count: int = service.cart.get(sku,0)
		quantities[sku].text = str(count)
		remove_buttons[sku].disabled = count == 0
		add_buttons[sku].disabled = count >= (space if sku == "plates" else service.MAX_IN_TRANSIT)
		if count > 0:
			cart.append("%s ×%d" % [entry.name.get_slice(" · ",1),count])
	cart_items.text = "空" if cart.is_empty() else "\n".join(cart)
	var total_sen: int = service.cart_total()
	cart_total.text = _money(total_sen)
	if total_sen > 0:
		var rem_sen: int = service.wallet_sen - total_sen
		cart_balance.text = "余 " + _money(rem_sen) if rem_sen >= 0 else "余额不足 · 差 " + _money(-rem_sen)
		cart_balance.add_theme_color_override("font_color", Color("a33a2c") if rem_sen < 0 else MUTED)
	else:
		cart_balance.text = "送达：后门"
		cart_balance.add_theme_color_override("font_color", MUTED)
	checkout.disabled = cart.is_empty()
	var tracking := PackedStringArray()
	for order in service.delivery.transit_orders():
		var contents := PackedStringArray()
		for sku in order.items:
			contents.append("%s ×%d" % [service.CATALOG[sku].name.get_slice(" · ",1),order.items[sku]])
		tracking.append("#%03d · %s · %ds" % [order.id,"、".join(contents),order.eta])
	transit.text = "无" if tracking.is_empty() else "\n".join(tracking)

func _update_staff(service) -> void:
	var locked: bool = service.day < service.STAFF_UNLOCK_DAY
	staff_status.text = "第%d天解锁" % service.STAFF_UNLOCK_DAY if locked else "今日工资 %s · 收档结算" % _money(service.wages_due())
	for role in hire_buttons:
		var hired: bool = service.staff.hired.has(role)
		hire_buttons[role].set_meta("hired",hired)
		hire_buttons[role].disabled = locked
		hire_buttons[role].text = "解雇" if hired else "聘用"
		wage_labels[role].text = "%s/天 · %s" % [_money(service.STAFF_WAGES[role]),"在岗" if hired else "空缺"]

func _update_ledger(service) -> void:
	ledger_wages.text = "今日工资 " + _money(service.wages_due())
	var records: Array = service.ledger.duplicate()
	records.reverse()
	if not service.closed:
		records.push_front(service.ledger_row())
	if records == ledger_rows:
		return
	ledger_rows = records
	for row in ledger_body.get_children():
		ledger_body.remove_child(row)
		row.queue_free()
	for record in records:
		var today: bool = record.day == service.day and not service.closed
		_ledger_row(ledger_body, ["D%d" % record.day + ("·今" if today else ""),
			_money(record.revenue), _money(record.spend), _money(record.wages),
			"%d" % record.walked_out, _money(record.opening), _money(record.wallet)], false)

func _money(sen: int) -> String:
	return "RM %.2f" % (sen / 100.0)

func _page(parent: Control, key: String) -> VBoxContainer:
	var page := _column(parent, 24)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pages[key] = page
	return page

func _label(parent: Control, wording: String, size: int, tint := INK) -> Label:
	var label := Label.new()
	label.text = wording
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", size)
	parent.add_child(label)
	return label

func _row(parent: Control, gap := 12) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Control, gap: int) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", gap)
	parent.add_child(column)
	return column

func _style(tint: Color, radius: int, horizontal: int, vertical: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(radius)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style

func _panel(parent: Control, tint: Color, radius := 8, horizontal := 22, vertical := 20) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(tint,radius,horizontal,vertical))
	parent.add_child(panel)
	return panel

func _button(parent: Control, wording: String, primary: bool, min_width := 0) -> Button:
	var button := Button.new()
	button.text = wording
	button.custom_minimum_size = Vector2(min_width,42)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	var normal := AMBER if primary else LEAF
	var text_tint := INK if primary else CREAM
	for mode in ["normal","hover","pressed","disabled"]:
		var tint := normal
		match mode:
			"hover": tint = normal.lightened(0.12)
			"pressed": tint = normal.darkened(0.13)
			"disabled": tint = LINE
		button.add_theme_stylebox_override(mode, _style(tint,6,9,7))
		button.add_theme_color_override("font_color" if mode == "normal" else "font_" + mode + "_color", MUTED if mode == "disabled" else text_tint)
	var focus := _style(AMBER,6,0,0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = CREAM if primary else AMBER
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_focus_color", text_tint)
	parent.add_child(button)
	return button
