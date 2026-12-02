extends SceneTree

# Non-headless preview script for the exterior streetscape art trial.
# Example:
#   <godot> --path game --resolution 1664x936 --script "$PWD\qa\street_preview.gd"

const TARGET_SIZE := Vector2i(1664, 936)
const StreetScene = preload("res://street/street_scene.gd")
const Daylight = preload("res://stall_daylight.gd")

var street: Node3D
var daylight: Node3D
var cam: Camera3D
var out_dir: String
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _set_shot_lighting(minutes: float, is_night: bool) -> void:
	daylight.set_minutes(minutes)
	street.set_time_of_day(minutes)

	var env: Environment = daylight.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08 if not is_night else 1.02
	env.glow_enabled = true
	env.glow_intensity = 0.35 if not is_night else 0.55
	env.glow_strength = 0.85
	env.glow_bloom = 0.14 if not is_night else 0.22
	env.glow_hdr_threshold = 1.15
	env.fog_enabled = true
	env.fog_density = 0.0028 if not is_night else 0.0042

	if not is_night:
		# Crisp Malaysian early-dusk blue-hour (~19:00), matching concept image A
		daylight.sky_material.sky_top_color = Color("4c7bb8")
		daylight.sky_material.sky_horizon_color = Color("bad0e6")
		daylight.sky_material.ground_horizon_color = Color("7b8999")
		daylight.sky_material.ground_bottom_color = Color("2a323c")
		daylight.sun.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
		daylight.sun.light_energy = 0.34
		daylight.sun.light_color = Color("ffe0bc")
		daylight.sun.directional_shadow_max_distance = 55.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.88
		env.ambient_light_color = Color("8fa5c2")
		env.ambient_light_energy = 0.70
		env.fog_light_color = Color("a2b8d0")
	else:
		# Deep warm-lit Malaysian night (~21:30)
		daylight.sky_material.sky_top_color = Color("081022")
		daylight.sky_material.sky_horizon_color = Color("19253b")
		daylight.sky_material.ground_horizon_color = Color("101622")
		daylight.sky_material.ground_bottom_color = Color("080a0f")
		daylight.sun.light_energy = 0.05
		daylight.sun.light_color = Color("7c98c8")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("2b3852")
		env.ambient_light_energy = 0.32
		env.fog_light_color = Color("162034")


func _aim(pos: Vector3, target: Vector3, fov := 44.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(pos, target, Vector3.UP)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await RenderingServer.frame_post_draw


func _measure_frame_ms(frames := 24) -> float:
	await _wait_frames(8)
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


func _run() -> void:
	var project_dir := ProjectSettings.globalize_path("res://").simplify_path()
	var repo_dir := project_dir.get_base_dir()
	out_dir = repo_dir.path_join("shots").path_join("street")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# Enforce exact 1664x936 render resolution
	DisplayServer.window_set_size(TARGET_SIZE)
	root.size = TARGET_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED

	var world_root := Node3D.new()
	world_root.name = "StreetPreviewRoot"
	root.add_child(world_root)

	daylight = Daylight.new()
	world_root.add_child(daylight)

	street = StreetScene.new()
	world_root.add_child(street)
	street.build()

	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 220.0
	world_root.add_child(cam)
	cam.make_current()

	await process_frame
	await process_frame

	# 1. street-corner-dusk.png — hero corner view matching concept image A (~19:00)
	var corner_cam_pos := Vector3(11.8, 1.85, 23.4)
	var corner_target := Vector3(3.4, 3.10, 1.6)
	_set_shot_lighting(19.0 * 60.0, false)
	_aim(corner_cam_pos, corner_target, 47.5)
	var frame_ms := await _measure_frame_ms(24)
	print("METRIC: view1_frame_ms=%.2f (%.1f FPS)" % [frame_ms, 1000.0 / maxf(0.01, frame_ms)])
	await _capture("street-corner-dusk.png")

	# 2. street-corner-night.png — same hero camera at ~21:30
	_set_shot_lighting(21.5 * 60.0, true)
	_aim(corner_cam_pos, corner_target, 47.5)
	await _capture("street-corner-night.png")

	# 3. five-foot-way.png — eye-level view walking along the five-foot way toward the corner
	_set_shot_lighting(19.0 * 60.0, false)
	_aim(Vector3(-11.2, 1.65, 6.95), Vector3(8.5, 2.20, 5.6), 54.0)
	await _capture("five-foot-way.png")

	# 4. side-street.png — view down the side street with the striped green/yellow awning
	_set_shot_lighting(19.0 * 60.0, false)
	_aim(Vector3(11.4, 1.75, 10.8), Vector3(11.8, 2.30, -15.0), 48.0)
	await _capture("side-street.png")

	quit(1 if failed else 0)
