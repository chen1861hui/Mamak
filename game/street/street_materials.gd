extends RefCounted

const TEX_DIR := "res://street/textures/"
const PH_TEX_DIR := "res://street/polyhaven/textures/"
const WEATHER_SHADER := preload("res://street/weather_pbr.gdshader")

var _mat_cache := {}
var _tex_cache := {}
var _box_cache := {}
var _scene_cache := {}

var sign_materials: Array[StandardMaterial3D] = []
var window_glow_materials: Array[StandardMaterial3D] = []
var lamp_bulb_materials: Array[StandardMaterial3D] = []
var tube_bulb_materials: Array[StandardMaterial3D] = []
var taillight_materials: Array[StandardMaterial3D] = []
var headlight_materials: Array[StandardMaterial3D] = []

var interior_lights: Array[Light3D] = []
var street_lights: Array[Light3D] = []
var shop_lights: Array[Light3D] = []


func load_tex(filename: String, base_dir := TEX_DIR) -> Texture2D:
	if filename.is_empty():
		return null
	var cache_key := base_dir + filename
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key]
	var path := base_dir + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path)
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	_tex_cache[cache_key] = tex
	return tex


func ph_pbr_mat(
	key: String,
	asset_id: String,
	tint := Color.WHITE,
	metal := 0.0,
	rough_scale := 1.0,
	uv_scale := Vector3.ONE,
	triplanar := true,
	normal_scale := 1.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough_scale
	var atex := load_tex(asset_id + "_diff.jpg", PH_TEX_DIR)
	if atex:
		m.albedo_texture = atex
	var ntex := load_tex(asset_id + "_nor_gl.jpg", PH_TEX_DIR)
	if ntex:
		m.normal_enabled = true
		m.normal_texture = ntex
		m.normal_scale = normal_scale
	var rtex := load_tex(asset_id + "_rough.jpg", PH_TEX_DIR)
	if rtex:
		m.roughness_texture = rtex
	m.uv1_triplanar = triplanar
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


func weather_mat(
	key: String,
	asset_id: String,
	tint := Color.WHITE,
	uv_scale := 0.28,
	normal_strength := 0.85,
	rough_scale := 0.90,
	metal := 0.0,
	macro_var := 0.14,
	grime_str := 0.22,
	rain_str := 0.0,
	drip_top_y := 6.90,
	albedo_strength := 1.0
) -> ShaderMaterial:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := ShaderMaterial.new()
	m.shader = WEATHER_SHADER
	m.set_shader_parameter("albedo_tex", load_tex(asset_id + "_diff.jpg", PH_TEX_DIR))
	m.set_shader_parameter("normal_tex", load_tex(asset_id + "_nor_gl.jpg", PH_TEX_DIR))
	m.set_shader_parameter("rough_tex", load_tex(asset_id + "_rough.jpg", PH_TEX_DIR))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("albedo_strength", albedo_strength)
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("normal_strength", normal_strength)
	m.set_shader_parameter("roughness_scale", rough_scale)
	m.set_shader_parameter("metallic_val", metal)
	m.set_shader_parameter("macro_variation", macro_var)
	m.set_shader_parameter("ground_grime_strength", grime_str)
	m.set_shader_parameter("rain_streak_strength", rain_str)
	m.set_shader_parameter("drip_top_y", drip_top_y)
	_mat_cache[key] = m
	return m


func spawn_glb(
	parent: Node3D,
	res_path: String,
	pos: Vector3,
	rot_y := 0.0,
	scale_v := Vector3.ONE,
	mat_overrides := {}
) -> Node3D:
	var packed: PackedScene = null
	if _scene_cache.has(res_path):
		packed = _scene_cache[res_path]
	elif ResourceLoader.exists(res_path):
		packed = load(res_path)
		_scene_cache[res_path] = packed
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = scale_v
	parent.add_child(inst)
	if not mat_overrides.is_empty():
		_apply_material_overrides(inst, mat_overrides)
	return inst


func _apply_material_overrides(node: Node, overrides: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var smat := mi.mesh.surface_get_material(s)
				var sname := smat.resource_name if smat != null else ""
				for key in overrides.keys():
					if sname == key or sname.begins_with(key + "."):
						mi.set_surface_override_material(s, overrides[key])
						break
	for child in node.get_children():
		_apply_material_overrides(child, overrides)


func pbr_mat(
	key: String,
	albedo_file: String,
	normal_file := "",
	rough_file := "",
	tint := Color.WHITE,
	metal := 0.0,
	rough := 0.8,
	uv_scale := Vector3.ONE,
	triplanar := true,
	normal_scale := 1.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough
	var atex := load_tex(albedo_file)
	if atex:
		m.albedo_texture = atex
	var ntex := load_tex(normal_file)
	if ntex:
		m.normal_enabled = true
		m.normal_texture = ntex
		m.normal_scale = normal_scale
	var rtex := load_tex(rough_file)
	if rtex:
		m.roughness_texture = rtex
		m.roughness = 1.0
	m.uv1_triplanar = triplanar
	m.uv1_scale = uv_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


func solid_mat(
	key: String,
	tint: Color,
	metal := 0.0,
	rough := 0.65,
	clearcoat := 0.0
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metal
	m.roughness = rough
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.12
	_mat_cache[key] = m
	return m


func sign_mat(filename: String, base_energy := 0.85) -> StandardMaterial3D:
	var key := "sign:" + filename
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	var tex := load_tex(filename)
	m.albedo_texture = tex
	m.roughness = 0.28
	m.metallic = 0.02
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = tex
	m.emission = Color.WHITE
	m.emission_energy_multiplier = base_energy
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.set_meta("base_energy", base_energy)
	_mat_cache[key] = m
	sign_materials.append(m)
	return m


func emissive_mat(
	key: String,
	albedo: Color,
	emission: Color,
	energy: float,
	bucket: Array[StandardMaterial3D]
) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = emission
	m.emission_energy_multiplier = energy
	m.set_meta("base_energy", energy)
	_mat_cache[key] = m
	bucket.append(m)
	return m


func foliage_mat(key := "foliage", tint := Color.WHITE) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load_tex("foliage_leaf_albedo.png")
	m.albedo_color = tint
	m.roughness = 0.72
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.32, 0.48, 0.18)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mat_cache[key] = m
	return m


func awning_mat() -> StandardMaterial3D:
	var key := "awning_stripes"
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := pbr_mat(
		key,
		"awning_stripes_albedo.png",
		"awning_stripes_normal.png",
		"",
		Color.WHITE,
		0.0,
		0.82,
		Vector3(1.0, 1.0, 1.0),
		false,
		0.75
	)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true
	m.backlight = Color(0.28, 0.34, 0.22)
	return m


func glass_mat(key := "shop_glass", tint := Color(0.76, 0.86, 0.90, 0.22)) -> StandardMaterial3D:
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = 0.08
	m.metallic = 0.12
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_cache[key] = m
	return m


func part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, cast_shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, cast_shadow := true) -> MeshInstance3D:
	var key := "%.3f:%.3f:%.3f" % [size.x, size.y, size.z]
	var mesh: BoxMesh
	if _box_cache.has(key):
		mesh = _box_cache[key]
	else:
		mesh = BoxMesh.new()
		mesh.size = size
		_box_cache[key] = mesh
	return part(parent, mesh, pos, mat, cast_shadow)


func cyl(
	parent: Node3D,
	pos: Vector3,
	r_bot: float,
	height: float,
	mat: Material,
	r_top := -1.0,
	segments := 20,
	cast_shadow := true
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r_bot
	mesh.top_radius = r_bot if r_top < 0.0 else r_top
	mesh.height = height
	mesh.radial_segments = segments
	return part(parent, mesh, pos, mat, cast_shadow)


func sphere(
	parent: Node3D,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	cast_shadow := true
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 10
	return part(parent, mesh, pos, mat, cast_shadow)


func quad(parent: Node3D, pos: Vector3, size: Vector2, mat: Material, cast_shadow := false) -> MeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = size
	return part(parent, mesh, pos, mat, cast_shadow)


func chamfer_column(parent: Node3D, pos: Vector3, w: float, d: float, h: float, bevel: float, mat: Material) -> MeshInstance3D:
	var hw := w * 0.5
	var hd := d * 0.5
	var b := minf(bevel, minf(hw, hd) * 0.35)
	var ring := PackedVector2Array([
		Vector2(-hw + b, -hd),
		Vector2(hw - b, -hd),
		Vector2(hw, -hd + b),
		Vector2(hw, hd - b),
		Vector2(hw - b, hd),
		Vector2(-hw + b, hd),
		Vector2(-hw, hd - b),
		Vector2(-hw, -hd + b),
	])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := ring.size()
	var y0 := -h * 0.5
	var y1 := h * 0.5
	var u_acc := 0.0
	for i in range(n):
		var p0 := ring[i]
		var p1 := ring[(i + 1) % n]
		var seg_len := p0.distance_to(p1)
		var v0 := Vector3(p0.x, y0, p0.y)
		var v1 := Vector3(p1.x, y0, p1.y)
		var v2 := Vector3(p1.x, y1, p1.y)
		var v3 := Vector3(p0.x, y1, p0.y)
		st.set_uv(Vector2(u_acc, 0.0))
		st.add_vertex(v0)
		st.set_uv(Vector2(u_acc + seg_len, 0.0))
		st.add_vertex(v1)
		st.set_uv(Vector2(u_acc + seg_len, h))
		st.add_vertex(v2)
		st.set_uv(Vector2(u_acc, 0.0))
		st.add_vertex(v0)
		st.set_uv(Vector2(u_acc + seg_len, h))
		st.add_vertex(v2)
		st.set_uv(Vector2(u_acc, h))
		st.add_vertex(v3)
		u_acc += seg_len
	# Top and bottom caps
	for i in range(1, n - 1):
		st.set_uv(Vector2(ring[0].x, ring[0].y))
		st.add_vertex(Vector3(ring[0].x, y1, ring[0].y))
		st.set_uv(Vector2(ring[i].x, ring[i].y))
		st.add_vertex(Vector3(ring[i].x, y1, ring[i].y))
		st.set_uv(Vector2(ring[i + 1].x, ring[i + 1].y))
		st.add_vertex(Vector3(ring[i + 1].x, y1, ring[i + 1].y))
	st.generate_normals()
	return part(parent, st.commit(), pos, mat, true)


func add_omni(
	parent: Node3D,
	pos: Vector3,
	color: Color,
	energy: float,
	reach: float,
	bucket: Array[Light3D],
	shadows := false
) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.65
	l.shadow_enabled = shadows
	if shadows:
		l.shadow_bias = 0.04
	l.set_meta("base_energy", energy)
	parent.add_child(l)
	bucket.append(l)
	return l


func add_spot(
	parent: Node3D,
	pos: Vector3,
	rot_deg: Vector3,
	color: Color,
	energy: float,
	reach: float,
	angle_deg: float,
	bucket: Array[Light3D],
	shadows := false
) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.rotation_degrees = rot_deg
	l.light_color = color
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = angle_deg
	l.spot_attenuation = 1.35
	l.shadow_enabled = shadows
	if shadows:
		l.shadow_bias = 0.04
	l.set_meta("base_energy", energy)
	parent.add_child(l)
	bucket.append(l)
	return l


func set_practical_factor(night_factor: float) -> void:
	# night_factor: 0.0 = midday, ~0.72 = dusk (19:00), 1.0 = full night (21:30)
	var sign_boost := lerpf(0.18, 1.05, night_factor)
	for m in sign_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * sign_boost
	for m in window_glow_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * lerpf(0.08, 1.15, night_factor)
	for m in lamp_bulb_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * lerpf(0.05, 2.20, night_factor)
	for m in tube_bulb_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * lerpf(0.35, 1.35, night_factor)
	for m in taillight_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * lerpf(0.25, 2.00, night_factor)
	for m in headlight_materials:
		m.emission_energy_multiplier = float(m.get_meta("base_energy")) * lerpf(0.18, 1.85, night_factor)

	var int_scale := lerpf(0.50, 1.25, night_factor)
	for l in interior_lights:
		l.light_energy = float(l.get_meta("base_energy")) * int_scale
	var street_scale := lerpf(0.0, 1.65, smoothstep(0.30, 0.95, night_factor))
	for l in street_lights:
		l.light_energy = float(l.get_meta("base_energy")) * street_scale
	var shop_scale := lerpf(0.45, 1.30, night_factor)
	for l in shop_lights:
		l.light_energy = float(l.get_meta("base_energy")) * shop_scale
