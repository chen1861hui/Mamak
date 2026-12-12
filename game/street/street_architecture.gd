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
	_build_street_extensions_and_closures(arch, m, cfg)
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
	m.add_omni(upper, Vector3(3.6, gf_h - 0.25, z1 + 1.15), Color("f8f5ec"), 1.05, 7.0, m.shop_lights, false)
	m.add_omni(upper, Vector3(x1 + 1.25, gf_h - 0.25, z1 + 1.15), Color("ffedd0"), 1.05, 7.2, m.shop_lights, false)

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
		m.add_omni(awn, Vector3(x_in + span_x * 0.52, y_low - 0.20, lz), Color("ffebc4"), 1.15, 6.4, m.shop_lights, false)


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

	var x_face: float = cfg.side_kerb_x + cfg.side_street_width + 2.3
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

		# Upper floor block + rear solid block behind recessed 3D shop interior (+0.04 overlap avoids vertical sky slits)
		m.box(row, Vector3(x_face + depth * 0.5, gf_h + uf_h * 0.5 + 0.4, cz), Vector3(depth, uf_h + 0.8, unit_len + 0.04), wall_m)
		m.box(row, Vector3(x_face + 1.5 + (depth - 1.5) * 0.5, gf_h * 0.5, cz), Vector3(depth - 1.5, gf_h, unit_len + 0.04), wall_m)
		m.box(row, Vector3(x_face + 1.45, gf_h * 0.5, cz), Vector3(0.10, gf_h, unit_len - 0.1), int_bg)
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
		var eave := m.box(row, Vector3(x_face + 1.4, gf_h + uf_h + 0.90, cz), Vector3(3.6, 0.16, unit_len + 0.04), roof_red)
		eave.rotation.z = 0.22

		if i < 4:
			m.add_omni(row, Vector3(x_face - 0.85, 2.55, cz), sp.light, 1.65, 9.5, m.shop_lights, false)


func _build_across_main_street_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var row := Node3D.new()
	row.name = "AcrossMainStreetRow"
	parent.add_child(row)

	var z_face: float = cfg.main_kerb_z + cfg.main_street_width + 2.4
	var concrete_aged := _concrete_aged_mat(m, 7.2)
	var plaster_alt := _plaster_alt_mat(m, 7.2)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var int_bg := m.solid_mat("opp_int_bg", Color("e8e4da"), 0.0, 0.88)

	var signs := ["sign_kedai_runcit.png", "sign_farmasi.png", "sign_bakeri.png", "sign_dobi.png", "sign_kedai_telefon.png"]
	var kinds := ["grocery", "pharmacy", "bakery", "pharmacy", "grocery"]
	# Stop west of the side-street intersection (x <= 8.5) so the corner camera at (13.2, 1.85, 19.6) is 100% clear!
	for i in range(6):
		var cx := -24.5 + i * 6.0
		var wm := concrete_aged if i % 2 == 0 else plaster_alt
		m.box(row, Vector3(cx, 5.4, z_face + 3.5), Vector3(6.04, 4.0, 7.0), wm)
		m.box(row, Vector3(cx, 1.7, z_face + 4.2), Vector3(6.04, 3.4, 5.6), wm)
		m.box(row, Vector3(cx, 1.7, z_face + 1.38), Vector3(5.85, 3.3, 0.10), int_bg)
		_place_3d_shelf_rack(row, Vector3(cx, 0.0, z_face + 1.05), PI, 5.1, 2.30, 0.42, kinds[i % kinds.size()], m)
		m.box(row, Vector3(cx - 2.95, 1.70, z_face - 0.16), Vector3(0.42, 3.4, 0.42), wm)

		m.box(row, Vector3(cx, 3.80, z_face - 0.10), Vector3(5.5, 0.88, 0.20), dark_metal)
		var sq := m.quad(row, Vector3(cx, 3.80, z_face - 0.21), Vector2(5.4, 0.82), m.sign_mat(signs[i % signs.size()], 0.72), false)
		sq.rotation.y = PI
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(cx + dx, 5.65, z_face - 0.03), 1.9, 1.30, PI, m, wm, steel_mat, dark_metal, i % 3 == 1)
		var eave := m.box(row, Vector3(cx, 7.55, z_face + 1.4), Vector3(6.04, 0.16, 3.4), roof_red)
		eave.rotation.x = 0.22

	# Continue main-street shophouse rows east across the side street (aligned with opposite pavement)
	var x_east: float = cfg.side_kerb_x + cfg.side_street_width + 2.3
	for j in range(4):
		var ex := x_east + 3.0 + j * 6.0
		var wm := plaster_alt if j % 2 == 0 else concrete_aged
		m.box(row, Vector3(ex, 3.7, 2.2), Vector3(6.04, 7.4, 7.0), wm)
		m.box(row, Vector3(ex, 3.75, 5.80), Vector3(5.5, 0.88, 0.20), dark_metal)
		m.quad(row, Vector3(ex, 3.75, 5.91), Vector2(5.4, 0.82), m.sign_mat(signs[(j + 1) % signs.size()], 0.72), false)
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(ex + dx, 5.60, 5.73), 1.85, 1.28, 0.0, m, wm, steel_mat, dark_metal, false)
		# Far-side east block across main street (z = z_face)
		m.box(row, Vector3(ex, 3.7, z_face + 3.5), Vector3(6.04, 7.4, 7.0), wm)
		m.box(row, Vector3(ex, 3.80, z_face - 0.10), Vector3(5.5, 0.88, 0.20), dark_metal)
		var sqe := m.quad(row, Vector3(ex, 3.80, z_face - 0.21), Vector2(5.4, 0.82), m.sign_mat(signs[(j + 3) % signs.size()], 0.70), false)
		sqe.rotation.y = PI
		for dx in [-1.35, 1.35]:
			_build_louvre_window(row, Vector3(ex + dx, 5.65, z_face - 0.03), 1.85, 1.28, PI, m, wm, steel_mat, dark_metal, false)


func _build_service_lane_backdrop(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Encloses the rear service lane behind our shophouse row (x = -54 .. +8.1, NEVER protruding into the side street!)
	# Rich Malaysian back-alley details: open concrete drains, gratings, PVC/cast-iron downpipes,
	# rear service doors, shutters, AC units, wheeled dumpsters (tong sampah), meter boxes, and kitchen exhaust.
	var alley := Node3D.new()
	alley.name = "ServiceLaneBackdrop"
	parent.add_child(alley)

	var concrete_aged := _concrete_aged_mat(m, 7.2)
	var shutter := _shutter_mat(m)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var pvc_mat := m.solid_mat("alley_pvc_pipe", Color("d2d5d0"), 0.05, 0.48)
	var cast_pipe := m.solid_mat("alley_cast_pipe", Color("3b4244"), 0.45, 0.62)
	var dado_damp := m.solid_mat("alley_damp_dado", Color("5e635d"), 0.0, 0.92)
	var drain_dark := m.solid_mat("alley_drain_trough", Color("242726"), 0.0, 0.96)
	var drain_conc := m.solid_mat("drain_concrete", Color("4d5154"), 0.0, 0.88)
	var bin_green := m.solid_mat("alley_dumpster_green", Color("245938"), 0.08, 0.58)
	var bin_dark := m.solid_mat("alley_dumpster_lid", Color("1f2424"), 0.10, 0.68)
	var door_rust := m.solid_mat("alley_service_door", Color("53625c"), 0.25, 0.68)
	var meter_box := m.solid_mat("alley_meter_box", Color("b4b8b5"), 0.35, 0.52)

	var z_wall: float = cfg.service_lane_z_min - 0.60 # -9.20
	var x_back_min := -54.0
	var x_back_max := 8.1
	var back_len := x_back_max - x_back_min
	var back_cx := (x_back_min + x_back_max) * 0.5

	# Opposite row rear wall (joins seamlessly into SideStreetContinuation at x = +8.1!)
	m.box(alley, Vector3(back_cx, 3.7, z_wall - 2.0), Vector3(back_len, 7.4, 4.0), concrete_aged)
	# Damp splash-stained lower concrete plinth along opposite alley wall
	m.box(alley, Vector3(back_cx, 0.42, z_wall + 0.02), Vector3(back_len - 0.2, 0.84, 0.05), dado_damp, false)
	# Corrugated roof parapet trim along top of opposite back wall
	m.box(alley, Vector3(back_cx, 7.45, z_wall + 0.06), Vector3(back_len, 0.16, 0.24), dark_metal, false)

	# Open concrete monsoon drain channel along north edge of service lane (z = -8.78) + drain gratings
	m.box(alley, Vector3(back_cx, -0.025, z_wall + 0.42), Vector3(back_len - 0.4, 0.05, 0.46), drain_conc, false)
	m.box(alley, Vector3(back_cx, -0.015, z_wall + 0.42), Vector3(back_len - 0.4, 0.04, 0.24), drain_dark, false)
	# South-side monsoon drain lip along our shop row back wall (clear of back door threshold x=4.4..5.9)
	m.box(alley, Vector3(-11.0, -0.020, cfg.unit_back_z - 0.24), Vector3(30.0, 0.04, 0.32), drain_conc, false)
	m.box(alley, Vector3(-11.0, -0.012, cfg.unit_back_z - 0.24), Vector3(30.0, 0.035, 0.16), drain_dark, false)
	for gx in [-14.0, -8.0, -2.5, 2.2, 6.2]:
		m.spawn_glb(alley, "res://art/props/drain_grille.glb", Vector3(gx, -0.045, z_wall + 0.42), 0.0, Vector3(0.85, 0.85, 0.85))

	# Opposite back-alley bays: shutters, steel service doors, lean-to awnings, barred windows, pipes, AC units
	for bx in [-28.0, -21.5, -15.0, -8.5, -2.0, 4.2]:
		# Rear metal roller shutter + concrete threshold step
		m.box(alley, Vector3(bx, 1.25, z_wall + 0.05), Vector3(2.2, 2.5, 0.10), shutter)
		m.box(alley, Vector3(bx, 2.66, z_wall + 0.42), Vector3(2.55, 0.06, 0.78), shutter, false).rotation.x = 0.22
		# Adjacent steel staff back door + electric meter box
		m.box(alley, Vector3(bx - 1.95, 1.12, z_wall + 0.04), Vector3(0.96, 2.24, 0.08), door_rust, false)
		m.box(alley, Vector3(bx - 2.75, 1.55, z_wall + 0.09), Vector3(0.38, 0.52, 0.16), meter_box, false)
		# Upper-floor rear barred utility windows
		_build_louvre_window(alley, Vector3(bx, 4.85, z_wall + 0.03), 1.90, 1.15, 0.0, m, concrete_aged, steel_mat, dark_metal, int(absf(bx)) % 3 == 0)
		# Wall-mounted AC condenser + vertical condensate pipe
		_build_ac_unit(alley, Vector3(bx + 1.9, 3.6, z_wall + 0.24), 0.0, m)
		m.cyl(alley, Vector3(bx + 2.35, 1.8, z_wall + 0.07), 0.020, 3.5, pvc_mat, -1.0, 8, false)
		# Vertical rainwater / waste downpipe with horizontal branch elbow into drain
		var px: float = bx + 2.95
		var pmat: Material = cast_pipe if int(absf(bx)) % 2 == 0 else pvc_mat
		m.cyl(alley, Vector3(px, 3.65, z_wall + 0.10), 0.055, 7.1, pmat, -1.0, 10, false)
		m.box(alley, Vector3(px, 0.16, z_wall + 0.24), Vector3(0.11, 0.11, 0.30), pmat, false)
		for cy in [1.4, 3.2, 5.2]:
			m.box(alley, Vector3(px, cy, z_wall + 0.06), Vector3(0.16, 0.05, 0.14), dark_metal, false)

	# Horizontal overhead utility conduit pipe running along opposite back wall at y = 2.95
	var hpipe := m.cyl(alley, Vector3(-12.0, 2.95, z_wall + 0.10), 0.042, 40.0, cast_pipe, -1.0, 8, false)
	hpipe.rotation.z = PI * 0.5

	# Malaysian wheeled commercial dumpster bins (tong sampah) tucked at z = -8.38 (well clear of lorry at z=-6.20!)
	for dx in [-12.6, -6.4, -0.6, 2.5]:
		_build_alley_dumpster(alley, Vector3(dx, -0.02, z_wall + 0.82), 0.06 * sin(dx), m, bin_green, bin_dark, dark_metal)

	# Stacked plastic crates along opposite alley wall & beside our kitchen back wall (clear of back door & drop spots!)
	var crate_path := "res://street/polyhaven/models/plastic_crate_01/plastic_crate_01_1k.gltf"
	m.spawn_glb(alley, crate_path, Vector3(-3.4, -0.02, z_wall + 0.78), 0.12, Vector3.ONE * 1.1)
	m.spawn_glb(alley, crate_path, Vector3(-3.38, 0.29, z_wall + 0.78), -0.08, Vector3.ONE * 1.1)
	m.spawn_glb(alley, crate_path, Vector3(1.55, -0.02, cfg.unit_back_z - 0.42), 0.05, Vector3.ONE * 1.05)

	# Dress our own rear kitchen exterior wall (z = -3.20, x = -5.8 .. +3.4) with exhaust hood, pipes & utility box
	var exhaust_z: float = cfg.unit_back_z - 0.24
	m.box(alley, Vector3(-0.35, 2.48, exhaust_z), Vector3(0.76, 0.56, 0.44), steel_mat, false)
	m.box(alley, Vector3(-0.35, 4.90, exhaust_z - 0.10), Vector3(0.36, 4.80, 0.30), steel_mat, false)
	m.cyl(alley, Vector3(-5.65, 3.60, cfg.unit_back_z - 0.14), 0.052, 7.1, pvc_mat, -1.0, 10, false)
	m.box(alley, Vector3(2.55, 1.55, cfg.unit_back_z - 0.13), Vector3(0.42, 0.56, 0.16), meter_box, false)

	# Overhead pipe-bridge & shadowed corrugated bend closing the far west end of the service lane
	# The supplier reverses through the loading shutter below the pipe bridge.
	var door := m.box(alley, Vector3(-36, 1.6, -6.2), Vector3(0.15, 3.2, 6.2), shutter)
	door.name = "LoadingShutter"
	m.box(alley, Vector3(-36, 5.3, -6.2), Vector3(0.35, 4.2, 6.2), concrete_aged)
	m.box(alley, Vector3(-34.0, 4.35, -6.2), Vector3(1.1, 0.28, 6.2), dark_metal, false)
	m.cyl(alley, Vector3(-34.0, 4.62, -6.2), 0.11, 6.2, steel_mat, -1.0, 10, false).rotation.x = PI * 0.5
	m.box(alley, Vector3(-46.5, 3.7, -6.2), Vector3(2.6, 7.4, 6.6), concrete_aged, false)
	m.box(alley, Vector3(-45.15, 1.45, -6.2), Vector3(0.14, 2.9, 4.8), shutter, false)

	# Subtle warm back-alley bulkhead light over back door delivery area
	var bulb := m.emissive_mat("alley_bulb", Color("fff2cc"), Color("ffca78"), 3.2, m.lamp_bulb_materials)
	m.box(alley, Vector3(5.15, 2.85, cfg.unit_back_z - 0.14), Vector3(0.24, 0.14, 0.12), bulb, false)
	m.add_omni(alley, Vector3(5.15, 2.75, cfg.unit_back_z - 0.55), Color("ffd89a"), 1.35, 8.5, m.street_lights, false)


func _build_alley_dumpster(parent: Node3D, pos: Vector3, rot_y: float, m: Mats, body_mat: Material, lid_mat: Material, metal_mat: Material) -> void:
	var d := Node3D.new()
	d.position = pos
	d.rotation.y = rot_y
	parent.add_child(d)
	m.box(d, Vector3(0.0, 0.56, 0.0), Vector3(1.08, 0.88, 0.72), body_mat, false)
	m.box(d, Vector3(0.0, 1.03, 0.0), Vector3(1.14, 0.08, 0.78), lid_mat, false)
	for wx in [-0.38, 0.38]:
		for wz in [-0.24, 0.24]:
			m.box(d, Vector3(wx, 0.07, wz), Vector3(0.08, 0.14, 0.14), metal_mat, false)


func _st_box_cw(st: SurfaceTool, center: Vector3, size: Vector3, col: Color, include_bottom := false) -> void:
	# Clockwise outward-facing box for Godot 4 SurfaceTool meshes (zero inverted normals!)
	var h := size * 0.5
	var v000 := center + Vector3(-h.x, -h.y, -h.z)
	var v100 := center + Vector3( h.x, -h.y, -h.z)
	var v110 := center + Vector3( h.x,  h.y, -h.z)
	var v010 := center + Vector3(-h.x,  h.y, -h.z)
	var v001 := center + Vector3(-h.x, -h.y,  h.z)
	var v101 := center + Vector3( h.x, -h.y,  h.z)
	var v111 := center + Vector3( h.x,  h.y,  h.z)
	var v011 := center + Vector3(-h.x,  h.y,  h.z)
	var faces := [
		[v001, v011, v111, v101, 1.00], # +Z front
		[v100, v110, v010, v000, 0.84], # -Z back
		[v101, v111, v110, v100, 0.92], # +X right
		[v000, v010, v011, v001, 0.88], # -X left
		[v010, v110, v111, v011, 1.06], # +Y top
	]
	if include_bottom:
		faces.append([v001, v101, v100, v000, 0.68]) # -Y bottom
	for f in faces:
		var shade: float = f[4]
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
		st.add_vertex(f[0]); st.add_vertex(f[1]); st.add_vertex(f[2])
		st.add_vertex(f[0]); st.add_vertex(f[2]); st.add_vertex(f[3])


func _st_box_rot_cw(st: SurfaceTool, center: Vector3, size: Vector3, rot_y: float, col: Color, include_bottom := false) -> void:
	if absf(rot_y) < 0.001:
		_st_box_cw(st, center, size, col, include_bottom)
		return
	var h := size * 0.5
	var b := Basis(Vector3.UP, rot_y)
	var v000 := center + b * Vector3(-h.x, -h.y, -h.z)
	var v100 := center + b * Vector3( h.x, -h.y, -h.z)
	var v110 := center + b * Vector3( h.x,  h.y, -h.z)
	var v010 := center + b * Vector3(-h.x,  h.y, -h.z)
	var v001 := center + b * Vector3(-h.x, -h.y,  h.z)
	var v101 := center + b * Vector3( h.x, -h.y,  h.z)
	var v111 := center + b * Vector3( h.x,  h.y,  h.z)
	var v011 := center + b * Vector3(-h.x,  h.y,  h.z)
	var faces := [
		[v001, v011, v111, v101, 1.00],
		[v100, v110, v010, v000, 0.84],
		[v101, v111, v110, v100, 0.92],
		[v000, v010, v011, v001, 0.88],
		[v010, v110, v111, v011, 1.06],
	]
	if include_bottom:
		faces.append([v001, v101, v100, v000, 0.68])
	for f in faces:
		var shade: float = f[4]
		st.set_color(Color(col.r * shade, col.g * shade, col.b * shade, 1.0))
		st.add_vertex(f[0]); st.add_vertex(f[1]); st.add_vertex(f[2])
		st.add_vertex(f[0]); st.add_vertex(f[2]); st.add_vertex(f[3])


func _append_shophouse_row(
	st_solid: SurfaceTool,
	st_glow: SurfaceTool,
	start_pos: Vector3,
	axis_dir: Vector3,
	face_normal: Vector3,
	count: int,
	unit_w: float,
	depth: float,
	height: float,
	seed_offset: int
) -> void:
	# Batches a continuous row of Malaysian shophouse units (solid facade, terracotta roof eave,
	# dark ground-floor shutters/shopfronts, fascia signboard frame, upper windows, lit glow bands)
	# into just 2 shared SurfaceTools for minimal draw calls.
	var wall_palette := [
		Color("d6d8d4"), Color("e2dccb"), Color("cdd2d4"),
		Color("dfd6c3"), Color("cfd4ce"), Color("e6e0d2"),
	]
	var sign_palette := [
		Color("1f5d3c"), Color("1e4f8a"), Color("9e3228"),
		Color("c67d22"), Color("2a6668"), Color("823850"),
	]
	var roof_col := Color("8b4536")
	var dark_col := Color("252a2c")
	var shutter_col := Color("6e7478")
	var win_dark := Color("3b4852")
	var trim_col := Color("c2c6c8")

	var rot_y := atan2(face_normal.x, face_normal.z)
	var b := Basis(Vector3.UP, rot_y)

	for i in range(count):
		var c_base := start_pos + axis_dir * ((float(i) + 0.5) * unit_w)
		var wall_col: Color = wall_palette[(i + seed_offset) % wall_palette.size()]
		var sign_col: Color = sign_palette[(i * 3 + seed_offset) % sign_palette.size()]
		# Solid building body (overlaps adjacent units by 0.08m so zero cracks ever appear)
		var body_center := c_base - face_normal * (depth * 0.5) + Vector3(0.0, height * 0.5, 0.0)
		_st_box_rot_cw(st_solid, body_center, Vector3(unit_w + 0.08, height, depth), rot_y, wall_col)
		# Party wall pilaster + horizontal cornice ledges
		_st_box_rot_cw(st_solid, c_base + b * Vector3(-unit_w * 0.48, height * 0.5, 0.08), Vector3(0.32, height + 0.15, 0.28), rot_y, trim_col)
		_st_box_rot_cw(st_solid, c_base + b * Vector3(0.0, height + 0.12, -0.55), Vector3(unit_w + 0.08, 0.24, 2.2), rot_y, roof_col)
		_st_box_rot_cw(st_solid, c_base + b * Vector3(0.0, 3.35, 0.10), Vector3(unit_w + 0.06, 0.22, 0.34), rot_y, trim_col)
		# Ground-floor shopfront opening / shutter
		_st_box_rot_cw(st_solid, c_base + b * Vector3(0.0, 1.55, 0.04), Vector3(unit_w - 0.55, 3.05, 0.14), rot_y, shutter_col if (i + seed_offset) % 3 == 0 else dark_col)
		# Fascia signboard box + glowing sign panel
		_st_box_rot_cw(st_solid, c_base + b * Vector3(0.0, 3.85, 0.16), Vector3(unit_w - 0.38, 0.86, 0.20), rot_y, dark_col)
		_st_box_rot_cw(st_glow, c_base + b * Vector3(0.0, 3.85, 0.28), Vector3(unit_w - 0.52, 0.72, 0.04), rot_y, sign_col.lightened(0.28))
		# Upper-floor windows (1 or 2 floors depending on height)
		var upper_floors := 2 if height >= 9.5 else 1
		for fl in range(upper_floors):
			var wy := 5.65 + fl * 3.15
			for dx in [-unit_w * 0.24, unit_w * 0.24]:
				_st_box_rot_cw(st_solid, c_base + b * Vector3(dx, wy + 0.68, 0.14), Vector3(1.85, 0.11, 0.34), rot_y, trim_col)
				var lit := ((i * 5 + fl * 3 + seed_offset + (1 if dx > 0.0 else 0)) % 4 == 0)
				if lit:
					_st_box_rot_cw(st_glow, c_base + b * Vector3(dx, wy, 0.06), Vector3(1.65, 1.18, 0.06), rot_y, Color("ffd996"))
				else:
					_st_box_rot_cw(st_solid, c_base + b * Vector3(dx, wy, 0.06), Vector3(1.65, 1.18, 0.06), rot_y, win_dark)


func _build_street_extensions_and_closures(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Closes EVERY street vista so no player position ever sees an open road edge or empty horizon:
	# 1. Continuous shophouse extensions on West Main, East Main, North Side, and South Side legs
	#    (South Side leg leaves x=8.5..21.0 open road so hero corner camera at (13.2,1.85,19.6) stays 100% unobstructed!)
	# 2. Elevated Malaysian LRT Viaduct crossing East-West over North Side Street (z=-56)
	# 3. Four T-junction 3-storey commercial blocks + rooftop billboards at x=+-62 and z=+-66.
	var ext := Node3D.new()
	ext.name = "StreetClosures"
	parent.add_child(ext)

	var st_solid := SurfaceTool.new()
	st_solid.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_glow := SurfaceTool.new()
	st_glow.begin(Mesh.PRIMITIVE_TRIANGLES)

	var z_main_opp: float = cfg.main_kerb_z + cfg.main_street_width + 2.4
	var x_side_opp: float = cfg.side_kerb_x + cfg.side_street_width + 2.3

	# Wrap the T junctions with a second staggered layer of low-rise blocks.
	# All four runs join beyond the bends and extend below the asphalt.
	for side in [-1.0, 1.0]:
		_st_box_cw(st_solid, Vector3(side * 73, 5, 0), Vector3(4, 11, 155), Color("b6b8b2"))
		_st_box_cw(st_solid, Vector3(0, 5, side * 76), Vector3(148, 11, 4), Color("c8c2b6"))

	# --- A. Continuous shophouse row extensions along all 4 street legs ---
	# 1. West Main Street North (continuing NeighbourRow from x=-36.0 to -54.0, facing +Z)
	_append_shophouse_row(st_solid, st_glow, Vector3(-36.0, 0.0, cfg.unit_front_z), Vector3(-1, 0, 0), Vector3(0, 0, 1), 3, 6.0, 9.6, 7.4, 1)
	# Extend five-foot-way overhang slab along West Main North extension
	_st_box_cw(st_solid, Vector3(-45.0, cfg.ground_floor_height + 0.08, (cfg.unit_back_z + cfg.five_foot_front_z) * 0.5), Vector3(18.2, 0.22, cfg.five_foot_front_z - cfg.unit_back_z), Color("c4c8cb"), true)
	# 2. West Main Street South (continuing AcrossMainStreetRow West from x=-27.5 to -54.5, facing -Z)
	_append_shophouse_row(st_solid, st_glow, Vector3(-27.5, 0.0, z_main_opp), Vector3(-1, 0, 0), Vector3(0, 0, -1), 5, 5.4, 7.4, 7.5, 7)
	# 3. East Main Street North (continuing from x=45.0 to 57.0, facing +Z)
	_append_shophouse_row(st_solid, st_glow, Vector3(45.0, 0.0, 5.7), Vector3(1, 0, 0), Vector3(0, 0, 1), 2, 6.0, 7.4, 7.4, 13)
	# 4. East Main Street South (continuing from x=45.0 to 57.0, facing -Z)
	_append_shophouse_row(st_solid, st_glow, Vector3(45.0, 0.0, z_main_opp), Vector3(1, 0, 0), Vector3(0, 0, -1), 2, 6.0, 7.4, 7.4, 19)
	# 5. North Side Street West (continuing SideStreetContinuation from z=-33.2 to -57.2, facing +X)
	_append_shophouse_row(st_solid, st_glow, Vector3(cfg.unit_max_x + 2.1, 0.0, -33.2), Vector3(0, 0, -1), Vector3(1, 0, 0), 4, 6.0, 9.2, 7.4, 23)
	# 6. North Side Street East (continuing AcrossSideStreetRow from z=-36.7 to -60.7, facing -X)
	_append_shophouse_row(st_solid, st_glow, Vector3(x_side_opp, 0.0, -36.7), Vector3(0, 0, -1), Vector3(-1, 0, 0), 4, 6.0, 7.4, 7.4, 29)
	# 7. South Side Street Leg — West side (z=+26.3 to +56.3, x=1.5..8.5, facing +X — clear of corner camera!)
	_append_shophouse_row(st_solid, st_glow, Vector3(8.5, 0.0, 26.3), Vector3(0, 0, 1), Vector3(1, 0, 0), 5, 6.0, 7.4, 7.5, 31)
	# 8. South Side Street Leg — East side (z=+26.3 to +56.3, x=21.0..28.4, facing -X)
	_append_shophouse_row(st_solid, st_glow, Vector3(x_side_opp, 0.0, 26.3), Vector3(0, 0, 1), Vector3(-1, 0, 0), 5, 6.0, 7.4, 7.5, 37)

	# --- B. Elevated Malaysian LRT Viaduct crossing East-West over North Side Street (z = -56.0) ---
	var via_z := -56.0
	var via_conc := Color("b8bec2")
	var via_dark := Color("767e84")
	var via_teal := Color("1f7666")
	# Box-girder deck + underside + acoustic side parapet walls (spanning x = -48 .. +68)
	_st_box_cw(st_solid, Vector3(10.0, 6.85, via_z), Vector3(116.0, 1.35, 7.4), via_conc, true)
	_st_box_cw(st_solid, Vector3(10.0, 7.95, via_z + 3.65), Vector3(116.0, 1.15, 0.36), via_conc, true)
	_st_box_cw(st_solid, Vector3(10.0, 7.95, via_z - 3.65), Vector3(116.0, 1.15, 0.36), via_conc, true)
	# RapidKL-style green/teal transit stripe along viaduct parapet
	_st_box_cw(st_solid, Vector3(10.0, 7.98, via_z + 3.85), Vector3(116.0, 0.34, 0.06), via_teal)
	# Sculpted concrete T-piers straddling the side street cleanly (cars drive between x=9.2 and x=21.2!)
	for px in [-24.0, -7.0, 8.8, 21.6, 38.0, 54.0]:
		_st_box_cw(st_solid, Vector3(px, 3.0, via_z), Vector3(1.55, 6.4, 2.2), via_dark)
		_st_box_cw(st_solid, Vector3(px, 6.05, via_z), Vector3(2.4, 0.72, 6.6), via_conc, true)
	# Overhead green directional gantry signboard facing south (+Z) on viaduct
	_st_box_cw(st_solid, Vector3(15.1, 8.65, via_z + 4.10), Vector3(9.4, 1.85, 0.22), Color("165e3a"))
	_st_box_cw(st_glow, Vector3(15.1, 8.65, via_z + 4.24), Vector3(8.6, 1.25, 0.05), Color("d6f4e2"))
	# Viaduct track-level lamp posts
	for lx in [-12.0, 2.0, 15.1, 28.0, 42.0]:
		_st_box_cw(st_solid, Vector3(lx, 10.2, via_z), Vector3(0.16, 3.6, 0.16), Color("586066"))
		_st_box_cw(st_glow, Vector3(lx, 11.9, via_z + 0.65), Vector3(0.55, 0.10, 0.22), Color("ffdf9c"))

	# --- C. Four 3-storey T-Junction closing blocks + rooftop billboards (100% sealing all 4 street ends!) ---
	# 1. North T-junction behind LRT viaduct (z = -67.0, facing +Z, x = -40 .. +68)
	_append_shophouse_row(st_solid, st_glow, Vector3(-40.0, 0.0, -67.0), Vector3(1, 0, 0), Vector3(0, 0, 1), 18, 6.0, 8.5, 11.4, 41)
	# 2. South T-junction closing South Side Street leg (z = +65.0, facing -Z, x = -34 .. +62)
	_append_shophouse_row(st_solid, st_glow, Vector3(-34.0, 0.0, 65.0), Vector3(1, 0, 0), Vector3(0, 0, -1), 16, 6.0, 8.5, 11.4, 53)
	_add_rooftop_billboard(st_solid, st_glow, Vector3(15.1, 11.4, 65.5), 0.0, 11.5, 3.6, Color("1f6850"), Color("ffe8a6"))
	# 3. West T-junction closing West Main Street & service lane (x = -63.0, facing +X, z = -26 .. +46)
	_append_shophouse_row(st_solid, st_glow, Vector3(-63.0, 0.0, -26.0), Vector3(0, 0, 1), Vector3(1, 0, 0), 12, 6.0, 8.5, 11.4, 61)
	_add_rooftop_billboard(st_solid, st_glow, Vector3(-63.5, 11.4, 12.5), PI * 0.5, 10.5, 3.4, Color("205082"), Color("d4eeff"))
	# 4. East T-junction closing East Main Street (x = +63.0, facing -X, z = -26 .. +46)
	_append_shophouse_row(st_solid, st_glow, Vector3(63.0, 0.0, -26.0), Vector3(0, 0, 1), Vector3(-1, 0, 0), 12, 6.0, 8.5, 11.4, 71)
	_add_rooftop_billboard(st_solid, st_glow, Vector3(63.5, 11.4, 12.5), -PI * 0.5, 10.5, 3.4, Color("8a342a"), Color("ffe4b5"))

	st_solid.generate_normals()
	var solid_mat := m.solid_mat("distant_shophouse_solid", Color.WHITE, 0.04, 0.88)
	solid_mat.vertex_color_use_as_albedo = true
	m.part(ext, st_solid.commit(), Vector3.ZERO, solid_mat, false)

	st_glow.generate_normals()
	var glow_mat := m.emissive_mat("distant_shophouse_glow", Color.WHITE, Color.WHITE, 0.62, m.window_glow_materials)
	glow_mat.vertex_color_use_as_albedo = true
	glow_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.part(ext, st_glow.commit(), Vector3.ZERO, glow_mat, false)


func _add_rooftop_billboard(
	st_solid: SurfaceTool,
	st_glow: SurfaceTool,
	base_pos: Vector3,
	rot_y: float,
	w: float,
	h: float,
	frame_col: Color,
	face_col: Color
) -> void:
	var b := Basis(Vector3.UP, rot_y)
	var steel := Color("4a5054")
	for sx in [-w * 0.36, 0.0, w * 0.36]:
		_st_box_rot_cw(st_solid, base_pos + b * Vector3(sx, 0.9, 0.0), Vector3(0.22, 1.8, 0.22), rot_y, steel)
	_st_box_rot_cw(st_solid, base_pos + b * Vector3(0.0, 1.8 + h * 0.5, 0.0), Vector3(w, h, 0.34), rot_y, frame_col)
	_st_box_rot_cw(st_glow, base_pos + b * Vector3(0.0, 1.8 + h * 0.5, 0.20), Vector3(w - 0.55, h - 0.55, 0.06), rot_y, face_col)
	_st_box_rot_cw(st_glow, base_pos + b * Vector3(0.0, 1.8 + h * 0.5, -0.20), Vector3(w - 0.55, h - 0.55, 0.06), rot_y, face_col)


func _build_distant_apartments(parent: Node3D, m: Mats, _cfg: Dictionary) -> void:
	# Full 360-degree two-ring Malaysian mid-rise apartment skyline (PPR & walk-up flats)
	# + batched low-poly tropical background tree belt.
	# Baked into just 3 draw calls total (skyline solid, skyline lit windows, background trees)
	# plus 1 visibility-ranged rooftop/balcony detail mesh -> keeps >= 120 fps effortlessly!
	var bg := Node3D.new()
	bg.name = "DistantSkyline"
	parent.add_child(bg)

	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_detail := SurfaceTool.new()
	st_detail.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_lit := SurfaceTool.new()
	st_lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_trees := SurfaceTool.new()
	st_trees.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tints := [
		Color("c6ccd4"), Color("d4cec0"), Color("bcc4cf"),
		Color("c8d0ca"), Color("d6c9bc"), Color("b6c0cc"),
	]
	var trim_tints := [
		Color("949ea8"), Color("a49c8e"), Color("8894a2"),
		Color("8da094"), Color("a49082"), Color("7f8d9c"),
	]
	var win_dark := Color("55616e")
	var lit_colors := [Color("ffde9e"), Color("ffd082"), Color("fff0c8"), Color("d2eaff")]

	# Inner ring (r ~ 50..85m) + Outer skyline ring (r ~ 86..126m) covering EVERY azimuth 0..360 deg!
	var blocks := [
		# --- North sector (-Z) ---
		{"pos": Vector3(-34.0, 0.0, -82.0), "size": Vector3(22.0, 22.0, 12.0), "yaw": 0.05},
		{"pos": Vector3(-8.0,  0.0, -90.0), "size": Vector3(22.0, 26.0, 12.0), "yaw": 0.0},
		{"pos": Vector3(17.5,  0.0, -88.0), "size": Vector3(20.0, 24.0, 11.0), "yaw": -0.04},
		{"pos": Vector3(41.0,  0.0, -82.0), "size": Vector3(22.0, 20.0, 12.0), "yaw": 0.06},
		{"pos": Vector3(66.0,  0.0, -76.0), "size": Vector3(22.0, 23.0, 12.0), "yaw": -0.35},
		{"pos": Vector3(-56.0, 0.0, -72.0), "size": Vector3(22.0, 21.0, 12.0), "yaw": 0.35},
		# Outer north skyline
		{"pos": Vector3(-22.0, 0.0, -112.0), "size": Vector3(28.0, 32.0, 14.0), "yaw": 0.0},
		{"pos": Vector3(8.0,   0.0, -116.0), "size": Vector3(28.0, 35.0, 14.0), "yaw": 0.03},
		{"pos": Vector3(38.0,  0.0, -110.0), "size": Vector3(28.0, 30.0, 14.0), "yaw": -0.04},
		{"pos": Vector3(-54.0, 0.0, -104.0), "size": Vector3(26.0, 29.0, 14.0), "yaw": 0.18},
		{"pos": Vector3(70.0,  0.0, -100.0), "size": Vector3(26.0, 31.0, 14.0), "yaw": -0.22},

		# --- East sector (+X) ---
		{"pos": Vector3(78.0,  0.0, -48.0), "size": Vector3(22.0, 22.0, 12.0), "yaw": -PI * 0.5 + 0.06},
		{"pos": Vector3(80.0,  0.0, -20.0), "size": Vector3(24.0, 25.0, 12.0), "yaw": -PI * 0.5},
		{"pos": Vector3(80.0,  0.0,  10.0), "size": Vector3(24.0, 23.0, 12.0), "yaw": -PI * 0.5 - 0.04},
		{"pos": Vector3(78.0,  0.0,  38.0), "size": Vector3(22.0, 21.0, 12.0), "yaw": -PI * 0.5 + 0.05},
		{"pos": Vector3(68.0,  0.0,  64.0), "size": Vector3(22.0, 22.0, 12.0), "yaw": -PI * 0.25},
		# Outer east skyline
		{"pos": Vector3(106.0, 0.0, -56.0), "size": Vector3(28.0, 31.0, 14.0), "yaw": -PI * 0.5},
		{"pos": Vector3(108.0, 0.0, -24.0), "size": Vector3(30.0, 34.0, 14.0), "yaw": -PI * 0.5},
		{"pos": Vector3(108.0, 0.0,  12.0), "size": Vector3(30.0, 32.0, 14.0), "yaw": -PI * 0.5},
		{"pos": Vector3(104.0, 0.0,  46.0), "size": Vector3(28.0, 29.0, 14.0), "yaw": -PI * 0.5},
		{"pos": Vector3(92.0,  0.0,  78.0), "size": Vector3(28.0, 30.0, 14.0), "yaw": -PI * 0.30},

		# --- South sector (+Z) ---
		{"pos": Vector3(44.0,  0.0,  82.0), "size": Vector3(24.0, 24.0, 12.0), "yaw": PI - 0.05},
		{"pos": Vector3(15.0,  0.0,  84.0), "size": Vector3(24.0, 26.0, 12.0), "yaw": PI},
		{"pos": Vector3(-14.0, 0.0,  82.0), "size": Vector3(24.0, 22.0, 12.0), "yaw": PI + 0.04},
		{"pos": Vector3(-44.0, 0.0,  78.0), "size": Vector3(22.0, 21.0, 12.0), "yaw": PI + 0.12},
		{"pos": Vector3(-68.0, 0.0,  62.0), "size": Vector3(22.0, 22.0, 12.0), "yaw": PI * 0.72},
		# Outer south skyline
		{"pos": Vector3(58.0,  0.0, 108.0), "size": Vector3(28.0, 32.0, 14.0), "yaw": PI},
		{"pos": Vector3(26.0,  0.0, 112.0), "size": Vector3(30.0, 35.0, 14.0), "yaw": PI},
		{"pos": Vector3(-8.0,  0.0, 110.0), "size": Vector3(30.0, 31.0, 14.0), "yaw": PI},
		{"pos": Vector3(-42.0, 0.0, 106.0), "size": Vector3(28.0, 30.0, 14.0), "yaw": PI},
		{"pos": Vector3(-76.0, 0.0,  90.0), "size": Vector3(28.0, 29.0, 14.0), "yaw": PI * 0.75},

		# --- West sector (-X) ---
		{"pos": Vector3(-80.0, 0.0,  36.0), "size": Vector3(24.0, 23.0, 12.0), "yaw": PI * 0.5 - 0.05},
		{"pos": Vector3(-82.0, 0.0,   8.0), "size": Vector3(24.0, 26.0, 12.0), "yaw": PI * 0.5},
		{"pos": Vector3(-80.0, 0.0, -20.0), "size": Vector3(24.0, 24.0, 12.0), "yaw": PI * 0.5 + 0.04},
		{"pos": Vector3(-76.0, 0.0, -48.0), "size": Vector3(22.0, 22.0, 12.0), "yaw": PI * 0.5 + 0.10},
		# Outer west skyline
		{"pos": Vector3(-108.0, 0.0,  48.0), "size": Vector3(28.0, 31.0, 14.0), "yaw": PI * 0.5},
		{"pos": Vector3(-110.0, 0.0,  16.0), "size": Vector3(30.0, 34.0, 14.0), "yaw": PI * 0.5},
		{"pos": Vector3(-110.0, 0.0, -18.0), "size": Vector3(30.0, 33.0, 14.0), "yaw": PI * 0.5},
		{"pos": Vector3(-104.0, 0.0, -52.0), "size": Vector3(28.0, 30.0, 14.0), "yaw": PI * 0.5},

		# --- Mid-depth infill blocks tucked directly behind nearby shophouse quadrants ---
		{"pos": Vector3(-28.0, 0.0, -34.0), "size": Vector3(22.0, 17.5, 11.0), "yaw": 0.04},
		{"pos": Vector3(-42.0, 0.0,  44.0), "size": Vector3(22.0, 18.0, 11.0), "yaw": PI - 0.06},
		{"pos": Vector3(-12.0, 0.0,  44.0), "size": Vector3(20.0, 16.5, 11.0), "yaw": PI + 0.04},
		{"pos": Vector3(44.0,  0.0, -28.0), "size": Vector3(22.0, 18.5, 11.0), "yaw": -PI * 0.5 + 0.05},
		{"pos": Vector3(44.0,  0.0,  44.0), "size": Vector3(22.0, 17.5, 11.0), "yaw": -PI * 0.5 - 0.05},
	]

	for idx in range(blocks.size()):
		var b: Dictionary = blocks[idx]
		var s: Vector3 = b.size
		var yaw: float = b.yaw
		var base_p: Vector3 = b.pos
		var c_pos := Vector3(base_p.x, s.y * 0.5, base_p.z)
		var col: Color = tints[idx % tints.size()]
		var tcol: Color = trim_tints[idx % trim_tints.size()]
		var rot_b := Basis(Vector3.UP, yaw)

		# Main concrete tower mass
		_st_box_rot_cw(st_body, c_pos, s, yaw, col)
		# Roof parapet & lift motor penthouse (detail mesh with visibility range!)
		_st_box_rot_cw(st_detail, c_pos + Vector3(0.0, s.y * 0.5 + 0.45, 0.0), Vector3(s.x + 0.35, 0.9, s.z + 0.35), yaw, tcol)
		_st_box_rot_cw(st_detail, c_pos + rot_b * Vector3(-s.x * 0.16, s.y * 0.5 + 1.85, 0.0), Vector3(4.2, 2.4, 3.8), yaw, tcol)
		# Floor ledges & dark/lit apartment windows on front (+Z) face (facing toward the town center!)
		var floors := int(s.y / 3.0)
		var cols := maxi(4, int(s.x / 3.4))
		var col_step := (s.x - 2.6) / float(maxi(1, cols - 1))
		for fl in range(1, floors):
			var fy := fl * 3.0
			_st_box_rot_cw(st_detail, base_p + rot_b * Vector3(0.0, fy - 0.55, s.z * 0.5 + 0.16), Vector3(s.x + 0.2, 0.18, 0.32), yaw, tcol)
			for ci in range(cols):
				var wx := -(s.x - 2.6) * 0.5 + float(ci) * col_step
				var h_val := (fl * 13 + ci * 7 + idx * 11) % 11
				if h_val < 3:
					var lcol: Color = lit_colors[(fl + ci + idx) % lit_colors.size()]
					_st_box_rot_cw(st_lit, base_p + rot_b * Vector3(wx, fy + 0.15, s.z * 0.5 + 0.06), Vector3(1.45, 1.02, 0.06), yaw, lcol)
				else:
					_st_box_rot_cw(st_body, base_p + rot_b * Vector3(wx, fy + 0.15, s.z * 0.5 + 0.06), Vector3(1.45, 1.02, 0.06), yaw, win_dark)

	# --- Batched Low-Poly Tropical Background Tree Belt (fills gaps behind shophouses & along T-junctions) ---
	var tree_spots := [
		# Along North LRT viaduct & T-junction
		Vector3(-22.0, 0.0, -50.0), Vector3(-8.0, 0.0, -50.0), Vector3(5.0, 0.0, -61.5),
		Vector3(24.0, 0.0, -61.5), Vector3(36.0, 0.0, -52.0), Vector3(48.0, 0.0, -56.0),
		# Behind West & East Main Street shophouses + T-junctions
		Vector3(-56.5, 0.0, 4.0), Vector3(-56.5, 0.0, 19.5), Vector3(-56.5, 0.0, -14.0),
		Vector3(-42.0, 0.0, -17.0), Vector3(-24.0, 0.0, -18.0), Vector3(-12.0, 0.0, -19.0),
		Vector3(56.5, 0.0, 3.5), Vector3(56.5, 0.0, 21.0), Vector3(56.5, 0.0, -12.0),
		Vector3(34.0, 0.0, -16.0), Vector3(36.0, 0.0, -34.0), Vector3(36.0, 0.0, 32.0),
		# Along South Side Street leg & T-junction
		Vector3(6.0, 0.0, 58.5), Vector3(23.5, 0.0, 58.5), Vector3(-10.0, 0.0, 58.0),
		Vector3(36.0, 0.0, 58.0), Vector3(-26.0, 0.0, 32.0), Vector3(-6.0, 0.0, 32.0),
		# Mid-distance tree clusters around apartment bases
		Vector3(-54.0, 0.0, -34.0), Vector3(-54.0, 0.0, 36.0), Vector3(54.0, 0.0, -36.0),
		Vector3(54.0, 0.0, 36.0), Vector3(0.0, 0.0, -76.0), Vector3(30.0, 0.0, -76.0),
		Vector3(0.0, 0.0, 74.0), Vector3(30.0, 0.0, 74.0),
	]
	var trunk_col := Color("564638")
	var leaf_greens := [Color("345736"), Color("3e643a"), Color("2c4c32"), Color("486e40")]
	for ti in range(tree_spots.size()):
		var tp: Vector3 = tree_spots[ti]
		var sc := 0.92 + float((ti * 17) % 5) * 0.14
		var lcol: Color = leaf_greens[ti % leaf_greens.size()]
		var lcol_hi := lcol.lightened(0.14)
		# Trunk
		_st_box_cw(st_trees, tp + Vector3(0.0, 2.6 * sc, 0.0), Vector3(0.72 * sc, 5.2 * sc, 0.72 * sc), trunk_col)
		# Layered broad Malaysian rain-tree crown (3 overlapping offset masses, zero alpha overdraw!)
		_st_box_cw(st_trees, tp + Vector3(0.0, 6.2 * sc, 0.0), Vector3(6.8 * sc, 3.0 * sc, 6.4 * sc), lcol, true)
		_st_box_cw(st_trees, tp + Vector3(1.6 * sc, 7.6 * sc, -1.1 * sc), Vector3(4.6 * sc, 2.4 * sc, 4.4 * sc), lcol_hi)
		_st_box_cw(st_trees, tp + Vector3(-1.5 * sc, 7.2 * sc, 1.2 * sc), Vector3(4.4 * sc, 2.2 * sc, 4.5 * sc), lcol.darkened(0.08))

	st_body.generate_normals()
	var body_mat := m.solid_mat("distant_skyline_body", Color.WHITE, 0.0, 0.94)
	body_mat.vertex_color_use_as_albedo = true
	m.part(bg, st_body.commit(), Vector3.ZERO, body_mat, false)

	st_detail.generate_normals()
	var detail_mi := m.part(bg, st_detail.commit(), Vector3.ZERO, body_mat, false)
	detail_mi.visibility_range_end = 135.0
	detail_mi.visibility_range_end_margin = 15.0

	st_lit.generate_normals()
	var lit_mat := m.emissive_mat("distant_skyline_lit", Color.WHITE, Color("ffcf80"), 0.58, m.window_glow_materials)
	lit_mat.vertex_color_use_as_albedo = true
	lit_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.part(bg, st_lit.commit(), Vector3.ZERO, lit_mat, false)

	st_trees.generate_normals()
	var tree_mat := m.solid_mat("distant_tree_belt", Color.WHITE, 0.0, 0.92)
	tree_mat.vertex_color_use_as_albedo = true
	var tree_mi := m.part(bg, st_trees.commit(), Vector3.ZERO, tree_mat, false)
	tree_mi.visibility_range_end = 155.0
	tree_mi.visibility_range_end_margin = 15.0
