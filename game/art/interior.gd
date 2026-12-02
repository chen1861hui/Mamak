extends RefCounted
## Ground-floor dressing. All placements are children of existing station or room roots.
const Fixtures = preload("res://art/fixtures.gd")
const BENCH := preload("res://art/props/prep_bench.glb")
const BOWL := preload("res://art/props/mixing_bowl.glb")
const TOWEL := preload("res://art/props/folded_towel.glb")
const SHELF := preload("res://art/props/kitchen_shelf.glb")
const TABLE := preload("res://art/props/dining_table.glb")
const RED := preload("res://art/props/chair_red.glb")
const GREEN := preload("res://art/props/chair_green.glb")
const CONDIMENTS := preload("res://art/props/condiments.glb")
const DRINKS := preload("res://art/props/drinks_bar.glb")
const CURRY := preload("res://art/props/curry_case.glb")

static func mount(parent: Node3D, model: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	parent.add_child(model)
	model.position = at
	model.rotation.y = yaw
	return model

static func dining(table: StaticBody3D, number: int, size: Vector3) -> void:
	var top := mount(table, TABLE.instantiate(), Vector3.DOWN * size.y / 2)
	top.scale = Vector3(size.x/1.22, size.y/0.75, size.z/0.75)
	for side in [-1, 1]:
		var chair: PackedScene = GREEN if (number + side + 1) % 3 == 0 else RED
		mount(table, chair.instantiate(), Vector3(side * 0.92, -size.y/2, 0), -side * PI/2)
	mount(table, CONDIMENTS.instantiate(), Vector3(0.19, size.y/2, 0.28))

static func floor_finish() -> StandardMaterial3D:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("cfcec0")
	floor_mat.albedo_texture = preload("res://art/terrazzo.png")
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3.ONE * 1.25
	floor_mat.roughness = 0.55
	return floor_mat

static func tile_finish() -> ShaderMaterial:
	var tile := ShaderMaterial.new()
	tile.shader = preload("res://art/tile_finish.gdshader")
	tile.set_shader_parameter("grain",preload("res://art/surface-grain.png"))
	tile.set_shader_parameter("tile",Color("b9c9ad"))
	return tile

static func wall_finishes(art, room: Node3D, frame: Material) -> void:
	var tile := tile_finish()
	# The kitchen dado stops before the rear service doorway.
	for spec in [[Vector3(-0.725,0.72,-3.024),Vector3(10.50,1.44,0.025)],
			[Vector3(-5.865,0.72,1.68),Vector3(0.023,1.44,9.55)],
			[Vector3(5.865,0.72,-1.46),Vector3(0.023,1.44,3.27)]]:
		var pos: Vector3 = spec[0]
		var size: Vector3 = spec[1]
		art.box(room,pos,size,tile)
		art.box(room,Vector3(pos.x,1.465,pos.z),Vector3(size.x,0.053,size.z),frame)
		art.box(room,Vector3(pos.x,0.055,pos.z),Vector3(size.x+0.002,0.11,size.z+0.002),frame)
	for x in [-2.42,0.17,2.43]:
		mount(room,SHELF.instantiate(),Vector3(x,1.58,-2.91))
	for offset in [Vector3(-1.06,2.88,2.65),Vector3(3.43,2.88,2.65),Vector3(0.98,2.88,5.25)]:
		var fan := mount(room,Fixtures.ceiling_fan(),offset)
		fan.add_to_group("upper_storey")
