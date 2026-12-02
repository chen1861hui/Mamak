extends Node3D

# A business day run by the host: cash box, supplier orders, the dough bowl's
# stock, the BUKA/TUTUP sign, walk-in diners, the order clip, BAYAR and the
# closing count. The host simulates it; guests mirror capture()/apply().
const Diner = preload("res://diner.gd")
const Delivery = preload("res://delivery.gd")
const PRICE_SEN := 200
const CRATE_PRICE_SEN := 480
const CRATE_PORTIONS := 6
const START_WALLET_SEN := 1000
const MAX_IN_TRANSIT := 4
const PLATE_COUNT := 6
const TUTORIAL_GUESTS := 3
const EAT_TIME := 6.0
const PATIENCE_QUEUE := 60.0
const PATIENCE_GREET := 45.0
const PATIENCE_FOOD := 100.0
const TUTORIAL_GAP := 5.0
const NORMAL_GAP := 24.0
const OPEN_MINUTE := 16*60 + 30
const CLOSING_MINUTE := 22*60
const DOOR := Vector3(-2.57,0,6.0)
const STREET := Vector3(-2.57,0,8.7)
const LOBBY := Vector3(-2.57,0,4.95)
const TILL_SPOT := Vector3(-2.77,0,4.5)
const TILL_QUEUE_STEP := Vector3(0.78,0,0)
# Seat, seated heading, the aisle used to reach it and to leave it.
const SEATS := {
	1: [Vector3(-3.25,0,2.4), PI/2, [Vector3(-2.57,0,3.5), Vector3(-3.25,0,3.5)], [Vector3(-3.25,0,3.5)]],
	2: [Vector3(3.25,0,2.4), -PI/2, [Vector3(-2.57,0,3.6), Vector3(3.25,0,3.6)], [Vector3(3.25,0,3.6)]],
}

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
var plate_stock := PLATE_COUNT
var closed := false
var bankrupt := false
var summary := {}
var guests: Array = []
var delivery := Delivery.new()
var ticket: StaticBody3D
var till: StaticBody3D
var sign_board: StaticBody3D
var computer: StaticBody3D
var screen_text: Label3D
var receipt: Label3D

func build(owner_shop, shop_art, grill: Node3D) -> void:
	shop = owner_shop
	art = shop_art
	add_child(delivery)
	delivery.build(self,art)
	var green: Material = art.material("31564b")
	var steel: Material = art.material("a2aaa7",0.45,0.36)
	till = art.surface(self,Vector3(-3.72,0.49,4.5),Vector3(1.3,0.98,0.70),"till")
	till.rotation.y = PI/2
	art.box(till,Vector3.ZERO,Vector3(1.25,0.94,0.63),green)
	art.box(till,Vector3(0,0.49,0),Vector3(1.30,0.045,0.70),steel)
	art.box(till,Vector3(0,0.54,0),Vector3(0.44,0.07,0.29),green)
	art.box(till,Vector3(0,0.64,0),Vector3(0.065,0.20,0.07),steel)
	var display = art.box(till,Vector3(0,0.79,0),Vector3(0.47,0.26,0.055),green)
	var screen_hit := CollisionShape3D.new()
	var screen_box := BoxShape3D.new()
	screen_box.size = Vector3(0.47,0.26,0.08)
	screen_hit.shape = screen_box
	till.add_child(screen_hit)
	screen_hit.position = display.position
	art.sign_text(display,Vector3(0,0,0.032),"BAYAR",0.0012,Color("fbe7ba"))
	var screen = art.box(display,Vector3(0,0,-0.032),Vector3(0.42,0.21,0.012),art.material("213830"))
	receipt = art.sign_text(screen,Vector3(0,0,-0.008),"RESIT",0.00082,Color("cde9cf"))
	receipt.rotation.y = PI
	for row in range(3):
		for col in range(4):
			art.box(till,Vector3(-0.055+col*0.036,0.52,-0.18-row*0.042),Vector3(0.029,0.024,0.032),green)
	ticket = art.surface(grill,Vector3(0.83,0.77,-0.46),Vector3(0.28,0.26,0.040),"ticket")
	art.box(ticket,Vector3(0,-0.22,-0.03),Vector3(0.030,0.25,0.025),steel)
	art.box(ticket,Vector3(0,-0.04,-0.02),Vector3(0.28,0.35,0.025),green)
	art.box(ticket,Vector3.ZERO,Vector3(0.25,0.24,0.015),art.material("f5ead1")).name = "Paper"
	art.box(ticket,Vector3(0,0.113,0),Vector3(0.136,0.025,0.038),steel)
	art.sign_text(ticket,Vector3(0,0.018,0.014),"",0.00040,Color("332e28")).name = "Ink"
	art.sign_text(ticket,Vector3(0,-0.166,0.004),"PESANAN",0.00045,Color("f5ead1"))
	_build_sign(steel)
	_build_computer(steel)
	refresh()

func _build_sign(steel: Material) -> void:
	# Hangs in the entrance bay above the cashier's aisle: read from the street,
	# flipped by whoever stands behind BAYAR.
	sign_board = art.surface(self,Vector3(-4.25,2.12,5.45),Vector3(0.50,0.28,0.05),"sign")
	for x in [-0.17,0.17]:
		art.box(sign_board,Vector3(x,0.37,0),Vector3(0.008,0.46,0.008),steel)
	art.box(sign_board,Vector3.ZERO,Vector3(0.50,0.28,0.03),art.material("efe3c4"))
	for side in [1,-1]:
		var word: Label3D = art.sign_text(sign_board,Vector3(0,0,side*0.017),"TUTUP",0.0024,Color("a33a2c"))
		word.name = "Front" if side > 0 else "Back"
		word.rotation.y = 0.0 if side > 0 else PI

func _build_computer(steel: Material) -> void:
	# Supplier terminal on a small desk in the back corner of the kitchen.
	var desk_base := Vector3(-3.9,0,-2.72)
	var wood: Material = art.material("6d5238")
	art.box(self,desk_base+Vector3(0,0.73,0),Vector3(0.90,0.04,0.56),wood)
	for x in [-0.41,0.41]:
		for z in [-0.24,0.24]:
			art.box(self,desk_base+Vector3(x,0.355,z),Vector3(0.04,0.71,0.04),steel)
	computer = art.surface(self,desk_base+Vector3(0,1.02,-0.02),Vector3(0.66,0.56,0.40),"computer")
	var shell: Material = art.material("2c3133",0.2,0.4)
	art.box(computer,Vector3(0,0.04,-0.08),Vector3(0.56,0.36,0.04),shell)
	art.box(computer,Vector3(0,0.04,-0.058),Vector3(0.52,0.32,0.006),art.material("16322d",0.0,0.25))
	art.box(computer,Vector3(0,-0.19,-0.10),Vector3(0.05,0.12,0.05),shell)
	art.box(computer,Vector3(0,-0.255,0.10),Vector3(0.44,0.018,0.15),shell)
	screen_text = art.sign_text(computer,Vector3(0,0.04,-0.053),"",0.00050,Color("bfeac8"))

func announce(message: String) -> void:
	shop.announce(message)

# ---- simulation (host only) ----

func tick(dt: float) -> void:
	sign_cooldown = maxf(0.0,sign_cooldown-dt)
	if bankrupt:
		return
	delivery.tick(dt)
	if closed:
		return
	if open and past_closing():
		open = false
		announce("22:00 到了，招牌翻到 TUTUP。店里的客人照常服务。")
	if open:
		_arrivals(dt)
	for g in guests.duplicate():
		_tick_guest(g,dt)
	if opened_today and not open and guests.is_empty():
		_close_day()
	elif out_of_business():
		bankrupt = true
		open = false
		summary = _summary()
		announce("店铺经营结束。")
	refresh()

func past_closing() -> bool:
	var minute: float = art.daylight.minutes
	return minute >= CLOSING_MINUTE or minute < 6*60

func _arrivals(dt: float) -> void:
	arrival_timer += dt
	if day == 1:
		if spawned >= target_guests:
			return
		var latest = _latest_guest()
		if spawned > 0 and latest and latest.stage < Diner.Stage.EATING:
			arrival_timer = 0.0
			return
		if spawned > 0 and arrival_timer < TUTORIAL_GAP:
			return
		_spawn()
		if spawned >= target_guests:
			open = false
			announce("今天的教学客人都进门了，招牌已翻到 TUTUP。送走店里的客人就收档。")
	elif arrival_timer >= (3.0 if spawned == 0 else NORMAL_GAP) and _queued() == 0:
		_spawn()

func _latest_guest():
	var latest = null
	for g in guests:
		if latest == null or g.uid > latest.uid:
			latest = g
	return latest

func _queued() -> int:
	var count := 0
	for g in guests:
		if g.stage == Diner.Stage.QUEUE:
			count += 1
	return count

func _spawn() -> void:
	var g = _make_guest(next_uid)
	next_uid += 1
	g.number = next_ticket
	next_ticket += 1
	g.position = STREET
	g.path = [DOOR, LOBBY]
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
	for number in SEATS:
		if table_free(number):
			return number
	return 0

func table_free(number: int) -> bool:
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
	var was_seated: bool = g.seated()
	walked_out += 1
	g.table = 0
	g.patience = 0.0
	g.patience_limit = 0.0
	g.stage = Diner.Stage.LEAVING
	if was_seated and SEATS.has(old_table):
		g.path = SEATS[old_table][3].duplicate()
		g.path.append(DOOR)
		g.path.append(STREET)
	else:
		g.path = [DOOR, STREET]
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
					g.path = SEATS[number][2].duplicate()
					g.path.append(SEATS[number][0])
					g.patience = 0.0
					g.patience_limit = 0.0
					g.stage = Diner.Stage.ARRIVING
				else:
					g.settle(PI)
		Diner.Stage.ARRIVING:
			if g.walk(dt):
				g.stage = Diner.Stage.GREETING
				g.patience = 0.0
				g.patience_limit = stage_patience(g)
				g.settle(SEATS[g.table][1])
		Diner.Stage.EATING:
			g.eating_time += dt
			if g.eating_time >= EAT_TIME:
				shop.finish_meal(g.served_id)
				g.served_id = 0
				till_turns += 1
				g.till_turn = till_turns
				g.stage = Diner.Stage.WALK_TO_TILL
				g.path = SEATS[g.table][3].duplicate()
				g.path.append(_till_spot(g))
				g.settle(g.rotation.y)
		Diner.Stage.WALK_TO_TILL:
			if g.walk(dt):
				g.stage = Diner.Stage.PAYMENT
				g.settle(-PI/2)
		Diner.Stage.PAYMENT:
			var spot := _till_spot(g)
			if not g.position.is_equal_approx(spot):
				g.path = [spot]
				if g.walk(dt):
					g.settle(-PI/2)
		Diner.Stage.LEAVING:
			if g.walk(dt):
				guests.erase(g)
				g.queue_free()
				return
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

func _close_day() -> void:
	closed = true
	open = false
	if not past_closing():
		art.daylight.set_minutes(CLOSING_MINUTE)
	summary = _summary()
	announce("第 %d 天收档。" % day)

func out_of_business() -> bool:
	if wallet_sen >= CRATE_PRICE_SEN or bowl_stock > 0 or delivery.in_transit() > 0:
		return false
	for g in guests:
		if g.owes_money():
			return false
	return not shop.has_food_or_stock()

func _summary() -> Dictionary:
	var crates: int = shop.crate_portions()
	return {"day":day,"served":paid_today,"walked_out":walked_out,"revenue":revenue_sen,"spend":spend_sen,"wallet":wallet_sen,
		"bowl":bowl_stock,"crate_portions":crates,"transit":delivery.in_transit(),"lost":shop.lost-lost_at_open,
		"leftovers":shop.leftover_food(),"dirty":shop.table_dishes(1).size()+shop.table_dishes(2).size(),
		"clean_plates":plate_stock,"dirty_plates":shop.dirty_plate_count()}

func start_next_day() -> void:
	if not closed or bankrupt:
		return
	day += 1
	closed = false
	open = false
	opened_today = false
	spawned = 0
	arrival_timer = 0.0
	revenue_sen = 0
	spend_sen = 0
	paid_today = 0
	walked_out = 0
	lost_at_open = shop.lost
	summary = {}
	art.daylight.set_minutes(OPEN_MINUTE)
	refresh()

# ---- player actions (run on the host for whichever station acted) ----

func buy_crate() -> String:
	if closed:
		return "今天已收档。"
	if delivery.in_transit() >= MAX_IN_TRANSIT:
		return "已有 %d 箱在路上，等 abang 送到再订。" % delivery.in_transit()
	if wallet_sen < CRATE_PRICE_SEN:
		return "钱箱只剩 RM %.2f，不够订一箱面料（RM %.2f）。" % [wallet_sen/100.0,CRATE_PRICE_SEN/100.0]
	wallet_sen -= CRATE_PRICE_SEN
	spend_sen += CRATE_PRICE_SEN
	delivery.order(1)
	refresh()
	return "已订 1 箱面料（%d 份）· −RM %.2f · 约 %d 秒后送到门口" % [CRATE_PORTIONS,CRATE_PRICE_SEN/100.0,delivery.eta()]

func toggle_sign() -> String:
	if closed:
		return ""
	if sign_cooldown > 0.0:
		return "挂牌刚被翻过（现在是 %s）。" % ("BUKA" if open else "TUTUP")
	sign_cooldown = SIGN_COOLDOWN
	if open:
		open = false
		refresh()
		return "招牌翻到 TUTUP：不再接新客，店里的客人照常服务。"
	if past_closing():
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
			return "已记单 #%03d。把纸单带到铁板右后方的绿色单夹，按 E 夹好。" % g.number
		Diner.Stage.QUEUE:
			return "客人：「Ada meja kosong?」 · 收走空盘的桌子才可入座。"
	return _guest_line(g)

func read_ticket() -> String:
	var clipped := false
	for g in guests:
		if g.stage == Diner.Stage.CARRY_NOTE:
			g.stage = Diner.Stage.COOKING
			clipped = true
	refresh()
	var lines := _ticket_lines(false)
	if lines.is_empty():
		return "单夹是空的。"
	return ("已夹单 · " if clipped else "") + "　".join(lines)

func _ticket_lines(short: bool) -> PackedStringArray:
	var lines := PackedStringArray()
	var cooking := guests.filter(func(g): return g.stage == Diner.Stage.COOKING)
	cooking.sort_custom(func(a,b): return a.number < b.number)
	for g in cooking:
		lines.append(("#%03d  T%02d\nROTI  x1" if short else "#%03d · %02d 桌 · roti kosong ×1") % [g.number,g.table])
	return lines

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
		if g.stage == Diner.Stage.PAYMENT and _till_rank(g) == 0 and g.position.is_equal_approx(_till_spot(g)):
			return g
	return null

func till_prompt(viewpoint: Vector3) -> String:
	if not at_register(viewpoint):
		return "BAYAR · 顾客付款区　｜　绕到屏幕和按键一侧收银"
	var g = _paying_guest()
	if g:
		return "E 按 #%03d · %02d 桌单据收 RM %.2f" % [g.number,g.table,PRICE_SEN/100.0]
	return "收银位 · 等待客人付款"

func collect(viewpoint: Vector3) -> String:
	if not at_register(viewpoint):
		return ""
	var g = _paying_guest()
	if g == null:
		return "柜台暂无待结单据。"
	wallet_sen += PRICE_SEN
	revenue_sen += PRICE_SEN
	paid_today += 1
	g.stage = Diner.Stage.LEAVING
	g.path = [DOOR, STREET]
	refresh()
	return "#%03d · %02d 桌已付款 · +RM %.2f" % [g.number,g.table,PRICE_SEN/100.0]

func pour_crate(portions: int) -> String:
	bowl_stock += portions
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
	plate_stock = mini(plate_stock + 1, PLATE_COUNT)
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
		Diner.Stage.PAYMENT: return "柜台待收 RM %.2f · 到屏幕和按键一侧按 E" % (PRICE_SEN/100.0)
		Diner.Stage.LEAVING: return "已结账 · 客人正在离店" if g.table > 0 else "客人已离开"
	return ""

func objective() -> String:
	if bankrupt:
		return "店铺经营结束"
	if closed:
		return "第 %d 天已收档" % day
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
		return "到厨房后角的采购电脑，按 E 订一箱面料（RM %.2f）" % (CRATE_PRICE_SEN/100.0)
	if crates > 0 and bowl_stock <= 0:
		return "把门口的面料箱搬进店，对准面料碗按 E 倒入"
	if not opened_today:
		return "到门口把挂牌翻到 BUKA，开门迎客"
	if not guests.is_empty():
		return _guest_line(guests[0])
	if open:
		return "营业中 · 等客人进门"
	return "已挂 TUTUP · 店里没有客人"

func computer_prompt() -> String:
	return "E 订一箱面料（%d 份 · RM %.2f）　｜　钱箱 RM %.2f · 在途 %d 箱" % [CRATE_PORTIONS,CRATE_PRICE_SEN/100.0,wallet_sen/100.0,delivery.in_transit()]

func refresh() -> void:
	var lines := _ticket_lines(true)
	ticket.get_node("Paper").visible = not lines.is_empty()
	var ink: Label3D = ticket.get_node("Ink")
	ink.visible = not lines.is_empty()
	ink.text = "\n".join(lines.slice(0,3))
	for side in ["Front","Back"]:
		var word: Label3D = sign_board.get_node(side)
		word.text = "BUKA" if open else "TUTUP"
		word.modulate = Color("2f6b3f") if open else Color("a33a2c")
	var paying = _paying_guest()
	receipt.text = "RESIT  %03d\nRM %.2f" % [paying.number,PRICE_SEN/100.0] if paying else "RESIT"
	screen_text.text = "BEKALAN  ·  LORI ABANG\nTepung roti  %d bola\nRM %.2f / kotak\n\nBaki      RM %.2f\nDalam jalan   %d kotak" % [CRATE_PORTIONS,CRATE_PRICE_SEN/100.0,wallet_sen/100.0,delivery.in_transit()]
	shop.show_bowl(bowl_stock)
	shop.show_stack(plate_stock)

# ---- persistence and replication ----

func capture() -> Dictionary:
	var crowd := []
	for g in guests:
		crowd.append(g.capture())
	return {"day":day,"target":target_guests,"open":open,"opened":opened_today,"spawned":spawned,
		"ticket_no":next_ticket,"uid":next_uid,"turns":till_turns,"arrival":arrival_timer,
		"wallet":wallet_sen,"revenue":revenue_sen,"spend":spend_sen,"paid":paid_today,"walked_out":walked_out,"lost_at_open":lost_at_open,
		"bowl":bowl_stock,"plates":plate_stock,"closed":closed,"bankrupt":bankrupt,"summary":summary,"guests":crowd,"delivery":delivery.capture()}

func apply(state: Dictionary, animate_dt := 0.0) -> void:
	day = state.day
	target_guests = state.target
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
	delivery.apply(state.delivery)
	refresh()
