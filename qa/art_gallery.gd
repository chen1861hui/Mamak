extends SceneTree
## Render the isolated V3 catalogue. MAMAK_SHOTS selects the output folder.

const Fixtures = preload("res://art/fixtures.gd")
const Person = preload("res://art/person_rig.gd")
const Traffic = preload("res://art/traffic.gd")
const Daylight = preload("res://stall_daylight.gd")
var stage := Node3D.new()
var cam := Camera3D.new()
var daylight := Daylight.new()
var out := OS.get_environment("MAMAK_SHOTS")
var failed := false
var fan
var canopy
var seated
var walker

func _initialize():
	call_deferred("run")

func solid(tint: String, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint)
	m.roughness = rough
	return m

func box(at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = material
	stage.add_child(item)
	item.position = at
	return item

func place(node: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	stage.add_child(node)
	node.position = at
	node.rotation.y = deg_to_rad(yaw)
	return node

func prop(id: String, at: Vector3, yaw := 0.0) -> Node3D:
	return place(load("res://art/props/" + id + ".glb").instantiate(), at, yaw)

func person(at: Vector3, yaw: float, color: String, woman := false, sitting := false):
	var rig := Person.new()
	rig.body = Person.Body.WOMAN if woman else Person.Body.MAN
	place(rig, at, yaw)
	rig.build(null, color)
	rig.pose(sitting, 0.0)
	return rig

func practical(at: Vector3, warm := false):
	var diffuser := solid("fff1ce")
	diffuser.emission_enabled = true
	diffuser.emission = Color("fff0cb")
	box(at, Vector3(1.20,0.045,0.088), diffuser)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color("ffdeb7" if warm else "fff1dc")
	bulb.omni_range = 5.2
	bulb.shadow_enabled = true
	bulb.omni_attenuation = 1.45
	bulb.light_size = 0.20
	place(bulb, at - Vector3.UP*0.42)
	daylight.tubes.append(bulb)

func build_room():
	var floor_mat := solid("c0c6bb")
	floor_mat.albedo_texture = preload("res://art/terrazzo.png")
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3.ONE*1.65
	var tiles := ShaderMaterial.new()
	tiles.shader = preload("res://art/tile_finish.gdshader")
	tiles.set_shader_parameter("grain",preload("res://art/surface-grain.png"))
	var paint := solid("dfd3b5")
	box(Vector3(0,-0.05,0), Vector3(8.02,0.10,5.35),floor_mat)
	box(Vector3(0,1.52,-2.57),Vector3(8.02,3.04,0.16),paint)
	box(Vector3(0,0.81,-2.465),Vector3(7.99,1.62,0.075),tiles)
	box(Vector3(0,1.64,-2.46),Vector3(7.99,0.055,0.079),solid("40684e"))
	box(Vector3(0,3.01,0),Vector3(8.02,0.125,5.33),paint)
	for x in [-3.85,3.85]:
		box(Vector3(x,1.49,2.46),Vector3(.25,2.98,.25),paint)
		box(Vector3(x,.44,2.46),Vector3(.257,.88,.257),solid("396447"))
	for x in [-2.0,2.0]:
		prop("upper_facade",Vector3(x,3.42,2.35))
	for x in [-3.28,0.0,3.13]:
		practical(Vector3(x,2.905,-.35))
	practical(Vector3(-1.6,2.91,1.9),true)
	practical(Vector3(2.1,2.91,1.9),true)
	place(Fixtures.shop_sign(),Vector3(-1.99,2.78,2.735))
	place(Fixtures.side_sign(),Vector3(1.99,2.78,2.735))
	place(Fixtures.side_sign(),Vector3(-4.04,2.78,0.65),-90)
	prop("upper_facade",Vector3(-3.97,3.42,0.45),-90)
	box(Vector3(0,6.19,.29),Vector3(8.02,.09,4.21),solid("797e73"))
	box(Vector3(0,4.79,-1.83),Vector3(7.95,2.79,.16),paint)
	box(Vector3(3.94,4.8,.37),Vector3(.15,2.81,4.19),paint)
	var probe := ReflectionProbe.new()
	probe.size = Vector3(8.8,3.5,5.8)
	probe.box_projection = true
	probe.intensity = 0.62
	place(probe,Vector3(0,1.50,0))
	box(Vector3(-3.93,1.42,-1.98),Vector3(.16,2.85,1.03),paint)
	canopy = place(Fixtures.awning(),Vector3(1.94,2.12,2.75))
	fan = place(Fixtures.ceiling_fan(),Vector3(-.45,2.60,.31))
	place(Fixtures.ceiling_fan(),Vector3(2.31,2.60,.31))
	place(Fixtures.menu_board(),Vector3(-2.53,1.91,-2.36))
	place(Fixtures.wall_tv(),Vector3(-.40,1.86,-2.31))
	prop("drinks_bar",Vector3(-2.74,0,-1.91))
	prop("curry_case",Vector3(-1.02,0,-1.90))
	for x in [-2.10,1.86]:
		prop("dining_table",Vector3(x,0,.86))
		prop("condiments",Vector3(x+.39,.75,.86))
		prop("chair_red",Vector3(x-.26,0,.19))
		prop("chair_green",Vector3(x+.26,0,1.54),180)
	seated = person(Vector3(-2.36,0,.19),0,"9f5953",true,true)
	person(Vector3(2.12,0,1.54),180,"58718a",false,true)
	walker = person(Vector3(.19,0,-.94),17,"c49848")
	walker.pose(false,.016)
	person(Vector3(-3.40,0,-.38),30,"34594e")
	prop("neighbour_shop",Vector3(6.07,0,2.31))
	prop("upper_facade",Vector3(6.07,3.28,2.31))
	prop("streetlight",Vector3(4.78,0,4.13),-28)
	prop("drain_grille",Vector3(1.15,-.038,3.64))
	prop("zebra_crossing",Vector3(-.85,-.045,5.52))
	box(Vector3(0,-.113,2),Vector3(60,.14,60),solid("626765"))
	box(Vector3(0,-.036,3.11),Vector3(16,.071,1.38),floor_mat)
	for i in range(4):
		place(Traffic.vehicle(i),Vector3(-4.1 + i*2.58,0,12.9),-42 if i == 3 else -26)
	prop("step_through",Vector3(5.66,0,12.9),-47)

func shot(file: String, at: Vector3, target: Vector3, fov: float, minute: float):
	daylight.set_minutes(minute)
	cam.fov = fov
	cam.position = at
	cam.look_at(target)
	for i in range(8):
		await RenderingServer.frame_post_draw
	var shot_image := root.get_texture().get_image()
	var path := out.path_join(file+".jpg")
	if shot_image.save_jpg(path,0.95) != OK:
		failed = true
	else:
		print("PASS: ",path)

func run():
	if DisplayServer.get_name() == "headless":
		push_error("The gallery requires the rendering window.")
		quit(1)
		return
	if out.is_empty():
		out = ProjectSettings.globalize_path("res://../shots/gallery")
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(1)
		return
	root.add_child(stage)
	stage.add_child(daylight)
	stage.add_child(cam)
	cam.current = true
	build_room()
	await shot("01-corner",Vector3(-7.1,3.03,12.9),Vector3(.0,2.52,.92),46,1000)
	await shot("02-service",Vector3(.17,1.53,1.40),Vector3(-1.95,1.31,-1.95),52,1105)
	await shot("03-dining",Vector3(-.24,1.40,3.07),Vector3(-1.95,1.03,.19),55,1120)
	await shot("04-traffic",Vector3(1.23,2.67,24.55),Vector3(.12,.65,12.74),44,1000)
	await shot("05-night",Vector3(-3.10,1.67,6.32),Vector3(-.34,1.64,-.14),56,1245)
	canopy.set_deployed(false,false)
	for i in range(100):
		await process_frame
	await shot("06-retracted",Vector3(4.45,2.27,5.91),Vector3(1.8,2.87,2.27),44,1040)
	await shot("07-counter-detail",Vector3(-2.30,1.58,-.18),Vector3(-1.82,1.09,-1.91),49,1085)
	await shot("08-seated-profile",Vector3(-.40,1.29,.45),Vector3(-2.16,.86,.31),49,1070)
	await shot("09-two-wheelers",Vector3(7.76,1.33,15.24),Vector3(4.81,.49,12.94),43,1070)
	if canopy.fraction != 0.0 or is_zero_approx(fan.rotor.rotation.y):
		failed = true
		push_error("Animated fixture check failed.")
	quit(int(failed))
