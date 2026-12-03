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
const GHEE_MUG := preload("res://art/props/ghee_mug.glb")
const NAPKIN := preload("res://art/props/napkin_holder.glb")
const BASKET := preload("res://art/props/prep_basket.glb")
const TRAYS := preload("res://art/props/prep_trays.glb")
const SYRUP := preload("res://art/props/syrup_shelf.glb")
const FAN_EXHAUST := preload("res://art/props/exhaust_fan.glb")
const SINK_PIPE := preload("res://art/props/sink_plumbing.glb")
const SINK_RACK := preload("res://art/props/sink_rack.glb")
const STEEL := preload("res://art/finishes/brushed_steel.tres")
const POLISHED_STEEL := preload("res://art/finishes/polished_steel.tres")
const INK := preload("res://art/finishes/counter_print.tres")
const WEAVE := preload("res://art/finishes/towel_print.tres")

static var _warm_diffuser: StandardMaterial3D

enum Finish { FLOOR, WALKWAY, DADO, PLASTER, CEILING }
const SCANS := [
	[preload("res://art/finishes/terrazzo_color.jpg"), preload("res://art/finishes/terrazzo_nr.webp"), 2.0, 0.60],
	[preload("res://art/finishes/mosaic_color.jpg"), preload("res://art/finishes/mosaic_nr.webp"), 2.0, 0.60],
	[preload("res://art/finishes/glaze_color.jpg"), preload("res://art/finishes/glaze_nr.webp"), 0.87, 0.46],
	[preload("res://art/finishes/plaster_color.jpg"), preload("res://art/finishes/plaster_nr.webp"), 2.0, 0.56],
	[preload("res://art/finishes/plaster_color.jpg"), preload("res://art/finishes/plaster_nr.webp"), 2.0, 0.28],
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

static func _diffuser_mat() -> StandardMaterial3D:
	if _warm_diffuser == null:
		_warm_diffuser = StandardMaterial3D.new()
		_warm_diffuser.albedo_color = Color("fff0c8")
		_warm_diffuser.roughness = 0.34
		_warm_diffuser.emission_enabled = true
		_warm_diffuser.emission = Color("ffd07a")
		_warm_diffuser.emission_energy_multiplier = 1.65
	return _warm_diffuser

static func station_metals(art) -> void:
	# Existing till, wash-station and trim builders request StandardMaterial3Ds from the palette.
	# Their dimensions, nodes and selection surfaces stay with those builders.
	var steel_col := preload("res://art/finishes/steel_color.jpg")
	var steel_nr := preload("res://art/finishes/steel_nr.webp")
	var plaster_nr := preload("res://art/finishes/plaster_nr.webp")
	for spec in [
		["a2aaa7", 0.45, 0.36, Color("c4cbc9"), 0.24, 0.72, 1.55],
		["a6b0ad", 0.52, 0.32, Color("c4cbc9"), 0.24, 0.70, 1.55],
		["6d7876", 0.48, 0.38, Color("86918f"), 0.24, 0.76, 1.55],
		["7d8b86", 0.5, 0.7, Color("a2adaa"), 0.22, 0.66, 1.65],
		["7d8b86", 0.50, 0.40, Color("a2adaa"), 0.22, 0.66, 1.65],
		["cfd8d6", 0.78, 0.18, Color("dce2e0"), 0.12, 0.34, 2.20],
		["c2a36a", 0.4, 0.40, Color("cca86e"), 0.18, 0.62, 1.90],
	]:
		var mat: StandardMaterial3D = art.material(spec[0], spec[1], spec[2])
		mat.albedo_texture = steel_col
		mat.albedo_color = spec[3]
		mat.uv1_scale = Vector3.ONE * spec[6]
		mat.normal_enabled = true
		mat.normal_texture = steel_nr
		mat.normal_scale = spec[4]
		mat.roughness_texture = steel_nr
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		mat.roughness = spec[5]
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	# Painted enamel and powder-coated counter/till/trim housings get subtle tactile micro-grain
	# without touching the BAYAR screen face, ticket paper or Label3D contrast.
	for paint_spec in [
		["31564b", 0.0, 0.7, 0.14, 0.58, 3.4],
		["184943", 0.0, 0.7, 0.12, 0.48, 3.6],
		["333935", 0.10, 0.43, 0.13, 0.52, 6.0],
		["2c3133", 0.2, 0.4, 0.11, 0.48, 6.2],
		["5d6c64", 0.0, 0.7, 0.16, 0.68, 2.8],
	]:
		var pmat: StandardMaterial3D = art.material(paint_spec[0], paint_spec[1], paint_spec[2])
		pmat.uv1_scale = Vector3.ONE * paint_spec[5]
		pmat.normal_enabled = true
		pmat.normal_texture = plaster_nr
		pmat.normal_scale = paint_spec[3]
		pmat.roughness_texture = plaster_nr
		pmat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		pmat.roughness = paint_spec[4]
		pmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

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
				"Polished steel":
					mesh.set_surface_override_material(slot,POLISHED_STEEL)
				"Warm diffuser":
					mesh.set_surface_override_material(slot,_diffuser_mat())
				"Counter print atlas":
					mesh.set_surface_override_material(slot,print_material)

static func mount(parent: Node3D, model: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	parent.add_child(model)
	model.position = at
	model.rotation.y = yaw
	apply_finishes(model, WEAVE if model.scene_file_path == TOWEL.resource_path else INK)
	return model

static func table_service(table: Node3D, number: int, surface_y: float) -> void:
	# Placed along the back-right edge (z = -0.28) so served dishes at (+/-0.38, 0.10) stay unobstructed.
	if number in [1, 4, 7, 8]:
		mount(table, TABLEWARE.instantiate(), Vector3(0.40, surface_y, -0.28), -0.18)
	elif number in [2, 3, 5, 6]:
		mount(table, NAPKIN.instantiate(), Vector3(0.42, surface_y, -0.28), 0.12)

static func dining(table: StaticBody3D, number: int, size: Vector3) -> void:
	var top := mount(table, TABLE.instantiate(), Vector3.DOWN * size.y / 2)
	top.scale = Vector3(size.x/1.22, size.y/0.75, size.z/0.75)
	for side in [-1, 1]:
		var chair: PackedScene = GREEN if (number + side + 1) % 3 == 0 else RED
		mount(table, chair.instantiate(), Vector3(side * 0.92, -size.y/2, 0), -side * PI/2)
	mount(table, CONDIMENTS.instantiate(), Vector3(0.19, size.y/2, 0.28))
	table_service(table,number,size.y/2)

static func bench_dressing(art, body: Node3D, kind: String) -> void:
	if kind == "grill":
		mount(body, PANELS.instantiate(), Vector3(0, -0.025, -0.511), PI)
		mount(body, GHEE_MUG.instantiate(), Vector3(-0.78, 0.446, 0.30), 0.45)
		# Stainless vertical corner angle trims soften the griddle cabinet edges.
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				art.box(body, Vector3(sx * 0.955, -0.028, sz * 0.505), Vector3(0.022, 0.858, 0.022), POLISHED_STEEL)
	else:
		mount(body, BENCH.instantiate(), Vector3(0, -0.5, 0))
		mount(body, CRATE.instantiate(), Vector3(-0.22, -0.49, 0.16))
		# Under-shelf storage clear of the two existing bowls (x in [-0.575, 0.485]).
		mount(body, BASKET.instantiate(), Vector3(0.69, -0.212, -0.04), 0.06)
		mount(body, TRAYS.instantiate(), Vector3(-0.72, -0.212, -0.05), -0.04)

static func curry_warmer(art, cabinet: Node3D) -> void:
	# Subtle non-shadow warm practical inside the glass food-warmer canopy.
	var glow := OmniLight3D.new()
	cabinet.add_child(glow)
	glow.position = Vector3(0.0, 1.24, -0.06)
	glow.light_color = Color("ffcb72")
	glow.omni_range = 1.65
	glow.shadow_enabled = false
	var sync := func(_minutes: float, practical: float) -> void:
		glow.light_energy = 0.26 + 0.42 * practical
	sync.call(art.daylight.minutes, 0.25)
	art.daylight.listeners.append(sync)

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
	# Brushed brass threshold transition strips where terrazzo meets the five-foot-way mosaic.
	var brass_strip: Material = art.material("c2a36a", 0.4, 0.40)
	art.box(room, Vector3(0.05, 0.009, inside_z), Vector3(12.14, 0.003, 0.042), brass_strip)
	art.box(room, Vector3(inside_x, 0.009, 1.68), Vector3(0.042, 0.003, 9.76), brass_strip)
	# Separate ceiling lining so the existing upper-storey visibility toggle still works.
	var soffit: MeshInstance3D = art.box(room,Vector3(1.05,Layout.CEILING_Y-0.005,2.505),
		Vector3(14.08,0.008,11.23),finish(Finish.CEILING))
	soffit.add_to_group("upper_storey")
	# Stepped ceiling cornice / coving along the three solid interior walls.
	var cornice_mat: Material = art.material("bfb8a6", 0.0, 0.78)
	for spec in [
		[Vector3(0.0, Layout.CEILING_Y - 0.036, -3.025), Vector3(11.76, 0.058, 0.046)],
		[Vector3(-5.865, Layout.CEILING_Y - 0.036, 1.68), Vector3(0.046, 0.058, 9.56)],
		[Vector3(5.865, Layout.CEILING_Y - 0.036, -1.46), Vector3(0.046, 0.058, 3.28)],
	]:
		var cove: MeshInstance3D = art.box(room, spec[0], spec[1], cornice_mat)
		cove.add_to_group("upper_storey")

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
	# Vertical door jambs framing the rear service doorway to match its lintel.
	var jamb_mat: Material = art.material("262e2d")
	for jx in [Layout.BACK_DOOR_X_MIN, Layout.BACK_DOOR_X_MAX]:
		art.box(room, Vector3(jx, Layout.BACK_DOOR_HEIGHT * 0.5, Layout.SHOP_Z_MIN), Vector3(0.06, Layout.BACK_DOOR_HEIGHT, 0.20), jamb_mat)
	# Stainless corner guards on the interior rear wall junctions.
	for cx in [-5.855, 5.855]:
		art.box(room, Vector3(cx, 0.74, -3.015), Vector3(0.028, 1.46, 0.028), POLISHED_STEEL)
	# Surface-mounted PVC electrical conduit runs and junction boxes on plaster walls.
	var pvc: Material = art.material("b6b1a6", 0.0, 0.52)
	art.box(room, Vector3(0.81, 2.52, -3.030), Vector3(0.016, 1.52, 0.016), pvc)
	art.box(room, Vector3(0.55, 2.68, -3.030), Vector3(0.54, 0.016, 0.016), pvc)
	art.box(room, Vector3(0.81, 2.68, -3.024), Vector3(0.054, 0.054, 0.024), pvc)
	art.box(room, Vector3(-3.90, 2.40, -3.030), Vector3(0.016, 1.76, 0.016), pvc)
	art.box(room, Vector3(-5.870, 2.94, 2.25), Vector3(0.016, 0.68, 0.016), pvc)
	art.box(room, Vector3(-5.870, 2.45, 5.58), Vector3(0.016, 1.66, 0.016), pvc)
	art.box(room, Vector3(-5.862, 1.62, 5.58), Vector3(0.024, 0.095, 0.095), pvc)
	# Kitchen and service wall fixtures (mounted flush against walls, clear of colliders).
	for x in [-2.42,2.43]:
		mount(room,SHELF.instantiate(),Vector3(x,1.58,-2.91))
	mount(room,TEA.instantiate(),Vector3(-5.75,1.67,.55),PI/2)
	mount(room,SYRUP.instantiate(),Vector3(-5.805,1.62,2.80),PI/2)
	mount(room,RAIL.instantiate(),Vector3(.25,1.88,-2.98))
	mount(room,preload("res://art/props/masala_shelf.glb").instantiate(),Vector3(.25,1.26,-2.87))
	mount(room,FAN_EXHAUST.instantiate(),Vector3(.25,2.68,-3.018))
	mount(room,SINK_PIPE.instantiate(),Vector3(3.87,0.0,-2.73))
	mount(room,SINK_RACK.instantiate(),Vector3(3.90,1.56,-2.975))
	mount(room,preload("res://art/props/pelita_shelf.glb").instantiate(),Vector3(5.78,1.96,-.65),-PI/2)
	mount(room,CALENDAR.instantiate(),Vector3(-3.72,1.84,-3.011))
	var clock := mount(room,CLOCK.instantiate(),Vector3(-5.86,2.39,3.20),PI/2)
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
	var enamel: Material = art.material("c2bfb6", 0.06, 0.34)
	var body: MeshInstance3D = art.box(parent, pos, Vector3(1.20, 0.044, 0.115), enamel)
	body.add_to_group("upper_storey")
	# Subtle sloped reflector lip along both sides of the fluorescent trough.
	for side in [-1.0, 1.0]:
		var wing: MeshInstance3D = art.box(body, Vector3(0, -0.024, side * 0.062), Vector3(1.19, 0.008, 0.036), enamel)
		wing.rotation.x = side * 0.42
	var bulb: MeshInstance3D = art.disc(body, Vector3(0, -0.036, 0), 0.020, 1.09, glass)
	bulb.rotation.z = PI / 2
	for x in [-0.558, 0.558]:
		art.box(body, Vector3(x, -0.030, 0), Vector3(0.030, 0.052, 0.056), housing)

static func cook_light(light: OmniLight3D) -> void:
	# The two existing shadow maps serve the cook and sink. Tighter bias holds feet,
	# cabinet edges and plates to the surface without adding dynamic lights.
	if light.shadow_enabled:
		light.shadow_bias = 0.023
		light.shadow_normal_bias = 0.55
		light.light_size = 0.105
		light.omni_range = 5.5
