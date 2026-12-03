extends SceneTree
## Run with Godot --path game --script ../qa/people_preview.gd in a rendering window.
## MAMAK_SHOTS optionally overrides the default shots/people destination.

const Person = preload("res://people/person_mh.gd")
const OldPerson = preload("res://art/person_rig.gd")
const Daylight = preload("res://stall_daylight.gd")
const Fixtures = preload("res://art/fixtures.gd")
const CHAIR = preload("res://art/props/chair_red.glb")
const TABLE = preload("res://art/props/dining_table.glb")
const CONDIMENTS = preload("res://art/props/condiments.glb")
const SIZE := Vector2i(1664, 936)
const PORTRAITS := ["03-regular", "04-young-woman", "05-older-man"]

var stage := Node3D.new()
var camera := Camera3D.new()
var daylight := Daylight.new()
var output := OS.get_environment("MAMAK_SHOTS")
var failed := false

func _initialize() -> void:
	call_deferred("run")

func place(parent: Node3D, node: Node3D, at: Vector3, yaw := 0.0) -> Node3D:
	parent.add_child(node)
	node.position = at
	node.rotation_degrees.y = yaw
	return node

func solid(tint: String, roughness := 0.75) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	material.roughness = roughness
	return material

func box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	place(stage, instance, at)

func practical(at: Vector3, tint: String) -> void:
	var diffuser := solid(tint)
	diffuser.emission_enabled = true
	diffuser.emission = Color(tint)
	box(at, Vector3(1.30, 0.038, 0.092), diffuser)
	var bulb := OmniLight3D.new()
	bulb.light_color = Color(tint)
	bulb.omni_range = 6.5
	bulb.omni_attenuation = 1.26
	bulb.light_size = 0.22
	bulb.shadow_enabled = true
	place(stage, bulb, at - Vector3.UP * 0.3)
	daylight.tubes.append(bulb)

func furnish() -> void:
	var floor_material := solid("b5b6ab")
	floor_material.albedo_texture = preload("res://art/terrazzo.png")
	floor_material.uv1_triplanar = true
	floor_material.uv1_scale = Vector3.ONE * 1.65
	var tiles := ShaderMaterial.new()
	tiles.shader = preload("res://art/tile_finish.gdshader")
	tiles.set_shader_parameter("grain", preload("res://art/surface-grain.png"))
	box(Vector3(0, -0.052, 0), Vector3(12, 0.10, 11), floor_material)
	box(Vector3(0, 1.56, -2.86), Vector3(11, 3.14, 0.12), solid("d8cba9"))
	box(Vector3(0, 0.77, -2.78), Vector3(11, 1.54, 0.05), tiles)
	box(Vector3(0, 1.56, -2.76), Vector3(11, 0.045, 0.058), solid("315e50"))
	place(stage, Fixtures.menu_board(), Vector3(-2.87, 2.46, -2.73))
	for x in [-2.7, 0.0, 2.7]:
		practical(Vector3(x, 2.8, 1.3), "fff2de")
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 151, 0)
	fill.light_color = Color("e5edff")
	fill.light_energy = 0.45
	stage.add_child(fill)
	daylight.set_minutes(18.0 * 60.0 + 35.0)

func person(parent: Node3D, index: int, at: Vector3, yaw: float) -> Person:
	var actor := Person.new()
	actor.body = index as Person.Body
	place(parent, actor, at, yaw)
	actor.build(null)
	return actor

func label_text(parent: Node3D, title: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = title
	label.font_size = 44
	label.outline_size = 8
	label.pixel_size = 0.0017
	label.modulate = Color("f8edde")
	label.no_depth_test = true
	place(parent, label, at)

func shot(file: String, at: Vector3, target: Vector3, fov: float) -> void:
	camera.fov = fov
	camera.position = at
	camera.look_at(target)
	for frame in range(8):
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := output.path_join(file + ".png")
	if image.get_size() != SIZE or image.save_png(path) != OK:
		failed = true
		push_error("Could not capture %s at %s." % [path, SIZE])
	else:
		print("Saved ", path)

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The people preview requires a rendering window.")
		quit(1)
		return
	if output.is_empty():
		output = ProjectSettings.globalize_path("res://../shots/people")
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Could not create " + output)
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = SIZE
	root.msaa_3d = Viewport.MSAA_4X
	root.add_child(stage)
	stage.add_child(camera)
	stage.add_child(daylight)
	camera.current = true
	furnish()

	var lineup := Node3D.new()
	stage.add_child(lineup)
	var positions := [1.5, 0.5, -0.5]
	var titles := ["Regular", "Young woman", "Older man"]
	var old := OldPerson.new()
	place(lineup, old, Vector3(-1.5, 0, 0), -8)
	old.build(null)
	label_text(lineup, "Quaternius", Vector3(-1.5, -0.10, 0.20))
	for index in range(3):
		person(lineup, index, Vector3(positions[index], 0, 0), -8)
		label_text(lineup, titles[index], Vector3(positions[index], -0.10, 0.20))
	await shot("01-lineup", Vector3(0, 0.96, 4.2), Vector3(0, 0.84, 0), 32.0)
	lineup.visible = false

	var dining := Node3D.new()
	stage.add_child(dining)
	for index in range(3):
		var x := 1.60 - index * 1.60
		var at := Vector3(x, 0, -0.31)
		place(dining, CHAIR.instantiate(), at, 13)
		place(dining, TABLE.instantiate(), at + Vector3(0.14, 0, 0.77), 13)
		place(dining, CONDIMENTS.instantiate(), at + Vector3(0.46, 0.75, 0.78), 13)
		var actor := person(dining, index, at, 13)
		actor.pose(true, 0.0)
		actor.player.advance(0.18)
	await shot("02-seated-from-counter", Vector3(0.08, 1.58, 3.70), Vector3(0, 0.79, 0), 43.0)
	dining.visible = false

	var eye_heights := [1.57, 1.51, 1.56]
	for index in range(3):
		var actor := person(stage, index, Vector3.ZERO, -13)
		var center := float(eye_heights[index]) - 0.065
		await shot(PORTRAITS[index], Vector3(-0.20, center + 0.02, 1.22), Vector3(0, center, 0.02), 30.0)
		actor.free()

	for index in range(3):
		var actor := person(stage, index, Vector3(1.25 - index * 1.25, 0, index * 0.12), -35)
		actor.pose(false, 0.016)
		actor.player.play(&"Walk", 0.0)
		actor.player.advance(0.0)
		actor.player.seek(0.23 + 0.31 * index, true)
		actor.player.pause()
	await shot("06-walking", Vector3(-0.18, 1.13, 4.25), Vector3(0, 0.86, 0.12), 30.0)
	quit(int(failed))
