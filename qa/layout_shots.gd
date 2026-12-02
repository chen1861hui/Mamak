extends SceneTree

# Non-headless top-down floorplan and street-corner captures for layout verification.
# Env: MAMAK_SHOTS (output folder), MAMAK_SHOT_PREFIX ("before" or "after"), MAMAK_SAVE.
var out := OS.get_environment("MAMAK_SHOTS")
var prefix := OS.get_environment("MAMAK_SHOT_PREFIX") if OS.get_environment("MAMAK_SHOT_PREFIX") != "" else "layout"
var failed := false

func _initialize():
	call_deferred("run")

func capture(name: String) -> void:
	for i in range(8):
		await RenderingServer.frame_post_draw
	var path := out.path_join("%s-%s.jpg" % [prefix, name])
	var ok := root.get_texture().get_image().save_jpg(path, 0.93) == OK
	print(("PASS: captured " if ok else "FAIL: capture ") + path)
	failed = failed or not ok

func _hide_upper_meshes(node: Node, hidden: Array) -> void:
	for child in node.get_children():
		if child is Node3D and child.is_in_group("upper_storey"):
			if child.visible:
				child.visible = false
				hidden.append(child)
			continue
		if child is MeshInstance3D and child.global_position.y > 3.15 and child.visible:
			child.visible = false
			hidden.append(child)
		_hide_upper_meshes(child, hidden)

func run():
	var shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.start.pressed.emit()
	for i in range(12):
		await physics_frame
	shop.art.daylight.set_minutes(17 * 60 + 15)
	shop.canvas.hide()
	shop.set_physics_process(false)
	var cam := Camera3D.new()
	cam.fov = 55
	cam.near = 0.1
	cam.far = 160.0
	shop.add_child(cam)
	cam.current = true
	# 1. Street-corner exterior shot (front-right corner looking back at shop & row).
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	if prefix == "before":
		cam.global_position = Vector3(8.2, 2.3, 9.3)
		cam.look_at(Vector3(-0.6, 1.7, 2.2), Vector3.UP)
	else:
		cam.global_position = Vector3(13.8, 3.1, 13.5)
		cam.look_at(Vector3(-0.4, 2.5, 1.8), Vector3.UP)
	await capture("corner")
	# 2. Top-down floorplan shot with roof/upper storey hidden (+z down, +x right, matching concept plan).
	var hidden: Array = []
	_hide_upper_meshes(shop, hidden)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 18.5
	cam.global_position = Vector3(1.2, 22.0, 2.1)
	cam.look_at(Vector3(1.2, 0.0, 2.1), Vector3(0, 0, -1))
	await capture("topdown")
	for n in hidden:
		if is_instance_valid(n):
			n.visible = true
	quit(int(failed))
