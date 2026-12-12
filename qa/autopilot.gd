extends RefCounted

# Plays a business day through the same inputs a player uses: stand somewhere,
# look at something, press E (or Q). Roles split the work the way two friends
# would: "front" buys, carries, opens, takes orders, runs plates and collects;
# "kitchen" kneads, grills and leaves cooked roti on the pass; "all" does both.
const Stage = preload("res://diner.gd").Stage
const Layout = preload("res://layout_v3.gd")
const PASS_SPOTS := [Vector3(-1.72,1.0,-0.13), Vector3(-1.30,1.0,0.22), Vector3(-2.10,1.0,0.25)]
const PREP_SPOTS := [Vector3(2.1,1.0,-0.13), Vector3(1.55,1.0,-0.13), Vector3(1.55,1.0,0.30)]
const BOWL := Vector3(2.65,1.12,0.26)
const STACK := Vector3(-2.55,1.08,0.24)
const SINK_STAND := Vector3(3.46,0.87,-1.75)
const TILL_STAND := Layout.TILL_STAND
const SIGN_STAND := Layout.SIGN_STAND
const DENOM_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
var tree: SceneTree
var shop
var role := "all"
var networked := false
var actions := 0
var trace := PackedStringArray()

func _init(scene_tree: SceneTree, scene, play_role := "all", over_network := false) -> void:
	tree = scene_tree
	shop = scene
	role = play_role
	networked = over_network

func frames(count: int) -> void:
	for i in range(count):
		await tree.physics_frame

func stand(pos: Vector3, look: Vector3) -> void:
	shop.player.position = pos
	shop.player.velocity = Vector3.ZERO
	shop.cam.look_at(look)
	await frames(2)

func press(code := KEY_E) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	shop._input(event)
	actions += 1
	# A guest's action makes a round trip through the host before it shows up.
	await frames(14 if networked else 2)

func open_computer() -> bool:
	await stand(Vector3(-3.9,0.87,-1.75),shop.service.computer.global_position)
	await press()
	return await wait_for(func(): return shop.computer_os.visible)

func click(button: Button) -> void:
	button.pressed.emit()
	await frames(14 if networked else 2)

func wait_for(condition: Callable) -> bool:
	for i in range(120 if networked else 1):
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()

func order_crate() -> bool:
	if not await open_computer():
		return false
	var app = shop.computer_os
	await click(app.app_buttons.shop)
	if not shop.service.cart.has("crate"):
		await click(app.add_buttons.crate)
	if not await wait_for(func(): return shop.service.cart.has("crate")):
		await press(KEY_ESCAPE)
		return false
	var before: int = shop.service.spend_sen
	await click(app.checkout)
	var purchased := await wait_for(func(): return shop.service.spend_sen > before)
	await press(KEY_ESCAPE)
	return purchased

func swipe(points: Array) -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	shop._input(click)
	for point in points:
		var motion := InputEventMouseMotion.new()
		motion.relative = point
		shop._input(motion)
	click.pressed = false
	shop._input(click)
	actions += 1
	await frames(14 if networked else 2)

func _do(label: String) -> String:
	if trace.size() > 400:
		trace.remove_at(0)
	trace.append("%s %s" % [shop.art.daylight.clock_text(),label])
	return label

func dishes(item := "") -> Array:
	var found := []
	for d in tree.get_nodes_in_group("dishes"):
		if item=="" or d.get_meta("item")==item:
			found.append(d)
	return found

func free_spot(spots: Array) -> Vector3:
	for spot in spots:
		var clear := true
		for d in dishes():
			if Vector2(d.global_position.x-spot.x,d.global_position.z-spot.z).length() < 0.52 and d.global_position.y > 0.6:
				clear = false
		if clear:
			return spot
	return Vector3.INF

func guests_in(stages: Array) -> Array:
	return shop.service.guests.filter(func(g): return g.stage in stages)

func pipeline() -> int:
	# Portions already on their way to a plate.
	var count: int = dishes("mix").size() + dishes("raw").size()
	for d in dishes("cooked") + dishes("meal"):
		if not d.get_meta("eating",false) and not d.get_meta("served",false):
			count += 1
	for slot in shop.grill_slots:
		if slot.bread and not slot.ruined:
			count += 1
	# On a friend's machine only the snapshot knows what the others hold.
	var hands: Array = shop.network.hands_seen if shop.network.is_guest() else shop._workers().map(func(w): return w.hand)
	for held in hands:
		if held in ["mix","raw","cooked","meal"]:
			count += 1
	return count

func food_needed() -> int:
	return guests_in([Stage.GREETING,Stage.HEARD,Stage.CARRY_NOTE,Stage.COOKING]).size() - pipeline()

func portions_on_hand() -> int:
	return shop.service.bowl_stock + shop.crate_portions() + shop.service.delivery.in_transit()*shop.Service.CRATE_PORTIONS

func guests_still_to_feed() -> int:
	var s = shop.service
	var coming: int = maxi(0,s.target_guests - s.spawned) if s.day==1 else 2
	return coming + guests_in([Stage.QUEUE,Stage.ARRIVING,Stage.GREETING,Stage.HEARD,Stage.CARRY_NOTE,Stage.COOKING]).size()

func front() -> bool:
	return role in ["all","front"]

func kitchen() -> bool:
	return role in ["all","kitchen"]

func empty_grill_slot() -> int:
	for index in range(shop.grill_slots.size()):
		if not shop.grill_slots[index].bread:
			return index
	return -1

func stand_at_grill(index: int) -> void:
	var point: Vector3 = shop.grill_point(index)
	await stand(Vector3(point.x,0.87,-1.50),point)

# One decision. Returns what it did, or "" when there is nothing to do yet.
func step() -> String:
	var s = shop.service
	if s.closed or s.bankrupt:
		return ""
	if s.is_sale_active() and s.sale_owner_station() == shop.local_station() and shop.pos_ui.is_open():
		return await cashier_step()
	match shop.hand:
		"crate":
			await stand(Vector3(2.65,0.87,1.25),BOWL)
			await press()
			return _do("pour crate")
		"mix":
			var spot := free_spot(PREP_SPOTS)
			await stand(Vector3(spot.x-0.35,0.87,-1.55),spot)
			await press()
			return _do("dough on worktop")
		"raw":
			var index := empty_grill_slot()
			if index >= 0:
				await stand_at_grill(index)
				await press()
				return _do("raw onto griddle")
			var rest := free_spot(PREP_SPOTS)
			await stand(Vector3(rest.x-0.35,0.87,-1.55),rest)
			await press()
			return _do("raw rests on worktop")
		"cooked", "meal":
			var waiting := guests_in([Stage.COOKING])
			if front() and not waiting.is_empty():
				return await serve(waiting[0].table)
			var pass_spot := free_spot(PASS_SPOTS)
			await stand(Vector3(pass_spot.x+0.2,0.87,-1.55),pass_spot)
			await press()
			return _do("cooked roti on the pass")
		"plate":
			if kitchen():
				for index in range(shop.grill_slots.size()):
					var slot = shop.grill_slots[index]
					if slot.cooked(shop.READY) and not slot.flipping:
						await stand_at_grill(index)
						await press()
						return _do("plate roti at griddle")
			var loose := pass_roti()
			if front() and loose and loose.get_meta("item")=="cooked":
				await stand(Vector3(loose.global_position.x,0.87,1.2),loose.global_position)
				await press()
				return _do("plate roti on the pass")
			await stand(Vector3(-1.5,0.87,-1.55),STACK)
			await press()
			return _do("plate back on stack")
		"dirty":
			if shop.dishwash.can_drop():
				await stand(SINK_STAND,shop.dishwash.tub_body.global_position)
				await press()
				return _do("dirty plate into sink")
			var rest := free_spot(PREP_SPOTS + PASS_SPOTS)
			if rest != Vector3.INF:
				await stand(Vector3(rest.x,0.87,-1.55),rest)
				await press()
				return _do("dirty plate on worktop")
			return ""
	if front():
		var done := await front_step()
		if done != "":
			return done
	if kitchen():
		return await kitchen_step()
	return ""

func cashier_step() -> String:
	var s = shop.service
	var sale: Dictionary = s.active_sale
	var ticket := int(sale.get("ticket_no", 0))
	if str(sale.get("method", "")) == "ewallet":
		await press(KEY_E)
		return _do("scan qr #%03d" % ticket)
	var due := int(sale.get("change_due_sen", 0))
	var given := int(sale.get("change_given_sen", 0))
	if given == due:
		await press(KEY_E)
		return _do("complete cash #%03d" % ticket)
	if given > due:
		await press(KEY_BACKSPACE)
		return _do("undo change #%03d" % ticket)
	var rem := due - given
	for i in range(s.CHANGE_DENOMS.size() - 1, -1, -1):
		var denom: int = s.CHANGE_DENOMS[i]
		if rem >= denom:
			await press(DENOM_KEYS[i])
			return _do("give change %d #%03d" % [denom, ticket])
	return ""

func front_step() -> String:
	var s = shop.service
	if not s.is_sale_active():
		for g in guests_in([Stage.PAYMENT]):
			if g.position.is_equal_approx(s.TILL_SPOT):
				await stand(TILL_STAND,s.till.to_global(Vector3(0,0.79,0)))
				await press()
				return _do("start sale #%03d" % g.number)
	for g in guests_in([Stage.GREETING,Stage.HEARD]):
		var spec: Dictionary = Layout.TABLES[g.table]
		await stand(spec.stand,spec.seat + Vector3(0,1.02,0))
		await press()
		return _do("order from table %d" % g.table)
	if not guests_in([Stage.CARRY_NOTE]).is_empty():
		await stand(Vector3(-0.8,0.87,-1.25),s.ticket.global_position)
		await press()
		return _do("clip note")
	# Plate the cooked roti left on the pass, then run it to the table.
	var waiting := guests_in([Stage.COOKING])
	if not waiting.is_empty():
		var loose := pass_roti()
		if loose and loose.get_meta("item")=="cooked" and s.plate_stock > 0:
			await stand(Vector3(-2.55,0.87,1.25),STACK)
			await press()
			return _do("plate from stack for the pass")
		if loose and loose.get_meta("item")=="meal":
			await stand(Vector3(loose.global_position.x,0.87,1.2),loose.global_position)
			await press()
			return _do("pick meal from pass")
		if loose and loose.get_meta("item")=="cooked" and s.plate_stock == 0 and dishes("dirty").is_empty() and not shop.dishwash.has_plate and not shop.dishwash.racked:
			await stand(Vector3(loose.global_position.x,0.87,1.2),loose.global_position)
			await press()
			return _do("pick bare cooked roti from pass")
	if shop.dishwash.racked:
		await stand(SINK_STAND,shop.dishwash.rack_body.global_position)
		await press()
		return _do("take clean plate")
	# Wash any plate already in the sink.
	if shop.dishwash.has_plate:
		if shop.dishwash.needs_scrub() and shop.dishwash.remaining <= 0.0:
			await stand(SINK_STAND,shop.dishwash.aim_point())
			await press()
			return _do("scrub %d" % shop.dishwash.scrubs)
	# A guest waits at the door while every table still has dirty plates.
	if not guests_in([Stage.QUEUE]).is_empty() and s.free_table()==0:
		for number in s.active_tables():
			if s.guest_at_table(number)==null and not shop.table_dishes(number).is_empty():
				var plate: Node3D = shop.table_dishes(number)[0]
				await stand(Layout.TABLES[number].stand,plate.global_position)
				await press()
				return _do("clear table %d" % number)
	# Stack ran out or front worker is free to clear a finished table and wash.
	var crates := dishes("crate")
	if s.bowl_stock <= 1 and not crates.is_empty():
		var crate: Node3D = crates[0]
		var from := Vector3(crate.global_position.x,0.87,crate.global_position.z-0.95)
		if crate.global_position.y > 0.6:
			from = Vector3(crate.global_position.x,0.87,-1.55)
		await stand(from,crate.global_position)
		await press()
		return _do("lift crate")
	if portions_on_hand() < mini(guests_still_to_feed(),s.CRATE_PORTIONS) and s.wallet_sen >= s.CRATE_PRICE_SEN and s.delivery.in_transit()==0:
		if await order_crate():
			return _do("order crate")
	# The host opens the shop; a friend's stale view would flip it straight back.
	if not networked and not s.opened_today and s.bowl_stock > 0 and not s.past_closing():
		await stand(SIGN_STAND,s.sign_board.global_position)
		await press()
		return _do("flip BUKA")
	if (s.plate_stock == 0 or not dishes("dirty").is_empty()) and not shop.dishwash.has_plate:
		for number in s.active_tables():
			if s.guest_at_table(number)==null and not shop.table_dishes(number).is_empty():
				var plate: Node3D = shop.table_dishes(number)[0]
				if plate.get_meta("item") == "dirty":
					await stand(Layout.TABLES[number].stand,plate.global_position)
					await press()
					return _do("clear table %d" % number)
		for d in dishes("dirty"):
			var from := Vector3(d.global_position.x,0.87,-1.55) if d.global_position.z < 1.2 else Vector3(d.global_position.x,0.87,d.global_position.z-1.05)
			await stand(from,d.global_position)
			await press()
			return _do("fetch dirty plate for sink")
	return ""

func kitchen_step() -> String:
	var s = shop.service
	for index in range(shop.grill_slots.size()):
		var slot = shop.grill_slots[index]
		if not slot.bread or slot.flipping:
			continue
		if slot.ruined:
			await stand_at_grill(index)
			await press()
			return _do("scrape burnt roti")
		if slot.cooked(shop.READY):
			if role == "all" and s.plate_stock > 0:
				await stand(Vector3(-1.5,0.87,-1.55),STACK)
				await press()
				return _do("plate from stack")
			await stand_at_grill(index)
			await press()
			return _do("lift cooked roti")
		if slot.heat[slot.face] >= shop.READY:
			await stand_at_grill(index)
			await press()
			return _do("flip")
	var empty := empty_grill_slot() >= 0
	if empty:
		for d in dishes("raw"):
			await stand(Vector3(d.global_position.x-0.35,0.87,-1.55),d.global_position)
			await press()
			return _do("take resting raw")
	for d in dishes("mix"):
		var dough = d.get_node("Item/Dough")
		if dough.remaining > 0.0:
			continue
		if dough.folds >= shop.PrepDough.FOLDS and not empty:
			continue
		var label := "knead %d" % (dough.folds+1) if dough.folds < shop.PrepDough.FOLDS else "stretch"
		await stand(Vector3(d.global_position.x-0.35,0.87,-1.55),d.global_position+Vector3.UP*0.06)
		await press()
		return _do(label)
	if food_needed() > 0 and s.bowl_stock > 0 and dishes("mix").size() < 2:
		await stand(Vector3(1.75,0.87,-1.55),BOWL)
		await press()
		return _do("take dough")
	return ""

func pass_roti() -> Node3D:
	for d in dishes("cooked") + dishes("meal"):
		if d.global_position.y > 0.9 and d.global_position.z < 0.7 and d.global_position.x < 0.0 and not d.get_meta("served",false):
			return d
	return null

func serve(table: int) -> String:
	var spec: Dictionary = Layout.TABLES[table]
	var tbl: Node3D = shop.tables[table]
	var local_aim := Vector3(-0.30, 0.40, 0.0)
	for d in shop.table_dishes(table):
		if tbl.to_local(d.global_position).x < 0.0:
			local_aim = Vector3(0.30, 0.40, 0.0)
	await stand(spec.stand,tbl.to_global(local_aim))
	await press()
	return _do("serve table %d" % table)

# Run until done() is true, idling a frame whenever there is nothing to do.
func run_until(done: Callable, frame_budget := 40000) -> bool:
	var spent := 0
	while not done.call():
		var did: String = await step()
		if did == "":
			await frames(1)
			spent += 1
		else:
			spent += 4
		if spent > frame_budget:
			return false
	return true
