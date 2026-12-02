extends RefCounted

const Interior = preload("res://art/interior.gd")
var palette := {}
const ATLAS = preload("res://worktop-atlas.png")
const Layout = preload("res://layout_v3.gd")
var daylight := preload("res://stall_daylight.gd").new()
var roti_mesh: ArrayMesh
var round_roti_mesh: ArrayMesh
var plate_mesh: ArrayMesh

func worktop(quadrant: Vector2, metal: float, rough: float, meters: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://worktop.gdshader")
	mat.set_shader_parameter("atlas",ATLAS)
	mat.set_shader_parameter("grain",preload("res://art/surface-grain.png"))
	mat.set_shader_parameter("quadrant",quadrant)
	mat.set_shader_parameter("metallicity",metal)
	mat.set_shader_parameter("surface_roughness",rough)
	mat.set_shader_parameter("scale_m",meters)
	return mat

func material(tint: String, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var key := "%s:%s:%s" % [tint, metal, rough]
	if not palette.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(tint)
		m.metallic = metal
		m.roughness = rough
		var grain := FastNoiseLite.new()
		grain.frequency = 0.065
		var grain_map := NoiseTexture2D.new()
		grain_map.width = 192
		grain_map.height = 192
		grain_map.seamless = true
		grain_map.noise = grain
		var variation := Gradient.new()
		variation.colors = PackedColorArray([Color("ebebeb"),Color.WHITE])
		grain_map.color_ramp = variation
		m.albedo_texture = grain_map
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(1.6,15.0,2.0) if metal>0.0 else Vector3.ONE*1.5
		palette[key] = m
	return palette[key]

func part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = pos
	return instance

func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return part(parent, mesh, pos, mat)

func disc(parent: Node3D, pos: Vector3, r: float, height: float, mat: Material, top := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 36
	mesh.bottom_radius = r
	mesh.top_radius = r if top < 0.0 else top
	mesh.height = height
	return part(parent, mesh, pos, mat)

func sign_text(parent: Node3D, pos: Vector3, wording: String, scale_px: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = wording
	label.font_size = 64
	label.pixel_size = scale_px
	label.outline_size = 0
	label.modulate = color
	parent.add_child(label)
	label.position = pos
	return label

func surface(parent: Node3D, pos: Vector3, size: Vector3, tag: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = pos
	body.set_meta("tag", tag)
	body.set_meta("size", size)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	return body

func lamp(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	parent.add_child(light)
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	return light

func build(stall: Node3D) -> Dictionary:
	var steel := worktop(Vector2(0,0.5),0.60,0.30,0.57)
	var tube := material("7d8b86", 0.5)
	var forest := material("184943")
	var cream := material("f1d69a")
	var dark := material("262e2d")
	var plaster := material("cfcbb8")
	var red := material("944734")
	stall.add_child(daylight)
	box(stall, Vector3(0,-0.15,2.0), Vector3(130,0.24,100), material("555b59"))
	surface(stall, Vector3(0,-0.1,1.5), Vector3(46,0.2,34), "ground")
	_corner_shophouse(stall,forest,plaster,cream,tube,dark,steel,red)
	_street(stall,daylight.window_glass,forest,plaster,red,cream,tube,dark)
	var stations := {}
	for spec in [["prep",-2.1],["grill",0.0],["plate",2.1]]:
		var x: float = spec[1]
		var body := surface(stall, Vector3(-x,0.5,0),Vector3(2.04,1.0,1.14),"grill" if spec[0]=="grill" else "counter")
		body.rotation.y = PI
		stations[spec[0]] = body
		var work_y := 0.426 if spec[0]=="grill" else 0.48
		box(body,Vector3(0,work_y,0),Vector3(2.04,0.04,1.14),steel)
		if spec[0] == "grill":
			box(body,Vector3(0,-0.028,0),Vector3(1.91,0.856,1.01),steel)
			box(body,Vector3(0,-0.42,0),Vector3(1.79,0.151,0.92),dark)
			box(body,Vector3(0,0.306,0.508),Vector3(1.87,0.186,0.012),tube)
		else:
			Interior.mount(body, Interior.BENCH.instantiate(), Vector3(0,-0.5,0))
		for side in [-1,1]:
			var rim := disc(body,Vector3(0,work_y+0.006,side*.558),0.012,2.012,tube)
			rim.rotation.z = PI/2
	var g: Node3D = stations.grill
	var iron := worktop(Vector2(0.5,0),0.48,0.35,0.92)
	disc(g,Vector3(0,0.465,0.06),0.445,0.037,dark)
	disc(g,Vector3(0,0.487,0.06),0.465,0.029,iron)
	var lip := TorusMesh.new()
	lip.inner_radius = 0.454
	lip.outer_radius = 0.467
	var rolled := part(g,lip,Vector3(0,0.500,0.06),material("51483b",0.63,0.36))
	rolled.scale.y = 0.68
	for n in range(12):
		box(g,Vector3(-0.30+n*0.054,0.30,0.506),Vector3(0.032,0.083,0.005),dark)
	box(g,Vector3(0,0.54,-0.53),Vector3(2.0,0.11,0.045),steel)
	for x in [-0.72,0.72]:
		var bezel := disc(g,Vector3(x,0.32,0.51),0.061,0.025,steel)
		bezel.rotation.x=PI/2
		disc(bezel,Vector3(0,0.026,0),0.046,0.034,dark)
		box(bezel,Vector3(0,0.046,0.018),Vector3(0.006,0.004,0.025),cream)
	Interior.mount(g,Interior.TOWEL.instantiate(),Vector3(-0.73,0.446,-0.23),-0.13)
	_condiment_pot(g,Vector3(0.72,0.446,-0.23),steel)
	var prep: Node3D = stations.prep
	var bowl := surface(prep,Vector3(-0.55,0.58,-0.26),Vector3(0.43,0.17,0.43),"bowl")
	bowl.add_to_group("counter_props")
	Interior.mount(prep,Interior.BOWL.instantiate(),Vector3(-0.55,0.50,-0.26))
	stations["bowl_fill"] = disc(prep,Vector3(-0.55,0.515,-0.26),0.10,0.002,material("c3b896",0.25,0.23))
	var portion := SphereMesh.new()
	portion.radius = 0.055
	portion.height = 0.078
	var balls: Array[Node3D] = []
	var dough := material("e2cd9e",0.0,0.36)
	for i in range(6):
		var angle := TAU*i/5.0 + 0.18
		var radius := 0.111 if i < 5 else 0.016
		var h := 0.568 if i < 5 else 0.556
		var pos := Vector3(-0.55+cos(angle)*radius,h,-0.26+sin(angle)*radius)
		var ball := part(prep,portion,pos,dough)
		ball.scale = Vector3(1.07,0.97 + 0.06*(i%2),0.96)
		ball.rotation.y = angle
		balls.append(ball)
	stations["bowl_balls"] = balls
	for x in [0.45,0.7]:
		var prop := surface(prep,Vector3(x,0.66,-0.35),Vector3(0.11,0.32,0.11),"bottle")
		prop.add_to_group("counter_props")
		var bottle := material("ceaf78",0.0,0.34)
		disc(prep,Vector3(x,0.62,-0.35),0.055,0.24,bottle)
		disc(prep,Vector3(x,0.755,-0.35),0.055,0.03,bottle,0.029)
		disc(prep,Vector3(x,0.779,-0.35),0.030,0.025,material("78523a"))
		disc(prep,Vector3(x,0.813,-0.35),0.019,0.05,bottle,0.005)
	var rack: Node3D = stations.plate
	var stack := surface(rack,Vector3(0.45,0.546,-0.24),Vector3(0.47,0.092,0.47),"stack")
	stack.add_to_group("counter_props")
	for n in range(5):
		plate(rack).position = Vector3(0.45,0.50+0.013*n,-0.24)
	for number in Layout.TABLES:
		var spec: Dictionary = Layout.TABLES[number]
		var table := surface(stall, spec.pos, Layout.TABLE_SIZE, "table")
		table.rotation.y = spec.rot_y
		table.set_meta("table_number", number)
		table.set_meta("locked", spec.locked)
		var plaque_mat := material("5b615d") if spec.locked else forest
		var number_plate := box(table, Vector3(0, 0.464, 0.0), Vector3(0.18, 0.135, 0.030), plaque_mat)
		for side in [-1, 1]:
			var digits := sign_text(number_plate, Vector3(0, 0, side * 0.018), "%02d" % number, 0.00145, Color("cfd4cf") if spec.locked else Color("fff1d6"))
			digits.rotation.y = PI if side < 0 else 0.0
		if number <= 6:
			Interior.dining(table,number,Layout.TABLE_SIZE)
			continue
		box(table, Vector3(0, 0.36, 0), Vector3(Layout.TABLE_SIZE.x, 0.08, Layout.TABLE_SIZE.z), material("8f948f", 0.2, 0.5) if spec.locked else steel)
		for x in [-0.52, 0.52]:
			for z in [-0.31, 0.31]:
				box(table, Vector3(x, -0.04, z), Vector3(0.045, 0.72, 0.045), tube)
		var stool_mat := material("7a766d") if spec.locked else red
		for dx in [-0.92, 0.92]:
			var seat := Vector3(dx, 0.03, 0.0)
			disc(table, seat, 0.21, 0.075, stool_mat)
			for sx in [-0.13, 0.13]:
				for sz in [-0.13, 0.13]:
					box(table, seat + Vector3(sx, -0.22, sz), Vector3(0.038, 0.40, 0.038), stool_mat)
	return stations

func _corner_shophouse(stall: Node3D, paint: Material, masonry: Material, cream: Material, metal: Material, dark: Material, steel: Material, red: Material) -> void:
	# Interior tiled floor, wrapping five-foot way, awning expansion pad and service lane.
	var tile := Interior.floor_finish()
	var walkway := material("bcbdb3", 0.0, 0.75)
	var expansion_pad := material("cfc7b2", 0.0, 0.78)
	var lane := material("6f7470", 0.0, 0.85)
	var kerb_white := material("e4e2d8", 0.0, 0.75)
	var kerb_black := material("272b2a", 0.0, 0.75)
	box(stall, Vector3(0.0, -0.05, 1.68), Vector3(12.2, 0.10, 9.76), tile)
	# Wrapping five-foot way (front + right side) and neighbour front apron.
	box(stall, Vector3(-3.0, -0.045, 7.50), Vector3(22.2, 0.09, 2.04), walkway)
	box(stall, Vector3(7.05, -0.045, 2.64), Vector3(2.10, 0.09, 11.70), walkway)
	# Awning expansion area pad on the side street with orange-ochre border markers.
	box(stall, Vector3(9.30, -0.045, 2.10), Vector3(2.40, 0.09, 8.60), expansion_pad)
	var mark := material("c86e33", 0.0, 0.65)
	box(stall, Vector3(9.30, 0.004, Layout.EXPANSION_Z_MIN), Vector3(2.36, 0.006, 0.07), mark)
	box(stall, Vector3(9.30, 0.004, Layout.EXPANSION_Z_MAX), Vector3(2.36, 0.006, 0.07), mark)
	box(stall, Vector3(Layout.EXPANSION_X_MIN + 0.04, 0.004, 2.10), Vector3(0.07, 0.006, 8.60), mark)
	box(stall, Vector3(Layout.EXPANSION_X_MAX - 0.04, 0.004, 2.10), Vector3(0.07, 0.006, 8.60), mark)
	# Service lane behind the shop row.
	box(stall, Vector3(-3.5, -0.06, -5.90), Vector3(29.0, 0.08, 5.40), lane)
	# Alternating black/white kerbs along main street (z=8.60) and side street (x=10.65).
	for i in range(28):
		box(stall, Vector3(-17.5 + i * 1.0, -0.02, Layout.MAIN_KERB_Z), Vector3(0.98, 0.14, 0.22), kerb_white if i % 2 == 0 else kerb_black)
	for i in range(13):
		box(stall, Vector3(Layout.SIDE_KERB_X, -0.02, -3.5 + i * 1.0), Vector3(0.22, 0.14, 0.98), kerb_white if i % 2 == 0 else kerb_black)
	# Zebra crossing stripes near the corner on the main street.
	for i in range(5):
		box(stall, Vector3(7.0 + i * 0.80, -0.025, 10.6), Vector3(0.42, 0.01, 2.8), kerb_white)
	# Ground-floor structural walls (back wall split around back door, left party wall, right kitchen wall).
	for w in Layout.WALLS:
		var body := surface(stall, w[0], w[1], w[2])
		box(body, Vector3.ZERO, w[1], masonry)
	# Back wall lintel over the back door + green tile dado + open door leaf outside on left hinge.
	var door_w := Layout.BACK_DOOR_X_MAX - Layout.BACK_DOOR_X_MIN
	var lintel_h := Layout.CEILING_Y - Layout.BACK_DOOR_HEIGHT
	box(stall, Vector3(Layout.BACK_DOOR_CENTER.x, Layout.BACK_DOOR_HEIGHT + lintel_h * 0.5, Layout.SHOP_Z_MIN), Vector3(door_w, lintel_h, 0.16), masonry)
	box(stall, Vector3(Layout.BACK_DOOR_CENTER.x, Layout.BACK_DOOR_HEIGHT, Layout.SHOP_Z_MIN), Vector3(door_w + 0.08, 0.06, 0.20), dark)
	box(stall, Vector3(4.02, 1.15, -3.26), Vector3(1.06, 2.28, 0.06), material("5d6c64"))
	Interior.wall_finishes(self,stall,paint)
	# Open-side square columns (green lower base + cream upper shaft).
	for col in Layout.COLUMNS:
		var cbody := surface(stall, col[0], col[1], "wall")
		var sz: Vector3 = col[1]
		box(cbody, Vector3(0, -sz.y * 0.5 + 0.55, 0), Vector3(sz.x, 1.10, sz.z), paint)
		box(cbody, Vector3(0, 0.55, 0), Vector3(sz.x, sz.y - 1.10, sz.z), masonry)
	# Left party wall stations: drinks bar (teh tarik), curry display cabinet, menu board & TV.
	_build_left_counters(stall)
	# Overhead lighting (ground-floor ceiling tubes).
	for lz in [-1.0, 2.4, 5.2]:
		for lx in [-2.6, 1.4, 4.6]:
			var fixture := box(stall, Vector3(lx, 3.22, lz), Vector3(1.20, 0.05, 0.12), metal)
			fixture.add_to_group("upper_storey")
			var bulb := disc(stall, Vector3(lx, 3.17, lz), 0.022, 1.12, daylight.tube_glass)
			bulb.rotation.z = PI / 2
			bulb.add_to_group("upper_storey")
	for lpos in [Vector3(-2.1, 2.70, -0.8), Vector3(1.6, 2.70, -0.8), Vector3(-4.4, 2.70, 3.3), Vector3(0.5, 2.75, 3.2), Vector3(4.2, 2.75, 4.2)]:
		var light := lamp(stall, lpos, Color("fff1d9") if lpos.z > 0 else Color("faf5e7"), 1.05, 6.6)
		light.shadow_enabled = lpos.z < 0.0
		light.shadow_bias = 0.03
		light.light_size = 0.15
		daylight.tubes.append(light)
	# Upper storey, fascia signboards, five-foot way roof & side-street awning (hidden in top-down shots).
	var upper := Node3D.new()
	upper.name = "UpperStorey"
	upper.add_to_group("upper_storey")
	stall.add_child(upper)
	box(upper, Vector3(1.0, 3.36, 2.64), Vector3(14.2, 0.18, 11.76), masonry)
	# Main-street & side-street fascia signboards (above the overhang slab).
	box(upper, Vector3(0.0, 3.84, 6.62), Vector3(12.25, 0.76, 0.18), paint)
	sign_text(upper, Vector3(-1.1, 3.84, 6.72), "KEDAI  MAMAK", 0.0052, Color("f6e7c2"))
	box(upper, Vector3(3.85, 3.84, 6.72), Vector3(2.45, 0.56, 0.04), cream)
	sign_text(upper, Vector3(3.85, 3.84, 6.75), "BUKA 24 JAM", 0.0024, Color("a82924"))
	var side_sign := box(upper, Vector3(6.14, 3.84, 1.68), Vector3(0.18, 0.76, 9.90), paint)
	var stext := sign_text(side_sign, Vector3(0.10, 0.0, 0.6), "ROTI CANAI  ·  TEH TARIK", 0.0040, Color("f6e7c2"))
	stext.rotation.y = PI / 2
	# Second storey volume with green corner pilasters, barred windows and AC condensers.
	box(upper, Vector3(0.0, 5.40, 1.68), Vector3(12.1, 2.85, 9.70), masonry)
	box(upper, Vector3(0.0, 6.90, 1.68), Vector3(12.3, 0.24, 9.90), paint)
	for cx in [-5.96, 5.96]:
		for cz in [-3.08, 6.46]:
			box(upper, Vector3(cx, 5.40, cz), Vector3(0.42, 2.95, 0.42), paint)
	for wx in [-3.4, 0.0, 3.4]:
		box(upper, Vector3(wx, 5.50, 6.55), Vector3(2.1, 1.20, 0.08), daylight.window_glass)
		box(upper, Vector3(wx, 4.68, 6.72), Vector3(0.75, 0.48, 0.32), material("d8d8cf"))
	for wz in [-0.6, 3.2]:
		box(upper, Vector3(6.08, 5.50, wz), Vector3(0.08, 1.20, 2.2), daylight.window_glass)
		box(upper, Vector3(6.24, 4.68, wz), Vector3(0.32, 0.48, 0.75), material("d8d8cf"))
	# Striped green/cream retractable awning over the side-street expansion area.
	var awning := Node3D.new()
	upper.add_child(awning)
	awning.position = Vector3(8.30, 2.92, 2.10)
	awning.rotation.z = -0.14
	for stripe in range(14):
		var sz := -4.15 + stripe * 0.635
		box(awning, Vector3(0, 0, sz), Vector3(4.50, 0.06, 0.635), paint if stripe % 2 == 0 else cream)
	# Neighbour shophouse units continuing left (-X) along the row.
	for nb in Layout.NEIGHBOURS:
		var nx: float = nb.x
		var nw: float = nb.width
		var nbody := surface(stall, Vector3(nx, 1.65, 1.68), Vector3(nw, 3.30, 9.76), "wall")
		box(nbody, Vector3.ZERO, Vector3(nw, 3.30, 9.76), material(nb.wall_tint))
		box(stall, Vector3(nx, 1.25, 6.58), Vector3(nw - 0.8, 2.50, 0.08), dark)
		box(upper, Vector3(nx, 3.84, 6.62), Vector3(nw - 0.1, 0.74, 0.16), material(nb.sign_color))
		sign_text(upper, Vector3(nx, 3.84, 6.72), nb.name, 0.0036, Color("f6f4ec"))
		box(upper, Vector3(nx, 5.40, 1.68), Vector3(nw, 2.85, 9.70), material(nb.wall_tint))
		box(upper, Vector3(nx, 6.88, 1.68), Vector3(nw + 0.05, 0.22, 9.85), metal)
		box(upper, Vector3(nx, 3.36, 7.50), Vector3(nw, 0.18, 2.04), material(nb.wall_tint))
		for dwx in [-1.4, 1.4]:
			box(upper, Vector3(nx + dwx, 5.50, 6.55), Vector3(1.5, 1.2, 0.08), daylight.window_glass)

func _build_left_counters(stall: Node3D) -> void:
	# Drinks bar (teh tarik station, prop only).
	var bar := surface(stall, Layout.DRINKS_BAR_POS, Layout.DRINKS_BAR_SIZE, "fixture")
	var drinks := Interior.mount(bar,Interior.DRINKS.instantiate(),Vector3(0,-Layout.DRINKS_BAR_POS.y,0),PI/2)
	drinks.scale = Vector3(1.01,0.98/0.88,1.04)
	var curry := surface(stall, Layout.CURRY_DISPLAY_POS, Layout.CURRY_DISPLAY_SIZE, "fixture")
	var cabinet := Interior.mount(curry,Interior.CURRY.instantiate(),Vector3(0,-Layout.CURRY_DISPLAY_POS.y,0),PI/2)
	cabinet.scale = Vector3(1.26,0.98/0.88,1.0)
	var menu := Interior.mount(stall,Interior.Fixtures.menu_board(),Vector3(-5.73,1.90,4.45),PI/2)
	menu.scale = Vector3.ONE*1.33
	var tv := Interior.mount(stall,Interior.Fixtures.wall_tv(),Vector3(-5.69,1.97,2.25),PI/2)
	tv.scale = Vector3.ONE*1.25

func plate(parent: Node3D) -> Node3D:
	if not plate_mesh:
		# Section through a pressed enamel plate, from the eating surface over its
		# rolled rim and back across the underside of the raised foot.
		var section := PackedVector2Array([Vector2(0,0.012),Vector2(0.166,0.012),
			Vector2(0.189,0.015),Vector2(0.212,0.027),Vector2(0.232,0.036),
			Vector2(0.240,0.037),Vector2(0.243,0.035),Vector2(0.241,0.031),
			Vector2(0.233,0.031),Vector2(0.206,0.020),Vector2(0.184,0.010),
			Vector2(0.133,0.007),Vector2(0.130,0.001),Vector2(0.124,0.001),
			Vector2(0.121,0.007),Vector2(0,0.007)])
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEGMENTS := 72
		for ring in range(section.size()):
			for seg in range(SEGMENTS):
				var a := TAU*seg/SEGMENTS
				var glaze := Color("205844") if ring in [3,5,6,7] else Color("f4edd4")
				tool.set_color(glaze)
				tool.add_vertex(Vector3(section[ring].x*0.74*cos(a),section[ring].y,section[ring].x*0.74*sin(a)))
		for ring in range(section.size()-1):
			for seg in range(SEGMENTS):
				var next := (seg+1)%SEGMENTS
				var i := ring*SEGMENTS
				for index in [i+seg,i+SEGMENTS+seg,i+next,i+next,i+SEGMENTS+seg,i+SEGMENTS+next]:
					tool.add_index(index)
		tool.generate_normals()
		plate_mesh = tool.commit()
	var glaze_material := material("ffffff",0.15,0.25)
	glaze_material.vertex_color_use_as_albedo = true
	return part(parent,plate_mesh,Vector3.ZERO,glaze_material)

func _condiment_pot(parent: Node3D, base: Vector3, steel: Material) -> void:
	var pot := Node3D.new()
	parent.add_child(pot)
	pot.position = base
	disc(pot,Vector3(0,0.077,0),0.118,0.154,steel,0.131)
	disc(pot,Vector3(0,0.156,0),0.125,0.003,material("945820",0,0.26))
	var rim := TorusMesh.new()
	rim.inner_radius = 0.123
	rim.outer_radius = 0.134
	part(pot,rim,Vector3(0,0.158,0),steel)
	var ladle := disc(pot,Vector3(-0.064,0.207,0.015),0.006,0.21,steel)
	ladle.rotation.z = 0.56

func _street(stall: Node3D, glass: Material, forest: Material, plaster: Material, red: Material, cream: Material, tube: Material, dark: Material) -> void:
	# Road lane markings on main street (+Z) and side street (+X).
	var dash := material("d6cfb2")
	for x in range(-18, 12, 3):
		box(stall, Vector3(x, -0.025, 13.0), Vector3(1.5, 0.01, 0.14), dash)
	for z in range(-8, 12, 3):
		box(stall, Vector3(15.0, -0.025, z), Vector3(0.14, 0.01, 1.5), dash)
	# Opposite shopfronts across the main street (z = +18.2).
	var main_names := ["KEDAI KOPI", "KEDAI BUKU", "DOBI", "KEDAI RUNCIT", "BAKERI", "RESTORAN"]
	for i in range(main_names.size()):
		var x := -14.0 + i * 5.2
		box(stall, Vector3(x, 3.0, 19.2), Vector3(5.1, 6.0, 2.2), [plaster, red, forest][i % 3])
		box(stall, Vector3(x, 1.3, 18.05), Vector3(4.2, 2.5, 0.12), dark)
		box(stall, Vector3(x, 2.85, 17.95), Vector3(4.9, 0.46, 0.16), dark)
		var lbl := sign_text(stall, Vector3(x, 2.85, 17.85), main_names[i], 0.0032, Color("f0e6cc"))
		lbl.rotation.y = PI
		box(stall, Vector3(x, 4.6, 18.06), Vector3(3.6, 1.2, 0.08), glass)
	# Opposite shopfronts across the side street (x = +20.2).
	var side_names := ["KEDAI TELEFON", "DOBI", "BAKERI", "KLINIK"]
	var side_colors := ["255387", "2e6952", "8f3c2d", "3c5775"]
	for i in range(side_names.size()):
		var z := -4.0 + i * 5.2
		box(stall, Vector3(21.2, 3.0, z), Vector3(2.2, 6.0, 5.1), [plaster, cream, plaster, red][i % 4])
		box(stall, Vector3(20.05, 1.3, z), Vector3(0.12, 2.5, 4.2), dark)
		box(stall, Vector3(19.95, 2.85, z), Vector3(0.16, 0.50, 4.8), material(side_colors[i]))
		var slbl := sign_text(stall, Vector3(19.85, 2.85, z), side_names[i], 0.0030, Color("f6f1e2"))
		slbl.rotation.y = -PI / 2
		box(stall, Vector3(20.06, 4.6, z), Vector3(0.08, 1.2, 3.6), glass)
	# Back-alley opposite wall enclosing the service lane (z = -9.20).
	box(stall, Vector3(-3.5, 2.6, -9.6), Vector3(29.0, 5.2, 0.8), material("9c9b90"))
	box(stall, Vector3(-3.5, 0.12, -9.15), Vector3(29.0, 0.24, 0.15), tube)

func crate(parent: Node3D) -> Node3D:
	# A taped cardboard carton of portioned roti dough; origin at its base.
	var carton := Node3D.new()
	parent.add_child(carton)
	var card := material("b08654",0.0,0.86)
	box(carton,Vector3(0,0.16,0),Vector3(0.50,0.32,0.38),card)
	box(carton,Vector3(0,0.3215,0),Vector3(0.505,0.004,0.07),material("d9c79c",0.0,0.45))
	for side in [1,-1]:
		var words := sign_text(carton,Vector3(0,0.175,side*0.1915),"TEPUNG ROTI
6 x 180g",0.0010,Color("4c3523"))
		words.rotation.y = 0.0 if side > 0 else PI
	return carton

func spatula(parent: Node3D) -> Node3D:
	var tool := Node3D.new()
	parent.add_child(tool)
	var steel := worktop(Vector2(0,0.5),0.68,0.23,0.21)
	var blade := CSGPolygon3D.new()
	blade.polygon = PackedVector2Array([
		Vector2(-0.070,-0.103), Vector2(0.070,-0.103), Vector2(0.085,-0.088),
		Vector2(0.077,0.043), Vector2(0.044,0.086), Vector2(-0.044,0.086),
		Vector2(-0.077,0.043), Vector2(-0.085,-0.088)])
	blade.depth = 0.003
	blade.rotation.x = PI/2
	blade.material = steel
	tool.add_child(blade)
	var shaft := Node3D.new()
	tool.add_child(shaft)
	shaft.position.z = 0.060
	shaft.rotation.x = -0.27
	box(shaft, Vector3(0,0.005,0.092), Vector3(0.030,0.009,0.19), steel)
	var collar := disc(shaft,Vector3(0,0.006,0.168),0.0205,0.029,steel)
	collar.rotation.x = PI/2
	var grip := disc(shaft, Vector3(0,0.006,0.249),0.023,0.18,worktop(Vector2(0.5,0.5),0.0,0.47,0.18),0.018)
	grip.rotation.x=PI/2
	grip.scale.z=0.78
	for z in [-0.046,0.050]:
		disc(shaft,Vector3(0,0.023,0.249+z),0.0045,0.002,steel)
	return tool

# Roti canai is a thin round sheet while it is stretched and griddled, then
# folded into a square parcel when it is lifted off to serve.
func roti(parent: Node3D, folded := false) -> Node3D:
	var bread := Node3D.new()
	parent.add_child(bread)
	var crust := ShaderMaterial.new()
	crust.shader = preload("res://flatbread.gdshader")
	crust.set_shader_parameter("atlas",ATLAS)
	if folded:
		if not roti_mesh:
			roti_mesh = _bake_roti_mesh()
		part(bread,roti_mesh,Vector3(0,0.006,0),crust)
		return bread
	if not round_roti_mesh:
		round_roti_mesh = _bake_round_roti_mesh()
	var top := part(bread,round_roti_mesh,Vector3(0,0.006,0),crust)
	for layer in range(2):
		var fold := disc(top,Vector3(0,-0.005-layer*0.003,0),0.198-layer*0.004,0.003,crust)
		fold.rotation.y = 0.11*(layer+1)
	return bread

func _bake_round_roti_mesh() -> ArrayMesh:
	# Closely spaced outer rings roll a thin irregular edge beneath the puffed centre.
	var profile := [Vector2(0.001,0.010),Vector2(0.033,0.014),Vector2(0.068,0.017),
		Vector2(0.103,0.014),Vector2(0.140,0.012),Vector2(0.168,0.015),
		Vector2(0.188,0.009),Vector2(0.201,0.004),Vector2(0.198,-0.001),
		Vector2(0.185,-0.003),Vector2(0.001,-0.003)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 80
	for ring in range(profile.size()):
		var radius: float = profile[ring].x
		for seg in range(SEGMENTS):
			var a := TAU*seg/SEGMENTS
			var x := radius*cos(a)
			var z := radius*sin(a)
			var puff := maxf(0.0,sin(x*50+cos(z*27))*cos(z*51+x*13))
			var h: float = profile[ring].y
			if ring < 8:
				h += 0.010*puff*smoothstep(0.0,0.045,radius)
			tool.add_vertex(Vector3(x,h,z))
	for ring in range(profile.size()-1):
		for seg in range(SEGMENTS):
			var next := (seg+1)%SEGMENTS
			var i := ring*SEGMENTS
			for index in [i+seg,i+SEGMENTS+seg,i+next,i+next,i+SEGMENTS+seg,i+SEGMENTS+next]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()

func _bake_roti_mesh() -> ArrayMesh:
	# Closely spaced outer rings roll a thin irregular edge beneath the puffed centre.
	var profile := [Vector2(0.001,0.012),Vector2(0.021,0.015),Vector2(0.046,0.017),
		Vector2(0.071,0.019),Vector2(0.094,0.013),Vector2(0.110,0.014),
		Vector2(0.122,0.010),Vector2(0.127,0.006),Vector2(0.124,0.004),
		Vector2(0.127,0.002),Vector2(0.123,0.000),Vector2(0.125,-0.002),
		Vector2(0.119,-0.004),Vector2(0.001,-0.004)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGMENTS := 80
	for ring in range(profile.size()):
		var radius: float = profile[ring].x
		for seg in range(SEGMENTS):
			var a := TAU*seg/SEGMENTS
			var corrugation := 1.0 + 0.012*cos(11*a+ring*.4) + 0.009*sin(17*a)
			var x := radius*signf(cos(a))*pow(absf(cos(a)),0.41)*corrugation
			var z := radius*signf(sin(a))*pow(absf(sin(a)),0.45)*corrugation
			var puff := maxf(0.0,sin(x*50+cos(z*27))*cos(z*51+x*13))
			var h: float = profile[ring].y
			if ring < 8:
				h += 0.007*puff*smoothstep(0.0,0.045,radius)
			tool.add_vertex(Vector3(x,h,z))
	for ring in range(profile.size()-1):
		for seg in range(SEGMENTS):
			var next := (seg+1)%SEGMENTS
			var i := ring*SEGMENTS
			for index in [i+seg,i+SEGMENTS+seg,i+next,i+next,i+SEGMENTS+seg,i+SEGMENTS+next]:
				tool.add_index(index)
	tool.generate_normals()
	return tool.commit()
