extends Node3D

const START_MINUTE := 16.0 * 60.0 + 30.0
const MINUTES_PER_SECOND := 3.0
# Business days run slower than free practice so 16:30–22:00 spans a session.
const BUSINESS_MINUTES_PER_SECOND := 0.8

const SKY_SHADER_PATH := "res://street/mamak_sky.gdshader"
const DUSK_HDRI_PATH := "res://street/polyhaven/hdri/qwantani_dusk_2_puresky_1k.hdr"
const NIGHT_HDRI_PATH := "res://street/polyhaven/hdri/qwantani_night_puresky_1k.hdr"

var rate := MINUTES_PER_SECOND
var minutes := START_MINUTE
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var sky_material := ProceduralSkyMaterial.new()
var hdri_sky_material: ShaderMaterial
var tubes: Array[OmniLight3D] = []
var interior_probe: ReflectionProbe
var tube_glass := StandardMaterial3D.new()
var window_glass := StandardMaterial3D.new()
var listeners: Array[Callable] = []


func _ready() -> void:
	var world := WorldEnvironment.new()
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	var use_hdri := ResourceLoader.exists(SKY_SHADER_PATH) and ResourceLoader.exists(DUSK_HDRI_PATH) and ResourceLoader.exists(NIGHT_HDRI_PATH)
	if use_hdri:
		hdri_sky_material = ShaderMaterial.new()
		hdri_sky_material.shader = load(SKY_SHADER_PATH)
		hdri_sky_material.set_shader_parameter("dusk_panorama", load(DUSK_HDRI_PATH))
		hdri_sky_material.set_shader_parameter("night_panorama", load(NIGHT_HDRI_PATH))
		hdri_sky_material.set_shader_parameter("sky_yaw", 2.15)
		sky.sky_material = hdri_sky_material
	else:
		sky.sky_material = sky_material

	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.tonemap_exposure = 0.92
	environment.tonemap_agx_white = 16.0
	environment.tonemap_agx_contrast = 1.32

	if RenderingServer.get_current_rendering_method() == "forward_plus":
		environment.ssao_enabled = true
		environment.ssao_radius = 0.66
		environment.ssao_intensity = 1.95
		environment.ssao_power = 1.50
		environment.ssao_light_affect = 0.20
		environment.ssao_ao_channel_affect = 0.18
		environment.ssil_enabled = true
		environment.ssil_radius = 1.9
		environment.ssil_intensity = 0.22
		environment.glow_enabled = true
		environment.glow_strength = 0.74
		environment.glow_hdr_threshold = 1.32
		environment.fog_enabled = true
		environment.fog_mode = Environment.FOG_MODE_DEPTH
		environment.fog_depth_begin = 26.0
		environment.fog_depth_end = 165.0
		environment.fog_depth_curve = 1.35
		environment.fog_aerial_perspective = 0.48
		environment.fog_sky_affect = 0.18

	world.environment = environment
	add_child(world)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 55.0
	sun.shadow_blur = 1.5

	tube_glass.emission_enabled = true
	tube_glass.emission = Color("f7faff")
	tube_glass.albedo_color = Color("eff2f5")
	window_glass.emission_enabled = true
	window_glass.emission = Color("ffc680")
	window_glass.albedo_color = Color("495b5b")
	window_glass.roughness = 0.22
	set_minutes(START_MINUTE)


func advance(dt: float) -> void:
	var next_minute := fposmod(minutes + dt * rate, 1440.0)
	# Updating the sky invalidates its reflection map. Sub-minute clock ticks
	# keep the transition smooth without rebuilding it every physics frame.
	if floori(next_minute * 2.0) != floori(minutes * 2.0):
		set_minutes(next_minute)
	else:
		minutes = next_minute


func set_minutes(value: float) -> void:
	minutes = fposmod(value, 1440.0)
	var hour := minutes / 60.0
	var elevation := sin((hour - 7.0) * TAU / 24.0)
	var daylight := smoothstep(-0.14, 0.42, elevation)
	var twilight := 1.0 - smoothstep(0.01, 0.50, absf(elevation))
	var practical := 1.0 - smoothstep(-0.04, 0.30, elevation)
	var night_mix := clampf(1.0 - smoothstep(-0.34, 0.04, elevation), 0.0, 1.0)
	var afternoon_mix := clampf(smoothstep(0.06, 0.52, elevation), 0.0, 1.0)

	# Keep sun pitch gently readable during dusk before fading smoothly into moonlight at night
	var sun_pitch := lerpf(-28.0, -maxf(12.0, rad_to_deg(asin(clampf(elevation, 0.0, 1.0)))), afternoon_mix)
	var sun_yaw := lerpf(24.0, (hour - 13.0) * 15.0, afternoon_mix)
	sun.rotation_degrees = Vector3(sun_pitch, sun_yaw, 0.0)
	sun.light_energy = lerpf(0.04, 1.05, smoothstep(-0.10, 0.45, elevation)) + 0.22 * twilight * (1.0 - night_mix)
	sun.light_color = Color("fff2dc").lerp(Color("ffd09e"), twilight).lerp(Color("7d98c8"), night_mix)

	if hdri_sky_material != null:
		hdri_sky_material.set_shader_parameter("night_mix", night_mix)
		hdri_sky_material.set_shader_parameter("afternoon_mix", afternoon_mix)
		hdri_sky_material.set_shader_parameter("dusk_exposure", lerpf(0.32, 0.48, afternoon_mix))
		hdri_sky_material.set_shader_parameter("night_exposure", 0.58)
	else:
		sky_material.sky_top_color = Color("0d162a").lerp(Color("5d87b8"), daylight)
		sky_material.sky_horizon_color = Color("1b273d").lerp(Color("ccdbe6"), daylight).lerp(Color("dfa886"), twilight * 0.45)
		sky_material.ground_horizon_color = sky_material.sky_horizon_color

	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY if night_mix < 0.7 else Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_sky_contribution = lerpf(0.82, 0.42, night_mix)
	environment.ambient_light_color = Color("2a3752").lerp(Color("8ea6c4"), 1.0 - night_mix).lerp(Color("dce6ee"), afternoon_mix)
	environment.ambient_light_energy = lerpf(0.26, 0.35, afternoon_mix) * lerpf(1.0, 0.85, night_mix)
	environment.tonemap_exposure = lerpf(0.92, 1.00, night_mix)
	environment.glow_intensity = lerpf(0.20, 0.40, night_mix)
	environment.glow_bloom = lerpf(0.05, 0.12, night_mix)
	environment.fog_density = lerpf(0.52, 0.68, night_mix)
	environment.fog_light_color = Color("141e32").lerp(Color("7f9ab8"), 1.0 - night_mix).lerp(Color("c6d4e2"), afternoon_mix)
	environment.fog_light_energy = lerpf(0.65, 1.05, 1.0 - night_mix * 0.45)

	# Keep the roofed shop interior shielded from unoccluded sky ambient while preserving bright fluorescent bounce.
	if interior_probe != null:
		interior_probe.ambient_color = Color("a4b0bc").lerp(Color("c9ccc8"), 1.0 - night_mix).lerp(Color("dcd6c7"), afternoon_mix)
		interior_probe.ambient_color_energy = lerpf(0.36, 0.42, afternoon_mix) * lerpf(1.0, 0.90, night_mix)
		interior_probe.intensity = lerpf(0.96, 0.84, night_mix)

	# Interior cool-clean fluorescent tubes stay bright & even across afternoon, dusk and night like a 24-hour mamak
	tube_glass.emission_energy_multiplier = 0.85 + 0.80 * practical
	window_glass.emission_energy_multiplier = 0.04 + 0.52 * practical
	for tube in tubes:
		tube.light_color = Color("fff7ea").lerp(Color("f6f9ff"), 0.40 * practical)
		tube.light_energy = 1.12 + 0.82 * practical

	for cb in listeners:
		if cb.is_valid():
			cb.call(minutes, practical)


func clock_text() -> String:
	return "%02d:%02d" % [floori(minutes / 60.0), floori(minutes) % 60]
