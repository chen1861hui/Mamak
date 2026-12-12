extends SceneTree

# Non-headless 1664x936 capture of the integrated V3 corner shophouse exterior,
# lighting, and interior readability (dusk & night) in the REAL game scene.
# Usage:
#   <godot> --path game --resolution 1664x936 --script "$PWD\qa\street_preview.gd"

const TARGET_SIZE := Vector2i(1664, 936)
const Layout = preload("res://layout_v3.gd")
const Stage = preload("res://diner.gd").Stage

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


func _place_demo_roti_and_tickets() -> void:
	var browning := [3.7,1.9,0.3]
	for i in range(shop.grill_slots.size()):
		var slot = shop.grill_slots[i]
		slot.clear()
		slot.put(shop.art.roti(shop.stations.grill))
		slot.heat[1] = browning[i]
		slot.color_bread(shop.READY)
	var service = shop.service
	for number in [1,4,6]:
		service._spawn()
		var guest = service.guests.back()
		guest.table = number
		guest.stage = Stage.CARRY_NOTE
	service.read_ticket()


func _capture_crossings() -> void:
	var traffic = shop.art.street.props
	var initial: PackedFloat32Array = traffic.traffic_state()
	for corridor in ["main", "side"]:
		var main: bool = corridor == "main"
		var crossing := Vector3(Layout.MAIN_CROSS, 0, 12) if main else Vector3(15, 0, Layout.SIDE_CROSS)
		var axis := Vector3.RIGHT if main else Vector3.BACK
		for car in traffic._moving_cars:
			if car.corridor != corridor:
				continue
			var start: Vector3 = car.waypoints[1]
			car.dist = car.seg_lengths[0] + absf((crossing - start).dot(axis)) - 5.0
			traffic._pose_car(car)
			for i in range(45):
				traffic._tick_cars(1.0 / 60.0, traffic.crossings_at(crossing))
			var car_pos: Vector3 = car.node.position
			var target := crossing.lerp(car_pos, 0.45) + Vector3.UP * 0.7
			var eye := Vector3(Layout.MAIN_CROSS, 1.65, 19.15) if main else Vector3(20.75, 1.65, Layout.SIDE_CROSS)
			_aim(eye, target, 62.0)
			await _capture("%s-zebra-waiting.png" % corridor)
			break
		traffic.apply_traffic(initial)


func _capture_extended_street_and_sink() -> void:
	for view in [
		["opposite-main-walk.png", Vector3(1, 1.65, 18.95), Vector3(0, 2.6, 5.5)],
		["opposite-side-walk.png", Vector3(20.6, 1.65, 1), Vector3(6.5, 2.6, 2)],
		["west-main-walk.png", Vector3(-29.8, 1.65, 7.45), Vector3(-12, 2.1, 7.4)],
		["west-opposite-walk.png", Vector3(-29.8, 1.65, 18.95), Vector3(-10, 2.1, 19)],
		["west-loading-shutter.png", Vector3(-29.8, 1.65, -5.4), Vector3(-36, 1.6, -6.2)],
		["north-limit-looking-north.png", Vector3(9.1, 1.65, -32.8), Vector3(13, 2, -49)],
		["north-limit-looking-south.png", Vector3(9.1, 1.65, -32.8), Vector3(11, 2, 5)],
	]:
		_aim(view[1], view[2], 62.0)
		await _capture(view[0])
	await _capture_crossings()

	var sink = shop.dishwash
	sink.apply({"queued": 6, "racked": 6, "has_plate": true, "scrubs": 1, "remaining": 0.24})
	_aim(Vector3(3.46, 1.65, -1.25), Vector3(3.46, 0.94, -2.68), 63.0)
	await _capture("double-sink-unattended.png")
	var staff = shop.service.staff
	staff.set_hired("dishwasher", true)
	# Frame the worker beside the basin so the plate stacks stay visible.
	staff.dishwasher.position = staff.SINK_STAND + Vector3(0.66, 0, -0.12)
	staff.dishwasher.rotation.y = PI * 0.75
	await _capture("double-sink-dishwasher.png")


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
	_place_demo_roti_and_tickets()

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
	var griddle_pos := Vector3(-0.16, 1.61, -1.50)
	var griddle_target := Vector3(0.0, 1.22, 0.10)
	daylight.set_minutes(19.0 * 60.0)
	_aim(griddle_pos, griddle_target, 56.0)
	var inside_ms := await _measure_frame_ms(30)
	print("METRIC: interior_griddle_dusk_ms=%.2f (%.1f FPS)" % [inside_ms, 1000.0 / maxf(0.01, inside_ms)])
	await _capture("interior-griddle-dusk.png")

	daylight.set_minutes(21.5 * 60.0)
	_aim(griddle_pos, griddle_target, 56.0)
	await _capture("interior-griddle-night.png")
	_aim(Vector3(0.12, 1.61, 1.86),Vector3(0.0, 1.30, 0.42),56.0)
	await _capture("interior-order-rail-night.png")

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

	await _capture_extended_street_and_sink()
	quit(1 if failed else 0)
