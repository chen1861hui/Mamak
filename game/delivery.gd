extends Node3D

# The supplier's lorry. Crates ordered on the kitchen computer ride one truck:
# a short lead time, the drive up the lane, abang carrying each crate onto the
# shop apron, then the drive away. Everything visible is derived from
# (state, t, load, unloaded, spot) so a save or a network snapshot can resume it.
const Layout = preload("res://layout_v3.gd")
enum State { IDLE, LEAD, DRIVE_IN, UNLOAD, DRIVE_OUT }
const LEAD_TIME := 11.0
const DRIVE_TIME := 4.5
const CRATE_CYCLE := 3.0
const WALK_OUT := 1.2
const DROP_AT := 1.45
const WALK_BACK := 1.4
const LANE_Z := Layout.DELIVERY_LANE_Z
const STOP_X := Layout.DELIVERY_STOP_X
const FAR_X := Layout.DELIVERY_FAR_X
const MAX_LOAD := 4
const DROP_SPOTS := Layout.DELIVERY_DROP_SPOTS
var service
var art
var state := State.IDLE
var t := 0.0
var pending: Array = []
var cargo: Array = []
var unloaded := 0
var spot := DROP_SPOTS[0]
var truck := Node3D.new()
var shutter: Node3D
var bed_crates: Array[Node3D] = []
var abang
var abang_crate: Node3D

func build(owner_service, shop_art) -> void:
	service = owner_service
	art = shop_art
	add_child(truck)
	shutter = art.street.get_node("Architecture/ServiceLaneBackdrop/LoadingShutter")
	var cab_paint: Material = art.material("2f5d86",0.2,0.45)
	var chassis: Material = art.material("2a2c2b",0.3,0.6)
	var glass: Material = art.material("1c2a30",0.4,0.12)
	var plank: Material = art.material("8a6a45")
	# The lorry faces +x; the cargo bed trails behind the cab.
	art.box(truck,Vector3(-0.2,0.52,0),Vector3(4.1,0.22,1.46),chassis)
	art.box(truck,Vector3(1.38,1.22,0),Vector3(1.05,1.20,1.50),cab_paint)
	art.box(truck,Vector3(1.92,1.40,0),Vector3(0.03,0.52,1.30),glass)
	art.box(truck,Vector3(1.38,1.47,0.752),Vector3(0.62,0.42,0.012),glass)
	art.box(truck,Vector3(1.38,1.47,-0.752),Vector3(0.62,0.42,0.012),glass)
	art.box(truck,Vector3(1.92,0.82,0),Vector3(0.06,0.26,1.48),art.material("9aa3a2",0.6,0.3))
	art.box(truck,Vector3(-0.78,0.66,0),Vector3(2.85,0.06,1.50),plank)
	for side in [-1,1]:
		art.box(truck,Vector3(-0.78,0.88,side*0.74),Vector3(2.85,0.40,0.04),plank)
		art.sign_text(truck,Vector3(1.38,1.05,side*0.756),"BEKALAN ROTI",0.0016,Color("f2e6c4")).rotation.y = 0.0 if side>0 else PI
	art.box(truck,Vector3(-2.19,0.88,0),Vector3(0.04,0.40,1.50),plank)
	for x in [-1.45,1.25]:
		for side in [-1,1]:
			var wheel = art.disc(truck,Vector3(x,0.34,side*0.66),0.33,0.24,chassis)
			wheel.rotation.x = PI/2
	for side in [-1,1]:
		art.disc(truck,Vector3(1.93,0.85,side*0.55),0.06,0.02,art.material("fff1c8",0.0,0.2)).rotation.z = PI/2
	for i in range(MAX_LOAD):
		var crate: Node3D = art.crate(truck)
		crate.position = Vector3(-0.35-i*0.56,0.69,0)
		bed_crates.append(crate)
	abang = preload("res://people/person_mh.gd").new()
	add_child(abang)
	abang.build(art,"df9b29")
	abang_crate = art.crate(abang)
	abang_crate.position = Vector3(0,0.97,0.37)
	_pose()

func order(packages: Array) -> void:
	pending.append_array(packages)
	if state == State.IDLE:
		state = State.LEAD
		t = 0.0

func in_transit() -> int:
	return pending.size() + cargo.size() - unloaded

func eta() -> int:
	return _package_eta(0) if in_transit() > 0 else 0

func _package_eta(index: int) -> int:
	var aboard := cargo.size() - unloaded
	var next_run := DRIVE_TIME + LEAD_TIME + DRIVE_TIME + DROP_AT
	match state:
		State.LEAD:
			return ceili(LEAD_TIME - t + DRIVE_TIME + DROP_AT + index * CRATE_CYCLE)
		State.DRIVE_IN, State.UNLOAD:
			var before_unload := DRIVE_TIME - t if state == State.DRIVE_IN else -t
			if index < aboard:
				return ceili(before_unload + (unloaded + index) * CRATE_CYCLE + DROP_AT)
			return ceili(before_unload + cargo.size() * CRATE_CYCLE + next_run + (index - aboard) * CRATE_CYCLE)
		State.DRIVE_OUT:
			return ceili(next_run - t + index * CRATE_CYCLE)
	return 0

func status_text() -> String:
	match state:
		State.LEAD: return "abang 装车中 · 约 %d 秒到后门" % eta()
		State.DRIVE_IN: return "abang 的货车开进后巷了"
		State.UNLOAD: return "abang 正在后门卸货"
		State.DRIVE_OUT: return "下一车约 %d 秒到" % eta() if not pending.is_empty() else ""
	return ""

func transit_orders() -> Array:
	var orders := {}
	var packages := cargo.slice(unloaded) + pending
	for i in range(packages.size()):
		var package: Dictionary = packages[i]
		var id: int = package.order
		if not orders.has(id):
			orders[id] = {"id":id, "eta":_package_eta(i), "items":{}}
		var items: Dictionary = orders[id].items
		items[package.sku] = items.get(package.sku, 0) + package.units
	return orders.values()

func tick(dt: float) -> void:
	if state == State.IDLE:
		return
	t += dt
	match state:
		State.LEAD:
			if t >= LEAD_TIME:
				cargo = pending.slice(0,MAX_LOAD)
				pending = pending.slice(cargo.size())
				unloaded = 0
				state = State.DRIVE_IN
				t = 0.0
		State.DRIVE_IN:
			if t >= DRIVE_TIME:
				state = State.UNLOAD
				t = 0.0
				spot = _free_spot()
				service.announce("abang 的货车到后巷了，正在后门卸货。")
		State.UNLOAD:
			var next_cycle := unloaded*CRATE_CYCLE
			if unloaded < cargo.size() and t - dt < next_cycle and t >= next_cycle:
				spot = _free_spot()
			if unloaded < cargo.size() and t >= next_cycle + DROP_AT:
				service.drop_supply(spot,cargo[unloaded])
				unloaded += 1
			if t >= cargo.size()*CRATE_CYCLE:
				state = State.DRIVE_OUT
				cargo.clear()
				unloaded = 0
				t = 0.0
				service.announce("货已卸在后门外。面团搬到面料碗，新盘子搬到盘叠。")
		State.DRIVE_OUT:
			if t >= DRIVE_TIME:
				state = State.IDLE if pending.is_empty() else State.LEAD
				t = 0.0
	_pose()

func _free_spot() -> Vector3:
	for candidate in DROP_SPOTS:
		var taken := false
		for dish in get_tree().get_nodes_in_group("dishes"):
			if Vector2(dish.global_position.x-candidate.x,dish.global_position.z-candidate.z).length() < 0.62:
				taken = true
		if not taken:
			return candidate
	return DROP_SPOTS[unloaded % DROP_SPOTS.size()]

func _pose() -> void:
	truck.visible = state in [State.DRIVE_IN, State.UNLOAD, State.DRIVE_OUT]
	abang.visible = state == State.UNLOAD
	var x := STOP_X
	# The lane is a dead end. Reverse into the screened loading bay instead
	# of driving through the far pavement and disappearing inside a shop.
	var drive_t := clampf(t / DRIVE_TIME, 0, 1)
	if state == State.DRIVE_IN:
		x = lerpf(-FAR_X, STOP_X, smoothstep(0, 1, drive_t))
	elif state == State.DRIVE_OUT:
		x = lerpf(STOP_X, -FAR_X, smoothstep(0, 1, drive_t))
	shutter.position.y = 1.6 + (3.2 * smoothstep(-FAR_X, -38.5, x) if truck.visible else 0.0)
	truck.position = Vector3(x,0,LANE_Z)
	if state != State.UNLOAD:
		for crate in bed_crates:
			crate.visible = truck.visible and bed_crates.find(crate) < cargo.size() - unloaded
		return
	# Abang steps off beside the cargo bed, carries one crate to the apron, walks back.
	var k := clampi(floori(t/CRATE_CYCLE),0,maxi(cargo.size()-1,0))
	var phase := t - k*CRATE_CYCLE
	var carrying := k >= unloaded and phase < DROP_AT
	var aboard := cargo.size() - unloaded - (1 if carrying else 0)
	for i in range(bed_crates.size()):
		bed_crates[i].visible = i < aboard
	var tail := Layout.DELIVERY_TAIL
	var stop := spot + (tail-spot).normalized()*0.42
	var progress := 1.0
	var stride := 0.0
	if phase < WALK_OUT:
		progress = phase/WALK_OUT
		stride = 0.016
	elif phase > DROP_AT + 0.2:
		progress = 1.0 - clampf((phase-DROP_AT-0.2)/WALK_BACK,0,1)
		stride = 0.016 if progress > 0.0 else 0.0
	var heading := (spot-tail) if phase < DROP_AT + 0.2 else (tail-spot)
	abang.position = tail.lerp(stop,progress)
	abang.rotation.y = atan2(heading.x,heading.z)
	abang.pose(false,stride)
	abang.carry_crate(carrying)
	abang_crate.visible = carrying

func capture() -> Dictionary:
	return {"state":state,"t":t,"pending_packages":pending.duplicate(true),"cargo":cargo.duplicate(true),"unloaded":unloaded,"spot":spot}

func apply(data: Dictionary) -> void:
	state = data.state
	t = data.t
	pending = data.get("pending_packages",_legacy_packages(data.get("pending",0))).duplicate(true)
	cargo = data.get("cargo",_legacy_packages(data.get("load",0))).duplicate(true)
	unloaded = data.unloaded
	spot = data.spot
	_pose()

func _legacy_packages(count: int) -> Array:
	var packages := []
	for i in range(count):
		packages.append({"sku":"crate","units":1,"order":0})
	return packages
