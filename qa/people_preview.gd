extends SceneTree
## Run with Godot --path game --script ../qa/people_preview.gd in a rendering window.
## MAMAK_SHOTS optionally overrides the default shots/people destination.

const Person = preload("res://people/person_mh.gd")
const Daylight = preload("res://stall_daylight.gd")
const Fixtures = preload("res://art/fixtures.gd")
const CHAIR = preload("res://art/props/chair_red.glb")
const TABLE = preload("res://art/props/dining_table.glb")
const CONDIMENTS = preload("res://art/props/condiments.glb")
const SIZE := Vector2i(1664, 936)

const LINEUP_ORDER := [
	Person.Body.SHORT_OLDER_WOMAN,
	Person.Body.YOUNG_WOMAN,
	Person.Body.OLDER_MAN,
	Person.Body.REGULAR,
	Person.Body.HEAVY_UNCLE,
	Person.Body.OFFICE_WORKER,
	Person.Body.SLIM_YOUNG_MAN,
]
const TITLES := {
	Person.Body.REGULAR: "Regular\n1.69 m",
	Person.Body.YOUNG_WOMAN: "Young woman\n1.62 m",
	Person.Body.OLDER_MAN: "Older man\n1.67 m",
	Person.Body.SLIM_YOUNG_MAN: "Slim young man\n1.79 m",
	Person.Body.HEAVY_UNCLE: "Heavy uncle\n1.72 m",
	Person.Body.SHORT_OLDER_WOMAN: "Older woman\n1.56 m",
	Person.Body.OFFICE_WORKER: "Office worker\n1.74 m",
}
const PORTRAITS := [
	"03-regular",
	"04-young-woman",
	"05-older-man",
	"06-slim-young-man",
	"07-heavy-uncle",
	"08-short-older-woman",
	"09-office-worker",
]
const EYE_HEIGHTS := [1.609, 1.554, 1.579, 1.698, 1.651, 1.464, 1.655]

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
	bulb.omni_range = 7.5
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
	box(Vector3(0, -0.052, 0), Vector3(16, 0.10, 12), floor_material)
	box(Vector3(0, 1.56, -2.86), Vector3(15, 3.14, 0.12), solid("d8cba9"))
	box(Vector3(0, 0.77, -2.78), Vector3(15, 1.54, 0.05), tiles)
	box(Vector3(0, 1.56, -2.76), Vector3(15, 0.045, 0.058), solid("315e50"))
	place(stage, Fixtures.menu_board(), Vector3(-3.3, 2.46, -2.73))
	for x in [-3.4, 0.0, 3.4]:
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
	label.font_size = 38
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

	# 01: Full 7-variant height & body-size lineup
	var lineup := Node3D.new()
	stage.add_child(lineup)
	for i in range(LINEUP_ORDER.size()):
		var b: int = LINEUP_ORDER[i]
		var x := -2.40 + i * 0.80
		person(lineup, b, Vector3(x, 0, 0), -6)
		label_text(lineup, TITLES[b], Vector3(x, -0.11, 0.24))
	await shot("01-lineup", Vector3(0, 0.98, 5.45), Vector3(0, 0.88, 0), 34.0)
	lineup.visible = false

	# 02: Seated from counter — mix of smallest, heaviest, tallest and medium builds
	var dining := Node3D.new()
	stage.add_child(dining)
	var seated_mix := [
		Person.Body.SHORT_OLDER_WOMAN,
		Person.Body.HEAVY_UNCLE,
		Person.Body.YOUNG_WOMAN,
		Person.Body.SLIM_YOUNG_MAN,
	]
	for i in range(seated_mix.size()):
		var x := -2.25 + i * 1.50
		var at := Vector3(x, 0, -0.31)
		place(dining, CHAIR.instantiate(), at, 12)
		place(dining, TABLE.instantiate(), at + Vector3(0.14, 0, 0.77), 12)
		place(dining, CONDIMENTS.instantiate(), at + Vector3(0.46, 0.75, 0.78), 12)
		var actor := person(dining, seated_mix[i], at, 12)
		actor.pose(true, 0.0)
		actor.player.advance(0.18)
	await shot("02-seated-from-counter", Vector3(0.05, 1.55, 4.35), Vector3(0, 0.78, 0), 43.0)

	# 02b: Seated side-3/4 check of smallest, heaviest and tallest on plastic chairs
	await shot("02b-seated-fit", Vector3(3.45, 1.05, 2.35), Vector3(-0.35, 0.58, -0.05), 38.0)
	dining.visible = false

	# 03..09: Close-up face and hair portraits of all 7 variants
	for index in range(Person.Body.size()):
		var actor := person(stage, index, Vector3.ZERO, -13)
		var center := float(EYE_HEIGHTS[index]) - 0.055
		await shot(PORTRAITS[index], Vector3(-0.20, center + 0.02, 1.18), Vector3(0, center, 0.02), 30.0)
		actor.free()

	# 10: Walking stride ground contact check across all 7 variants
	for i in range(LINEUP_ORDER.size()):
		var b: int = LINEUP_ORDER[i]
		var x := -2.40 + i * 0.80
		var actor := person(stage, b, Vector3(x, 0, (i % 2) * 0.14), -32)
		actor.pose(false, 0.016)
		actor.player.play(&"Walk", 0.0)
		actor.player.advance(0.0)
		actor.player.seek(0.16 + 0.15 * i, true)
		actor.player.pause()
	await shot("10-walking", Vector3(-0.18, 1.10, 5.60), Vector3(0, 0.88, 0.08), 32.0)
	quit(int(failed))
