extends RefCounted

const Interior = preload("res://art/interior.gd")
var palette := {}
const ATLAS = preload("res://worktop-atlas.png")
const Layout = preload("res://layout_v3.gd")
const StreetScene = preload("res://street/street_scene.gd")
var daylight := preload("res://stall_daylight.gd").new()
var street: Node3D
var roti_mesh: ArrayMesh
var round_roti_mesh: ArrayMesh
var plate_mesh: ArrayMesh

func worktop(quadrant: Vector2, metal: float, rough: float, meters: float) -> ShaderMaterial:
	if quadrant == Vector2(0, 0.5):
		return Interior.brushed(metal, rough, meters)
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
	var plaster := Interior.finish(Interior.Finish.PLASTER)
	Interior.station_metals(self)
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
		Interior.mount(body, Interior.WORKTOP.instantiate(), Vector3(0,work_y,0))
		if spec[0] == "grill":
			box(body,Vector3(0,-0.028,0),Vector3(1.91,0.856,1.01),steel)
			box(body,Vector3(0,-0.42,0),Vector3(1.79,0.151,0.92),dark)
			box(body,Vector3(0,0.306,0.508),Vector3(1.87,0.186,0.012),tube)
		Interior.bench_dressing(self, body, spec[0])
		for side in [-1,1]:
			var rim := disc(body,Vector3(0,work_y+0.006,side*.558),0.012,2.012,tube)
			rim.rotation.z = PI/2
	var g: Node3D = stations.grill
	var iron := worktop(Vector2(0.5,0),0.48,0.35,0.92)
	box(g,Vector3(0,0.466,0),Vector3(2.04,0.048,1.14),dark)
	box(g,Vector3(0,0.488,0),Vector3(2.02,0.024,1.12),iron)
	var lip := material("51483b",0.63,0.36)
	for side in [-1,1]:
		box(g,Vector3(side*1.006,0.505,0),Vector3(0.019,0.020,1.12),lip)
	box(g,Vector3(0,0.505,-0.552),Vector3(2.02,0.020,0.018),lip)
	for n in range(12):
		box(g,Vector3(-0.30+n*0.054,0.30,0.506),Vector3(0.032,0.083,0.005),dark)
	Interior.mount(g, Interior.SPLASHBACK.instantiate(), Vector3(0,0.54,-0.53))
	for x in [-0.72,0.0,0.72]:
		var bezel := disc(g,Vector3(x,0.32,0.51),0.061,0.025,steel)
		bezel.rotation.x=PI/2
		disc(bezel,Vector3(0,0.026,0),0.046,0.034,dark)
		box(bezel,Vector3(0,0.046,0.018),Vector3(0.006,0.004,0.025),cream)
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
		var band := Interior.OIL_BAND if x < 0.6 else Interior.GHEE_BAND
		Interior.mount(prep,band.instantiate(),Vector3(x,0.565,-0.35))
	var rack: Node3D = stations.plate
	var stack := surface(rack,Vector3(0.45,0.546,-0.24),Vector3(0.47,0.092,0.47),"stack")
	stations["stack"] = stack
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
		number_plate.name = "NumberPlate"
		for side in [-1, 1]:
			var digits := sign_text(number_plate, Vector3(0, 0, side * 0.018), "%02d" % number, 0.00145, Color("cfd4cf") if spec.locked else Color("fff1d6"))
			digits.rotation.y = PI if side < 0 else 0.0
		if number <= 6:
			Interior.dining(table, number, Layout.TABLE_SIZE)
			continue
		if spec.locked:
			for locked in [true, false]:
				var furnishings := Node3D.new()
				furnishings.name = "LockedFurnishings" if locked else "OpenFurnishings"
				table.add_child(furnishings)
				street.dress_exterior_table(furnishings, number, locked)
				furnishings.visible = locked
		else:
			street.dress_exterior_table(table, number, false)
		if spec.zone == "five_foot":
			Interior.apply_finishes(table)
			Interior.table_service(table,number,0.75*1.05-Layout.TABLE_SIZE.y/2)
	return stations

func show_expansion_table(table: Node3D, unlocked: bool) -> void:
	if table.get_meta("locked") == not unlocked:
		return
	table.set_meta("locked", not unlocked)
	table.get_node("LockedFurnishings").visible = not unlocked
	table.get_node("OpenFurnishings").visible = unlocked
	var plaque: MeshInstance3D = table.get_node("NumberPlate")
	plaque.material_override = material("31564b" if unlocked else "5b615d")
	for digit in plaque.get_children():
		digit.modulate = Color("fff1d6" if unlocked else "cfd4cf")

func _corner_shophouse(stall: Node3D, paint: Material, masonry: Material, _cream: Material, metal: Material, dark: Material, _steel: Material, _red: Material) -> void:
	# Interior floor (+8mm above exterior paving to prevent z-fighting with five-foot way).
	var tile := Interior.finish(Interior.Finish.FLOOR)
	box(stall, Vector3(0.0, -0.042, 1.68), Vector3(12.2, 0.10, 9.76), tile)
	Interior.envelope(self, stall)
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
	Interior.wall_finishes(self, stall, paint)
	# Open-side square columns: keep exact colliders, dress with weathered chamfered exterior plaster.
	for col in Layout.COLUMNS:
		var cbody := surface(stall, col[0], col[1], "wall")
		street.dress_column(cbody, col[1])
	# Left party wall stations: drinks bar (teh tarik), curry display cabinet, menu board & TV.
	_build_left_counters(stall)
	# Overhead lighting (ground-floor ceiling tubes).
	for lz in [-1.0, 2.4, 5.2]:
		for lx in [-2.6, 1.4, 4.6]:
			Interior.batten(self,stall,Vector3(lx,3.22,lz),metal,daylight.tube_glass)
	for lpos in [Vector3(-2.1, 2.70, -0.8), Vector3(1.6, 2.70, -0.8), Vector3(-4.4, 2.70, 3.3), Vector3(0.5, 2.75, 3.2), Vector3(4.2, 2.75, 4.2)]:
		var light := lamp(stall, lpos, Color("fff1d9") if lpos.z > 0 else Color("faf5e7"), 1.12, 7.2)
		light.omni_attenuation = 1.28
		light.shadow_enabled = lpos.z < 0.0
		light.shadow_bias = 0.03
		light.light_size = 0.20
		Interior.cook_light(light)
		daylight.tubes.append(light)
	# Interior reflection & ambient occlusion zone so open sky does not flood the roofed shop.
	var probe := ReflectionProbe.new()
	probe.name = "InteriorProbe"
	probe.position = Vector3(0.0, 1.65, 1.68)
	probe.size = Vector3(12.2, 3.4, 9.8)
	probe.origin_offset = Vector3(0.0, 0.25, 0.45)
	probe.interior = true
	probe.box_projection = true
	probe.blend_distance = 0.85
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	stall.add_child(probe)
	daylight.interior_probe = probe
	daylight.set_minutes(daylight.minutes)
	# Keep exact neighbour wall colliders (visuals are rendered as 3D recessed shops by StreetExterior).
	for nb in Layout.NEIGHBOURS:
		var nx: float = nb.x
		var nw: float = nb.width
		surface(stall, Vector3(nx, 1.65, 1.68), Vector3(nw, 3.30, 9.76), "wall")

func _build_left_counters(stall: Node3D) -> void:
	# Drinks bar (teh tarik station, prop only).
	var bar := surface(stall, Layout.DRINKS_BAR_POS, Layout.DRINKS_BAR_SIZE, "fixture")
	var drinks := Interior.mount(bar,Interior.DRINKS.instantiate(),Vector3(0,-Layout.DRINKS_BAR_POS.y,0),PI/2)
	drinks.scale = Vector3(1.01,0.98/0.88,1.04)
	var curry := surface(stall, Layout.CURRY_DISPLAY_POS, Layout.CURRY_DISPLAY_SIZE, "fixture")
	var cabinet := Interior.mount(curry,Interior.CURRY.instantiate(),Vector3(0,-Layout.CURRY_DISPLAY_POS.y,0),PI/2)
	cabinet.scale = Vector3(1.26,0.98/0.88,1.0)
	Interior.curry_warmer(self, cabinet)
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
