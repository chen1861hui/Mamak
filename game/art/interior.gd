extends RefCounted
## Ground-floor dressing. Models and finish layers are visual children only.
const Fixtures = preload("res://art/fixtures.gd")
const Layout = preload("res://layout_v3.gd")
const BENCH := preload("res://art/props/prep_bench.glb")
const BOWL := preload("res://art/props/mixing_bowl.glb")
const TOWEL := preload("res://art/props/checked_towel.glb")
const SHELF := preload("res://art/props/kitchen_shelf.glb")
const TABLE := preload("res://art/props/dining_table.glb")
const RED := preload("res://art/props/chair_red.glb")
const GREEN := preload("res://art/props/chair_green.glb")
const CONDIMENTS := preload("res://art/props/condiments.glb")
const DRINKS := preload("res://art/props/drinks_bar.glb")
const CURRY := preload("res://art/props/curry_case.glb")
const WORKTOP := preload("res://art/props/rolled_worktop.glb")
const SPLASHBACK := preload("res://art/props/rolled_splashback.glb")
const PANELS := preload("res://art/props/griddle_panels.glb")
const CRATE := preload("res://art/props/bottle_crate.glb")
const TEA := preload("res://art/props/tea_shelf.glb")
const RAIL := preload("res://art/props/kitchen_rail.glb")
const CLOCK := preload("res://art/props/wall_clock.glb")
const CALENDAR := preload("res://art/props/wall_calendar.glb")
const TABLEWARE := preload("res://art/props/kopitiam_tableware.glb")
const OIL_BAND := preload("res://art/props/oil_band.glb")
const GHEE_BAND := preload("res://art/props/ghee_band.glb")
const STEEL := preload("res://art/finishes/brushed_steel.tres")
const INK := preload("res://art/finishes/counter_print.tres")
const WEAVE := preload("res://art/finishes/towel_print.tres")

enum Finish { FLOOR, WALKWAY, DADO, PLASTER, CEILING }
const SCANS := [
	[preload("res://art/finishes/terrazzo_color.jpg"), preload("res://art/finishes/terrazzo_nr.webp"), 2.0, 0.60],
	[preload("res://art/finishes/mosaic_color.jpg"), preload("res://art/finishes/mosaic_nr.webp"), 2.0, 0.60],
	[preload("res://art/finishes/glaze_color.jpg"), preload("res://art/finishes/glaze_nr.webp"), 0.87, 0.42],
	[preload("res://art/finishes/plaster_color.jpg"), preload("res://art/finishes/plaster_nr.webp"), 2.0, 0.46],
	[preload("res://art/finishes/plaster_color.jpg"), preload("res://art/finishes/plaster_nr.webp"), 2.0, 0.21],
]

static func finish(kind: Finish) -> ShaderMaterial:
	var scan: Array = SCANS[kind]
	var material := ShaderMaterial.new()
	material.shader = preload("res://art/tile_finish.gdshader")
	material.set_shader_parameter("color_map", scan[0])
	material.set_shader_parameter("relief", scan[1])
	material.set_shader_parameter("repeat_m", scan[2])
	material.set_shader_parameter("relief_depth", scan[3])
	material.set_shader_parameter("wear_plan", preload("res://art/finishes/floor_wear.webp"))
	material.set_shader_parameter("finish", kind)
	return material

static func brushed(metal: float, rough: float, metres: float) -> ShaderMaterial:
	var mat := STEEL.duplicate() as ShaderMaterial
	mat.set_shader_parameter("metallicity", metal)
	mat.set_shader_parameter("surface_roughness", rough)
	mat.set_shader_parameter("repeat_m", metres)
	return mat

static func station_metals(art) -> void:
	# Existing till and wash-station builders request StandardMaterial3Ds from the palette.
	# Their dimensions, nodes and selection surfaces stay with those builders.
	for spec in [["a2aaa7",0.45,0.36], ["a6b0ad",0.52,0.32], ["6d7876",0.48,0.38]]:
		var mat: StandardMaterial3D = art.material(spec[0],spec[1],spec[2])
		mat.albedo_texture = preload("res://art/finishes/steel_color.jpg")
		mat.albedo_color = Color("949f9d") if spec[0] == "6d7876" else Color("e1e5e3")
		mat.uv1_scale = Vector3.ONE * 1.55
		mat.normal_enabled = true
		mat.normal_texture = preload("res://art/finishes/steel_nr.webp")
		mat.normal_scale = 0.22
		mat.roughness_texture = mat.normal_texture
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.roughness = 0.80
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func apply_finishes(model: Node3D, print_material: Material = INK) -> void:
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		meshes.append(model)
	for mesh: MeshInstance3D in meshes:
		for slot in mesh.mesh.get_surface_count():
			var original := mesh.mesh.surface_get_material(slot)
			if original == null:
				continue
			match original.resource_name:
				"Satin steel":
					mesh.set_surface_override_material(slot,STEEL)
				"Counter print atlas":
					mesh.set_surface_override_material(slot,print_material)

static func mount(parent: Node3D, model: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	parent.add_child(model)
	model.position = at
	model.rotation.y = yaw
	apply_finishes(model, WEAVE if model.scene_file_path == TOWEL.resource_path else INK)
	return model

static func table_service(table: Node3D, number: int, surface_y: float) -> void:
	if number in [1, 4, 7, 8]:
		mount(table,TABLEWARE.instantiate(),Vector3(-0.32,surface_y,0.28),-0.20)

static func dining(table: StaticBody3D, number: int, size: Vector3) -> void:
	var top := mount(table, TABLE.instantiate(), Vector3.DOWN * size.y / 2)
	top.scale = Vector3(size.x/1.22, size.y/0.75, size.z/0.75)
	for side in [-1, 1]:
		var chair: PackedScene = GREEN if (number + side + 1) % 3 == 0 else RED
		mount(table, chair.instantiate(), Vector3(side * 0.92, -size.y/2, 0), -side * PI/2)
	mount(table, CONDIMENTS.instantiate(), Vector3(0.19, size.y/2, 0.28))
	table_service(table,number,size.y/2)

static func envelope(art, room: Node3D) -> void:
	# Thin finish layers terminate on the existing slab/kerb. No physics shapes.
	var footway := finish(Finish.WALKWAY)
	var inside_x := 6.10
	var inside_z := 6.56
	var side_x := Layout.FIVE_FOOT_SIDE_X
	var front_z := Layout.FIVE_FOOT_FRONT_Z
	art.box(room,Vector3((side_x-inside_x)/2,0.0,(inside_z+front_z)/2),
		Vector3(side_x+inside_x,0.012,front_z-inside_z),footway)
	art.box(room,Vector3((side_x+inside_x)/2,0.0,(inside_z-3.20)/2),
		Vector3(side_x-inside_x,0.012,inside_z+3.20),footway)
	# Separate ceiling lining so the existing upper-storey visibility toggle still works.
	var soffit: MeshInstance3D = art.box(room,Vector3(1.05,Layout.CEILING_Y-0.005,2.505),
		Vector3(14.08,0.008,11.23),finish(Finish.CEILING))
	soffit.add_to_group("upper_storey")

static func wall_finishes(art, room: Node3D, frame: Material) -> void:
	var tile := finish(Finish.DADO)
	# The kitchen dado stops before the rear service doorway.
	for spec in [[Vector3(-0.725,0.72,-3.024),Vector3(10.50,1.44,0.025)],
			[Vector3(-5.865,0.72,1.68),Vector3(0.023,1.44,9.55)],
			[Vector3(5.865,0.72,-1.46),Vector3(0.023,1.44,3.27)]]:
		var pos: Vector3 = spec[0]
		var size: Vector3 = spec[1]
		art.box(room,pos,size,tile)
		art.box(room,Vector3(pos.x,1.465,pos.z),Vector3(size.x+0.01,0.053,size.z+0.01),frame)
		art.box(room,Vector3(pos.x,0.055,pos.z),Vector3(size.x+0.009,0.11,size.z+0.009),frame)
	for x in [-2.42,2.43]:
		mount(room,SHELF.instantiate(),Vector3(x,1.58,-2.91))
	mount(room,TEA.instantiate(),Vector3(-5.70,1.67,.55),PI/2)
	mount(room,RAIL.instantiate(),Vector3(.25,1.75,-2.96))
	mount(room,preload("res://art/props/masala_shelf.glb").instantiate(),Vector3(.25,1.26,-2.87))
	mount(room,preload("res://art/props/pelita_shelf.glb").instantiate(),Vector3(5.76,1.96,-.65),-PI/2)
	mount(room,CALENDAR.instantiate(),Vector3(-3.72,1.84,-3.011))
	var clock := mount(room,CLOCK.instantiate(),Vector3(-5.84,2.39,3.43),PI/2)
	var hour := clock.find_child("HourHand",true,false) as Node3D
	var minute := clock.find_child("MinuteHand",true,false) as Node3D
	var set_hands := func(minutes: float, _practical: float) -> void:
		hour.rotation.z = -TAU * minutes / 720.0
		minute.rotation.z = -TAU * minutes / 60.0
	set_hands.call(art.daylight.minutes,0.0)
	art.daylight.listeners.append(set_hands)
	for offset in [Vector3(-1.06,2.88,2.65),Vector3(3.43,2.88,2.65),Vector3(0.98,2.88,5.25)]:
		var fan := mount(room,Fixtures.ceiling_fan(),offset)
		fan.add_to_group("upper_storey")

static func batten(art, parent: Node3D, pos: Vector3, housing: Material, glass: Material) -> void:
	var body: MeshInstance3D = art.box(parent,pos,Vector3(1.20,0.05,0.12),housing)
	body.add_to_group("upper_storey")
	var bulb: MeshInstance3D = art.disc(body,Vector3(0,-0.037,0),0.021,1.09,glass)
	bulb.rotation.z = PI/2
	for x in [-0.558,0.558]:
		art.box(body,Vector3(x,-0.031,0),Vector3(0.030,0.056,0.060),housing)

static func cook_light(light: OmniLight3D) -> void:
	# The two existing shadow maps serve the cook and sink. Tighter bias holds feet,
	# cabinet edges and plates to the surface without adding dynamic lights.
	if light.shadow_enabled:
		light.shadow_bias = 0.023
		light.shadow_normal_bias = 0.55
		light.light_size = 0.105
		light.omni_range = 5.8
