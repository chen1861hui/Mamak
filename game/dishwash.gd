extends Node3D

# Kitchen dishwashing sink, visibly smeared dirty plates, and dynamic plate
# stack visuals. Built using stall_art helpers so visual files stay untouched.
const SCRUBS := 3
const SCRUB_TIME := 0.42
const CAPACITY := 6
const SINK_POS := Vector3(3.46, 0.0, -2.69)
const BASIN_CENTER := Vector3(0.0, 0.36, 0.03)
const SPONGE_REST := Vector3(-0.22, 0.468, -0.25)
const PLATE_STACK_STEP := 0.013

var art
var sink_body: StaticBody3D
var tub_body: StaticBody3D
var rack_body: StaticBody3D
var queued := 0
var racked := 0
var washed := 0
var dirty_stack: Array[Node3D] = []
var slots: Array[Node3D] = []
var stack_plates: Array[Node3D] = []
var stack_hit: CollisionShape3D
var stack_shape: BoxShape3D
var stack_base_size: Vector3
var shown_plates := -1
var has_plate := false
var scrubs := 0
var remaining := 0.0
var basin_plate: Node3D
var basin_smears: Array[Node3D] = []
var basin_suds: Node3D
var basin_water: MeshInstance3D
var sponge: Node3D

func build(shop_art, plate_station: Node3D, stack: StaticBody3D, max_plates: int) -> void:
	art = shop_art
	_build_sink()
	stack_hit = stack.get_child(0) as CollisionShape3D
	stack_shape = stack_hit.shape as BoxShape3D
	stack_base_size = stack_shape.size
	_bind_stack(plate_station, max_plates)
	_pose()

func _build_sink() -> void:
	var steel: Material = art.material("a6b0ad", 0.52, 0.32)
	var tube: Material = art.material("7d8b86", 0.50, 0.40)
	var basin_dark: Material = art.material("6d7876", 0.48, 0.38)
	var chrome: Material = art.material("cfd8d6", 0.78, 0.18)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.76, 0.88, 0.90, 0.58)
	water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_mat.roughness = 0.18

	sink_body = art.surface(self, SINK_POS + Vector3(0, 0.45, 0), Vector3(1.86, 0.90, 0.68), "sink")
	tub_body = art.surface(sink_body, Vector3(0.60, 0.46, 0.03), Vector3(0.54, 0.08, 0.49), "tub")
	rack_body = art.surface(sink_body, Vector3(-0.61, 0.61, 0.03), Vector3(0.54, 0.38, 0.46), "rack")
	for lx in [-0.86, 0.86]:
		for lz in [-0.28, 0.28]:
			art.box(sink_body, Vector3(lx, -0.01, lz), Vector3(0.045, 0.88, 0.045), tube)
	art.box(sink_body, Vector3(0, -0.25, 0), Vector3(1.78, 0.025, 0.60), steel)
	art.box(sink_body, Vector3(0, 0.33, 0.305), Vector3(1.86, 0.24, 0.07), steel)
	art.box(sink_body, Vector3(0, 0.33, -0.275), Vector3(1.86, 0.24, 0.13), steel)
	art.box(sink_body, Vector3(0, 0.525, -0.32), Vector3(1.86, 0.15, 0.03), steel)
	# Two recessed bowls share a stainless divider and a left drainboard.
	for x in [-0.30, 0.30, 0.90]:
		art.box(sink_body, Vector3(x, 0.33, 0.03), Vector3(0.06, 0.24, 0.48), steel)
	for x in [0.0, 0.60]:
		art.box(sink_body, Vector3(x, 0.215, 0.03), Vector3(0.54, 0.02, 0.48), basin_dark)
		art.disc(sink_body, Vector3(x, 0.228, 0.03), 0.042, 0.006, chrome)
		art.disc(sink_body, Vector3(x, 0.232, 0.03), 0.028, 0.004, art.material("2a3130"))
	basin_water = art.box(sink_body, Vector3(0, 0.35, 0.03), Vector3(0.54, 0.008, 0.48), water_mat)
	# Removable blue bus tub nested in the right bowl.
	var blue: Material = art.material("28647c", 0.0, 0.52)
	art.box(tub_body, Vector3(0, -0.115, 0), Vector3(0.51, 0.02, 0.46), blue)
	for side in [-1, 1]:
		art.box(tub_body, Vector3(0, -0.036, side * 0.22), Vector3(0.51, 0.15, 0.02), blue)
		art.box(tub_body, Vector3(side * 0.245, -0.036, 0), Vector3(0.02, 0.15, 0.42), blue)
		art.box(tub_body, Vector3(side * 0.25, 0.037, 0), Vector3(0.045, 0.02, 0.45), blue)
	# Upright enamel plates in six individual wire slots.
	art.box(sink_body, Vector3(-0.63, 0.33, 0.03), Vector3(0.60, 0.24, 0.48), steel)
	for z in [-0.13, 0.13]:
		art.box(rack_body, Vector3(0,-0.137,z), Vector3(0.55,0.026,0.022), tube)
	for i in range(CAPACITY + 1):
		var x := (i - 3) * 0.084
		for z in [-0.13, 0.13]:
			art.box(rack_body, Vector3(x,-0.062,z), Vector3(0.009,0.15,0.009), chrome)
		art.box(rack_body, Vector3(x,0.013,0), Vector3(0.009,0.009,0.27), chrome)
		if i == CAPACITY:
			break
		var clean: Node3D = art.plate(rack_body)
		clean.rotation.z = PI * 0.5
		clean.position = Vector3(x + 0.055, 0.022, 0)
		slots.append(clean)
		var dirty := dirty_plate(tub_body)
		dirty.position = Vector3(0, -0.105 + i * 0.023, 0)
		dirty_stack.append(dirty)
	for label in [["BERSIH", -0.61], ["BASUH", 0.0], ["KOTOR", 0.60]]:
		art.sign_text(sink_body, Vector3(label[1], 0.37, 0.342), label[0], 0.00105, Color("173c3e"))
	# Gooseneck faucet and handles.
	art.disc(sink_body, Vector3(-0.03, 0.46, -0.22), 0.032, 0.02, chrome)
	art.disc(sink_body, Vector3(-0.03, 0.57, -0.22), 0.014, 0.22, chrome)
	var neck: MeshInstance3D = art.disc(sink_body, Vector3(-0.03, 0.675, -0.145), 0.013, 0.16, chrome)
	neck.rotation.x = PI / 2
	art.disc(sink_body, Vector3(-0.03, 0.645, -0.07), 0.013, 0.06, chrome)
	for side in [-1, 1]:
		art.disc(sink_body, Vector3(-0.03 + side * 0.10, 0.47, -0.22), 0.016, 0.035, chrome)
		art.box(sink_body, Vector3(-0.03 + side * 0.10, 0.495, -0.22), Vector3(0.06, 0.014, 0.018), chrome)
	# Sponge on the drainboard.
	sponge = Node3D.new()
	sink_body.add_child(sponge)
	sponge.position = SPONGE_REST
	art.box(sponge, Vector3.ZERO, Vector3(0.11, 0.028, 0.075), art.material("e0be42", 0.0, 0.85))
	art.box(sponge, Vector3(0, 0.017, 0), Vector3(0.112, 0.008, 0.077), art.material("2f6e3f", 0.0, 0.92))
	# Plate resting inside the basin while being washed.
	basin_plate = Node3D.new()
	sink_body.add_child(basin_plate)
	basin_plate.position = BASIN_CENTER
	art.plate(basin_plate)
	basin_smears = _add_smears(basin_plate)
	basin_suds = Node3D.new()
	basin_plate.add_child(basin_suds)
	var foam: Material = art.material("f6fbfa", 0.0, 0.35)
	for bubble in [
		[Vector3(-0.06, 0.020, -0.03), 0.048],
		[Vector3(0.05, 0.021, 0.02), 0.055],
		[Vector3(0.00, 0.022, -0.07), 0.036],
		[Vector3(-0.09, 0.019, 0.06), 0.040],
		[Vector3(0.08, 0.019, -0.05), 0.038],
	]:
		art.disc(basin_suds, bubble[0], bubble[1], 0.008, foam)

func _bind_stack(plate_station: Node3D, max_plates: int) -> void:
	stack_plates.clear()
	for child in plate_station.get_children():
		if child is Node3D and not (child is StaticBody3D):
			if Vector2(child.position.x - 0.45, child.position.z + 0.24).length() < 0.05 and child.position.y >= 0.49:
				stack_plates.append(child)
	stack_plates.sort_custom(func(a, b): return a.position.y < b.position.y)
	while stack_plates.size() < max_plates:
		var idx := stack_plates.size()
		var p: Node3D = art.plate(plate_station)
		p.position = Vector3(0.45, 0.50 + PLATE_STACK_STEP * idx, -0.24)
		stack_plates.append(p)

func show_stack(count: int) -> void:
	if shown_plates == count:
		return
	shown_plates = count
	for i in range(stack_plates.size()):
		stack_plates[i].visible = i < count
	var extra_height := maxf(0.0, PLATE_STACK_STEP * maxi(0, count - 1) + 0.027 - stack_base_size.y)
	stack_shape.size = stack_base_size + Vector3.UP * extra_height
	stack_hit.position.y = extra_height * 0.5

func dirty_plate(parent: Node3D) -> Node3D:
	var holder := Node3D.new()
	holder.name = "DirtyPlate"
	parent.add_child(holder)
	art.plate(holder)
	_add_smears(holder)
	return holder

func _add_smears(parent: Node3D) -> Array[Node3D]:
	var smears: Array[Node3D] = []
	var curry: Material = art.material("8d511c", 0.05, 0.28)
	var gravy: Material = art.material("6c3b15", 0.05, 0.34)
	var oil: Material = art.material("b37e32", 0.08, 0.22)
	var spots := [
		[Vector3(-0.04, 0.0135, 0.02), 0.072, Vector3(1.35, 1.0, 0.85), curry],
		[Vector3(0.06, 0.0138, -0.04), 0.058, Vector3(0.95, 1.0, 1.30), gravy],
		[Vector3(0.01, 0.0133, 0.07), 0.050, Vector3(1.25, 1.0, 0.78), oil],
		[Vector3(-0.09, 0.0140, -0.05), 0.036, Vector3(1.10, 1.0, 1.10), gravy],
		[Vector3(0.08, 0.0142, 0.06), 0.028, Vector3(1.40, 1.0, 0.75), curry],
	]
	for spec in spots:
		var patch: MeshInstance3D = art.disc(parent, spec[0], spec[1], 0.003, spec[3])
		patch.scale = spec[2]
		smears.append(patch)
	return smears

func aim_point() -> Vector3:
	return SINK_POS + Vector3(0, 0.85, 0)

func needs_scrub() -> bool:
	return has_plate and scrubs < SCRUBS

func can_drop() -> bool:
	return queued < CAPACITY

# One atomic transfer at each boundary. A seventh washed plate waits in
# the basin when the rack is full until somebody takes a clean one.
func _transfer() -> void:
	if has_plate and scrubs == SCRUBS and remaining <= 0.0 and racked < CAPACITY:
		racked += 1
		washed += 1
		has_plate = false
		scrubs = 0
	if not has_plate and queued > 0:
		queued -= 1
		has_plate = true
		scrubs = 0
		remaining = 0.0
	_pose()

func put_plate() -> bool:
	if not can_drop():
		return false
	queued += 1
	_transfer()
	return true

func take_plate() -> bool:
	if racked == 0:
		return false
	racked -= 1
	_transfer()
	return true

func scrub() -> void:
	if has_plate and scrubs < SCRUBS and remaining <= 0.0:
		scrubs += 1
		remaining = SCRUB_TIME
		_pose()

func scrub_complete() -> void:
	if has_plate and scrubs < SCRUBS:
		scrubs = SCRUBS
		remaining = 0.0
		_transfer()

func advance(dt: float) -> void:
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - dt)
		if remaining == 0.0:
			_transfer()
		else:
			_pose()

func preview_scrub(offset: float) -> void:
	if not has_plate:
		return
	var shift := clampf(offset, -1.0, 1.0) * 0.065
	basin_plate.position = BASIN_CENTER + Vector3(shift * 0.35, 0.012, 0.0)
	sponge.position = BASIN_CENTER + Vector3(shift, 0.036, 0.0)
	basin_suds.visible = true

func _pose() -> void:
	if not is_instance_valid(basin_plate):
		return
	for i in CAPACITY:
		dirty_stack[i].visible = i < queued
		slots[i].visible = i < racked
	basin_plate.visible = has_plate
	basin_water.visible = has_plate
	if not has_plate:
		sponge.position = SPONGE_REST
		basin_suds.visible = false
		return
	var shown_smears := 0
	if scrubs == 0:
		shown_smears = basin_smears.size()
	elif scrubs == 1:
		shown_smears = 3
	elif scrubs == 2:
		shown_smears = 1
	for i in range(basin_smears.size()):
		basin_smears[i].visible = i < shown_smears
	if remaining > 0.0:
		var t := 1.0 - remaining / SCRUB_TIME
		var wobble := sin(TAU * t * 1.5)
		basin_plate.position = BASIN_CENTER + Vector3(wobble * 0.025, 0.015, 0.0)
		sponge.position = BASIN_CENTER + Vector3(wobble * 0.075, 0.038, 0.0)
		basin_suds.visible = true
	else:
		basin_plate.position = BASIN_CENTER
		sponge.position = SPONGE_REST
		basin_suds.visible = scrubs > 0 and scrubs < SCRUBS

func capture() -> Dictionary:
	return {"queued": queued, "racked": racked, "washed": washed, "has_plate": has_plate, "scrubs": scrubs, "remaining": remaining}

func apply(state: Dictionary) -> void:
	# Older v2 saves have just a basin. Move any finished plate to slot one.
	queued = int(state.get("queued", 0))
	racked = int(state.get("racked", 0))
	washed = int(state.get("washed", racked))
	has_plate = state.get("has_plate", false)
	scrubs = int(state.get("scrubs", 0))
	remaining = float(state.get("remaining", 0.0))
	_transfer()
