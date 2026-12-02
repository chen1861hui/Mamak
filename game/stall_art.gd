extends RefCounted

var palette := {}
const ATLAS = preload("res://worktop-atlas.png")
const Layout = preload("res://layout_v3.gd")
const StreetScene = preload("res://street/street_scene.gd")
var daylight := preload("res://stall_daylight.gd").new()
var street: Node3D
var roti_mesh: ArrayMesh
var plate_mesh: ArrayMesh

func worktop(quadrant: Vector2, metal: float, rough: float, meters: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://worktop.gdshader")
	mat.set_shader_parameter("atlas",ATLAS)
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
	street = StreetScene.new()
	street.name = "StreetExterior"
	street.integrated_mode = true
	stall.add_child(street)
	street.build(daylight)
	surface(stall, Vector3(0,-0.1,1.5), Vector3(46,0.2,34), "ground")
	_corner_shophouse(stall,forest,plaster,cream,tube,dark,steel,red)
	var stations := {}
	for spec in [["prep",-2.1],["grill",0.0],["plate",2.1]]:
		var x: float = spec[1]
		var body := surface(stall, Vector3(-x,0.5,0),Vector3(2.04,1.0,1.14),"grill" if spec[0]=="grill" else "counter")
		body.rotation.y = PI
		stations[spec[0]] = body
		var work_y := 0.426 if spec[0]=="grill" else 0.48
		box(body,Vector3(0,work_y,0),Vector3(2.04,0.04,1.14),steel)
		box(body,Vector3(0,0,0),Vector3(1.9,0.8,1.0),steel)
		box(body,Vector3(0,-0.19,0.503),Vector3(1.86,0.006,0.008),dark)
		for leg in [-0.8,0.8]:
			box(body,Vector3(leg,-0.41,0.38),Vector3(0.065,0.18,0.065),tube)
	var g: Node3D = stations.grill
	var iron := worktop(Vector2(0.5,0),0.32,0.45,0.76)
	disc(g,Vector3(0,0.465,0.06),0.445,0.037,dark)
	disc(g,Vector3(0,0.487,0.06),0.465,0.029,iron)
	for n in range(12):
		box(g,Vector3(-0.30+n*0.054,0.30,0.506),Vector3(0.032,0.083,0.005),dark)
	box(g,Vector3(0,0.54,-0.53),Vector3(2.0,0.11,0.045),steel)
	for x in [-0.72,0.72]:
		var bezel := disc(g,Vector3(x,0.32,0.51),0.061,0.025,steel)
		bezel.rotation.x=PI/2
		disc(bezel,Vector3(0,0.026,0),0.046,0.034,dark)
		box(bezel,Vector3(0,0.046,0.018),Vector3(0.006,0.004,0.025),cream)
	_prep_tray(g,Vector3(-0.72,0.446,-0.25),steel)
	_condiment_pot(g,Vector3(0.72,0.446,-0.23),steel)
	var prep: Node3D = stations.prep
	var bowl := surface(prep,Vector3(-0.55,0.58,-0.26),Vector3(0.43,0.17,0.43),"bowl")
	bowl.add_to_group("counter_props")
	disc(prep,Vector3(-0.55,0.57,-0.26),0.13,0.16,steel,0.23)
	stations["bowl_fill"] = disc(prep,Vector3(-0.55,0.651,-0.26),0.206,0.007,material("c9c3b4",0.5,0.35))
	# Portioned dough balls resting in the bowl; one hides per portion taken.
	var portion := SphereMesh.new()
	portion.radius = 0.05
	portion.height = 0.066
	var balls: Array[Node3D] = []
	for i in range(6):
		var a := TAU*i/6.0 + 0.3
		var ball := part(prep,portion,Vector3(-0.55+cos(a)*0.095,0.668+0.006*(i%2),-0.26+sin(a)*0.095),material("e3d5b5",0,0.49))
		ball.scale.x = 1.08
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
		if spec.zone == "indoor":
			box(table, Vector3(0, 0.36, 0), Vector3(Layout.TABLE_SIZE.x, 0.08, Layout.TABLE_SIZE.z), steel)
			for x in [-0.52, 0.52]:
				for z in [-0.31, 0.31]:
					box(table, Vector3(x, -0.04, z), Vector3(0.045, 0.72, 0.045), tube)
			for dx in [-0.92, 0.92]:
				var seat := Vector3(dx, 0.03, 0.0)
				disc(table, seat, 0.21, 0.075, red)
				for sx in [-0.13, 0.13]:
					for sz in [-0.13, 0.13]:
						box(table, seat + Vector3(sx, -0.22, sz), Vector3(0.038, 0.40, 0.038), red)
		else:
			street.dress_exterior_table(table, number, spec.locked)
	return stations

func _corner_shophouse(stall: Node3D, paint: Material, masonry: Material, _cream: Material, metal: Material, dark: Material, steel: Material, red: Material) -> void:
	# Interior tiled floor (+8mm above exterior paving to prevent z-fighting with five-foot way).
	var tile: Material = street.interior_floor_material()
	box(stall, Vector3(0.0, -0.042, 1.68), Vector3(12.2, 0.10, 9.76), tile)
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
	var sill := material("b9c5bb", 0.04, 0.30)
	box(stall, Vector3(-0.725, 0.48, -3.025), Vector3(10.50, 0.96, 0.03), sill)
	box(stall, Vector3(-0.725, 0.975, -3.015), Vector3(10.52, 0.032, 0.06), steel)
	box(stall, Vector3(0.0, 2.92, -3.01), Vector3(5.1, 0.42, 0.06), paint)
	sign_text(stall, Vector3(0.0, 2.92, -2.965), "KEDAI   MAMAK", 0.0040, Color("ffedbb"))
	# Open-side square columns: keep exact colliders, dress with weathered chamfered exterior plaster.
	for col in Layout.COLUMNS:
		var cbody := surface(stall, col[0], col[1], "wall")
		street.dress_column(cbody, col[1])
	# Left party wall stations: drinks bar (teh tarik), curry display cabinet, menu board & TV.
	_build_left_counters(stall, steel, paint, dark, metal, red)
	# Overhead lighting (ground-floor ceiling tubes).
	for lz in [-1.0, 2.4, 5.2]:
		for lx in [-2.6, 1.4, 4.6]:
			var fixture := box(stall, Vector3(lx, 3.22, lz), Vector3(1.20, 0.05, 0.12), metal)
			fixture.add_to_group("upper_storey")
			var bulb := disc(stall, Vector3(lx, 3.17, lz), 0.022, 1.12, daylight.tube_glass)
			bulb.rotation.z = PI / 2
			bulb.add_to_group("upper_storey")
	for lpos in [Vector3(-2.4, 2.75, -0.8), Vector3(1.6, 2.75, -0.8), Vector3(0.5, 2.75, 3.2), Vector3(4.2, 2.75, 4.2)]:
		var light := lamp(stall, lpos, Color("fff0d5"), 1.05, 7.6)
		light.shadow_enabled = lpos.z < 0.0
		light.shadow_bias = 0.03
		light.light_size = 0.15
		daylight.tubes.append(light)
	# Keep exact neighbour wall colliders (visuals are rendered as 3D recessed shops by StreetExterior).
	for nb in Layout.NEIGHBOURS:
		var nx: float = nb.x
		var nw: float = nb.width
		surface(stall, Vector3(nx, 1.65, 1.68), Vector3(nw, 3.30, 9.76), "wall")

func _build_left_counters(stall: Node3D, steel: Material, paint: Material, dark: Material, metal: Material, red: Material) -> void:
	# Drinks bar (teh tarik station, prop only).
	var bar := surface(stall, Layout.DRINKS_BAR_POS, Layout.DRINKS_BAR_SIZE, "fixture")
	box(bar, Vector3.ZERO, Layout.DRINKS_BAR_SIZE - Vector3(0.04, 0.04, 0.04), steel)
	box(bar, Vector3(0, 0.49, 0), Vector3(Layout.DRINKS_BAR_SIZE.x + 0.02, 0.04, Layout.DRINKS_BAR_SIZE.z + 0.02), steel)
	disc(bar, Vector3(0.0, 0.72, -0.45), 0.18, 0.42, metal)
	disc(bar, Vector3(0.0, 0.94, -0.45), 0.19, 0.03, dark)
	for mz in [0.15, 0.45]:
		disc(bar, Vector3(0.08, 0.58, mz), 0.055, 0.13, steel)
	for tz in [0.68, 0.80]:
		disc(bar, Vector3(-0.08, 0.56, tz), 0.042, 0.10, red)
	# Curry display cabinet (prop only).
	var curry := surface(stall, Layout.CURRY_DISPLAY_POS, Layout.CURRY_DISPLAY_SIZE, "fixture")
	box(curry, Vector3.ZERO, Layout.CURRY_DISPLAY_SIZE - Vector3(0.04, 0.04, 0.04), steel)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.84, 0.92, 0.90, 0.34)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.15
	box(curry, Vector3(0, 0.74, 0), Vector3(0.62, 0.48, 1.85), glass)
	var tray_tints := ["b5621e", "944018", "c48c2b", "7e351a"]
	for i in range(4):
		var tz := -0.66 + i * 0.44
		box(curry, Vector3(0.02, 0.54, tz), Vector3(0.46, 0.07, 0.36), steel)
		box(curry, Vector3(0.02, 0.58, tz), Vector3(0.42, 0.02, 0.32), material(tray_tints[i]))
	# Party-wall menu board and football TV prop.
	var menu := box(stall, Vector3(-5.85, 2.25, 4.45), Vector3(0.05, 0.72, 1.95), paint)
	var mtext := sign_text(menu, Vector3(0.032, 0.0, 0.0), "ROTI CANAI   RM 2.00\nTEH TARIK    RM 2.50", 0.0014, Color("fff1d6"))
	mtext.rotation.y = PI / 2
	var tv := box(stall, Vector3(-5.85, 2.32, 2.25), Vector3(0.06, 0.68, 1.15), dark)
	box(tv, Vector3(0.032, 0.0, 0.0), Vector3(0.01, 0.60, 1.06), material("2c7a42", 0.0, 0.25))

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
				var glaze := Color("365c53") if ring>=5 and ring<=7 else Color("e9e7d9")
				tool.set_color(glaze)
				tool.add_vertex(Vector3(section[ring].x*cos(a),section[ring].y,section[ring].x*sin(a)))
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

func _prep_tray(parent: Node3D, base: Vector3, steel: Material) -> void:
	var tray := Node3D.new()
	parent.add_child(tray)
	tray.position = base
	box(tray,Vector3(0,0.008,0),Vector3(0.42,0.016,0.31),steel)
	for x in [-0.206,0.206]:
		box(tray,Vector3(x,0.043,0),Vector3(0.009,0.078,0.31),steel)
	for z in [-0.151,0.151]:
		box(tray,Vector3(0,0.043,z),Vector3(0.42,0.078,0.009),steel)
	var dough := SphereMesh.new()
	dough.radius = 0.057
	dough.height = 0.077
	for x in [-0.125,0.0,0.123]:
		for z in [-0.057,0.06]:
			var ball := part(tray,dough,Vector3(x,0.052,z),material("e3d5b5",0,0.49))
			ball.scale.x = 1.06+x*0.23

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
	var ladle := disc(pot,Vector3(0.066,0.212,-0.018),0.006,0.23,steel)
	ladle.rotation.z = -0.45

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
	var grip := disc(shaft, Vector3(0,0.006,0.249),0.023,0.18,worktop(Vector2(0.5,0.5),0.0,0.47,0.18),0.018)
	grip.rotation.x=PI/2
	grip.scale.z=0.78
	for z in [-0.052,0.052]:
		disc(shaft,Vector3(0,0.023,0.249+z),0.0045,0.002,steel)
	return tool

func roti(parent: Node3D) -> Node3D:
	var bread := Node3D.new()
	parent.add_child(bread)
	var crust := ShaderMaterial.new()
	crust.shader = preload("res://flatbread.gdshader")
	crust.set_shader_parameter("atlas",ATLAS)
	if not roti_mesh:
		roti_mesh = _bake_roti_mesh()
	var top := part(bread,roti_mesh,Vector3(0,0.006,0),crust)
	for layer in range(2):
		var fold := disc(top,Vector3(0,-0.005-layer*0.003,0),0.198-layer*0.004,0.003,crust)
		fold.rotation.y = 0.11*(layer+1)
	return bread

func _bake_roti_mesh() -> ArrayMesh:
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
