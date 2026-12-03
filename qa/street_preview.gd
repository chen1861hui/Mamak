extends SceneTree

# Non-headless 1664x936 capture of the integrated V3 corner shophouse exterior,
# lighting, and interior readability (dusk & night) in the REAL game scene.
# Usage:
#   <godot> --path game --resolution 1664x936 --script "$PWD\qa\street_preview.gd"

const TARGET_SIZE := Vector2i(1664, 936)
const Layout = preload("res://layout_v3.gd")

var shop
var cam: Camera3D
var out_dir: String
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _aim(pos: Vector3, target: Vector3, fov := 46.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(pos, target, Vector3.UP)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _measure_frame_ms(frames := 30) -> float:
	await _wait_frames(10)
	var t0 := Time.get_ticks_usec()
	await _wait_frames(frames)
	var elapsed_us := Time.get_ticks_usec() - t0
	return (float(elapsed_us) / 1000.0) / float(frames)


func _capture(filename: String) -> void:
	await _wait_frames(10)
	var img := root.get_texture().get_image()
	if img.get_size() != TARGET_SIZE:
		img.resize(TARGET_SIZE.x, TARGET_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var full_path := out_dir.path_join(filename)
	var err := img.save_png(full_path)
	if err == OK:
		print("PASS: saved %s (%dx%d)" % [full_path, img.get_width(), img.get_height()])
	else:
		print("FAIL: could not save %s (err=%d)" % [full_path, err])
		failed = true


func _place_demo_roti_and_ticket() -> void:
	# Place a browned roti on the griddle and show a real paper order ticket on the PESANAN clip
	# so dusk & night interior readability of both the roti crust and ticket text is verified directly.
	var grill: Node3D = shop.stations.grill
	var bread: Node3D = shop.art.roti(grill)
	bread.position = Vector3(0.0, 0.506, 0.06)
	var shader_mat := bread.get_child(0).material_override as ShaderMaterial
	if shader_mat != null:
		shader_mat.set_shader_parameter("toast", 0.85)
		shader_mat.set_shader_parameter("char_amount", 0.08)
	if shop.service and shop.service.ticket:
		var t: Node3D = shop.service.ticket
		t.get_node("Paper").visible = true
		var ink: Label3D = t.get_node("Ink")
		ink.visible = true
		ink.text = "#01  01桌  kosong\n#02  04桌  kosong"


func _run() -> void:
	var project_dir := ProjectSettings.globalize_path("res://").simplify_path()
	var repo_dir := project_dir.get_base_dir()
	out_dir = repo_dir.path_join("shots").path_join("street")
	DirAccess.make_dir_recursive_absolute(out_dir)

	DisplayServer.window_set_size(TARGET_SIZE)
	root.size = TARGET_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED

	shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.start.pressed.emit()
	for _i in range(12):
		await physics_frame
	shop.canvas.hide()
	shop.set_physics_process(false)
	_place_demo_roti_and_ticket()

	cam = Camera3D.new()
	cam.near = 0.08
	cam.far = 220.0
	shop.add_child(cam)
	cam.make_current()

	var daylight = shop.art.daylight
	var corner_pos := Vector3(13.2, 1.85, 19.6)
	var corner_target := Vector3(3.4, 3.15, 2.2)

	# 1. street-corner-dusk.png (~19:00) + FPS measurement
	daylight.set_minutes(19.0 * 60.0)
	_aim(corner_pos, corner_target, 48.0)
	var corner_ms := await _measure_frame_ms(30)
	print("METRIC: street_corner_dusk_ms=%.2f (%.1f FPS)" % [corner_ms, 1000.0 / maxf(0.01, corner_ms)])
	await _capture("street-corner-dusk.png")

	# 2. street-corner-night.png (~21:30)
	daylight.set_minutes(21.5 * 60.0)
	_aim(corner_pos, corner_target, 48.0)
	await _capture("street-corner-night.png")

	# 3. five-foot-way.png (~19:00, eye-level walking toward corner along five-foot way)
	daylight.set_minutes(19.0 * 60.0)
	_aim(Vector3(-12.2, 1.65, 7.55), Vector3(8.5, 2.15, 6.45), 54.0)
	await _capture("five-foot-way.png")

	# 4. side-street.png (~19:00, view down side street with deployed striped awning over tables 09-11)
	daylight.set_minutes(19.0 * 60.0)
	_aim(Vector3(13.8, 1.78, 11.4), Vector3(13.2, 2.20, -14.0), 49.0)
	await _capture("side-street.png")

	# 5. Interior griddle + paper order ticket view at dusk (~19:00) & night (~21:30) + inside FPS
	var griddle_pos := Vector3(-0.35, 1.48, -1.18)
	var griddle_target := Vector3(-0.22, 1.02, 0.25)
	daylight.set_minutes(19.0 * 60.0)
	_aim(griddle_pos, griddle_target, 56.0)
	var inside_ms := await _measure_frame_ms(30)
	print("METRIC: interior_griddle_dusk_ms=%.2f (%.1f FPS)" % [inside_ms, 1000.0 / maxf(0.01, inside_ms)])
	await _capture("interior-griddle-dusk.png")

	daylight.set_minutes(21.5 * 60.0)
	_aim(griddle_pos, griddle_target, 56.0)
	await _capture("interior-griddle-night.png")

	# 6. Interior BAYAR cashier view at dusk (~19:00) & night (~21:30)
	var cashier_pos := Vector3(-5.30, 1.52, 4.75)
	var cashier_target := Vector3(-2.60, 1.15, 4.75)
	daylight.set_minutes(19.0 * 60.0)
	_aim(cashier_pos, cashier_target, 58.0)
	await _capture("interior-cashier-dusk.png")

	daylight.set_minutes(21.5 * 60.0)
	_aim(cashier_pos, cashier_target, 58.0)
	await _capture("interior-cashier-night.png")

	# 7. Occlusion verification views from reachable player eye-level positions (dusk ~19:00)
	daylight.set_minutes(19.0 * 60.0)
	_aim(Vector3(6.2, 1.61, 7.8), Vector3(-48.0, 2.4, 11.5), 58.0)
	await _capture("occlusion-main-west.png")

	_aim(Vector3(3.5, 1.61, 7.8), Vector3(58.0, 2.8, 12.2), 58.0)
	await _capture("occlusion-main-east.png")

	_aim(Vector3(9.8, 1.61, 4.2), Vector3(14.8, 3.2, -56.0), 56.0)
	await _capture("occlusion-side-north.png")

	_aim(Vector3(9.6, 1.61, 7.2), Vector3(14.8, 2.8, 62.0), 58.0)
	await _capture("occlusion-side-south.png")

	_aim(Vector3(6.4, 1.61, -4.8), Vector3(-36.0, 2.1, -6.2), 60.0)
	await _capture("occlusion-service-lane-west.png")

	_aim(Vector3(-2.5, 1.61, -5.2), Vector3(24.0, 2.4, -7.0), 60.0)
	await _capture("occlusion-service-lane-east.png")

	_aim(Vector3(-0.5, 1.61, 2.0), Vector3(16.0, 2.3, 24.0), 66.0)
	await _capture("occlusion-interior-out.png")

	quit(1 if failed else 0)
