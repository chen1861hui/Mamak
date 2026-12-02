extends SceneTree

# Non-headless preview script for the exterior streetscape art trial.
# Example:
#   <godot> --path game --resolution 1664x936 --script "$PWD\qa\street_preview.gd"

const TARGET_SIZE := Vector2i(1664, 936)
const StreetScene = preload("res://street/street_scene.gd")
const Daylight = preload("res://stall_daylight.gd")
const DUSK_HDRI := "res://street/polyhaven/hdri/qwantani_dusk_2_puresky_1k.hdr"
const NIGHT_HDRI := "res://street/polyhaven/hdri/qwantani_night_puresky_1k.hdr"

var street: Node3D
var daylight: Node3D
var cam: Camera3D
var out_dir: String
var failed := false
var dusk_sky_mat := PanoramaSkyMaterial.new()
var night_sky_mat := PanoramaSkyMaterial.new()


func _initialize() -> void:
	call_deferred("_run")


func _set_shot_lighting(minutes: float, is_night: bool) -> void:
	daylight.set_minutes(minutes)
	street.set_time_of_day(minutes)

	var env: Environment = daylight.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94 if not is_night else 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.28 if not is_night else 0.52
	env.glow_strength = 0.85
	env.glow_bloom = 0.10 if not is_night else 0.20
	env.glow_hdr_threshold = 1.20
	env.fog_enabled = true
	env.fog_density = 0.0020 if not is_night else 0.0038

	if not is_night:
		# Poly Haven CC0 Qwantani Dusk 2 (Pure Sky) HDRI calibrated for rich Malaysian blue-hour dusk (~19:00)
		if dusk_sky_mat.panorama == null and ResourceLoader.exists(DUSK_HDRI):
			dusk_sky_mat.panorama = load(DUSK_HDRI)
		if dusk_sky_mat.panorama != null:
			env.sky.sky_material = dusk_sky_mat
			env.background_energy_multiplier = 0.26
			env.sky_rotation = Vector3(0.0, 2.15, 0.0)
		daylight.sun.rotation_degrees = Vector3(-28.0, 22.0, 0.0)
		daylight.sun.light_energy = 0.30
		daylight.sun.light_color = Color("ffdcb4")
		daylight.sun.directional_shadow_max_distance = 55.0
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 0.85
		env.ambient_light_color = Color("7b93b8")
		env.ambient_light_energy = 0.22
		env.fog_light_color = Color("8aa4c2")
	else:
		# Poly Haven CC0 Qwantani Night (Pure Sky) HDRI for deep tropical night sky & subtle IBL
		if night_sky_mat.panorama == null and ResourceLoader.exists(NIGHT_HDRI):
			night_sky_mat.panorama = load(NIGHT_HDRI)
		if night_sky_mat.panorama != null:
			env.sky.sky_material = night_sky_mat
			env.background_energy_multiplier = 0.65
			env.sky_rotation = Vector3(0.0, 1.4, 0.0)
		daylight.sun.light_energy = 0.05
		daylight.sun.light_color = Color("7c98c8")
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("28344e")
		env.ambient_light_energy = 0.30
		env.fog_light_color = Color("141e32")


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
