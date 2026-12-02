extends Node3D

const START_MINUTE := 16.0 * 60.0 + 30.0
const MINUTES_PER_SECOND := 3.0
# Business days run slower than free practice so 16:30–22:00 spans a session.
const BUSINESS_MINUTES_PER_SECOND := 0.8
var rate := MINUTES_PER_SECOND
var minutes := START_MINUTE
var sun := DirectionalLight3D.new()
var environment := Environment.new()
var sky_material := ProceduralSkyMaterial.new()
var tubes: Array[OmniLight3D] = []
var tube_glass := StandardMaterial3D.new()
var window_glass := StandardMaterial3D.new()

func _ready() -> void:
	var world := WorldEnvironment.new()
	var sky := Sky.new()
	sky.sky_material = sky_material
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if RenderingServer.get_current_rendering_method()=="forward_plus":
		environment.ssao_enabled = true
		environment.ssao_radius = 0.34
		environment.ssao_intensity = 2.1
	world.environment = environment
	add_child(world)
	add_child(sun)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 38
	tube_glass.emission_enabled = true
	tube_glass.emission = Color("fff3d3")
	tube_glass.albedo_color = Color("e1e0d2")
	window_glass.emission_enabled = true
	window_glass.emission = Color("ffb36a")
	window_glass.albedo_color = Color("495b5b")
	window_glass.roughness = 0.22
	set_minutes(START_MINUTE)

func advance(dt: float) -> void:
	var next_minute := fposmod(minutes + dt*rate,1440.0)
	# Updating the sky invalidates its reflection map. Sub-minute clock ticks
	# keep the transition smooth without rebuilding it every physics frame.
	if floori(next_minute*2.0) != floori(minutes*2.0):
		set_minutes(next_minute)
	else:
		minutes = next_minute

func set_minutes(value: float) -> void:
	minutes = fposmod(value,1440.0)
	var hour := minutes/60.0
	var elevation := sin((hour-7.0)*TAU/24.0)
	var daylight := smoothstep(-0.12,0.40,elevation)
	var twilight := 1.0-smoothstep(0.01,0.52,absf(elevation))
	var practical := 1.0-smoothstep(-0.03,0.29,elevation)
	sun.rotation_degrees = Vector3(-rad_to_deg(asin(elevation)),(hour-13.0)*15.0,0)
	sun.light_energy = 1.15*smoothstep(-0.02,0.27,elevation)
	sun.light_color = Color("fff0d1").lerp(Color("ffad73"),twilight)
	environment.ambient_light_color = Color("8491ac").lerp(Color("e1e7e9"),daylight)
	environment.ambient_light_energy = lerpf(0.24,0.81,daylight)
	sky_material.sky_top_color = Color("111b32").lerp(Color("6087ad"),daylight)
	sky_material.sky_horizon_color = Color("243046").lerp(Color("d6e2e5"),daylight).lerp(Color("e3a27f"),twilight*0.60)
	sky_material.ground_horizon_color = sky_material.sky_horizon_color
	tube_glass.emission_energy_multiplier = 0.15+1.8*practical
	window_glass.emission_energy_multiplier = 0.02+0.67*practical
	for tube in tubes:
		tube.light_energy = 0.20 + 2.2*practical

func clock_text() -> String:
	return "%02d:%02d" % [floori(minutes/60.0),floori(minutes)%60]
