extends Node3D

const Person = preload("res://people/person_mh.gd")
const Worker = preload("res://shift_worker.gd")
const Layout = preload("res://layout_v3.gd")
const WALK_SPEED := 2.2
# Hired NPC cashier uses the same host-authoritative POS sale path as players
# (start_sale -> give_change/scan_qr -> complete_sale). Till lock policy:
# busy-lock ("收银中") — while the NPC cashier owns an active sale, players at
# the till see "收银中" and cannot interrupt or double-charge; conversely, if a
# player already owns an active sale, the NPC waits until the till is free.
const CASHIER_STEP_TIME := 0.30
const SINK_STAND := Vector3(3.46, 0, -1.88)
const KITCHEN_AISLE := Vector3(3.9, 0, -1.25)
const SERVICE_PASS := Vector3(3.9, 0, 1.03)
const DINING_AISLE := Vector3(5.45, 0, 1.03)
const DINING_CROSSING := Vector3(5.45, 0, 5.65)
const STACK_STAND := Vector3(-2.55, 0, -1.25)

var service
var shop
var hired := {}
var cashier: Person
var dishwasher: Person
var worker := Worker.new()
var cashier_timer := 0.0
var path: Array = []
var sink_route: Array = []
var plate_id := 0
var pickup_spot := Vector3.ZERO
var carried_model: Node3D

func setup(shop_service, stall) -> void:
	service = shop_service
	shop = stall
	worker.station = 0

func _person(body: Person.Body, tint: String, at: Vector3, yaw: float) -> Person:
	var person := Person.new()
	person.body = body
	add_child(person)
	person.build(shop.art, tint)
	person.position = at
	person.rotation.y = yaw
	shop.art.box(person, Vector3(0, 1.04, Person.APRON_DEPTHS[body] - 0.02),
		Vector3(0.29, 0.48, 0.055), shop.art.material("304c3b"))
	return person

func _show_role(role: String, show_staff: bool) -> void:
	if role == "cashier":
		if show_staff and not cashier:
			cashier = _person(Person.Body.REGULAR, "a67237", Layout.TILL_STAND * Vector3(1, 0, 1), PI / 2)
		if cashier:
			cashier.visible = show_staff
	else:
		if show_staff and not dishwasher:
			dishwasher = _person(Person.Body.SLIM_YOUNG_MAN, "426a74", SINK_STAND, PI)
			worker.view = dishwasher
		if dishwasher:
			dishwasher.visible = show_staff

func set_hired(role: String, hire: bool) -> void:
	if hire:
		hired[role] = true
	else:
		hired.erase(role)
		if role == "cashier":
			cashier_timer = 0.0
			if service and service.sale_owner_station() == service.NPC_CASHIER_STATION:
				service.cancel_sale(service.NPC_CASHIER_STATION)
		elif role == "dishwasher":
			if worker.hand == "dirty":
				# Return the plate via a real dish, even when the basin is occupied.
				shop.spawn_dish(pickup_spot, "dirty", shop.next_dish_id)
				shop.next_dish_id += 1
			elif worker.hand == "plate":
				_use(shop.stations.stack)
			worker.hand = ""
			path.clear()
			sink_route.clear()
			plate_id = 0
			dishwasher.position = SINK_STAND
			dishwasher.rotation.y = PI
			_pose(0.0)
	_show_role(role, hire)

func _pose(walk_dt: float) -> void:
	if not dishwasher:
		return
	dishwasher.pose(false, walk_dt)
	if carried_model and carried_model.get_meta("item") != worker.hand:
		carried_model.queue_free()
		carried_model = null
	if not carried_model and worker.hand != "":
		carried_model = shop.item_model(dishwasher, worker.hand)
		carried_model.set_meta("item", worker.hand)
		carried_model.position = Vector3(0, 0.94, 0.36)
	dishwasher.carry_crate(worker.hand != "")

func _use(target: StaticBody3D, action := "use") -> void:
	shop.staff_interact(worker, target, action)
	_pose(0.0)

func _walk(dt: float) -> void:
	var point: Vector3 = path[0]
	var heading := point - dishwasher.position
	if heading.length_squared() > 0.0001:
		dishwasher.rotation.y = atan2(heading.x, heading.z)
	dishwasher.position = dishwasher.position.move_toward(point, dt * WALK_SPEED)
	if dishwasher.position.is_equal_approx(point):
		path.pop_front()
	_pose(dt)

func _look_at(target: Vector3) -> void:
	var heading := target - dishwasher.position
	dishwasher.rotation.y = atan2(heading.x, heading.z)

func _find_plate() -> void:
	for table in service.active_tables():
		if service.guest_at_table(table):
			continue
		for dish in shop.table_dishes(table):
			if dish.get_meta("item") != "dirty":
				continue
			plate_id = dish.get_meta("id")
			var to_table: Array = Layout.TABLES[table].from_seat.duplicate()
			to_table.reverse()
			path = [KITCHEN_AISLE, SERVICE_PASS, DINING_AISLE, DINING_CROSSING] + to_table
			sink_route = path.duplicate()
			sink_route.reverse()
			sink_route.append(SINK_STAND)
			return

func _tick_cashier(dt: float) -> void:
	if not hired.has("cashier") or not service:
		cashier_timer = 0.0
		return
	var npc_station: int = service.NPC_CASHIER_STATION
	if service.is_sale_active():
		if service.sale_owner_station() != npc_station:
			# A player is actively working the till; wait until they finish.
			cashier_timer = 0.0
			return
		cashier_timer += dt
		if cashier_timer < CASHIER_STEP_TIME:
			return
		cashier_timer = 0.0
		var sale: Dictionary = service.active_sale
		var res := {}
		if str(sale.get("method", "")) == "ewallet":
			res = service.scan_qr(npc_station)
		else:
			var due := int(sale.get("change_due_sen", 0))
			var given := int(sale.get("change_given_sen", 0))
			if given < due:
				for denom in service.make_change_denoms(due - given):
					service.give_change(denom, npc_station)
				if cashier:
					cashier.reach()
				return
			res = service.complete_sale(npc_station)
		if res.get("ok", false):
			if cashier:
				cashier.reach()
			var msg := str(res.get("message", ""))
			if msg != "":
				service.announce(msg)
		return
	cashier_timer = 0.0
	if service._paying_guest() != null:
		var started: Dictionary = service.start_sale(npc_station, Layout.TILL_STAND)
		if started.get("ok", false) and cashier:
			cashier.reach()

func tick(dt: float) -> void:
	_tick_cashier(dt)
	if not hired.has("dishwasher"):
		return
	if not path.is_empty():
		_walk(dt)
		return
	var sink = shop.dishwash
	if plate_id != 0:
		var plate: StaticBody3D = shop.find_dish(plate_id)
		if plate and plate.get_meta("item") == "dirty":
			pickup_spot = plate.global_position
			_look_at(pickup_spot)
			if sink.can_drop():
				_use(plate)
		plate_id = 0
		path = sink_route
		sink_route = []
		return
	if worker.hand == "plate":
		_look_at(shop.stations.stack.global_position)
		_use(shop.stations.stack)
		path = [KITCHEN_AISLE, SINK_STAND]
		return
	_pose(0.0)
	# If someone filled the sink during the trip, leave the collected plate at
	# its pickup spot, then finish what's already in the basin.
	if worker.hand == "dirty" and not sink.can_drop():
		shop.spawn_dish(pickup_spot, "dirty", shop.next_dish_id)
		shop.next_dish_id += 1
		worker.hand = ""
		_pose(0.0)
	if worker.hand == "dirty":
		_look_at(sink.tub_body.global_position)
		_use(sink.tub_body)
	elif sink.racked > 0 and (not sink.has_plate or sink.racked == sink.CAPACITY):
		_look_at(sink.rack_body.global_position)
		_use(sink.rack_body)
		path = [KITCHEN_AISLE, STACK_STAND]
	elif sink.needs_scrub() and sink.remaining <= 0.0:
		_look_at(sink.aim_point())
		dishwasher.reach()
		_use(sink.sink_body, "wash")
	elif not sink.has_plate:
		_find_plate()

func capture() -> Dictionary:
	var data := {"hired":hired.duplicate(), "path":path.duplicate(), "sink_route":sink_route.duplicate(),
		"target":plate_id, "pickup":pickup_spot, "hand":worker.hand,
		"position":dishwasher.position if dishwasher else SINK_STAND, "yaw":dishwasher.rotation.y if dishwasher else PI}
	if cashier_timer > 0.0:
		data["cashier_timer"] = cashier_timer
	return data

func apply(data: Dictionary, animate_dt: float) -> void:
	hired = data.get("hired", {}).duplicate()
	cashier_timer = float(data.get("cashier_timer", 0.0))
	for role in ["cashier", "dishwasher"]:
		_show_role(role, hired.has(role))
	path = data.get("path", []).duplicate()
	sink_route = data.get("sink_route", []).duplicate()
	plate_id = data.get("target", 0)
	pickup_spot = data.get("pickup", Vector3.ZERO)
	worker.hand = data.get("hand", "")
	if dishwasher:
		var at: Vector3 = data.get("position", SINK_STAND)
		var moving := not dishwasher.position.is_equal_approx(at)
		dishwasher.position = at
		dishwasher.rotation.y = data.get("yaw", PI)
		_pose(animate_dt if moving else 0.0)
