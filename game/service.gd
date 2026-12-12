extends Node3D

# A business day run by the host: cash box, supplier orders, the dough bowl's
# stock, the BUKA/TUTUP sign, walk-in diners, the order clip, BAYAR and the
# closing count. The host simulates it; guests mirror capture()/apply().
const Diner = preload("res://diner.gd")
const Delivery = preload("res://delivery.gd")
const Layout = preload("res://layout_v3.gd")
const ShopStaff = preload("res://shop_staff.gd")
const PRICE_SEN := 200
const CRATE_PRICE_SEN := 480
const CRATE_PORTIONS := 6
const START_WALLET_SEN := 1000
const MAX_IN_TRANSIT := Delivery.MAX_LOAD
const PLATE_COUNT := 6
const MAX_PLATE_COUNT := 18
const EXTRA_PLATE_PRICE_SEN := 100
const PREMADE_PORTION_PRICE_SEN := 120
const PREMADE_CRATE_PRICE_SEN := PREMADE_PORTION_PRICE_SEN * CRATE_PORTIONS
const STAFF_UNLOCK_DAY := 2
const STAFF_WAGES := {"cashier":300, "dishwasher":250}
const AWNING_PRICE_SEN := 1800
const CATALOG := {
	"crate":{"name":"Tepung roti · 面料箱","unit":"箱","price":CRATE_PRICE_SEN},
	"premade":{"name":"Doh siap · 成品面团箱","unit":"箱","price":PREMADE_CRATE_PRICE_SEN},
	"plates":{"name":"Pinggan · 备份盘子","unit":"个","price":EXTRA_PLATE_PRICE_SEN},
}
const TUTORIAL_GUESTS := 3
const EAT_TIME := 6.0
const PATIENCE_QUEUE := 60.0
const PATIENCE_GREET := 45.0
const PATIENCE_FOOD := 100.0
const TUTORIAL_GAP := 5.0
const TUTORIAL_PAIR_GAP := 3.0
const FIRST_ARRIVAL := 3.0
const PAIR_PERIOD := 48.0
const PAIR_GAP := 4.0
const OPEN_MINUTE := 16*60 + 30
const CLOSING_MINUTE := 22*60
const TILL_SPOT := Layout.TILL_SPOT
const TILL_QUEUE_STEP := Layout.TILL_QUEUE_STEP
const NPC_CASHIER_STATION := -10
const CHANGE_DENOMS := [10, 20, 50, 100, 500, 1000]
const SALE_TIME_LIMIT := 25.0
const DRAWER_CLOSED_Z := -0.04
const DRAWER_OPEN_Z := -0.23
const SLIP_REST_Y := 0.072
const SLIP_POP_Y := 0.145
const SLIP_ANIM_DURATION := 1.6

var shop
var art
var day := 1
var target_guests := TUTORIAL_GUESTS
var open := false
var opened_today := false
var spawned := 0
var next_ticket := 1
var next_uid := 1
var till_turns := 0
var arrival_timer := 0.0
var last_table := 0
# Two people reaching for the sign at once should not flip it straight back.
const SIGN_COOLDOWN := 1.5
var sign_cooldown := 0.0
var wallet_sen := START_WALLET_SEN
var revenue_sen := 0
var spend_sen := 0
var paid_today := 0
var walked_out := 0
var lost_at_open := 0
var bowl_stock := 0
var premade_stock := 0
var plate_stock := PLATE_COUNT
var plate_capacity := PLATE_COUNT
var ordered_plates := 0
var closed := false
var bankrupt := false
var summary := {}
var guests: Array = []
var delivery := Delivery.new()
var staff := ShopStaff.new()
var computer_owner := 0
var computer_session := 0
var cart := {}
var cart_revision := 0
var next_delivery_order := 1
var awning_open := false
var wage_commitments := {}
var wages_sen := 0
var opening_wallet_sen := START_WALLET_SEN
var ledger: Array = []
var ticket: StaticBody3D
var ticket_cards: Array[Node3D] = []
var clipped_orders: Array = []
var till: StaticBody3D
var qr_stand: StaticBody3D
var sign_board: StaticBody3D
var computer: StaticBody3D
var screen_text: Label3D
var receipt: Label3D
var customer_display: Label3D
var drawer_node: Node3D
var receipt_slip_node: Node3D
var qr_led_mat: StandardMaterial3D
var queue_marker_mat: StandardMaterial3D
var active_sale: Dictionary = {}
var drawer_open_amount := 0.0
var drawer_pulse_left := 0.0
var slip_anim_left := 0.0
var qr_flash_left := 0.0
var sale_seq := 0

func build(owner_shop, shop_art, grill: Node3D) -> void:
	shop = owner_shop
	art = shop_art
	add_child(delivery)
	delivery.build(self,art)
	add_child(staff)
	staff.setup(self,shop)
	var green: Material = art.material("31564b")
	var steel: Material = art.material("a2aaa7",0.45,0.36)
	till = art.surface(self,Layout.TILL_POS,Layout.TILL_SIZE,"till")
	till.rotation.y = PI/2
	var charcoal: Material = art.material("333935",0.10,0.43)
	art.box(till,Vector3(0,-0.432,0),Vector3(1.21,0.108,0.59),charcoal)
	art.box(till,Vector3(0,0.03,0),Vector3(1.25,0.846,0.63),green)
	for y in [-0.32,0.37]:
		art.box(till,Vector3(0,y,0.318),Vector3(1.22,0.013,0.006),art.material("c2a36a",0.4,0.40))
	art.sign_text(till,Vector3(0,0.062,0.322),"BAYAR",0.0037,Color("f3e2b9"))
	drawer_node = Node3D.new()
	drawer_node.name = "CashDrawer"
	drawer_node.position = Vector3(0,0.561,DRAWER_CLOSED_Z)
	till.add_child(drawer_node)
	art.box(drawer_node,Vector3.ZERO,Vector3(0.49,0.112,0.34),charcoal)
	art.box(drawer_node,Vector3(0,0,-0.171),Vector3(0.43,0.062,0.006),steel)
	art.box(drawer_node,Vector3(0,0.014,-0.178),Vector3(0.115,0.011,0.015),charcoal)
	# Visible note/coin tray slots inside the drawer when slid open toward staff.
	var tray_div: Material = art.material("222725",0.05,0.6)
	for dx in [-0.15, -0.05, 0.05, 0.15]:
		art.box(drawer_node,Vector3(dx,0.058,-0.02),Vector3(0.012,0.018,0.26),tray_div)
	art.box(drawer_node,Vector3(-0.10,0.060,-0.06),Vector3(0.075,0.008,0.12),art.material("3c77b8")) # RM1 blue
	art.box(drawer_node,Vector3(0.0,0.060,-0.06),Vector3(0.075,0.008,0.12),art.material("3d8f58")) # RM5 green
	art.box(drawer_node,Vector3(0.10,0.060,-0.06),Vector3(0.075,0.008,0.12),art.material("c94a3f")) # RM10 red
	var printer = art.box(till,Vector3(0.427,0.578,0.024),Vector3(0.155,0.129,0.183),charcoal)
	art.box(printer,Vector3(0,0.065,-0.031),Vector3(0.102,0.004,0.013),steel)
	receipt_slip_node = Node3D.new()
	receipt_slip_node.name = "ReceiptSlip"
	receipt_slip_node.position = Vector3(0,SLIP_REST_Y,-0.029)
	receipt_slip_node.rotation.x = -0.20
	printer.add_child(receipt_slip_node)
	var slip_paper := StandardMaterial3D.new()
	slip_paper.albedo_color = Color("f4ecd6")
	slip_paper.roughness = 0.85
	art.box(receipt_slip_node,Vector3(0,0.032,0),Vector3(0.084,0.078,0.002),slip_paper)
	var ink_bar: Material = art.material("353835",0.0,0.9)
	for ly in [0.056, 0.044, 0.032, 0.018]:
		art.box(receipt_slip_node,Vector3(0,ly,-0.002),Vector3(0.060,0.004,0.001),ink_bar)
	receipt_slip_node.scale = Vector3(1.0, 0.28, 1.0)
	art.box(till,Vector3(0,0.49,0),Vector3(1.30,0.045,0.70),steel)
	art.box(till,Vector3(0,0.626,0.05),Vector3(0.145,0.025,0.13),charcoal)
	art.box(till,Vector3(0,0.64,0),Vector3(0.065,0.22,0.07),steel)
	var display = art.box(till,Vector3(0,0.83,0),Vector3(0.54,0.34,0.055),green)
	var screen_hit := CollisionShape3D.new()
	var screen_box := BoxShape3D.new()
	screen_box.size = Vector3(0.54,0.34,0.08)
	screen_hit.shape = screen_box
	till.add_child(screen_hit)
	screen_hit.position = display.position
	art.sign_text(display,Vector3(0,0.085,0.032),"BAYAR",0.00105,Color("fbe7ba"))
	customer_display = art.sign_text(display,Vector3(0,-0.035,0.032),"SELAMAT DATANG",0.00072,Color("a9f0c0"))
	customer_display.shaded = false
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = Color("142a24")
	screen_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var screen = art.box(display,Vector3(0,0,-0.032),Vector3(0.49,0.29,0.012),screen_mat)
	receipt = art.sign_text(screen,Vector3(0,0,-0.008),"POS BAYAR",0.00046,Color("d8f3dc"))
	receipt.rotation.y = PI
	receipt.shaded = false
	receipt.double_sided = false
	var keypad = art.box(till,Vector3(0,0.529,-0.254),Vector3(0.36,0.038,0.151),charcoal)
	for row in range(3):
		for col in range(8):
			var key_tint: Material = green if col == 7 else steel
			art.box(keypad,Vector3(-0.145+col*0.041,0.021,-0.046+row*0.043),Vector3(0.032,0.012,0.029),key_tint)
	_build_qr_stand(charcoal)
	_build_queue_marker()
	_build_ticket_rail(grill,steel,green)
	_build_sign(steel)
	_build_computer(steel)
	refresh()

func _build_qr_stand(charcoal: Material) -> void:
	# DuitNow-style e-wallet QR stand on the till countertop, clear of the centre display.
	qr_stand = art.surface(till,Vector3(-0.44,0.61,0.12),Vector3(0.18,0.24,0.14),"qr_stand")
	var pink: Material = art.material("d12b6b",0.05,0.38)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("f8f5ef")
	white.roughness = 0.45
	var black := StandardMaterial3D.new()
	black.albedo_color = Color("181c1a")
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	art.box(qr_stand,Vector3(0,-0.092,0),Vector3(0.15,0.018,0.10),charcoal)
	var plaque = art.box(qr_stand,Vector3(0,0.01,0),Vector3(0.135,0.185,0.014),pink)
	plaque.rotation.x = -0.14
	for side in [-1, 1]:
		var face_z: float = side * 0.008
		art.box(plaque,Vector3(0,-0.012,face_z),Vector3(0.108,0.118,0.002),white)
		var hdr: Label3D = art.sign_text(plaque,Vector3(0,0.068,face_z + side*0.002),"QR PAY",0.00042,Color("fff7e6"))
		hdr.rotation.y = PI if side < 0 else 0.0
		hdr.shaded = false
		hdr.double_sided = false
		# Deterministic 5x5 QR finder/data squares.
		var pattern := [
			[1,1,0,1,1],
			[1,0,1,0,1],
			[0,1,1,1,0],
			[1,0,0,1,1],
			[1,1,1,0,1],
		]
		for r in range(5):
			for c in range(5):
				if pattern[r][c] == 1:
					var qx := -0.036 + c * 0.018
					var qy := 0.024 - r * 0.018
					art.box(plaque,Vector3(qx,qy,face_z + side*0.0018),Vector3(0.014,0.014,0.001),black)
	qr_led_mat = StandardMaterial3D.new()
	qr_led_mat.albedo_color = Color("2b5248")
	qr_led_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	art.box(plaque,Vector3(0,0.095,0),Vector3(0.125,0.012,0.016),qr_led_mat)

func _build_queue_marker() -> void:
	# Non-colliding floor marker at the front of the BAYAR queue + subtle lane spots behind.
	var marker := Node3D.new()
	marker.name = "TillQueueMarker"
	marker.position = Vector3(TILL_SPOT.x, 0.011, TILL_SPOT.z)
	add_child(marker)
	var mat_base := StandardMaterial3D.new()
	mat_base.albedo_color = Color("1b3d34")
	mat_base.roughness = 0.78
	art.box(marker,Vector3.ZERO,Vector3(0.76,0.004,0.76),mat_base)
	queue_marker_mat = StandardMaterial3D.new()
	queue_marker_mat.albedo_color = Color("d8b25c")
	queue_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Front bar facing till (-X edge) and side trim.
	art.box(marker,Vector3(-0.35,0.0025,0),Vector3(0.06,0.003,0.76),queue_marker_mat)
	for side in [-1, 1]:
		art.box(marker,Vector3(0,0.0025,side*0.365),Vector3(0.76,0.003,0.03),queue_marker_mat)
	var floor_lbl: Label3D = art.sign_text(marker,Vector3(0.04,0.006,0),"BAYAR\n排队首格",0.00145,Color("f7ecd0"))
	floor_lbl.rotation = Vector3(-PI/2, -PI/2, 0)
	floor_lbl.shaded = false
	var step_mat := StandardMaterial3D.new()
	step_mat.albedo_color = Color("b6995a")
	step_mat.roughness = 0.7
	for idx in [1, 2]:
		var offset: Vector3 = TILL_QUEUE_STEP * idx
		art.box(marker,Vector3(offset.x,0.001,offset.z),Vector3(0.46,0.003,0.045),step_mat)

func _build_ticket_rail(grill: Node3D, steel: Material, green: Material) -> void:
	var width := 1.96
	ticket = art.surface(grill,Vector3(0,0.91,-0.50),Vector3(width,0.23,0.04),"ticket")
	for side in [-1,1]:
		art.box(ticket,Vector3(side*0.96,-0.17,0),Vector3(0.025,0.54,0.03),steel)
	art.box(ticket,Vector3(0,0.103,0),Vector3(width,0.036,0.031),green)
	var title = art.box(ticket,Vector3(0,0.152,0),Vector3(0.28,0.075,0.029),green)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("e6dcc2")
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var count := Layout.TABLES.size()
	var pitch := width/count
	for i in range(count):
		var x := width*0.5 - pitch*(i+0.5)
		var card := Node3D.new()
		ticket.add_child(card)
		card.position.x = x
		ticket_cards.append(card)
		art.box(card,Vector3(0,-0.008,0),Vector3(pitch-0.022,0.19,0.008),paper).name = "Paper"
		art.box(ticket,Vector3(x,0.092,0),Vector3(0.058,0.047,0.042),steel)
		_ticket_label(card,Vector3(0,-0.018,0),"",Color("332e28")).name = "Ink"
		_ticket_label(card,Vector3(0,-0.018,0),"",Color("332e28"),true).name = "BackInk"
	for back in [false,true]:
		_ticket_label(title,Vector3.ZERO,"PESANAN",Color("f5ead1"),back)

func _ticket_label(parent: Node3D, at: Vector3, wording: String, color: Color, back := false) -> Label3D:
	at.z += -0.022 if back else 0.022
	var ink: Label3D = art.sign_text(parent,at,wording,0.00055,color)
	ink.rotation.y = PI if back else 0.0
	ink.double_sided = false
	ink.shaded = false
	return ink

func _build_sign(steel: Material) -> void:
	# Hangs at the main-street entrance near the till: read from the street,
	# flipped by whoever stands behind BAYAR.
	sign_board = art.surface(self,Layout.SIGN_POS,Vector3(0.50,0.28,0.05),"sign")
	for x in [-0.17,0.17]:
		art.box(sign_board,Vector3(x,0.58,0),Vector3(0.008,0.88,0.008),steel)
	art.box(sign_board,Vector3.ZERO,Vector3(0.50,0.28,0.03),art.material("efe3c4"))
	for side in [1,-1]:
		var word: Label3D = art.sign_text(sign_board,Vector3(0,0,side*0.017),"TUTUP",0.0024,Color("a33a2c"))
		word.name = "Front" if side > 0 else "Back"
		word.rotation.y = 0.0 if side > 0 else PI

func _build_computer(steel: Material) -> void:
	# Supplier terminal on a small desk in the back corner of the kitchen.
	var desk_base := Vector3(-3.9,0,-2.72)
	var wood: Material = art.worktop(Vector2(0.5,0.5),0.0,0.52,0.59)
	art.box(self,desk_base+Vector3(0,0.73,0),Vector3(0.90,0.04,0.56),wood)
	for x in [-0.41,0.41]:
		for z in [-0.24,0.24]:
			art.box(self,desk_base+Vector3(x,0.355,z),Vector3(0.04,0.71,0.04),steel)
	computer = art.surface(self,desk_base+Vector3(0,1.02,-0.02),Vector3(0.66,0.56,0.40),"computer")
	var shell: Material = art.material("2c3133",0.2,0.4)
	art.box(computer,Vector3(0,0.04,-0.08),Vector3(0.56,0.36,0.04),shell)
	art.box(computer,Vector3(0,0.04,-0.058),Vector3(0.52,0.32,0.006),art.material("16322d",0.0,0.25))
	art.box(computer,Vector3(0,-0.19,-0.10),Vector3(0.05,0.12,0.05),shell)
	art.box(computer,Vector3(0,-0.259,-0.094),Vector3(0.195,0.021,0.121),shell)
	var keys = art.box(computer,Vector3(0,-0.255,0.10),Vector3(0.38,0.018,0.133),shell)
	var key_top: Material = art.material("68706b",0,0.55)
	for row in range(4):
		for col in range(12):
			art.box(keys,Vector3(-.158+col*.029,0.011,-.044+row*.028),Vector3(.024,.008,.021),key_top)
	art.box(computer,Vector3(0.261,-0.244,0.097),Vector3(.054,.036,.09),shell)
	screen_text = art.sign_text(computer,Vector3(0,0.04,-0.053),"",0.00050,Color("bfeac8"))

func announce(message: String) -> void:
	shop.announce(message)

# ---- simulation (host only) ----

func tick(dt: float) -> void:
	sign_cooldown = maxf(0.0,sign_cooldown-dt)
	if bankrupt or closed:
		return
	delivery.tick(dt)
	if open and day > 1 and past_closing():
		open = false
		announce("22:00 到了，招牌翻到 TUTUP。店里的客人照常服务。")
	if open:
		_arrivals(dt)
	for g in guests.duplicate():
		_tick_guest(g,dt)
	_tick_staff(dt)
	_tick_sale(dt)
	advance_till_visuals(dt)
	if out_of_business():
		_pay_wages()
		bankrupt = true
		open = false
		active_sale = {}
		computer_owner = 0
		summary = _summary()
		announce("店铺经营结束。")
	elif opened_today and not open and guests.is_empty():
		_close_day()
	refresh()

func _tick_sale(dt: float) -> void:
	if active_sale.is_empty():
		return
	var g = guest_by_uid(int(active_sale.get("guest_uid", 0)))
	if g == null or g.stage != Diner.Stage.PAYMENT or g.paid:
		active_sale = {}
		return
	var limit := float(active_sale.get("time_limit", 0.0))
	if active_sale.get("method", "") == "cash" and limit > 0.0:
		active_sale.elapsed = float(active_sale.get("elapsed", 0.0)) + dt
		if active_sale.elapsed >= limit:
			var owner_station: int = int(active_sale.get("station", 1))
			active_sale = {}
			shop.tell_station(owner_station, "找零超时，本次收银已取消，请重新按 E 开始。")
			shop.save_now = true

func advance_till_visuals(dt: float) -> void:
	if drawer_pulse_left > 0.0:
		drawer_pulse_left = maxf(0.0, drawer_pulse_left - dt)
	if slip_anim_left > 0.0:
		slip_anim_left = maxf(0.0, slip_anim_left - dt)
	if qr_flash_left > 0.0:
		qr_flash_left = maxf(0.0, qr_flash_left - dt)
	var cash_open: bool = (not active_sale.is_empty() and str(active_sale.get("method", "")) == "cash") or drawer_pulse_left > 0.0
	var target_open := 1.0 if cash_open else 0.0
	var rate := 8.0 if target_open > drawer_open_amount else 6.5
	drawer_open_amount = move_toward(drawer_open_amount, target_open, dt * rate)
	if drawer_node:
		drawer_node.position.z = lerpf(DRAWER_CLOSED_Z, DRAWER_OPEN_Z, drawer_open_amount)
	if receipt_slip_node:
		if slip_anim_left > 0.0:
			var progress := 1.0 - slip_anim_left / SLIP_ANIM_DURATION
			var lift := 1.0
			if progress < 0.22:
				lift = progress / 0.22
			elif progress > 0.75:
				lift = maxf(0.0, (1.0 - progress) / 0.25)
			receipt_slip_node.position.y = lerpf(SLIP_REST_Y, SLIP_POP_Y, lift)
			receipt_slip_node.scale.y = lerpf(0.28, 1.0, lift)
		else:
			receipt_slip_node.position.y = SLIP_REST_Y
			receipt_slip_node.scale.y = 0.28
	if qr_led_mat:
		if qr_flash_left > 0.0:
			qr_led_mat.albedo_color = Color("3be86c")
		elif not active_sale.is_empty() and str(active_sale.get("method", "")) == "ewallet":
			qr_led_mat.albedo_color = Color("ff4f9a")
		else:
			qr_led_mat.albedo_color = Color("2b5248")
	if queue_marker_mat:
		queue_marker_mat.albedo_color = Color("5fe086") if _paying_guest() != null else Color("d8b25c")

func past_closing() -> bool:
	var minute: float = art.daylight.minutes
	return minute >= CLOSING_MINUTE or minute < 6*60

func tutorial_complete() -> bool:
	if day > 1:
		return true
	if paid_today < TUTORIAL_GUESTS:
		return false
	# New tutorial meals always leave a dirty plate. Legacy shifts could
	# serve all three bare, leaving nothing available to wash.
	return shop.dishwash.washed > 0 or (not shop.dishwash.has_plate and shop.dirty_plate_count() == 0)

func _arrivals(dt: float) -> void:
	arrival_timer += dt
	if day == 1:
		if spawned >= target_guests:
			return
		# One solo order, then a pair. Include both walks to the table so
		# the last guest is ready to order while the second roti cooks.
		if spawned == 1:
			if not guests.is_empty() and guests[0].stage < Diner.Stage.EATING:
				arrival_timer = 0.0
				return
			if arrival_timer < TUTORIAL_GAP:
				return
		elif spawned == 2 and arrival_timer < TUTORIAL_PAIR_GAP:
			return
		_spawn()
		if spawned >= target_guests:
			open = false
			announce("今天的教学客人都进门了，招牌已翻到 TUTUP。送走店里的客人就收档。")
	else:
		var gap := PAIR_GAP if spawned % 2 else PAIR_PERIOD - PAIR_GAP
		if arrival_timer < (FIRST_ARRIVAL if spawned == 0 else gap):
			return
		# One queue per door. The other entrance can still admit a guest.
		for g in guests:
			if g.stage == Diner.Stage.QUEUE and g.entry == _next_entry():
				return
		_spawn()

func _next_entry() -> String:
	return "main" if spawned % 2 == 0 else "side"

func _spawn() -> void:
	var g = _make_guest(next_uid)
	next_uid += 1
	g.number = next_ticket
	next_ticket += 1
	var entry_key := _next_entry()
	var entry_spec: Dictionary = Layout.ENTRIES[entry_key]
	g.entry = entry_key
	g.position = entry_spec.spawn
	g.path = entry_spec.path.duplicate()
	g.stage = Diner.Stage.QUEUE
	spawned += 1
	arrival_timer = 0.0

func _make_guest(uid: int):
	var g := Diner.new()
	g.uid = uid
	add_child(g)
	g.build(art)
	guests.append(g)
	return g

func free_table() -> int:
	var numbers := active_tables()
	for offset in range(numbers.size()):
		var number := numbers[(last_table + offset) % numbers.size()]
		if table_free(number):
			return number
	return 0

func table_free(number: int) -> bool:
	if table_locked(number) or not Layout.TABLES.has(number):
		return false
	for g in guests:
		if g.table == number and g.stage >= Diner.Stage.ARRIVING and g.stage <= Diner.Stage.EATING:
			return false
	return shop.table_dishes(number).is_empty()

func patience_enabled() -> bool:
	return day >= 2

func stage_patience(g) -> float:
	if not patience_enabled():
		return 0.0
	match g.stage:
		Diner.Stage.QUEUE:
			return PATIENCE_QUEUE if g.path.is_empty() else 0.0
		Diner.Stage.GREETING:
			return PATIENCE_GREET
		Diner.Stage.HEARD, Diner.Stage.CARRY_NOTE, Diner.Stage.COOKING:
			return PATIENCE_FOOD
	return 0.0

func _walk_out(g) -> void:
	var old_table: int = g.table
	walked_out += 1
	g.table = 0
	g.patience = 0.0
	g.patience_limit = 0.0
	g.stage = Diner.Stage.LEAVING
	g.path = Layout.walkout_path(old_table, g.entry)
	g.settle(g.rotation.y)
	if old_table > 0:
		announce("#%03d（%02d 桌）等太久走了。" % [g.number, old_table])
	else:
		announce("#%03d 在门口等太久走了。" % g.number)

func _tick_guest(g, dt: float) -> void:
	match g.stage:
		Diner.Stage.QUEUE:
			if g.walk(dt):
				var number := free_table()
				if number:
					g.table = number
					last_table = number
					g.path = Layout.TABLES[number].to_seat.duplicate()
					g.patience = 0.0
					g.patience_limit = 0.0
					g.stage = Diner.Stage.ARRIVING
				else:
					var wait_yaw: float = Layout.ENTRIES.get(g.entry, Layout.ENTRIES.main).wait_yaw
					g.settle(wait_yaw)
		Diner.Stage.ARRIVING:
			if g.walk(dt):
				g.stage = Diner.Stage.GREETING
				g.patience = 0.0
				g.patience_limit = stage_patience(g)
				g.settle(Layout.TABLES[g.table].seat_yaw)
		Diner.Stage.EATING:
			g.eating_time += dt
			if g.eating_time >= EAT_TIME:
				shop.finish_meal(g.served_id)
				g.served_id = 0
				till_turns += 1
				g.till_turn = till_turns
				g.stage = Diner.Stage.WALK_TO_TILL
				g.path = Layout.path_to_till(g.table, _till_spot(g))
				g.settle(g.rotation.y)
		Diner.Stage.WALK_TO_TILL:
			if g.walk(dt):
				g.stage = Diner.Stage.PAYMENT
				g.settle(_till_yaw(g))
		Diner.Stage.PAYMENT:
			var spot := _till_spot(g)
			if not g.position.is_equal_approx(spot):
				g.path = [spot]
				if g.walk(dt):
					g.settle(_till_yaw(g))
			else:
				var want_yaw := _till_yaw(g)
				if absf(angle_difference(g.rotation.y, want_yaw)) > 0.02:
					g.settle(want_yaw)
		Diner.Stage.LEAVING:
			g.tick_thanks(dt)
			if g.walk(dt):
				guests.erase(g)
				g.queue_free()
				return
	g.tick_thanks(dt)
	var limit := stage_patience(g)
	g.patience_limit = limit
	if limit > 0.0:
		g.patience += dt
		if g.patience >= limit:
			_walk_out(g)
			return
	else:
		g.patience = 0.0
	g.update_mood()

func _till_rank(g) -> int:
	var rank := 0
	for other in guests:
		if other != g and other.stage in [Diner.Stage.WALK_TO_TILL, Diner.Stage.PAYMENT] and other.till_turn < g.till_turn:
			rank += 1
	return rank

func _till_spot(g) -> Vector3:
	return TILL_SPOT + TILL_QUEUE_STEP*_till_rank(g)

func _till_yaw(g) -> float:
	return -PI/2 if _till_rank(g) == 0 else 0.0

func till_queue() -> Array:
	var list := []
	for g in guests:
		if g.stage in [Diner.Stage.WALK_TO_TILL, Diner.Stage.PAYMENT]:
			list.append(g)
	list.sort_custom(func(a, b): return a.till_turn < b.till_turn)
	return list

func till_waiting_guests() -> Array:
	var list := []
	for g in guests:
		if g.stage == Diner.Stage.PAYMENT:
			list.append(g)
	list.sort_custom(func(a, b): return a.till_turn < b.till_turn)
	return list

func waiting_at_till_count() -> int:
	return till_waiting_guests().size()

func _close_day() -> void:
	if closed or bankrupt or not tutorial_complete():
		return
	closed = true
	open = false
	active_sale = {}
	computer_owner = 0
	_pay_wages()
	if not past_closing():
		art.daylight.set_minutes(CLOSING_MINUTE)
	summary = _summary()
	ledger.append(ledger_row())
	announce("第 %d 天收档。" % day)

func _pay_wages() -> void:
	wages_sen = wages_due()
	wallet_sen -= wages_sen
	wage_commitments.clear()

func _has_supply() -> bool:
	if bowl_stock > 0 or premade_stock > 0:
		return true
	for order in delivery.transit_orders():
		if order.items.has("crate") or order.items.has("premade"):
			return true
	return shop.has_food_or_stock()

func _spend_error(cost: int, buying_food := false) -> String:
	var available := wallet_sen - wages_due() - cost
	if available < 0:
		return "预留今日工资后余额不够。" if wages_due() else "钱箱余额不够。"
	if buying_food or available >= CRATE_PRICE_SEN:
		return ""
	# Receivables count toward the next restock, never today's payroll.
	for g in guests:
		if g.owes_money():
			available += PRICE_SEN
	if available < CRATE_PRICE_SEN and not _has_supply():
		return "请预留 RM %.2f 补面料，或先订面料箱。" % (CRATE_PRICE_SEN/100.0)
	return ""

func out_of_business() -> bool:
	if wallet_sen - wages_due() >= CRATE_PRICE_SEN:
		return false
	for g in guests:
		if g.owes_money():
			return false
	return not _has_supply()

func _summary() -> Dictionary:
	var crates: int = shop.crate_portions()
	var table_dirty := 0
	for number in active_tables():
		table_dirty += shop.table_dishes(number).size()
	return {"day":day,"served":paid_today,"walked_out":walked_out,"revenue":revenue_sen,"spend":spend_sen,"wallet":wallet_sen,
		"bowl":bowl_stock,"crate_portions":crates,"transit":delivery.in_transit(),"lost":shop.lost-lost_at_open,
		"leftovers":shop.leftover_food(),"dirty":table_dirty,
		"clean_plates":plate_stock,"racked":shop.dishwash.racked,"dirty_plates":shop.dirty_plate_count(),"wages":wages_sen}

func start_next_day() -> void:
	if not closed or bankrupt or not tutorial_complete():
		return
	day += 1
	closed = false
	open = false
	opened_today = false
	spawned = 0
	last_table = 0
	arrival_timer = 0.0
	revenue_sen = 0
	spend_sen = 0
	wages_sen = 0
	wage_commitments.clear()
	for role in staff.hired.keys():
		if _spend_error(STAFF_WAGES[role]) == "":
			wage_commitments[role] = true
		else:
			staff.set_hired(role, false)
	opening_wallet_sen = wallet_sen
	paid_today = 0
	walked_out = 0
	lost_at_open = shop.lost
	active_sale = {}
	drawer_pulse_left = 0.0
	slip_anim_left = 0.0
	qr_flash_left = 0.0
	summary = {}
	art.daylight.set_minutes(OPEN_MINUTE)
	refresh()

# ---- kitchen computer (host only) ----

func open_computer(station: int) -> bool:
	if station <= 0 or computer_owner != 0 or closed or bankrupt:
		return false
	computer_owner = station
	computer_session += 1
	return true

func release_computer(station: int) -> void:
	if computer_owner == station:
		computer_owner = 0

func computer_action(station: int, session: int, action: String, key: String, value: int) -> String:
	if computer_owner == 0 or station != computer_owner or session != computer_session or closed or bankrupt:
		return ""
	match action:
		"close":
			release_computer(station)
		"add", "remove":
			return _change_cart(key, 1 if action == "add" else -1)
		"checkout":
			return _checkout(value)
		"hire", "fire":
			return _set_staff(key, action == "hire")
		"awning":
			return _buy_awning()
	return ""

func cart_total() -> int:
	var total := 0
	for sku in CATALOG:
		total += cart.get(sku, 0) * CATALOG[sku].price
	return total

func available_plate_space() -> int:
	return MAX_PLATE_COUNT - plate_capacity - ordered_plates

func _change_cart(sku: String, delta: int) -> String:
	if not CATALOG.has(sku):
		return ""
	var before: int = cart.get(sku, 0)
	var quantity := clampi(before + delta, 0, available_plate_space() if sku == "plates" else MAX_IN_TRANSIT)
	if quantity == before:
		return "已达到订购上限。" if delta > 0 else ""
	if quantity > 0:
		cart[sku] = quantity
	else:
		cart.erase(sku)
	cart_revision += 1
	return ""

func _checkout(revision: int) -> String:
	if revision != cart_revision or cart.is_empty():
		return "购物车已更新。"
	var packages := []
	for sku in ["crate", "premade"]:
		for i in range(cart.get(sku, 0)):
			packages.append({"sku":sku, "units":1, "order":next_delivery_order})
	var extra: int = cart.get("plates", 0)
	if extra > 0:
		if extra > available_plate_space():
			return "盘架最多容纳 %d 个盘子。" % MAX_PLATE_COUNT
		packages.append({"sku":"plates", "units":extra, "order":next_delivery_order})
	if packages.size() + delivery.in_transit() > MAX_IN_TRANSIT:
		return "货车最多装 %d 箱。请减少数量或等送到后再结账。" % MAX_IN_TRANSIT
	var total := cart_total()
	var reason := _spend_error(total, cart.has("crate") or cart.has("premade"))
	if reason != "":
		return reason
	wallet_sen -= total
	spend_sen += total
	ordered_plates += extra
	delivery.order(packages)
	next_delivery_order += 1
	cart.clear()
	cart_revision += 1
	refresh()
	return "订单已付款 · RM %.2f · abang 将送到后门" % (total / 100.0)

func drop_supply(spot: Vector3, package: Dictionary) -> void:
	var item: String = package.sku
	var units: int = package.units if item == "plates" else CRATE_PORTIONS
	shop.drop_supply(spot, item, units)

func add_plate_delivery(count: int) -> String:
	ordered_plates -= count
	plate_capacity += count
	plate_stock += count
	refresh()
	return "已补入 %d 个新盘子 · 盘架容量 %d" % [count,plate_capacity]

func wages_due() -> int:
	var total := 0
	for role in wage_commitments:
		total += STAFF_WAGES[role]
	return total

func _set_staff(role: String, hire: bool) -> String:
	if not STAFF_WAGES.has(role) or day < STAFF_UNLOCK_DAY or staff.hired.has(role) == hire:
		return ""
	if hire:
		var new_wage: int = 0 if wage_commitments.has(role) else STAFF_WAGES[role]
		var reason := _spend_error(new_wage)
		if reason != "":
			return reason
		wage_commitments[role] = true
	staff.set_hired(role, hire)
	return "已聘用 · 工资收档结算" if hire else "已解雇 · 今天的工资仍会结算"

func _tick_staff(dt: float) -> void:
	staff.tick(dt)

func _buy_awning() -> String:
	if awning_open:
		return ""
	var reason := _spend_error(AWNING_PRICE_SEN)
	if reason != "":
		return reason
	wallet_sen -= AWNING_PRICE_SEN
	spend_sen += AWNING_PRICE_SEN
	_apply_awning(true)
	return "雨棚已开放 · 09–11 桌现在可以接客"

func _apply_awning(unlocked: bool) -> void:
	if unlocked == awning_open:
		return
	awning_open = unlocked
	for number in Layout.TABLES:
		if Layout.is_locked_table(number):
			art.show_expansion_table(shop.tables[number], unlocked)

func active_tables() -> Array[int]:
	return Layout.active_table_numbers(awning_open)

func table_locked(number: int) -> bool:
	return not awning_open and Layout.is_locked_table(number)

func ledger_row() -> Dictionary:
	return {"day":day, "revenue":revenue_sen, "spend":spend_sen, "wages":wages_sen,
		"walked_out":walked_out, "opening":opening_wallet_sen, "wallet":wallet_sen}

# ---- player actions (run on the host for whichever station acted) ----

func toggle_sign() -> String:
	if closed:
		return ""
	if sign_cooldown > 0.0:
		return "挂牌刚被翻过（现在是 %s）。" % ("BUKA" if open else "TUTUP")
	sign_cooldown = SIGN_COOLDOWN
	if open:
		open = false
		refresh()
		if day == 1 and spawned < TUTORIAL_GUESTS:
			return "教学暂停 · 翻回 BUKA 继续接客"
		return "招牌翻到 TUTUP：不再接新客，店里的客人照常服务。"
	if day > 1 and past_closing():
		return "已过 22:00，今天不再开门。"
	if day == 1 and spawned >= target_guests:
		return "今天的教学客人已经到齐。"
	open = true
	opened_today = true
	arrival_timer = 0.0
	refresh()
	if bowl_stock <= 0 and shop.crate_portions() <= 0:
		return "招牌翻到 BUKA。面料碗还是空的，记得进货。"
	return "招牌翻到 BUKA，开门迎客！"

func guest_by_uid(uid: int):
	for g in guests:
		if g.uid == uid:
			return g
	return null

func guest_at_table(number: int):
	for g in guests:
		if g.table == number and g.seated():
			return g
	return null

func take_order(g) -> String:
	if g == null:
		return ""
	match g.stage:
		Diner.Stage.GREETING:
			g.stage = Diner.Stage.HEARD
			g.patience = 0.0
			g.patience_limit = stage_patience(g)
			g.update_mood()
			return "客人：「Roti kosong satu.」　按 E 抄到 %02d 桌纸单。" % g.table
		Diner.Stage.HEARD:
			g.stage = Diner.Stage.CARRY_NOTE
			return "已记单 #%03d。把纸单带到铁板后沿的绿色单夹，按 E 夹好。" % g.number
		Diner.Stage.QUEUE:
			return "客人：「Ada meja kosong?」 · 收走空盘的桌子才可入座。"
	return _guest_line(g)

func read_ticket() -> String:
	var clipped := false
	for g in guests:
		if g.stage == Diner.Stage.CARRY_NOTE:
			g.stage = Diner.Stage.COOKING
			clipped_orders.append(g.uid)
			clipped = true
	refresh()
	var lines := PackedStringArray()
	for uid in clipped_orders:
		var g = guest_by_uid(uid)
		lines.append("#%03d · %02d 桌 · roti kosong ×1" % [g.number,g.table])
	if lines.is_empty():
		return "单夹是空的。"
	return ("已夹单 · " if clipped else "") + "　".join(lines)

func notes_to_clip() -> bool:
	for g in guests:
		if g.stage == Diner.Stage.CARRY_NOTE:
			return true
	return false

func accept_meal(table_number: int, dish: StaticBody3D) -> bool:
	for g in guests:
		if g.table == table_number and g.stage == Diner.Stage.COOKING:
			g.served_id = dish.get_meta("id")
			g.eating_time = 0.0
			g.patience = 0.0
			g.patience_limit = 0.0
			g.stage = Diner.Stage.EATING
			g.update_mood()
			dish.set_meta("eating",true)
			refresh()
			return true
	return false

func refuse_meal_reason(table_number: int) -> String:
	if table_locked(table_number):
		return "%02d 桌属于雨棚扩建区，暂未开放。" % table_number
	var g = guest_at_table(table_number)
	if g == null:
		return "%02d 桌没有等餐的客人。" % table_number
	if g.stage < Diner.Stage.COOKING:
		return "%02d 桌的单还没夹到铁板旁。" % table_number
	return "%02d 桌已经上过餐。" % table_number

func at_register(viewpoint: Vector3) -> bool:
	var p := till.to_local(viewpoint)
	return p.z < -0.35 and absf(p.x) <= 0.95

func _paying_guest():
	for g in guests:
		if g.stage == Diner.Stage.PAYMENT and not g.paid and _till_rank(g) == 0 and g.position.is_equal_approx(_till_spot(g)):
			return g
	return null

# ---- cashier / POS logic (host-authoritative; callable by players or NPC staff) ----

func payment_plan_for(g) -> Dictionary:
	var total_sen := PRICE_SEN
	var items := [{"name": "Roti kosong", "qty": 1, "unit_sen": PRICE_SEN}]
	# Deterministic mix of cash and e-wallet decided by host from guest ticket number:
	# odd tickets (#001, #003, ...) pay cash; even tickets (#002, #004, ...) pay e-wallet.
	var method := "ewallet" if (g.number % 2 == 0) else "cash"
	var tendered_sen := total_sen
	if method == "cash":
		var cash_index := int(maxi(0, g.number - 1) / 2)
		var tenders := [500, 1000, 250, 300, 220, 550]
		tendered_sen = tenders[cash_index % tenders.size()]
		if tendered_sen < total_sen:
			tendered_sen = int(ceili(float(total_sen) / 500.0)) * 500
	return {
		"items": items,
		"total_sen": total_sen,
		"method": method,
		"tendered_sen": tendered_sen,
		"change_due_sen": maxi(0, tendered_sen - total_sen),
	}

static func make_change_denoms(amount_sen: int) -> Array[int]:
	var result: Array[int] = []
	var rem := amount_sen
	for i in range(CHANGE_DENOMS.size() - 1, -1, -1):
		var denom: int = CHANGE_DENOMS[i]
		while rem >= denom:
			result.append(denom)
			rem -= denom
	return result

func is_sale_active() -> bool:
	return not active_sale.is_empty()

func sale_owner_station() -> int:
	return int(active_sale.get("station", 0)) if not active_sale.is_empty() else 0

func sale_owner_label(station: int) -> String:
	if station == NPC_CASHIER_STATION or station <= 0:
		return "收银员"
	return "%d 号工位" % station

func is_till_busy_for(station: int) -> bool:
	return not active_sale.is_empty() and int(active_sale.get("station", 0)) != station

func _change_feedback(given_sen: int, due_sen: int) -> String:
	var diff := given_sen - due_sen
	if diff < 0:
		return "还差 RM %.2f" % (-diff / 100.0)
	if diff > 0:
		return "多找了 RM %.2f · 请撤回或清零" % (diff / 100.0)
	return "找零正好 · 按 E / 点击确认结账"

func start_sale(station := 1, viewpoint := Vector3.INF) -> Dictionary:
	if viewpoint != Vector3.INF and not at_register(viewpoint):
		return {"ok": false, "reason": "wrong_side", "message": ""}
	if closed or bankrupt:
		return {"ok": false, "reason": "closed", "message": ""}
	if is_sale_active():
		if sale_owner_station() != station:
			var owner := sale_owner_station()
			var who := "%d 号工位" % owner if owner > 0 else "收银员"
			return {"ok": false, "reason": "busy", "message": "收银中（%s正在结账）。" % who}
		return {"ok": true, "sale": active_sale.duplicate(true), "message": ""}
	var g = _paying_guest()
	if g == null:
		return {"ok": false, "reason": "no_guest", "message": "柜台暂无待结单据。"}
	var plan := payment_plan_for(g)
	var is_cash: bool = plan.method == "cash"
	active_sale = {
		"guest_uid": g.uid,
		"station": station,
		"ticket_no": g.number,
		"table": g.table,
		"items": plan.items,
		"total_sen": int(plan.total_sen),
		"method": str(plan.method),
		"tendered_sen": int(plan.tendered_sen),
		"change_due_sen": int(plan.change_due_sen),
		"change_given_sen": 0,
		"change_stack": [],
		"elapsed": 0.0,
		"time_limit": SALE_TIME_LIMIT if is_cash else 0.0,
		"feedback": _change_feedback(0, int(plan.change_due_sen)) if is_cash else "请扫描柜台 QR 立牌完成电子钱包收款",
		"qr_scanned": false,
	}
	if shop:
		shop.save_now = true
	refresh()
	return {"ok": true, "sale": active_sale.duplicate(true), "message": ""}

func give_change(amount_sen: int, station := 1) -> Dictionary:
	if not is_sale_active():
		return {"ok": false, "reason": "no_sale", "message": "当前没有进行中的收银。"}
	if sale_owner_station() != station:
		return {"ok": false, "reason": "busy", "message": "收银中。"}
	if str(active_sale.get("method", "")) != "cash":
		return {"ok": false, "reason": "not_cash", "message": "该笔为电子钱包，无需找零。"}
	if amount_sen not in CHANGE_DENOMS:
		return {"ok": false, "reason": "bad_denom", "message": "无效面额。"}
	var given := int(active_sale.get("change_given_sen", 0))
	if given + amount_sen > 5000:
		return {"ok": false, "reason": "cap", "message": "找零金额过高，请先撤回或清零。"}
	var stack: Array = active_sale.get("change_stack", [])
	stack.append(amount_sen)
	active_sale.change_stack = stack
	active_sale.change_given_sen = given + amount_sen
	var due := int(active_sale.get("change_due_sen", 0))
	active_sale.feedback = _change_feedback(active_sale.change_given_sen, due)
	if shop:
		shop.save_now = true
	refresh()
	return {
		"ok": true,
		"change_given_sen": int(active_sale.change_given_sen),
		"change_due_sen": due,
		"diff_sen": int(active_sale.change_given_sen) - due,
		"feedback": str(active_sale.feedback),
	}

func undo_change(station := 1) -> Dictionary:
	if not is_sale_active() or sale_owner_station() != station or str(active_sale.get("method", "")) != "cash":
		return {"ok": false, "message": ""}
	var stack: Array = active_sale.get("change_stack", [])
	if not stack.is_empty():
		var last := int(stack.pop_back())
		active_sale.change_stack = stack
		active_sale.change_given_sen = maxi(0, int(active_sale.get("change_given_sen", 0)) - last)
	var due := int(active_sale.get("change_due_sen", 0))
	active_sale.feedback = _change_feedback(int(active_sale.change_given_sen), due)
	if shop:
		shop.save_now = true
	refresh()
	return {
		"ok": true,
		"change_given_sen": int(active_sale.change_given_sen),
		"change_due_sen": due,
		"diff_sen": int(active_sale.change_given_sen) - due,
		"feedback": str(active_sale.feedback),
	}

func clear_change(station := 1) -> Dictionary:
	if not is_sale_active() or sale_owner_station() != station or str(active_sale.get("method", "")) != "cash":
		return {"ok": false, "message": ""}
	active_sale.change_stack = []
	active_sale.change_given_sen = 0
	var due := int(active_sale.get("change_due_sen", 0))
	active_sale.feedback = _change_feedback(0, due)
	if shop:
		shop.save_now = true
	refresh()
	return {
		"ok": true,
		"change_given_sen": 0,
		"change_due_sen": due,
		"diff_sen": -due,
		"feedback": str(active_sale.feedback),
	}

func scan_qr(station := 1) -> Dictionary:
	if not is_sale_active():
		return {"ok": false, "reason": "no_sale", "message": "当前没有进行中的收银。"}
	if sale_owner_station() != station:
		return {"ok": false, "reason": "busy", "message": "收银中。"}
	if str(active_sale.get("method", "")) != "ewallet":
		return {"ok": false, "reason": "not_ewallet", "message": "这位客人付现金，请从钱箱找零。"}
	active_sale.qr_scanned = true
	return complete_sale(station)

func complete_sale(station := 1) -> Dictionary:
	if not is_sale_active():
		return {"ok": false, "reason": "no_sale", "message": "当前没有进行中的收银。"}
	if sale_owner_station() != station:
		var owner := sale_owner_station()
		var who := "%d 号工位" % owner if owner > 0 else "收银员"
		return {"ok": false, "reason": "busy", "message": "收银中（%s正在结账）。" % who}
	var g = guest_by_uid(int(active_sale.get("guest_uid", 0)))
	if g == null or g.stage != Diner.Stage.PAYMENT or g.paid:
		active_sale = {}
		refresh()
		return {"ok": false, "reason": "already_paid", "message": "该单据已结清。"}
	var method := str(active_sale.get("method", "cash"))
	if method == "cash":
		var given := int(active_sale.get("change_given_sen", 0))
		var due := int(active_sale.get("change_due_sen", 0))
		var diff := given - due
		if diff < 0:
			var under_msg := "找零少了 RM %.2f，请补足后再确认。" % (-diff / 100.0)
			active_sale.feedback = under_msg
			refresh()
			return {"ok": false, "reason": "under_change", "diff_sen": diff, "message": under_msg}
		if diff > 0:
			var over_msg := "找零多了 RM %.2f，请撤回或清零后再确认。" % (diff / 100.0)
			active_sale.feedback = over_msg
			refresh()
			return {"ok": false, "reason": "over_change", "diff_sen": diff, "message": over_msg}
	elif method == "ewallet":
		active_sale.qr_scanned = true
		qr_flash_left = 1.2
	var total_sen := int(active_sale.get("total_sen", PRICE_SEN))
	g.paid = true
	wallet_sen += total_sen
	revenue_sen += total_sen
	paid_today += 1
	g.say_thanks()
	g.stage = Diner.Stage.LEAVING
	g.path = Layout.TILL_EXIT_PATH.duplicate()
	active_sale = {}
	sale_seq += 1
	slip_anim_left = SLIP_ANIM_DURATION
	drawer_pulse_left = 0.55 if method == "cash" else 0.40
	if shop:
		shop.save_now = true
	refresh()
	var method_cn := "扫码" if method == "ewallet" else "现金"
	var msg := "#%03d · %02d 桌已付款（%s）· +RM %.2f · 客人：「Terima kasih!」" % [g.number, g.table, method_cn, total_sen / 100.0]
	return {
		"ok": true,
		"total_sen": total_sen,
		"method": method,
		"guest_uid": g.uid,
		"ticket_no": g.number,
		"message": msg,
	}

func cancel_sale(station := 1, reason := "") -> Dictionary:
	if not is_sale_active():
		return {"ok": false, "message": ""}
	if station != -1 and sale_owner_station() != station:
		return {"ok": false, "reason": "busy", "message": "收银中。"}
	active_sale = {}
	if shop:
		shop.save_now = true
	refresh()
	return {"ok": true, "message": reason}

func till_prompt(viewpoint: Vector3, station := 1) -> String:
	var waiting := waiting_at_till_count()
	if not at_register(viewpoint):
		if waiting > 0:
			return "BAYAR · 顾客付款区（排队 %d 人）　｜　绕到屏幕和按键一侧收银" % waiting
		return "BAYAR · 顾客付款区　｜　绕到屏幕和按键一侧收银"
	if is_till_busy_for(station):
		var owner := sale_owner_station()
		var who := "%d 号工位" % owner if owner > 0 else "收银员"
		return "收银中 · %s正在为 #%03d 结账（排队 %d 人）" % [who, int(active_sale.get("ticket_no", 0)), waiting]
	if is_sale_active() and sale_owner_station() == station:
		return "收银中 · #%03d · %02d 桌（RM %.2f）" % [int(active_sale.ticket_no), int(active_sale.table), int(active_sale.total_sen) / 100.0]
	var g = _paying_guest()
	if g:
		var plan := payment_plan_for(g)
		var mode_tag := "电子钱包 QR" if plan.method == "ewallet" else "现金"
		return "E 收银 #%03d · %02d 桌（RM %.2f · %s）｜ 排队 %d 人" % [g.number, g.table, plan.total_sen / 100.0, mode_tag, waiting]
	var coming := till_queue().size()
	if coming > 0:
		return "收银位 · %d 位客人正走向柜台" % coming
	return "收银位 · 暂无排队"

func qr_prompt(viewpoint: Vector3, station := 1) -> String:
	if not at_register(viewpoint):
		return "BAYAR · DuitNow QR 立牌　｜　绕到收银台内侧操作"
	if is_till_busy_for(station):
		return "收银中 · %s正在使用柜台" % sale_owner_label(sale_owner_station())
	var g = _paying_guest()
	if g == null:
		return "DuitNow QR 立牌 · 暂无待结客人"
	var plan := payment_plan_for(g)
	if plan.method == "ewallet":
		return "E 扫码立牌 (QR) 收款 · #%03d（RM %.2f）｜ 排队 %d 人" % [g.number, plan.total_sen / 100.0, waiting_at_till_count()]
	return "这位客人（#%03d）付现金 · 按 E 打开收银台找零" % g.number

func collect(viewpoint: Vector3, station := 1) -> String:
	var res := start_sale(station, viewpoint)
	return str(res.get("message", ""))

func pour_crate(portions: int, premade := false) -> String:
	bowl_stock += portions
	if premade:
		premade_stock += portions
	refresh()
	return "倒入 %d 份面料 · 碗里共 %d 份" % [portions,bowl_stock]

func take_portion() -> bool:
	if bowl_stock <= 0:
		return false
	bowl_stock -= 1
	refresh()
	return true

func take_plate() -> bool:
	if plate_stock <= 0:
		return false
	plate_stock -= 1
	refresh()
	return true

func return_plate() -> void:
	plate_stock = mini(plate_stock + 1, plate_capacity)
	refresh()

# ---- text for HUD and in-world screens ----

func _guest_line(g) -> String:
	match g.stage:
		Diner.Stage.QUEUE: return ("客人 #%03d 正在进门" if not g.path.is_empty() else "#%03d 在门口等位") % g.number
		Diner.Stage.ARRIVING: return "客人正走向 %02d 桌" % g.table
		Diner.Stage.GREETING: return "到 %02d 桌，面向客人按 E 听单" % g.table
		Diner.Stage.HEARD: return "%02d 桌要一份 roti kosong · E 记单" % g.table
		Diner.Stage.CARRY_NOTE: return "纸单 #%03d 在手 · 去铁板右后方绿色单夹按 E" % g.number
		Diner.Stage.COOKING: return "#%03d · 做一份 roti kosong，送到 %02d 桌" % [g.number,g.table]
		Diner.Stage.EATING: return "%02d 桌正在用餐" % g.table
		Diner.Stage.WALK_TO_TILL: return "%02d 桌的客人走向 BAYAR" % g.table
		Diner.Stage.PAYMENT:
			var waiting := waiting_at_till_count()
			if is_sale_active():
				return "收银中 · #%03d（%02d 桌 · RM %.2f）｜ 排队 %d 人" % [int(active_sale.ticket_no), int(active_sale.table), int(active_sale.total_sen) / 100.0, waiting]
			return "柜台 %d 人排队待收 RM %.2f · 到屏幕一侧按 E" % [maxi(1, waiting), PRICE_SEN/100.0]
		Diner.Stage.LEAVING: return "已结账 · 客人正在离店" if g.table > 0 else "客人已离开"
	return ""

func objective() -> String:
	if bankrupt:
		return "店铺经营结束"
	if closed:
		return "第 %d 天已收档" % day
	if day == 1 and opened_today:
		if not open and spawned < TUTORIAL_GUESTS and guests.is_empty():
			return "翻回 BUKA 继续教学 · 已收款 %d/3" % paid_today
		if clipped_orders.size() >= 2:
			return "两张夹单 · 用铁板空位同时煎两份"
		if shop.dishwash.washed == 0 and _paying_guest() == null:
			if shop.dishwash.has_plate:
				return "在水槽擦洗一个脏盘 · 共三次"
			if shop.dirty_plate_count() > 0 and clipped_orders.is_empty():
				return "收一个脏盘 · 送到厨房右后方水槽"
	var urgent = null
	var rank := {Diner.Stage.PAYMENT:0, Diner.Stage.GREETING:1, Diner.Stage.HEARD:1, Diner.Stage.CARRY_NOTE:2, Diner.Stage.COOKING:3, Diner.Stage.QUEUE:4}
	for g in guests:
		if rank.has(g.stage) and (urgent == null or rank[g.stage] < rank[urgent.stage] or (rank[g.stage] == rank[urgent.stage] and g.number < urgent.number)):
			urgent = g
	if urgent:
		if urgent.stage == Diner.Stage.QUEUE and free_table() == 0:
			return "#%03d 在门口等位 · 把桌上的脏盘子收去水槽" % urgent.number
		return _guest_line(urgent)
	var crates: int = shop.crate_portions()
	if bowl_stock <= 0 and crates <= 0:
		if delivery.in_transit() > 0:
			return delivery.status_text() if delivery.status_text() != "" else "等 abang 送货"
		if not guests.is_empty():
			return _guest_line(guests[0])
		return "到厨房后角的采购电脑按 E → 采购 → 面料箱 +1 → 结账（RM %.2f）" % (CRATE_PRICE_SEN/100.0)
	if crates > 0 and bowl_stock <= 0:
		return "去后门把面料箱搬进店，对准面料碗按 E 倒入"
	if not opened_today:
		return "到门口把挂牌翻到 BUKA，开门迎客"
	if not guests.is_empty():
		return _guest_line(guests[0])
	if open:
		return "营业中 · 等客人进门"
	return "已挂 TUTUP · 店里没有客人"

func computer_prompt() -> String:
	return "电脑 · 使用中" if computer_owner != 0 else "E 打开店铺电脑 · Kedai Mamak"

func refresh() -> void:
	clipped_orders = clipped_orders.filter(func(uid):
		var g = guest_by_uid(uid)
		return g != null and g.stage == Diner.Stage.COOKING)
	for i in range(ticket_cards.size()):
		var card := ticket_cards[i]
		card.visible = i < clipped_orders.size()
		if card.visible:
			var g = guest_by_uid(clipped_orders[i])
			var wording := "#%03d  T%02d\nRoti kosong\nx1" % [g.number,g.table]
			card.get_node("Ink").text = wording
			card.get_node("BackInk").text = wording
	for side in ["Front","Back"]:
		var word: Label3D = sign_board.get_node(side)
		word.text = "BUKA" if open else "TUTUP"
		word.modulate = Color("2f6b3f") if open else Color("a33a2c")
	_refresh_pos_screen()
	screen_text.text = "KEDAI MAMAK\nSistem Kedai\n\nBaki      RM %.2f\nDalam jalan   %d kotak\n\n%s" % [
		wallet_sen/100.0,delivery.in_transit(),"Sedang digunakan" if computer_owner else "E  ·  Buka"]
	shop.show_bowl(bowl_stock)
	shop.show_stack(plate_stock)

func _refresh_pos_screen() -> void:
	var waiting_list := till_waiting_guests()
	var queue_all := till_queue()
	var paying = _paying_guest()
	var lines := PackedStringArray()
	if is_sale_active():
		var hdr := "POS BAYAR · 收银中 (%s)" % sale_owner_label(sale_owner_station())
		lines.append(hdr)
		lines.append("#%03d  T%02d" % [int(active_sale.ticket_no), int(active_sale.table)])
		for it in active_sale.get("items", []):
			lines.append("%s x%d  RM %.2f" % [str(it.name), int(it.qty), int(it.unit_sen) * int(it.qty) / 100.0])
		lines.append("TOTAL        RM %.2f" % (int(active_sale.total_sen) / 100.0))
		if str(active_sale.method) == "cash":
			lines.append("TUNAI RM %.2f | BAKI RM %.2f" % [int(active_sale.tendered_sen) / 100.0, int(active_sale.change_due_sen) / 100.0])
		else:
			lines.append("E-WALLET QR · SCAN")
	elif paying:
		var plan := payment_plan_for(paying)
		lines.append("POS BAYAR  |  排队 %d" % waiting_list.size())
		lines.append("#%03d  T%02d" % [paying.number, paying.table])
		for it in plan.items:
			lines.append("%s x%d  RM %.2f" % [str(it.name), int(it.qty), int(it.unit_sen) * int(it.qty) / 100.0])
		lines.append("TOTAL        RM %.2f" % (int(plan.total_sen) / 100.0))
		lines.append("PAY: %s" % ("E-WALLET QR" if plan.method == "ewallet" else "TUNAI (CASH)"))
	else:
		lines.append("POS BAYAR  |  排队 %d" % waiting_list.size())
		lines.append("TIADA BIL")
		lines.append("等待客人付款")
	var next_tags := PackedStringArray()
	var front_uid: int = int(active_sale.guest_uid) if is_sale_active() else (paying.uid if paying else -1)
	for qg in queue_all:
		if qg.uid == front_uid:
			continue
		next_tags.append("#%03d T%02d" % [qg.number, qg.table])
		if next_tags.size() >= 3:
			break
	if not next_tags.is_empty():
		lines.append("NEXT: " + ", ".join(next_tags))
	receipt.text = "\n".join(lines)
	if customer_display:
		if slip_anim_left > 0.0 and not is_sale_active():
			customer_display.text = "TERIMA KASIH!"
			customer_display.modulate = Color("7ef2a0")
		elif is_sale_active():
			var c_mode := "SCAN QR" if str(active_sale.method) == "ewallet" else "RM %.2f" % (int(active_sale.total_sen) / 100.0)
			customer_display.text = "#%03d  %s" % [int(active_sale.ticket_no), c_mode]
			customer_display.modulate = Color("fbe7ba")
		elif paying:
			customer_display.text = "#%03d  RM %.2f" % [paying.number, PRICE_SEN / 100.0]
			customer_display.modulate = Color("fbe7ba")
		else:
			customer_display.text = "SELAMAT DATANG"
			customer_display.modulate = Color("a9f0c0")

# ---- persistence and replication ----

func recover_shift() -> void:
	# Host load only. Older v2 shifts could time out before opening, pay
	# wages without a reserve, or close the tutorial after a single sale.
	if bankrupt:
		return
	if closed and not tutorial_complete():
		closed = false
		summary = {}
		if not ledger.is_empty() and ledger.back().day == day:
			ledger.pop_back()
	if not closed and not opened_today and past_closing():
		art.daylight.set_minutes(OPEN_MINUTE)
	if wallet_sen < 0:
		if closed:
			wages_sen = maxi(0, wages_sen + wallet_sen)
			summary.wages = wages_sen
			summary.wallet = 0
			if not ledger.is_empty():
				ledger.back().wages = wages_sen
				ledger.back().wallet = 0
		else:
			opening_wallet_sen -= wallet_sen
		wallet_sen = 0
	if not closed and wages_due() > wallet_sen:
		for role in wage_commitments.keys():
			if wages_due() <= wallet_sen:
				break
			wage_commitments.erase(role)
			if staff.hired.has(role):
				staff.set_hired(role, false)
	refresh()

func capture(live := false) -> Dictionary:
	var crowd := []
	for g in guests:
		crowd.append(g.capture())
	var data := {"day":day,"target":target_guests,"open":open,"opened":opened_today,"spawned":spawned,
		"last_table":last_table,
		"ticket_no":next_ticket,"uid":next_uid,"turns":till_turns,"arrival":arrival_timer,
		"wallet":wallet_sen,"revenue":revenue_sen,"spend":spend_sen,"paid":paid_today,"walked_out":walked_out,"lost_at_open":lost_at_open,
		"bowl":bowl_stock,"plates":plate_stock,"closed":closed,"bankrupt":bankrupt,"summary":summary,"guests":crowd,
		"clipped_orders":clipped_orders.duplicate(),"delivery":delivery.capture(),
		"computer":{"owner":computer_owner if live else 0,"cart":cart.duplicate(),"revision":cart_revision,
			"next_order":next_delivery_order,"premade":premade_stock,"plate_capacity":plate_capacity,"ordered_plates":ordered_plates,
			"awning":awning_open,"staff":staff.capture(),"wage_commitments":wage_commitments.duplicate(),"wages":wages_sen,
			"opening_wallet":opening_wallet_sen,"ledger":ledger.duplicate(true)}}
	if not active_sale.is_empty():
		data["active_sale"] = active_sale.duplicate(true)
	if drawer_pulse_left > 0.0:
		data["drawer_pulse"] = drawer_pulse_left
	if slip_anim_left > 0.0:
		data["slip_anim"] = slip_anim_left
	if qr_flash_left > 0.0:
		data["qr_flash"] = qr_flash_left
	if sale_seq > 0:
		data["sale_seq"] = sale_seq
	return data

func apply(state: Dictionary, animate_dt := 0.0) -> void:
	day = state.day
	target_guests = TUTORIAL_GUESTS if day == 1 else state.target
	last_table = int(state.get("last_table",0))
	open = state.open
	opened_today = state.opened
	spawned = state.spawned
	next_ticket = state.ticket_no
	next_uid = state.uid
	till_turns = state.turns
	arrival_timer = state.arrival
	wallet_sen = state.wallet
	revenue_sen = state.revenue
	spend_sen = state.spend
	paid_today = state.paid
	walked_out = int(state.get("walked_out", 0))
	lost_at_open = state.lost_at_open
	bowl_stock = state.bowl
	plate_stock = int(state.get("plates", PLATE_COUNT))
	closed = state.closed
	bankrupt = state.bankrupt
	summary = state.summary
	var keep := {}
	for data in state.guests:
		keep[int(data.uid)] = data
	for g in guests.duplicate():
		if not keep.has(g.uid):
			guests.erase(g)
			g.queue_free()
	for uid in keep:
		var g = guest_by_uid(uid)
		if g == null:
			g = _make_guest(uid)
		g.apply(keep[uid],animate_dt)
	guests.sort_custom(func(a,b): return a.uid < b.uid)
	clipped_orders = state.get("clipped_orders",[]).duplicate()
	if not state.has("clipped_orders"):
		for g in guests:
			if g.stage == Diner.Stage.COOKING:
				clipped_orders.append(g.uid)
	delivery.apply(state.delivery)
	var saved_sale = state.get("active_sale", {})
	active_sale = saved_sale.duplicate(true) if saved_sale is Dictionary else {}
	drawer_pulse_left = float(state.get("drawer_pulse", 0.0))
	slip_anim_left = float(state.get("slip_anim", 0.0))
	qr_flash_left = float(state.get("qr_flash", 0.0))
	sale_seq = int(state.get("sale_seq", 0))
	if not active_sale.is_empty():
		var sale_guest = guest_by_uid(int(active_sale.get("guest_uid", 0)))
		if sale_guest == null or sale_guest.stage != Diner.Stage.PAYMENT or sale_guest.paid:
			active_sale = {}
	var terminal: Dictionary = state.get("computer", {})
	computer_owner = terminal.get("owner", 0)
	cart = terminal.get("cart", {}).duplicate()
	cart_revision = terminal.get("revision", 0)
	next_delivery_order = terminal.get("next_order", 1)
	premade_stock = terminal.get("premade", 0)
	plate_capacity = terminal.get("plate_capacity", PLATE_COUNT)
	ordered_plates = terminal.get("ordered_plates", 0)
	_apply_awning(terminal.get("awning", false))
	staff.apply(terminal.get("staff", {}), animate_dt)
	wage_commitments = terminal.get("wage_commitments", {}).duplicate()
	wages_sen = terminal.get("wages", 0)
	opening_wallet_sen = terminal.get("opening_wallet", wallet_sen - revenue_sen + spend_sen + wages_sen)
	ledger = terminal.get("ledger", [ledger_row()] if closed else []).duplicate(true)
	refresh()
