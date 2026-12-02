extends Node3D

# The supplier's lorry. Crates ordered on the kitchen computer ride one truck:
# a short lead time, the drive up the lane, abang carrying each crate onto the
# shop apron, then the drive away. Everything visible is derived from
# (state, t, load, unloaded, spot) so a save or a network snapshot can resume it.
enum State { IDLE, LEAD, DRIVE_IN, UNLOAD, DRIVE_OUT }
const LEAD_TIME := 11.0
const DRIVE_TIME := 4.5
const CRATE_CYCLE := 3.0
const WALK_OUT := 1.2
const DROP_AT := 1.45
const WALK_BACK := 1.4
const LANE_Z := 9.5
const STOP_X := 1.3
const FAR_X := 20.0
const MAX_LOAD := 4
const DROP_SPOTS := [Vector3(0.55,0,7.25),Vector3(1.25,0,7.25),Vector3(1.95,0,7.25),
	Vector3(0.55,0,7.95),Vector3(1.25,0,7.95),Vector3(1.95,0,7.95),Vector3(-0.15,0,7.6),Vector3(2.65,0,7.6)]
var service
var art
var state := State.IDLE
var t := 0.0
var pending := 0
var load := 0
var unloaded := 0
var spot := Vector3(0.55,0,7.25)
var truck := Node3D.new()
var bed_crates: Array[Node3D] = []
var abang
var abang_crate: Node3D

func build(owner_service, shop_art) -> void:
	service = owner_service
	art = shop_art
	add_child(truck)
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
	abang = preload("res://customer.gd").new()
	add_child(abang)
	abang.build(art,"c58f2e")
	abang_crate = art.crate(abang)
	abang_crate.position = Vector3(0,0.86,0.30)
	_pose()

func order(crates: int) -> void:
	pending += crates
	if state == State.IDLE:
		state = State.LEAD
		t = 0.0

func in_transit() -> int:
	return pending + load - unloaded

func eta() -> int:
	match state:
		State.LEAD: return ceili(LEAD_TIME - t + DRIVE_TIME + DROP_AT)
		State.DRIVE_IN: return ceili(DRIVE_TIME - t + DROP_AT)
		State.UNLOAD: return ceili(maxf(0.0, unloaded*CRATE_CYCLE + DROP_AT - t))
		State.DRIVE_OUT: return ceili(DRIVE_TIME - t + LEAD_TIME + DRIVE_TIME + DROP_AT)
	return 0

func status_text() -> String:
	match state:
		State.LEAD: return "abang 装车中 · 约 %d 秒到门口" % eta()
		State.DRIVE_IN: return "abang 的货车开过来了"
		State.UNLOAD: return "abang 正在卸货"
		State.DRIVE_OUT: return "下一车约 %d 秒到" % eta() if pending>0 else ""
	return ""

func tick(dt: float) -> void:
	if state == State.IDLE:
		return
	t += dt
	match state:
		State.LEAD:
			if t >= LEAD_TIME:
				load = mini(pending,MAX_LOAD)
				pending -= load
				unloaded = 0
				state = State.DRIVE_IN
				t = 0.0
		State.DRIVE_IN:
			if t >= DRIVE_TIME:
				state = State.UNLOAD
				t = 0.0
				spot = _free_spot()
				service.announce("abang 的货车到门口了，正在卸货。")
		State.UNLOAD:
			var next_cycle := unloaded*CRATE_CYCLE
			if unloaded < load and t - dt < next_cycle and t >= next_cycle:
				spot = _free_spot()
			if unloaded < load and t >= next_cycle + DROP_AT:
				service.shop.drop_crate(spot,service.CRATE_PORTIONS)
				unloaded += 1
			if t >= load*CRATE_CYCLE:
				state = State.DRIVE_OUT
				t = 0.0
				service.announce("货已卸在店门口。把面料箱搬进店，倒进面料碗。")
		State.DRIVE_OUT:
			if t >= DRIVE_TIME:
				load = 0
				unloaded = 0
				state = State.LEAD if pending > 0 else State.IDLE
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
	if state == State.DRIVE_IN:
		x = lerpf(-FAR_X,STOP_X,ease(clampf(t/DRIVE_TIME,0,1),0.4))
	elif state == State.DRIVE_OUT:
		x = lerpf(STOP_X,FAR_X,ease(clampf(t/DRIVE_TIME,0,1),2.2))
	truck.position = Vector3(x,0,LANE_Z)
	if state != State.UNLOAD:
		for crate in bed_crates:
			crate.visible = truck.visible and bed_crates.find(crate) < load - unloaded
		return
	# Abang steps off beside the cargo bed, carries one crate to the apron, walks back.
	var k := clampi(floori(t/CRATE_CYCLE),0,maxi(load-1,0))
	var phase := t - k*CRATE_CYCLE
	var carrying := k >= unloaded and phase < DROP_AT
	var aboard := load - unloaded - (1 if carrying else 0)
	for i in range(bed_crates.size()):
		bed_crates[i].visible = i < aboard
	var tail := Vector3(STOP_X-0.9,0,8.65)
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
	abang_crate.visible = carrying

func capture() -> Dictionary:
	return {"state":state,"t":t,"pending":pending,"load":load,"unloaded":unloaded,"spot":spot}

func apply(data: Dictionary) -> void:
	state = data.state
	t = data.t
	pending = data.pending
	load = data.load
	unloaded = data.unloaded
	spot = data.spot
	_pose()
