extends RefCounted

const Mats = preload("res://street/street_materials.gd")

var _rack_mesh_cache := {}


func build_all(root: Node3D, m: Mats, cfg: Dictionary) -> void:
	var arch := Node3D.new()
	arch.name = "Architecture"
	root.add_child(arch)

	_build_mamak_exterior(arch, m, cfg)
	_build_neighbour_row(arch, m, cfg)
	_build_across_side_street_row(arch, m, cfg)
	_build_across_main_street_row(arch, m, cfg)
	_build_service_lane_backdrop(arch, m, cfg)
	_build_distant_apartments(arch, m, cfg)


func dress_column_in_body(parent: Node3D, col_size: Vector3, m: Mats) -> void:
	var h := col_size.y
	var w := col_size.x
	var d := col_size.z
	var green_ext := _green_plaster_mat(m, h)
	var cream_ext := _cream_plaster_mat(m, h)
	var plinth_mat := m.solid_mat("col_plinth", Color("1f4630"), 0.0, 0.88)

	var y_bottom := -h * 0.5
	var plinth_h := 0.08
	var band_h := 1.24
	# Dark green base plinth
	m.chamfer_column(parent, Vector3(0, y_bottom + plinth_h * 0.5, 0), w + 0.04, d + 0.04, plinth_h, 0.02, plinth_mat)
	# Painted heritage green lower band
	m.chamfer_column(parent, Vector3(0, y_bottom + plinth_h + (band_h - plinth_h) * 0.5, 0), w, d, band_h - plinth_h, 0.025, green_ext)
	# Cream stucco upper shaft
	m.chamfer_column(parent, Vector3(0, y_bottom + band_h + (h - band_h) * 0.5, 0), w, d, h - band_h, 0.025, cream_ext)
	# Subtle capital collar at ceiling line
	m.box(parent, Vector3(0, y_bottom + h - 0.06, 0), Vector3(w + 0.06, 0.11, d + 0.06), cream_ext)


func _cream_plaster_mat(m: Mats, drip_y := 7.25) -> Material:
	return m.weather_mat(
		"plaster_cream_w",
		"painted_plaster_wall",
		Color("f6f1e0"),
		0.32,
		0.76,
		0.84,
		0.0,
		0.035,
		0.06,
		0.03,
		drip_y,
		0.28
	)


func _green_plaster_mat(m: Mats, drip_y := 7.25) -> Material:
	return m.weather_mat(
		"plaster_green_w",
		"painted_plaster_wall",
		Color("227a46"),
		0.36,
		0.70,
		0.78,
		0.0,
		0.04,
		0.07,
		0.02,
		drip_y,
		0.24
	)


func _concrete_aged_mat(m: Mats, drip_y := 7.25) -> Material:
	return m.weather_mat(
		"concrete_aged_w",
		"concrete_wall_006",
		Color("d6dade"),
		0.26,
		0.88,
		0.88,
		0.0,
		0.05,
		0.09,
		0.06,
		drip_y,
		0.35
	)


func _plaster_alt_mat(m: Mats, drip_y := 7.25) -> Material:
	return m.weather_mat(
		"plaster_alt_w",
		"plastered_wall_02",
		Color("e8e3d5"),
		0.30,
		0.85,
		0.86,
		0.0,
		0.05,
		0.08,
		0.05,
		drip_y,
		0.32
	)


func _shutter_mat(m: Mats) -> Material:
	return m.ph_pbr_mat(
		"shutter_corrugated",
		"corrugated_iron",
		Color("8e9498"),
		0.55,
		0.62,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.95
	)


func _build_mamak_exterior(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x0: float = cfg.unit_min_x
	var x1: float = cfg.unit_max_x
	var z0: float = cfg.unit_back_z
	var z1: float = cfg.unit_front_z
	var uw := x1 - x0
	var ud := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var gf_h: float = cfg.ground_floor_height
	var fas_h: float = cfg.fascia_height
	var uf_h: float = cfg.upper_floor_height
	var integrated: bool = bool(cfg.get("integrated_mode", true))
	var uf_top := gf_h + fas_h + uf_h

	var cream_ext := _cream_plaster_mat(m, uf_top)
	var green_ext := _green_plaster_mat(m, uf_top)
	var green_dark := m.solid_mat("mamak_green_dark", Color("15482e"), 0.15, 0.45)
	var ceiling_mat := m.solid_mat("interior_ceiling", Color("ece9df"), 0.0, 0.88)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)

	# UpperStorey group hides cleanly in top-down floorplan shots (qa/layout_shots.gd)
	var upper := Node3D.new()
	upper.name = "KedaiMamakUpper"
	upper.add_to_group("upper_storey")
	parent.add_child(upper)

	# Ground-floor ceiling slab + five-foot-way overhang soffit (covers tables 07/08 without obstructing hero fascia!)
	var ff_front_z: float = cfg.five_foot_front_z - 0.35 # z = 8.13 (shelters Table 07 cleanly!)
	var ff_side_x: float = cfg.five_foot_side_x
	m.box(upper, Vector3((x0 + ff_side_x) * 0.5, gf_h + 0.08, (z0 + ff_front_z) * 0.5), Vector3(ff_side_x - x0, 0.16, ff_front_z - z0), ceiling_mat)
	# Exposed front & side concrete fascia drop-beams along the column line
	m.box(upper, Vector3(cx, gf_h - 0.10, z1), Vector3(uw + 0.1, 0.22, 0.38), cream_ext)
	m.box(upper, Vector3(x1, gf_h - 0.10, cz), Vector3(0.38, 0.22, ud + 0.1), cream_ext)
	# Subtle edge molding along the five-foot-way overhang eaves
	m.box(upper, Vector3((x0 + ff_side_x) * 0.5, gf_h + 0.08, ff_front_z), Vector3(ff_side_x - x0 + 0.06, 0.18, 0.10), cream_ext)
	m.box(upper, Vector3(ff_side_x, gf_h + 0.08, (z0 + ff_front_z) * 0.5), Vector3(0.10, 0.18, ff_front_z - z0 + 0.06), cream_ext)

	# Recessed warm-white fluorescent batten lights under the front five-foot-way soffit!
	var tube_mat := m.emissive_mat("fivefoot_soffit_tube", Color("fffef8"), Color("fff2d4"), 2.1, m.tube_bulb_materials)
	for tx in [-3.8, 0.0, 3.8]:
		m.box(upper, Vector3(tx, gf_h - 0.02, z1 + 1.0), Vector3(1.15, 0.04, 0.10), steel_mat, false)
		m.box(upper, Vector3(tx, gf_h - 0.05, z1 + 1.0), Vector3(1.08, 0.025, 0.03), tube_mat, false)
	# Subtle corner spillover lights illuminating tables 07/08 and the corner kerb at dusk/night
	m.add_omni(upper, Vector3(3.6, gf_h - 0.25, z1 + 1.15), Color("f8f5ec"), 1.35, 9.0, m.shop_lights, false)
	m.add_omni(upper, Vector3(x1 + 1.25, gf_h - 0.25, z1 + 1.15), Color("ffedd0"), 1.35, 9.5, m.shop_lights, false)

	# Ground-floor exterior plaster & painted green dado on the right kitchen-end wall (x = x1 + 0.125, z = -3.12..0.20)
	# and rear service-lane wall so the Mamak's exterior reads cleanly in cream & green from every angle!
	var plinth_mat := m.solid_mat("col_plinth", Color("1f4630"), 0.0, 0.88)
	var rw_z0 := z0
	var rw_z1 := 0.20
	var rw_cz := (rw_z0 + rw_z1) * 0.5
	var rw_len := rw_z1 - rw_z0
	m.box(parent, Vector3(x1 + 0.135, 0.045, rw_cz), Vector3(0.035, 0.09, rw_len + 0.04), plinth_mat)
	m.box(parent, Vector3(x1 + 0.128, 0.665, rw_cz), Vector3(0.020, 1.15, rw_len), green_ext)
	m.box(parent, Vector3(x1 + 0.136, 1.245, rw_cz), Vector3(0.032, 0.04, rw_len + 0.02), green_dark)
	m.box(parent, Vector3(x1 + 0.128, 2.28, rw_cz), Vector3(0.020, gf_h - 1.26, rw_len), cream_ext)
	# Hanging perpendicular blade sign under front five-foot-way soffit for Mamak 24-hour identity!
	_build_blade_sign(upper, Vector3(x0 + 0.42, gf_h - 0.44, z1 + 1.02), "KEDAI\nMAMAK", "24 JAM", Color("1d633b"), Color("fff5d8"), Color("ffd45a"), m, dark_metal)

	# In standalone preview mode (not integrated into stall.tscn), also draw empty placeholder slab/walls/columns
	if not integrated:
		var tile_mat := m.weather_mat("mamak_interior_floor", "floor_tiles_06", Color("ebe3cf"), 0.55, 0.65, 0.48, 0.02, 0.07, 0.0, 0.0, 3.3)
		var placeholder_wall := m.solid_mat("placeholder_wall", Color("ddd8c8"), 0.0, 0.86)
		m.box(parent, Vector3(cx, -0.052, cz), Vector3(uw + 0.1, 0.12, ud + 0.1), tile_mat, false)
		m.box(parent, Vector3(cx, gf_h * 0.5, z0 - 0.12), Vector3(uw + 0.2, gf_h, 0.24), placeholder_wall)
		m.box(parent, Vector3(x0 - 0.12, gf_h * 0.5, cz), Vector3(0.24, gf_h, ud), placeholder_wall)
		for px in [-5.88, -2.10, 2.10, 6.00]:
			var holder := Node3D.new()
			holder.position = Vector3(px, gf_h * 0.5, z1)
			parent.add_child(holder)
			dress_column_in_body(holder, Vector3(0.38, gf_h, 0.38), m)
		var side_holder := Node3D.new()
		side_holder.position = Vector3(x1, gf_h * 0.5, 3.34)
		parent.add_child(side_holder)
		dress_column_in_body(side_holder, Vector3(0.38, gf_h, 0.38), m)

	# 1. HERO BACKLIT GREEN FASCIA SIGNBOARDS wrapping the corner cleanly ABOVE the overhang soffit!
	var fas_y := gf_h + fas_h * 0.5 + 0.26
	var fas_proj := 0.28
	m.box(upper, Vector3(cx + fas_proj * 0.5, fas_y, z1 + fas_proj * 0.5), Vector3(uw + fas_proj + 0.18, fas_h + 0.05, 0.34), green_dark)
	m.box(upper, Vector3(x1 + fas_proj * 0.5, fas_y, cz + fas_proj * 0.5), Vector3(0.34, fas_h + 0.05, ud + fas_proj + 0.18), green_dark)
	# Crisp green top cornice ledge above lightbox
	m.box(upper, Vector3(cx + fas_proj * 0.5, fas_y + fas_h * 0.5 + 0.04, z1 + fas_proj + 0.04), Vector3(uw + fas_proj + 0.24, 0.06, 0.38), green_ext)
	m.box(upper, Vector3(x1 + fas_proj + 0.04, fas_y + fas_h * 0.5 + 0.04, cz + fas_proj * 0.5), Vector3(0.38, 0.06, ud + fas_proj + 0.24), green_ext)

	# Front backlit face: "KEDAI MAMAK | BUKA 24 JAM"
	var front_sign_mat := m.sign_mat("sign_kedai_mamak_front.png", 0.72)
	m.quad(upper, Vector3(cx + fas_proj * 0.5, fas_y, z1 + fas_proj + 0.176), Vector2(uw + fas_proj + 0.14, fas_h), front_sign_mat, false)

	# Side backlit face: "ROTI CANAI | TEH TARIK"
	var side_sign_mat := m.sign_mat("sign_kedai_mamak_side.png", 0.72)
	var side_q := m.quad(upper, Vector3(x1 + fas_proj + 0.176, fas_y, cz + fas_proj * 0.5), Vector2(ud + fas_proj + 0.14, fas_h), side_sign_mat, false)
	side_q.rotation.y = PI * 0.5

	# Mitered corner trim strip
	m.box(upper, Vector3(x1 + fas_proj + 0.16, fas_y, z1 + fas_proj + 0.16), Vector3(0.05, fas_h + 0.06, 0.05), green_dark)

	# 2. UPPER FLOOR (2nd Storey: cream stucco + green pilasters + stepped parapet + louvre windows + AC condensers)
	var uf_base := gf_h + fas_h + 0.28
	var uf_cy := uf_base + uf_h * 0.5
	uf_top = uf_base + uf_h

	m.box(upper, Vector3(cx, uf_cy, cz), Vector3(uw + 0.1, uf_h, ud + 0.1), cream_ext)
	# Green cornice band + stepped parapet coping
	var band_h := 0.48
	m.box(upper, Vector3(cx, uf_top - band_h * 0.5, z1 + 0.06), Vector3(uw + 0.24, band_h, 0.22), green_ext)
	m.box(upper, Vector3(x1 + 0.06, uf_top - band_h * 0.5, cz), Vector3(0.22, band_h, ud + 0.24), green_ext)
	m.box(upper, Vector3(cx, uf_top + 0.14, z1 + 0.08), Vector3(uw + 0.36, 0.22, 0.34), green_ext)
	m.box(upper, Vector3(x1 + 0.08, uf_top + 0.14, cz), Vector3(0.34, 0.22, ud + 0.36), green_ext)
	m.box(upper, Vector3(x1 + 0.05, uf_top + 0.22, z1 + 0.05), Vector3(0.72, 0.34, 0.72), green_ext)
	# Flat roof slab behind parapet
	m.box(upper, Vector3(cx, uf_top - 0.08, cz), Vector3(uw - 0.2, 0.16, ud - 0.2), m.solid_mat("roof_conc", Color("666967"), 0.0, 0.92))

	# Green vertical pilasters wrapping corner & dividing window bays
	m.box(upper, Vector3(x1 + 0.04, uf_cy, z1 + 0.04), Vector3(0.62, uf_h + 0.1, 0.62), green_ext)
	m.box(upper, Vector3(x0 + 0.14, uf_cy, z1 + 0.05), Vector3(0.34, uf_h, 0.22), green_ext)
	m.box(upper, Vector3(cx, uf_cy, z1 + 0.05), Vector3(0.28, uf_h, 0.20), green_ext)
	for spz in [z0 + 0.18, z0 + ud * 0.34, z0 + ud * 0.67]:
		m.box(upper, Vector3(x1 + 0.05, uf_cy, spz), Vector3(0.20, uf_h, 0.28), green_ext)
	# Green sill belt above fascia
	m.box(upper, Vector3(cx, uf_base + 0.10, z1 + 0.07), Vector3(uw + 0.22, 0.18, 0.20), green_ext)
	m.box(upper, Vector3(x1 + 0.07, uf_base + 0.10, cz), Vector3(0.20, 0.18, ud + 0.22), green_ext)

	# Upper-floor recessed louvre windows with concrete sun-shades & steel security grilles
	var win_y := uf_base + 1.48
	_build_louvre_window(upper, Vector3(x0 + uw * 0.27, win_y, z1 + 0.05), 4.35, 1.38, 0.0, m, cream_ext, steel_mat, dark_metal, false)
	_build_louvre_window(upper, Vector3(x0 + uw * 0.72, win_y, z1 + 0.05), 4.35, 1.38, 0.0, m, cream_ext, steel_mat, dark_metal, true)
	_build_louvre_window(upper, Vector3(x1 + 0.05, win_y, z1 - 1.75), 2.30, 1.35, PI * 0.5, m, cream_ext, steel_mat, dark_metal, true)
	_build_louvre_window(upper, Vector3(x1 + 0.05, win_y, z1 - 4.85), 2.40, 1.35, PI * 0.5, m, cream_ext, steel_mat, dark_metal, false)
	_build_louvre_window(upper, Vector3(x1 + 0.05, win_y, z1 - 7.80), 2.20, 1.35, PI * 0.5, m, cream_ext, steel_mat, dark_metal, false)
	# Back service-lane upper windows
	for bwx in [-3.2, 0.2, 3.6]:
		_build_louvre_window(upper, Vector3(bwx, win_y, z0 - 0.05), 2.2, 1.25, PI, m, cream_ext, steel_mat, dark_metal, false)

	# Wall-mounted AC outdoor condenser units (beveled Blender GLB!)
	var ac_y := uf_base + 0.48
	_build_ac_unit(upper, Vector3(x0 + 0.90, ac_y, z1 + 0.24), 0.0, m)
	_build_ac_unit(upper, Vector3(cx + 0.14, ac_y + 0.08, z1 + 0.24), 0.0, m)
	_build_ac_unit(upper, Vector3(x1 - 1.35, ac_y + 0.12, z1 + 0.24), 0.0, m)
	_build_ac_unit(upper, Vector3(x1 + 0.24, ac_y - 0.02, z1 - 1.55), PI * 0.5, m)
	_build_ac_unit(upper, Vector3(x1 + 0.24, ac_y + 0.04, z1 - 7.10), PI * 0.5, m)
	# Back-wall AC unit + rainwater downpipe
	_build_ac_unit(upper, Vector3(-1.4, ac_y, z0 - 0.24), PI, m)
	m.cyl(upper, Vector3(x1 + 0.14, uf_top * 0.5, z0 + 0.22), 0.050, uf_top, green_ext, -1.0, 12)

	# 3. DEPLOYED STRIPED GREEN/YELLOW AWNING covering the side five-foot way & locked expansion tables 09-11!
	_build_side_awning(upper, m, cfg, steel_mat)


func _build_louvre_window(
	parent: Node3D,
	center: Vector3,
	width: float,
	height: float,
	rot_y: float,
	m: Mats,
	wall_mat: Material,
	frame_mat: Material,
	grille_mat: Material,
	warm_lit: bool
) -> void:
	var wnode := Node3D.new()
	wnode.position = center
	wnode.rotation.y = rot_y
	parent.add_child(wnode)

	m.box(wnode, Vector3(0, height * 0.5 + 0.08, 0.18), Vector3(width + 0.26, 0.11, 0.38), wall_mat)
	m.box(wnode, Vector3(0, -height * 0.5 - 0.05, 0.10), Vector3(width + 0.18, 0.09, 0.22), wall_mat)
	for sx in [-1.0, 1.0]:
		m.box(wnode, Vector3(sx * (width * 0.5 + 0.05), 0, 0.07), Vector3(0.10, height + 0.12, 0.16), wall_mat)

	var wmat := m.pbr_mat(
		"window_louvre_lit" if warm_lit else "window_louvre_dark",
		"window_louvre_albedo.png",
		"window_louvre_normal.png",
		"",
		Color(1.0, 0.96, 0.88) if warm_lit else Color.WHITE,
		0.18,
		0.18,
		Vector3(maxf(1.0, roundf(width / 1.4)), 1.0, 1.0),
		false,
		1.0
	)
	if warm_lit and not wmat.emission_enabled:
		wmat.emission_enabled = true
		wmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		wmat.emission_texture = m.load_tex("window_louvre_albedo.png")
		wmat.emission = Color("ffd99e")
		wmat.emission_energy_multiplier = 0.22
		wmat.set_meta("base_energy", 0.22)
		m.window_glow_materials.append(wmat)
	m.quad(wnode, Vector3(0, 0, 0.025), Vector2(width, height), wmat, false)

	var bays := maxi(2, int(roundf(width / 0.72)))
	for b in range(bays + 1):
		var bx := -width * 0.5 + (float(b) / float(bays)) * width
		m.box(wnode, Vector3(bx, 0, 0.045), Vector3(0.036, height, 0.04), frame_mat, false)
	for r in range(1, 6):
		var gy := -height * 0.5 + (float(r) / 6.0) * height
		m.box(wnode, Vector3(0, gy, 0.072), Vector3(width - 0.04, 0.018, 0.018), grille_mat, false)
	m.box(wnode, Vector3(0, height * 0.5 - 0.02, 0.05), Vector3(width, 0.04, 0.05), frame_mat, false)
	m.box(wnode, Vector3(0, -height * 0.5 + 0.02, 0.05), Vector3(width, 0.04, 0.05), frame_mat, false)


func _build_ac_unit(parent: Node3D, pos: Vector3, rot_y: float, m: Mats) -> void:
	m.spawn_glb(parent, "res://street/models/ac_condenser.glb", pos, rot_y, Vector3.ONE)


func _build_side_awning(parent: Node3D, m: Mats, cfg: Dictionary, steel_mat: Material) -> void:
	# Deployed striped green/yellow awning spanning from the five-foot way eaves out over expansion tables 09-11!
	var x_in: float = cfg.five_foot_side_x - 0.15
	var x_out: float = cfg.expansion_x_max + 0.10
	var z_start: float = cfg.expansion_z_min - 0.20
	var z_end: float = cfg.expansion_z_max + 0.08
	var gf_h: float = cfg.ground_floor_height
	var length := z_end - z_start
	var z_mid := (z_start + z_end) * 0.5
	var span_x := x_out - x_in

	var awn := Node3D.new()
	awn.name = "SideAwning"
	parent.add_child(awn)

	var y_high := gf_h - 0.04
	var y_low := gf_h - 0.72
	var u_rep := length / 1.45

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(x_in, y_high, z_start))
	st.set_uv(Vector2(u_rep, 0.0)); st.add_vertex(Vector3(x_in, y_high, z_end))
	st.set_uv(Vector2(u_rep, 1.0)); st.add_vertex(Vector3(x_out, y_low, z_end))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(x_in, y_high, z_start))
	st.set_uv(Vector2(u_rep, 1.0)); st.add_vertex(Vector3(x_out, y_low, z_end))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(x_out, y_low, z_start))
	st.generate_normals()
	var awn_mat := m.awning_mat()
	m.part(awn, st.commit(), Vector3.ZERO, awn_mat, true)

	# Hanging striped valance along outer side-street edge
	var val_h := 0.24
	var vst := SurfaceTool.new()
	vst.begin(Mesh.PRIMITIVE_TRIANGLES)
	vst.set_uv(Vector2(0.0, 0.0)); vst.add_vertex(Vector3(x_out, y_low, z_start))
	vst.set_uv(Vector2(u_rep, 0.0)); vst.add_vertex(Vector3(x_out, y_low, z_end))
	vst.set_uv(Vector2(u_rep, 0.25)); vst.add_vertex(Vector3(x_out, y_low - val_h, z_end))
	vst.set_uv(Vector2(0.0, 0.0)); vst.add_vertex(Vector3(x_out, y_low, z_start))
	vst.set_uv(Vector2(u_rep, 0.25)); vst.add_vertex(Vector3(x_out, y_low - val_h, z_end))
	vst.set_uv(Vector2(0.0, 0.25)); vst.add_vertex(Vector3(x_out, y_low - val_h, z_start))
	vst.generate_normals()
	m.part(awn, vst.commit(), Vector3.ZERO, awn_mat, true)

	# Galvanized tubular frame + folding arms/rafters
	var front_bar := m.cyl(awn, Vector3(x_out - 0.03, y_low - 0.02, z_mid), 0.024, length + 0.08, steel_mat, -1.0, 10)
	front_bar.rotation.x = PI * 0.5
	var back_bar := m.cyl(awn, Vector3(x_in, y_high - 0.03, z_mid), 0.024, length + 0.08, steel_mat, -1.0, 10)
	back_bar.rotation.x = PI * 0.5

	var slope_vec := Vector3(span_x, y_low - y_high, 0.0)
	var slope_len := slope_vec.length()
	var slope_ang := atan2(slope_vec.y, slope_vec.x)
	for bz in [z_start + 0.25, z_start + length * 0.35, z_start + length * 0.68, z_end - 0.25]:
		var rafter := m.box(awn, Vector3((x_in + x_out) * 0.5, (y_high + y_low) * 0.5 - 0.03, bz), Vector3(slope_len, 0.035, 0.035), steel_mat)
		rafter.rotation.z = slope_ang
		# Folding support arm angling from eaves back up to outer roller
		var p_wall := Vector3(x_in - 0.08, y_high - 0.26, bz)
		var p_awn := Vector3(x_in + span_x * 0.72, lerpf(y_high, y_low, 0.72) - 0.04, bz)
		var bvec := p_awn - p_wall
		var brace := m.box(awn, (p_wall + p_awn) * 0.5, Vector3(bvec.length(), 0.028, 0.028), steel_mat)
		brace.rotation.z = atan2(bvec.y, bvec.x)

	# Warm under-awning fluorescent batten lights illuminating tables 08-11 at dusk/night!
	var tube_mat := m.emissive_mat("awning_tube", Color("fff9e8"), Color("ffebb8"), 2.1, m.tube_bulb_materials)
	for lz in [0.0, 2.5, 5.0]:
		m.box(awn, Vector3(x_in + span_x * 0.45, lerpf(y_high, y_low, 0.45) - 0.06, lz), Vector3(0.08, 0.04, 1.15), steel_mat, false)
		m.box(awn, Vector3(x_in + span_x * 0.45, lerpf(y_high, y_low, 0.45) - 0.085, lz), Vector3(0.03, 0.03, 1.08), tube_mat, false)
		m.add_omni(awn, Vector3(x_in + span_x * 0.52, y_low - 0.20, lz), Color("ffebc4"), 1.55, 8.5, m.shop_lights, false)


func _build_neighbour_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var row := Node3D.new()
	row.name = "NeighbourRow"
	parent.add_child(row)

	var upper := Node3D.new()
	upper.name = "NeighbourUpper"
	upper.add_to_group("upper_storey")
	row.add_child(upper)

	var x_cursor: float = cfg.unit_min_x - 0.12 # matches Layout.NEIGHBOURS (-6.12 .. -12.12 .. -18.12)
	var z0: float = cfg.unit_back_z
	var z1: float = cfg.unit_front_z
	var ff_front_z: float = cfg.five_foot_front_z
	var ud := z1 - z0
	var gf_h: float = cfg.ground_floor_height
	var uf_h: float = cfg.upper_floor_height
	var unit_w: float = cfg.neighbour_unit_width
	var count: int = cfg.neighbour_count
	var top_y := gf_h + 1.0 + uf_h

	var concrete_aged := _concrete_aged_mat(m, top_y)
	var plaster_alt := _plaster_alt_mat(m, top_y)
	var concrete_trim := m.solid_mat("concrete_trim", Color("c8cccf"), 0.0, 0.85)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var shutter := _shutter_mat(m)
	var glass := m.glass_mat("shop_glass", Color(0.76, 0.86, 0.92, 0.22))
	var tube_mat := m.emissive_mat("fivefoot_tube", Color("fffef8"), Color("fff2d4"), 2.1, m.tube_bulb_materials)
	var shop_floor := m.weather_mat("nb_floor_tiles", "floor_tiles_06", Color("e4e2dc"), 0.55, 0.55, 0.52, 0.0, 0.06, 0.0, 0.0, 3.3)

	var specs := [
		{"name": "FARMASI", "sign": "sign_farmasi.png", "light": Color("e8f4ff"), "kind": "pharmacy"},
		{"name": "KEDAI RUNCIT", "sign": "sign_kedai_runcit.png", "light": Color("fff0cc"), "kind": "grocery"},
		{"name": "DOBI", "sign": "sign_dobi.png", "light": Color("e2f2ff"), "kind": "laundry"},
		{"name": "BAKERI", "sign": "sign_bakeri.png", "light": Color("ffe4b5"), "kind": "bakery"},
		{"name": "CLOSED", "sign": "", "light": Color("fff0d4"), "kind": "closed"},
	]

	var total_units := mini(count + 1, specs.size())
	var shopfront_z := z1 - 0.18 # storefront glass/opening right at the front building line; five-foot way runs outside (z1 .. ff_front_z)!

	for i in range(total_units):
		var spec: Dictionary = specs[i]
		var ux1 := x_cursor - i * unit_w
		var ux0 := ux1 - unit_w
		var ucx := (ux0 + ux1) * 0.5

		# Covered five-foot way overhang ceiling slab spanning z = z0 .. ff_front_z
		m.box(upper, Vector3(ucx, gf_h + 0.08, (z0 + ff_front_z) * 0.5), Vector3(unit_w + 0.04, 0.20, ff_front_z - z0), concrete_trim)
		# Party piers along z = z1 separating neighbour units (with plinth base, painted dado & capital!)
		var pier_plinth := m.solid_mat("nb_pier_plinth", Color("3a3e40"), 0.0, 0.88)
		var pier_dado := m.solid_mat("nb_pier_dado", Color("7a807e"), 0.0, 0.84)
		m.box(row, Vector3(ux0, 0.06, z1 - 0.10), Vector3(0.42, 0.12, 0.42), pier_plinth)
		m.box(row, Vector3(ux0, 0.64, z1 - 0.10), Vector3(0.38, 1.04, 0.38), pier_dado)
		m.box(row, Vector3(ux0, 2.23, z1 - 0.10), Vector3(0.36, gf_h - 1.16, 0.36), concrete_aged)
		m.box(row, Vector3(ux0, gf_h - 0.06, z1 - 0.10), Vector3(0.42, 0.10, 0.42), concrete_trim)
		# Five-foot-way overhead fluorescent light under overhang + hanging perpendicular blade signs
		if spec.kind != "closed":
			m.box(upper, Vector3(ucx, gf_h - 0.04, z1 + 1.0), Vector3(1.1, 0.04, 0.10), steel_mat, false)
			m.box(upper, Vector3(ucx, gf_h - 0.07, z1 + 1.0), Vector3(1.04, 0.025, 0.03), tube_mat, false)
			if spec.kind == "pharmacy":
				_build_blade_sign(upper, Vector3(ucx, gf_h - 0.44, z1 + 1.02), "+ FARMASI", "UBAT & KESIHATAN", Color("18548c"), Color("ffffff"), Color("b8e6ff"), m, dark_metal)
			elif spec.kind == "grocery":
				_build_blade_sign(upper, Vector3(ucx, gf_h - 0.44, z1 + 1.02), "KEDAI\nRUNCIT", "BARANGAN HARIAN", Color("9c2b24"), Color("fff6e0"), Color("ffd46b"), m, dark_metal)

		# Ground-floor 3D recessed shop interior (z = 1.6 .. shopfront_z)!
		var back_z := 1.4
		var shop_d := shopfront_z - back_z
		var shop_cz := (back_z + shopfront_z) * 0.5

		if spec.kind == "closed":
			# Corrugated metal roller shutter using Poly Haven corrugated_iron PBR!
			m.box(row, Vector3(ucx, gf_h * 0.5, shopfront_z), Vector3(unit_w - 0.28, gf_h, 0.16), shutter)
			m.box(row, Vector3(ucx, gf_h - 0.22, shopfront_z + 0.12), Vector3(unit_w - 0.22, 0.38, 0.26), dark_metal)
			# Solid back volume
			m.box(row, Vector3(ucx, gf_h * 0.5, (z0 + shopfront_z) * 0.5), Vector3(unit_w - 0.1, gf_h, shopfront_z - z0), concrete_aged)
		else:
			var int_wall := m.solid_mat("shop_int_" + spec.kind, Color("f0ece2") if spec.kind != "pharmacy" else Color("eef6fa"), 0.0, 0.85)
			m.box(row, Vector3(ucx, -0.045, shop_cz), Vector3(unit_w - 0.12, 0.10, shop_d), shop_floor, false)
			# Solid rear block behind the 3D shop interior so back service lane looks enclosed
			m.box(row, Vector3(ucx, gf_h * 0.5, (z0 + back_z) * 0.5), Vector3(unit_w - 0.04, gf_h, back_z - z0), concrete_aged)
			# Interior painted back & side walls
			m.box(row, Vector3(ucx, gf_h * 0.5, back_z + 0.08), Vector3(unit_w - 0.22, gf_h, 0.12), int_wall)
			m.box(row, Vector3(ux0 + 0.12, gf_h * 0.5, shop_cz), Vector3(0.14, gf_h, shop_d), int_wall)
			m.box(row, Vector3(ux1 - 0.12, gf_h * 0.5, shop_cz), Vector3(0.14, gf_h, shop_d), int_wall)
			# Interior glowing fluorescent batten on shop ceiling
			m.box(upper, Vector3(ucx, gf_h - 0.06, shop_cz), Vector3(2.4, 0.03, 0.10), tube_mat, false)

			# TRUE 3D INTERIOR FURNISHINGS (3D shelves + 3D stocked products / 3D washers / bakery case!)
			if spec.kind == "laundry":
				_build_3d_laundromat(row, ucx, ux0, back_z, m, steel_mat)
			elif spec.kind == "bakery":
				_build_3d_bakery(row, ucx, ux0, ux1, back_z, shop_cz, m, glass, steel_mat)
			else:
				# Back wall 3D stocked shelf rack (width 5.0m, 5 shelves, real 3D boxes & bottles!)
				_place_3d_shelf_rack(row, Vector3(ucx, 0.0, back_z + 0.42), 0.0, 4.9, 2.35, 0.42, spec.kind, m)
				# Left & right wall 3D stocked shelf racks
				_place_3d_shelf_rack(row, Vector3(ux0 + 0.44, 0.0, shop_cz + 0.25), PI * 0.5, 3.2, 2.25, 0.40, spec.kind, m)
				_place_3d_shelf_rack(row, Vector3(ux1 - 0.44, 0.0, shop_cz + 0.25), -PI * 0.5, 3.2, 2.25, 0.40, spec.kind, m)
				# Center double-sided 3D gondola aisle rack (shifted slightly left to leave room for checkout counter)
				_place_3d_shelf_rack(row, Vector3(ucx - 0.95, 0.0, shop_cz + 0.35), 0.0, 1.75, 1.38, 0.46, spec.kind, m)
				# Lit 3D checkout counter + POS register & counter display near front-right of shop!
				_build_3d_shop_counter(row, Vector3(ux1 - 1.55, 0.0, shopfront_z - 1.25), spec.kind, m, steel_mat, dark_metal)

			# Shopfront glass aluminum framing OR partially rolled corrugated shutter
			if spec.kind == "grocery":
				# Kedai Runcit: corrugated shutter rolled up at top + Poly Haven CC0 plastic crates outside!
				m.box(row, Vector3(ucx, gf_h - 0.30, shopfront_z), Vector3(unit_w - 0.26, 0.56, 0.18), shutter)
				m.box(row, Vector3(ucx, gf_h - 0.58, shopfront_z), Vector3(unit_w - 0.26, 0.05, 0.20), dark_metal)
				var crate_path := "res://street/polyhaven/models/plastic_crate_01/plastic_crate_01_1k.gltf"
				m.spawn_glb(row, crate_path, Vector3(ux0 + 0.72, 0.0, shopfront_z + 0.42), 0.14, Vector3.ONE * 1.15)
				m.spawn_glb(row, crate_path, Vector3(ux0 + 0.74, 0.32, shopfront_z + 0.42), -0.06, Vector3.ONE * 1.15)
			else:
				m.box(row, Vector3(ucx, gf_h - 0.28, shopfront_z), Vector3(unit_w - 0.26, 0.56, 0.12), steel_mat)
				m.box(row, Vector3(ux0 + 0.20, gf_h * 0.5, shopfront_z), Vector3(0.08, gf_h, 0.08), steel_mat)
				m.box(row, Vector3(ux1 - 0.20, gf_h * 0.5, shopfront_z), Vector3(0.08, gf_h, 0.08), steel_mat)
				m.box(row, Vector3(ucx - 0.85, 1.38, shopfront_z), Vector3(0.06, 2.76, 0.06), steel_mat)
				m.box(row, Vector3(ucx + 0.85, 1.38, shopfront_z), Vector3(0.06, 2.76, 0.06), steel_mat)
				m.quad(row, Vector3(ux0 + 1.18, 1.38, shopfront_z + 0.02), Vector2(1.88, 2.72), glass, false)
				m.quad(row, Vector3(ux1 - 1.18, 1.38, shopfront_z + 0.02), Vector2(1.88, 2.72), glass, false)

			# Real interior shop light spilling onto five-foot way!
			m.add_omni(row, Vector3(ucx, gf_h - 0.45, shopfront_z - 0.65), spec.light, 2.0, 9.0, m.shop_lights, false)

		# Backlit Shop Fascia Signboard (aligned above overhang slab in upper_storey group!)
		if not String(spec.sign).is_empty():
			var sy := gf_h + 0.70
			m.box(upper, Vector3(ucx, sy, z1 + 0.08), Vector3(unit_w - 0.30, 0.90, 0.20), dark_metal)
			m.quad(upper, Vector3(ucx, sy, z1 + 0.186), Vector2(unit_w - 0.36, 0.84), m.sign_mat(spec.sign, 0.78), false)

		# Upper floor (clean light grey & warm cream Malaysian shophouses with subtle plaster grime!)
		var n_uf_base := gf_h + 1.18
		var n_uf_h := uf_h + 0.05
		var n_uf_cy := n_uf_base + n_uf_h * 0.5
		var nb_wall := concrete_aged if i % 2 == 0 else plaster_alt
		m.box(upper, Vector3(ucx, n_uf_cy, (z0 + z1) * 0.5), Vector3(unit_w, n_uf_h, ud), nb_wall)
		m.box(upper, Vector3(ux0, n_uf_cy + 0.12, z1 + 0.16), Vector3(0.24, n_uf_h + 0.40, 0.44), concrete_aged)
		if i == 0:
			m.box(upper, Vector3(ux1 - 0.08, n_uf_cy + 0.16, z1 + 0.18), Vector3(0.24, n_uf_h + 0.48, 0.48), concrete_aged)
		m.box(upper, Vector3(ucx, n_uf_base + 0.08, z1 + 0.14), Vector3(unit_w, 0.14, 0.32), concrete_aged)
		m.box(upper, Vector3(ucx, n_uf_base + n_uf_h + 0.08, z1 + 0.10), Vector3(unit_w, 0.24, 0.32), concrete_aged)
		for wx_off in [-1.35, 1.35]:
			_build_louvre_window(upper, Vector3(ucx + wx_off, n_uf_base + 1.44, z1 + 0.04), 2.10, 1.32, 0.0, m, nb_wall, steel_mat, dark_metal, (i == 1 and wx_off > 0.0))
		_build_ac_unit(upper, Vector3(ucx - 1.45, n_uf_base + 0.46, z1 + 0.22), 0.0, m)
		if i % 2 == 0:
			_build_ac_unit(upper, Vector3(ucx + 1.50, n_uf_base + 0.44, z1 + 0.22), 0.0, m)


func _place_3d_shelf_rack(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	width: float,
	height: float,
	depth: float,
	kind: String,
	m: Mats
) -> void:
	var key := "%s:%.2f:%.2f:%.2f" % [kind, width, height, depth]
	var mesh: ArrayMesh
	if _rack_mesh_cache.has(key):
		mesh = _rack_mesh_cache[key]
	else:
		mesh = _bake_3d_stocked_rack(width, height, depth, kind)
		_rack_mesh_cache[key] = mesh

	var mat := m.solid_mat("stocked_3d_rack_mat", Color.WHITE, 0.05, 0.58)
	mat.vertex_color_use_as_albedo = true
	var mi := m.part(parent, mesh, pos, mat, false)
	mi.rotation.y = rot_y


func _bake_3d_stocked_rack(width: float, height: float, depth: float, kind: String) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var frame_col := Color("d8dde2") if kind == "pharmacy" else Color("c8c3b8")
	var back_col := Color("e6eef4") if kind == "pharmacy" else Color("544c42")
	# Backing board & vertical side uprights
	_st_box(st, Vector3(0, height * 0.5, -depth * 0.46), Vector3(width, height, 0.03), back_col)
	for sx in [-width * 0.49, width * 0.49]:
		_st_box(st, Vector3(sx, height * 0.5, 0.0), Vector3(0.05, height, depth), frame_col)

	var palette: Array[Color]
	if kind == "pharmacy":
		palette = [
			Color("edf4f8"), Color("4298cc"), Color("48b284"),
			Color("dc4c48"), Color("f2ce4c"), Color("8674c0"), Color("f6f6f2"),
		]
	elif kind == "bakery":
		palette = [
			Color("d69a4a"), Color("b87a38"), Color("e8bc70"),
			Color("9c6230"), Color("e2c896"), Color("c68642"),
		]
	else:
		palette = [
			Color("d0302a"), Color("ebb626"), Color("2a8648"),
			Color("2e6cba"), Color("e87624"), Color("f2ead4"), Color("a8345c"),
		]

	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind) + int(width * 100.0)
	var levels := maxi(3, int(roundf(height / 0.44)))
	var step_y := (height - 0.16) / float(levels)

	for lv in range(levels):
		var sy := 0.12 + float(lv) * step_y
		# Shelf plank
		_st_box(st, Vector3(0, sy, 0.0), Vector3(width - 0.04, 0.032, depth), frame_col)
		# Populate real 3D product boxes & bottles along shelf!
		var x := -width * 0.46
		while x < width * 0.44:
			var pw := rng.randf_range(0.09, 0.22)
			if x + pw > width * 0.46:
				break
			var ph := rng.randf_range(step_y * 0.36, step_y * 0.76)
			var pd := rng.randf_range(depth * 0.42, depth * 0.78)
			var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			var pz := rng.randf_range(-depth * 0.12, depth * 0.14)
			_st_box(st, Vector3(x + pw * 0.5, sy + 0.016 + ph * 0.5, pz), Vector3(pw, ph, pd), col)
			x += pw + rng.randf_range(0.02, 0.055)

	st.generate_normals()
	return st.commit()


func _st_box(st: SurfaceTool, center: Vector3, size: Vector3, col: Color) -> void:
	var h := size * 0.5
	var v000 := center + Vector3(-h.x, -h.y, -h.z)
	var v100 := center + Vector3( h.x, -h.y, -h.z)
	var v110 := center + Vector3( h.x,  h.y, -h.z)
	var v010 := center + Vector3(-h.x,  h.y, -h.z)
	var v001 := center + Vector3(-h.x, -h.y,  h.z)
	var v101 := center + Vector3( h.x, -h.y,  h.z)
	var v111 := center + Vector3( h.x,  h.y,  h.z)
	var v011 := center + Vector3(-h.x,  h.y,  h.z)
	# Front (+Z), Right (+X), Left (-X), Top (+Y), Back (-Z) — skip hidden bottom
	var faces := [
		[v001, v101, v111, v011, 1.0],
		[v101, v100, v110, v111, 0.88],
		[v000, v001, v011, v010, 0.86],
		[v011, v111, v110, v010, 1.08],
		[v100, v000, v010, v110, 0.78],
	]
	for f in faces:
		var shade: float = f[4]
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
		st.add_vertex(f[0]); st.add_vertex(f[1]); st.add_vertex(f[2])
		st.add_vertex(f[0]); st.add_vertex(f[2]); st.add_vertex(f[3])


func _build_3d_shop_counter(
	parent: Node3D,
	pos: Vector3,
	kind: String,
	m: Mats,
	steel_mat: Material,
	dark_metal: Material
) -> void:
	var ctr := Node3D.new()
	ctr.position = pos
	parent.add_child(ctr)

	var body_col := Color("d6e8f2") if kind == "pharmacy" else Color("c8985c")
	var accent_col := Color("1c5e96") if kind == "pharmacy" else Color("983026")
	var top_col := Color("f4f6f8") if kind == "pharmacy" else Color("e8e2d4")
	var body_mat := m.solid_mat("shop_ctr_body_" + kind, body_col, 0.05, 0.58)
	var accent_mat := m.solid_mat("shop_ctr_acc_" + kind, accent_col, 0.05, 0.48)
	var top_mat := m.solid_mat("shop_ctr_top_" + kind, top_col, 0.08, 0.34)
	var screen_mat := m.emissive_mat("pos_screen_" + kind, Color("a6e8ff"), Color("7cd4ff"), 1.35, m.window_glow_materials)

	# Main 3D checkout counter cabinet + dark kickplate + front accent stripe + overhang top
	m.box(ctr, Vector3(0.0, 0.05, 0.0), Vector3(1.66, 0.10, 0.66), dark_metal, false)
	m.box(ctr, Vector3(0.0, 0.50, 0.0), Vector3(1.70, 0.80, 0.70), body_mat)
	m.box(ctr, Vector3(0.0, 0.74, 0.355), Vector3(1.70, 0.16, 0.02), accent_mat, false)
	m.box(ctr, Vector3(0.0, 0.92, 0.02), Vector3(1.76, 0.05, 0.78), top_mat)

	# 3D POS cash register + angled monitor screen + receipt printer + card reader
	m.box(ctr, Vector3(0.32, 0.99, -0.04), Vector3(0.42, 0.10, 0.38), dark_metal, false)
	m.box(ctr, Vector3(0.32, 1.14, -0.10), Vector3(0.06, 0.22, 0.06), steel_mat, false)
	var mon := m.box(ctr, Vector3(0.32, 1.24, -0.06), Vector3(0.36, 0.24, 0.04), dark_metal, false)
	mon.rotation.x = -0.18
	var scr := m.box(ctr, Vector3(0.32, 1.24, -0.085), Vector3(0.31, 0.19, 0.01), screen_mat, false)
	scr.rotation.x = -0.18
	# Countertop display stand & small stacked items
	m.box(ctr, Vector3(-0.46, 1.04, 0.08), Vector3(0.44, 0.18, 0.24), accent_mat, false)
	m.box(ctr, Vector3(-0.56, 1.19, 0.08), Vector3(0.14, 0.14, 0.14), top_mat, false)
	m.box(ctr, Vector3(-0.36, 1.17, 0.08), Vector3(0.16, 0.10, 0.14), body_mat, false)
	# Subtle warm/cool task lamp glow over the checkout counter
	m.add_omni(ctr, Vector3(0.0, 2.05, 0.10), Color("eef7ff") if kind == "pharmacy" else Color("ffebc2"), 0.85, 4.5, m.shop_lights, false)


func _build_blade_sign(
	parent: Node3D,
	pos: Vector3,
	title: String,
	subtitle: String,
	bg_col: Color,
	title_col: Color,
	sub_col: Color,
	m: Mats,
	dark_metal: Material
) -> void:
	# Perpendicular double-sided hanging five-foot-way blade sign (faces along +X / -X down the walkway!)
	var sign_node := Node3D.new()
	sign_node.position = pos
	parent.add_child(sign_node)

	var frame_d := 0.88 # projects along Z across the five-foot way
	var frame_h := 0.44
	var frame_t := 0.08
	# Twin ceiling hanger rods
	for rz in [-0.28, 0.28]:
		m.cyl(sign_node, Vector3(0.0, frame_h * 0.5 + 0.18, rz), 0.014, 0.38, dark_metal, -1.0, 8, false)
	# Outer metal casing
	m.box(sign_node, Vector3.ZERO, Vector3(frame_t, frame_h, frame_d), dark_metal, false)
	# Glowing backlit acrylic face panel on both +X and -X sides
	var panel_key := "blade_panel_" + bg_col.to_html(false)
	var panel_mat := m.emissive_mat(panel_key, bg_col, bg_col.lightened(0.18), 0.72, m.sign_materials)
	m.box(sign_node, Vector3.ZERO, Vector3(frame_t + 0.012, frame_h - 0.04, frame_d - 0.05), panel_mat, false)

	for side in [-1.0, 1.0]:
		var lbl := Label3D.new()
		lbl.text = title
		lbl.font_size = 54
		lbl.pixel_size = 0.0020
		lbl.outline_size = 4
		lbl.outline_modulate = bg_col.darkened(0.55)
		lbl.modulate = title_col
		lbl.shaded = false
		lbl.position = Vector3(side * (frame_t * 0.5 + 0.010), 0.045, 0.0)
		lbl.rotation.y = PI * 0.5 if side > 0.0 else -PI * 0.5
		sign_node.add_child(lbl)

		var sub := Label3D.new()
		sub.text = subtitle
		sub.font_size = 28
		sub.pixel_size = 0.0017
		sub.outline_size = 0
		sub.modulate = sub_col
		sub.shaded = false
		sub.position = Vector3(side * (frame_t * 0.5 + 0.010), -0.145, 0.0)
		sub.rotation.y = PI * 0.5 if side > 0.0 else -PI * 0.5
		sign_node.add_child(sub)


func _build_3d_laundromat(row: Node3D, ucx: float, ux0: float, back_z: float, m: Mats, steel_mat: Material) -> void:
	var mach_body := m.solid_mat("washer_body", Color("e4e8ec"), 0.2, 0.35)
	var mach_door := m.solid_mat("washer_door", Color("26445c"), 0.25, 0.14)
	var panel_mat := m.solid_mat("washer_panel", Color("303a44"), 0.1, 0.45)
	for widx in range(4):
		var wx := ux0 + 1.05 + widx * 1.30
		m.box(row, Vector3(wx, 0.65, back_z + 0.65), Vector3(0.95, 1.30, 0.82), mach_body)
		m.box(row, Vector3(wx, 1.18, back_z + 1.07), Vector3(0.86, 0.16, 0.04), panel_mat, false)
		var drum := m.cyl(row, Vector3(wx, 0.64, back_z + 1.08), 0.28, 0.05, mach_door, -1.0, 16, false)
		drum.rotation.x = PI * 0.5
		var ring := m.cyl(row, Vector3(wx, 0.64, back_z + 1.06), 0.33, 0.03, steel_mat, -1.0, 16, false)
		ring.rotation.x = PI * 0.5
	# Folding table in foreground
	m.box(row, Vector3(ucx, 0.78, back_z + 2.65), Vector3(2.2, 0.06, 0.85), mach_body)
	for lx in [-0.95, 0.95]:
		for lz in [-0.32, 0.32]:
			m.box(row, Vector3(ucx + lx, 0.38, back_z + 2.65 + lz), Vector3(0.05, 0.76, 0.05), steel_mat, false)


func _build_3d_bakery(row: Node3D, ucx: float, ux0: float, ux1: float, back_z: float, shop_cz: float, m: Mats, glass: Material, steel_mat: Material) -> void:
	_place_3d_shelf_rack(row, Vector3(ucx, 0.0, back_z + 0.42), 0.0, 4.9, 2.30, 0.42, "bakery", m)
	_place_3d_shelf_rack(row, Vector3(ux0 + 0.44, 0.0, shop_cz + 0.2), PI * 0.5, 3.0, 2.15, 0.38, "bakery", m)
	_place_3d_shelf_rack(row, Vector3(ux1 - 0.44, 0.0, shop_cz + 0.2), -PI * 0.5, 3.0, 2.15, 0.38, "bakery", m)
	# Glass pastry display case in foreground
	var wood := m.solid_mat("bakery_wood", Color("7a4e2e"), 0.0, 0.72)
	var bread := m.solid_mat("bakery_loaf", Color("d49646"), 0.0, 0.75)
	m.box(row, Vector3(ucx, 0.45, shop_cz + 0.95), Vector3(2.8, 0.90, 0.80), wood)
	m.box(row, Vector3(ucx, 1.15, shop_cz + 0.95), Vector3(2.74, 0.50, 0.74), glass, false)
	for k in range(5):
		m.box(row, Vector3(ucx - 1.0 + k * 0.5, 0.98, shop_cz + 0.95), Vector3(0.32, 0.14, 0.22), bread, false)
	m.box(row, Vector3(ucx, 1.40, shop_cz + 0.95), Vector3(2.78, 0.03, 0.76), steel_mat, false)


func _build_across_side_street_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var row := Node3D.new()
	row.name = "AcrossSideStreetRow"
	parent.add_child(row)

	var x_face: float = cfg.side_kerb_x + cfg.side_street_width + 1.45 # ~21.0 m (matches layout-v3.md x=20.2..21.2!)
	var depth := 7.0
	var unit_len := 5.8
	var gf_h := 3.35
	var uf_h := 3.35

	var concrete_aged := _concrete_aged_mat(m, gf_h + uf_h + 0.6)
	var plaster_alt := _plaster_alt_mat(m, gf_h + uf_h + 0.6)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var int_bg := m.solid_mat("opp_int_bg", Color("e8e4da"), 0.0, 0.88)

	var shops := [
		{"sign": "sign_bakeri.png", "kind": "bakery", "light": Color("ffe2ae")},
		{"sign": "sign_dobi.png", "kind": "pharmacy", "light": Color("dff0ff")},
		{"sign": "sign_kedai_telefon.png", "kind": "pharmacy", "light": Color("e2f2ff")},
		{"sign": "sign_kedai_runcit.png", "kind": "grocery", "light": Color("ffebc2")},
		{"sign": "sign_farmasi.png", "kind": "pharmacy", "light": Color("e4f3ff")},
		{"sign": "sign_kedai_buku.png", "kind": "grocery", "light": Color("ffeac4")},
		{"sign": "sign_dobi.png", "kind": "pharmacy", "light": Color("dff0ff")},
	]

	for i in range(shops.size()):
		var sp: Dictionary = shops[i]
		var cz := 1.0 - i * unit_len
		var wall_m := concrete_aged if i % 2 == 1 else plaster_alt

		# Upper floor block + rear solid block behind recessed 3D shop interior
		m.box(row, Vector3(x_face + depth * 0.5, gf_h + uf_h * 0.5 + 0.4, cz), Vector3(depth, uf_h + 0.8, unit_len - 0.04), wall_m)
		m.box(row, Vector3(x_face + 1.5 + (depth - 1.5) * 0.5, gf_h * 0.5, cz), Vector3(depth - 1.5, gf_h, unit_len - 0.04), wall_m)
		m.box(row, Vector3(x_face + 1.45, gf_h * 0.5, cz), Vector3(0.10, gf_h, unit_len - 0.3), int_bg)
		# 3D stocked shelf rack recessed inside opposite shopfront!
		_place_3d_shelf_rack(row, Vector3(x_face + 1.08, 0.0, cz), -PI * 0.5, unit_len - 0.85, 2.35, 0.42, sp.kind, m)
		# Ground floor piers
		m.box(row, Vector3(x_face - 0.20, gf_h * 0.5, cz - unit_len * 0.5), Vector3(0.52, gf_h, 0.38), wall_m)

		# Backlit fascia signboard facing -x toward the side street
		var sy := gf_h + 0.42
		m.box(row, Vector3(x_face - 0.12, sy, cz), Vector3(0.22, 0.88, unit_len - 0.24), dark_metal)
		var sign_q := m.quad(row, Vector3(x_face - 0.24, sy, cz), Vector2(unit_len - 0.30, 0.82), m.sign_mat(sp.sign, 0.78), false)
		sign_q.rotation.y = -PI * 0.5

		# Upper louvre windows & terracotta sloped roof eave
		for dz in [-1.3, 1.3]:
			_build_louvre_window(row, Vector3(x_face - 0.03, gf_h + 2.25, cz + dz), 1.85, 1.30, -PI * 0.5, m, wall_m, steel_mat, dark_metal, i % 3 == 0)
		var eave := m.box(row, Vector3(x_face + 1.4, gf_h + uf_h + 0.90, cz), Vector3(3.6, 0.16, unit_len), roof_red)
		eave.rotation.z = 0.22

		if i < 4:
			m.add_omni(row, Vector3(x_face - 0.85, 2.55, cz), sp.light, 1.65, 9.5, m.shop_lights, false)


func _build_across_main_street_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var row := Node3D.new()
	row.name = "AcrossMainStreetRow"
	parent.add_child(row)

	var z_face: float = cfg.main_kerb_z + cfg.main_street_width + 1.6 # ~19.4 m
	var concrete_aged := _concrete_aged_mat(m, 7.2)
	var plaster_alt := _plaster_alt_mat(m, 7.2)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var int_bg := m.solid_mat("opp_int_bg", Color("e8e4da"), 0.0, 0.88)

	var signs := ["sign_kedai_runcit.png", "sign_farmasi.png", "sign_bakeri.png", "sign_dobi.png", "sign_kedai_telefon.png"]
	var kinds := ["grocery", "pharmacy", "bakery", "pharmacy", "grocery"]
	# Stop west of the side-street intersection (x <= 7.5) so the corner camera across the intersection is 100% clear!
	for i in range(6):
		var cx := -24.5 + i * 6.0
		var wm := concrete_aged if i % 2 == 0 else plaster_alt
		m.box(row, Vector3(cx, 5.4, z_face + 3.5), Vector3(5.96, 4.0, 7.0), wm)
		m.box(row, Vector3(cx, 1.7, z_face + 4.2), Vector3(5.96, 3.4, 5.6), wm)
		m.box(row, Vector3(cx, 1.7, z_face + 1.38), Vector3(5.7, 3.3, 0.10), int_bg)
		_place_3d_shelf_rack(row, Vector3(cx, 0.0, z_face + 1.05), PI, 5.1, 2.30, 0.42, kinds[i % kinds.size()], m)
		m.box(row, Vector3(cx - 2.95, 1.70, z_face - 0.16), Vector3(0.42, 3.4, 0.42), wm)

		m.box(row, Vector3(cx, 3.80, z_face - 0.10), Vector3(5.5, 0.88, 0.20), dark_metal)
		var sq := m.quad(row, Vector3(cx, 3.80, z_face - 0.21), Vector2(5.4, 0.82), m.sign_mat(signs[i % signs.size()], 0.72), false)
		sq.rotation.y = PI
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(cx + dx, 5.65, z_face - 0.03), 1.9, 1.30, PI, m, wm, steel_mat, dark_metal, i % 3 == 1)
		var eave := m.box(row, Vector3(cx, 7.55, z_face + 1.4), Vector3(6.0, 0.16, 3.4), roof_red)
		eave.rotation.x = 0.22

	# Continue main-street shophouse rows east across the side street (both sides of main road!) to frame five-foot-way.png!
	var x_east: float = cfg.side_kerb_x + cfg.side_street_width + 1.45
	for j in range(4):
		var ex := x_east + 3.2 + j * 6.0
		var wm := plaster_alt if j % 2 == 0 else concrete_aged
		m.box(row, Vector3(ex, 3.7, 2.2), Vector3(5.96, 7.4, 7.0), wm)
		m.box(row, Vector3(ex, 3.75, 5.80), Vector3(5.5, 0.88, 0.20), dark_metal)
		m.quad(row, Vector3(ex, 3.75, 5.91), Vector2(5.4, 0.82), m.sign_mat(signs[(j + 1) % signs.size()], 0.72), false)
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(ex + dx, 5.60, 5.73), 1.85, 1.28, 0.0, m, wm, steel_mat, dark_metal, false)
		# Far-side east block across main street (z = z_face)
		m.box(row, Vector3(ex, 3.7, z_face + 3.5), Vector3(5.96, 7.4, 7.0), wm)
		m.box(row, Vector3(ex, 3.80, z_face - 0.10), Vector3(5.5, 0.88, 0.20), dark_metal)
		var sqe := m.quad(row, Vector3(ex, 3.80, z_face - 0.21), Vector2(5.4, 0.82), m.sign_mat(signs[(j + 3) % signs.size()], 0.70), false)
		sqe.rotation.y = PI
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(ex + dx, 5.65, z_face - 0.03), 1.85, 1.28, PI, m, wm, steel_mat, dark_metal, false)


func _build_service_lane_backdrop(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Encloses the rear service lane behind our shophouse row (x = -30 .. +7.8, NEVER protruding into the side street!)
	var alley := Node3D.new()
	alley.name = "ServiceLaneBackdrop"
	parent.add_child(alley)

	var concrete_aged := _concrete_aged_mat(m, 6.2)
	var shutter := _shutter_mat(m)
	var z_wall: float = cfg.service_lane_z_min - 0.60 # -9.20
	m.box(alley, Vector3(-11.0, 3.1, z_wall - 2.0), Vector3(38.0, 6.2, 4.0), concrete_aged)
	# Rear service roller doors & utility AC condensers strictly within the service alley (x <= 5.5)
	for bx in [-15.0, -8.5, -2.0, 4.2]:
		m.box(alley, Vector3(bx, 1.25, z_wall + 0.04), Vector3(2.2, 2.5, 0.10), shutter)
		_build_ac_unit(alley, Vector3(bx + 1.9, 3.6, z_wall + 0.24), 0.0, m)
	# Subtle warm back-alley bulkhead light over back door delivery area
	var bulb := m.emissive_mat("alley_bulb", Color("fff2cc"), Color("ffca78"), 3.2, m.lamp_bulb_materials)
	m.box(alley, Vector3(5.15, 2.85, cfg.unit_back_z - 0.14), Vector3(0.24, 0.14, 0.12), bulb, false)
	m.add_omni(alley, Vector3(5.15, 2.75, cfg.unit_back_z - 0.55), Color("ffd89a"), 1.35, 8.5, m.street_lights, false)


func _build_distant_apartments(parent: Node3D, m: Mats, _cfg: Dictionary) -> void:
	var bg := Node3D.new()
	bg.name = "DistantSkyline"
	parent.add_child(bg)

	var block_mat := m.solid_mat("distant_flat", Color("bcc4cf"), 0.0, 0.94)
	var block_trim := m.solid_mat("distant_flat_trim", Color("9aa4b2"), 0.0, 0.94)
	var win_dark := m.solid_mat("distant_win_dark", Color("667280"), 0.0, 0.65)
	var win_lit := m.emissive_mat("distant_win_lit", Color("ffe8b8"), Color("ffca78"), 0.55, m.window_glow_materials)

	var blocks := [
		{"pos": Vector3(17.5, 10.5, -94.0), "size": Vector3(13.5, 21.0, 10.0), "yaw": 0.0},
		{"pos": Vector3(33.0, 8.5, -86.0), "size": Vector3(11.5, 17.0, 10.0), "yaw": 0.0},
		{"pos": Vector3(-1.5, 9.0, -102.0), "size": Vector3(14.0, 18.0, 11.0), "yaw": 0.0},
		{"pos": Vector3(68.0, 9.5, 13.5), "size": Vector3(14.5, 19.0, 10.0), "yaw": -PI * 0.5},
	]
	for b in blocks:
		var blk := Node3D.new()
		blk.position = b.pos
		blk.rotation.y = b.yaw
		bg.add_child(blk)
		var s: Vector3 = b.size
		m.box(blk, Vector3.ZERO, s, block_mat, false)
		m.box(blk, Vector3(0, s.y * 0.5 + 0.45, 0), Vector3(s.x + 0.3, 0.9, s.z + 0.3), block_trim, false)
		m.box(blk, Vector3(-s.x * 0.18, s.y * 0.5 + 1.6, 0), Vector3(3.4, 2.1, 3.2), block_trim, false)
		var floors := int(s.y / 2.8)
		for fl in range(2, floors):
			var fy := -s.y * 0.5 + fl * 2.8
			m.box(blk, Vector3(0.0, fy - 0.55, s.z * 0.5 + 0.18), Vector3(s.x + 0.2, 0.16, 0.36), block_trim, false)
			for col in range(-2, 3):
				var is_lit := ((fl * 7 + col * 5 + int(b.pos.x)) % 7 == 0)
				m.box(blk, Vector3(col * 2.25, fy + 0.05, s.z * 0.5 + 0.05), Vector3(1.15, 0.85, 0.06), win_lit if is_lit else win_dark, false)
