extends RefCounted

var palette := {}
const ATLAS = preload("res://worktop-atlas.png")
var daylight := preload("res://stall_daylight.gd").new()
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
	var plaster := material("a3a694")
	var red := material("944734")
	stall.add_child(daylight)
	box(stall, Vector3(0,-0.15,1), Vector3(120,0.24,88), material("626966"))
	box(stall, Vector3(0,-0.05,0.8), Vector3(10.8,0.1,10), plaster)
	surface(stall, Vector3(0,-0.1,0.8), Vector3(27,0.2,24), "ground")
	for x in range(-5,6):
		box(stall,Vector3(x,0.003,0.8),Vector3(0.014,0.005,10),tube)
	for z in range(-4,6):
		box(stall,Vector3(0,0.003,z),Vector3(10.8,0.005,0.014),tube)
	var sill := material("b9c5bb",0.04,0.30)
	box(stall,Vector3(0,0.48,-3.12),Vector3(10.6,0.96,0.15),sill)
	surface(stall,Vector3(0,0.48,-3.12),Vector3(10.6,0.96,0.15),"wall")
	box(stall,Vector3(0,0.975,-3.12),Vector3(10.64,0.032,0.19),steel)
	for row in range(1,4):
		box(stall,Vector3(0,row*0.25,-3.042),Vector3(10.6,0.006,0.005),tube)
	for col in range(-17,18):
		box(stall,Vector3(col*0.3,0.48,-3.04),Vector3(0.005,0.96,0.007),tube)
	box(stall,Vector3(0,2.97,-3.0),Vector3(5.1,0.44,0.08),forest)
	sign_text(stall,Vector3(0,2.97,-2.945),"KEDAI   MAMAK",0.0042,Color("ffedbb"))
	_detached_shop(stall,forest,plaster,tube)
	for x in [-3.2,0.0,3.2]:
		box(stall,Vector3(x,3.18,-0.8),Vector3(1.25,0.055,0.13),tube)
		var bulb := disc(stall,Vector3(x,3.13,-0.8),0.022,1.18,daylight.tube_glass)
		bulb.rotation.z = PI/2
		var light := lamp(stall,Vector3(x,2.72,-0.8),Color("fff0d5"),1.1,6.3)
		light.shadow_enabled = true
		light.shadow_bias = 0.03
		light.light_size = 0.15
		daylight.tubes.append(light)
	# Shopfronts across the lane, with recessed shutters and striped awnings.
	for i in range(7):
		var x := (i-3)*4.5
		box(stall,Vector3(x,2.2,11.3),Vector3(4.45,4.5,2),[plaster,red,forest][i%3])
		box(stall,Vector3(x,1.2,10.25),Vector3(3.6,2.4,0.12),dark)
		for slat in range(13):
			box(stall,Vector3(x,0.15+slat*0.17,10.16),Vector3(3.55,0.025,0.06),tube)
		box(stall,Vector3(x,2.62,9.95),Vector3(4.4,0.12,0.9),cream)
	_street(stall,daylight.window_glass)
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
	for table_index in range(2):
		var cx := -2.15 if table_index==0 else 2.15
		var table := surface(stall,Vector3(cx,0.4,2.4),Vector3(1.5,0.8,0.95),"table")
		table.set_meta("table_number",table_index+1)
		var number := box(table,Vector3(0,0.464,0.38),Vector3(0.16,0.125,0.028),forest)
		for side in [-1,1]:
			var digits := sign_text(number,Vector3(0,0,side*0.017),"0%d" % (table_index+1),0.00130,Color("fff1d6"))
			digits.rotation.y = PI if side<0 else 0.0
		box(table,Vector3(0,0.36,0),Vector3(1.5,0.08,0.95),steel)
		for x in [-0.61,0.61]:
			for z in [-0.35,0.35]:
				box(table,Vector3(x,-0.04,z),Vector3(0.047,0.72,0.047),tube)
		for dx in [-1.1,1.1]:
			var seat := Vector3(cx+dx,0.43,2.4)
			disc(stall,seat,0.23,0.08,red)
			for sx in [-0.14,0.14]:
				for sz in [-0.14,0.14]:
					box(stall,seat+Vector3(sx,-0.22,sz),Vector3(0.04,0.4,0.04),red)
	return stations

func _detached_shop(stall: Node3D, paint: Material, masonry: Material, metal: Material) -> void:
	# Both side walls belong to this building. Leave the frontage and yard accessible.
	for x in [-5.28,5.28]:
		var side := surface(stall,Vector3(x,0.58,1.15),Vector3(0.18,1.16,8.7),"wall")
		box(side,Vector3.ZERO,Vector3(0.18,1.16,8.7),masonry)
		box(side,Vector3(0,0.59,0),Vector3(0.22,0.05,8.74),metal)
		for z in [-3.1,-0.25,2.6,5.4]:
			var pier := surface(stall,Vector3(x,1.68,z),Vector3(0.23,3.36,0.25),"wall")
			box(pier,Vector3.ZERO,Vector3(0.23,3.36,0.25),masonry)
		box(stall,Vector3(x,3.15,1.15),Vector3(0.20,0.36,8.8),masonry)
		# Half-height walls ventilate the dining room; the kitchen end is enclosed.
		box(stall,Vector3(x,2.09,-1.74),Vector3(0.16,1.85,2.72),masonry)
		var drain := disc(stall,Vector3(x+signf(x)*0.17,1.58,5.25),0.054,3.16,metal)
		for height in [-0.94,0.62]:
			disc(drain,Vector3(0,height,0),0.065,0.032,paint)
	box(stall,Vector3(0,1.79,-3.15),Vector3(10.58,1.60,0.15),masonry)
	box(stall,Vector3(0,3.12,-3.15),Vector3(10.58,0.47,0.15),masonry)
	for row in range(4):
		var louvre := box(stall,Vector3(0,2.60+row*0.075,-3.14),Vector3(10.45,0.024,0.13),metal)
		louvre.rotation.x = -0.35
	var roof := material("676c64",0.3,0.53)
	for sign_side in [-1,1]:
		var panel := box(stall,Vector3(sign_side*2.78,3.68,1.1),Vector3(5.73,0.12,9.35),roof)
		panel.rotation.z = -sign_side*0.115
		for i in range(24):
			box(panel,Vector3(-2.77+i*0.24,0.078,0),Vector3(0.038,0.036,9.36),metal)
	box(stall,Vector3(0,3.17,5.48),Vector3(10.7,0.47,0.21),paint)
	var trim := material("bda470",0.25,0.46)
	for y in [2.96,3.37]:
		box(stall,Vector3(0,y,5.60),Vector3(10.65,0.018,0.022),trim)
	sign_text(stall,Vector3(0.1,3.17,5.606),"KEDAI  MAMAK",0.0046,Color("f6e7c2"))
	sign_text(stall,Vector3(-3.76,3.17,5.606),"ROTI  CANAI",0.0017,Color("f6e7c2"))
	sign_text(stall,Vector3(3.74,3.17,5.606),"TEH  TARIK",0.0017,Color("f6e7c2"))
	for x in [-1.65,2.1]:
		var pier := surface(stall,Vector3(x,1.52,5.45),Vector3(0.20,3.04,0.23),"wall")
		box(pier,Vector3.ZERO,Vector3(0.20,3.04,0.23),masonry)
	# Level apron for later awning or open-air tables. The entrance aisle stays clear.
	box(stall,Vector3(0,-0.034,7.23),Vector3(10.8,0.054,3.2),material("9a9b8b"))
	for x in range(-5,6):
		box(stall,Vector3(x,-0.005,7.23),Vector3(0.014,0.005,3.2),metal)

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

func _street(stall: Node3D, glass: Material) -> void:
	var trim := material("d1cbb7")
	var frame := material("484c46",0.12)
	var drain := material("525650")
	box(stall,Vector3(0,-0.05,-10.8),Vector3(31,0.16,2.4),trim)
	box(stall,Vector3(0,0.005,-4.35),Vector3(26,0.026,0.48),drain)
	for x in range(-6,7):
		box(stall,Vector3(x*1.95,0.003,-7.4),Vector3(0.8,0.009,0.072),material("b3aa8b"))
	var plaster_tints := ["a99e87","bdafa0","99a8a1","b9ab88","baaba6"]
	var shop_names := ["KEDAI KOPI","DOBI","KEDAI RUNCIT","KEDAI JAHIT","BAKERI"]
	for i in range(5):
		var x := (i-2)*5.1
		var facade := material(plaster_tints[i])
		box(stall,Vector3(x,2.75,-13.2),Vector3(5.08,5.5,3.4),facade)
		box(stall,Vector3(x,1.20,-11.48),Vector3(4.65,2.36,0.09),material("797e75",0.18))
		for slat in range(18):
			box(stall,Vector3(x,0.15+slat*0.125,-11.415),Vector3(4.54,0.016,0.031),frame)
		for offset in [-2.40,2.40]:
			box(stall,Vector3(x+offset,2.59,-11.40),Vector3(0.22,5.18,0.18),trim)
		box(stall,Vector3(x,2.65,-11.24),Vector3(4.79,0.47,0.19),frame)
		sign_text(stall,Vector3(x,2.66,-11.135),shop_names[i],0.0037,Color("e6dec7"))
		var awning := box(stall,Vector3(x,2.40,-10.85),Vector3(4.68,0.095,1.3),material("586b61"))
		awning.rotation.x = 0.10
		for offset in [-1.38,0.0,1.38]:
			box(stall,Vector3(x+offset,4.17,-11.43),Vector3(1.0,1.45,0.11),trim)
			box(stall,Vector3(x+offset,4.17,-11.363),Vector3(0.87,1.31,0.035),glass)
			box(stall,Vector3(x+offset,4.17,-11.33),Vector3(0.048,1.31,0.035),frame)
			box(stall,Vector3(x+offset,4.46,-11.33),Vector3(0.87,0.04,0.035),frame)
			box(stall,Vector3(x+offset,3.43,-11.33),Vector3(1.17,0.10,0.32),trim)
		for h in [3.03,5.32,5.50]:
			box(stall,Vector3(x,h,-11.36),Vector3(5.10,0.09,0.34),trim)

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
