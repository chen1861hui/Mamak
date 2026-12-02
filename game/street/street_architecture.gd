extends RefCounted

const Mats = preload("res://street/street_materials.gd")


func build_all(root: Node3D, m: Mats, cfg: Dictionary) -> void:
	var arch := Node3D.new()
	arch.name = "Architecture"
	root.add_child(arch)

	_build_mamak_unit(arch, m, cfg)
	_build_neighbour_row(arch, m, cfg)
	_build_across_side_street_row(arch, m, cfg)
	_build_across_main_street_row(arch, m, cfg)
	_build_distant_apartments(arch, m, cfg)


func _build_mamak_unit(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var unit := Node3D.new()
	unit.name = "KedaiMamakUnit"
	parent.add_child(unit)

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
	var col_sp_f: float = cfg.column_spacing_front
	var col_sp_s: float = cfg.column_spacing_side
	var awn_d: float = cfg.awning_depth

	# Materials
	var tile_mat := m.pbr_mat(
		"interior_tile",
		"interior_tile_albedo.png",
		"interior_tile_normal.png",
		"",
		Color.WHITE,
		0.02,
		0.36,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.7
	)
	var placeholder_wall := m.pbr_mat(
		"placeholder_wall",
		"",
		"plaster_normal.png",
		"",
		Color("ddd8c8"),
		0.0,
		0.86,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.35
	)
	var cream_ext := m.pbr_mat(
		"plaster_cream",
		"plaster_cream_albedo.png",
		"plaster_normal.png",
		"plaster_rough.png",
		Color.WHITE,
		0.0,
		0.82,
		Vector3(0.28, 0.28, 0.28),
		true,
		0.75
	)
	var green_ext := m.pbr_mat(
		"plaster_green",
		"plaster_green_albedo.png",
		"plaster_normal.png",
		"",
		Color.WHITE,
		0.0,
		0.76,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.65
	)
	var green_dark := m.solid_mat("mamak_green_dark", Color("15482e"), 0.15, 0.45)
	var ceiling_mat := m.solid_mat("interior_ceiling", Color("ece9df"), 0.0, 0.88)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var plinth_mat := m.solid_mat("col_plinth", Color("214b33"), 0.0, 0.85)
	var back_door_mat := m.solid_mat("back_door", Color("c9c5b8"), 0.08, 0.62)

	# 1. EMPTY GROUND-FLOOR INTERIOR: floor slab (+8mm above exterior paving to prevent z-fighting), back wall, left wall, ceiling
	m.box(unit, Vector3(cx, -0.052, cz), Vector3(uw + 0.1, 0.12, ud + 0.1), tile_mat, false)
	# Back wall (z = z0) — neutral placeholder
	m.box(unit, Vector3(cx, gf_h * 0.5, z0 - 0.12), Vector3(uw + 0.2, gf_h, 0.24), placeholder_wall)
	# Subtle back service door frame outline near x = 3.5 (matches plan, keeps interior empty)
	m.box(unit, Vector3(3.55, 1.12, z0 + 0.01), Vector3(1.12, 2.24, 0.05), back_door_mat)
	m.box(unit, Vector3(3.55, 1.12, z0 + 0.025), Vector3(0.98, 2.12, 0.03), placeholder_wall)
	# Left party wall (x = x0) — neutral placeholder
	m.box(unit, Vector3(x0 - 0.12, gf_h * 0.5, cz), Vector3(0.24, gf_h, ud), placeholder_wall)
	# Ground floor ceiling slab + structural beams
	m.box(unit, Vector3(cx, gf_h + 0.12, cz), Vector3(uw + 0.2, 0.24, ud + 0.2), ceiling_mat)
	# Exposed front & side concrete header beams just beneath ceiling
	m.box(unit, Vector3(cx, gf_h - 0.14, z1), Vector3(uw, 0.28, 0.38), cream_ext)
	m.box(unit, Vector3(x1, gf_h - 0.14, cz), Vector3(0.38, 0.28, ud), cream_ext)

	# Interior fluorescent ceiling lights + ceiling fans (mounted high on ceiling, floor stays 100% empty)
	var tube_mat := m.emissive_mat("mamak_tube", Color("fffef6"), Color("fff5dc"), 2.4, m.tube_bulb_materials)
	var tube_xs := [x0 + 2.2, cx, x1 - 2.2]
	var tube_zs := [z0 + 2.2, z0 + 5.2, z1 - 1.25]
	for tx in tube_xs:
		for tz in tube_zs:
			m.box(unit, Vector3(tx, gf_h - 0.03, tz), Vector3(1.26, 0.05, 0.14), steel_mat, false)
			m.box(unit, Vector3(tx, gf_h - 0.068, tz - 0.032), Vector3(1.20, 0.028, 0.028), tube_mat, false)
			m.box(unit, Vector3(tx, gf_h - 0.068, tz + 0.032), Vector3(1.20, 0.028, 0.028), tube_mat, false)
	# Key interior OmniLights (clean warm-white glow spilling out onto five-foot way!)
	m.add_omni(unit, Vector3(cx - 2.6, gf_h - 0.45, cz + 1.4), Color("fff1d8"), 2.35, 11.5, m.interior_lights, false)
	m.add_omni(unit, Vector3(cx + 2.6, gf_h - 0.45, cz + 1.4), Color("fff1d8"), 2.55, 12.0, m.interior_lights, true)
	m.add_omni(unit, Vector3(cx, gf_h - 0.45, z0 + 2.1), Color("fff0d4"), 1.85, 9.5, m.interior_lights, false)

	# Ceiling fans (4 fans in dining bay ceiling, matching photo ceiling silhouette)
	for fx in [cx - 2.6, cx + 2.6]:
		for fz in [z0 + 3.4, z1 - 2.1]:
			_build_ceiling_fan(unit, Vector3(fx, gf_h, fz), m, dark_metal)

	# 2. GROUND-FLOOR SQUARE COLUMNS (Green bottom band + Cream upper shaft)
	var front_xs := _sample_line(x0, x1, col_sp_f)
	for i in range(front_xs.size()):
		var px: float = front_xs[i]
		var is_corner := (i == front_xs.size() - 1)
		var col_w := 0.56 if is_corner else 0.40
		_build_mamak_column(unit, Vector3(px, 0.0, z1), col_w, gf_h, m, green_ext, cream_ext, plinth_mat)

	var side_zs := _sample_line(z0, z1, col_sp_s)
	for i in range(side_zs.size() - 1): # skip corner already built
		var pz: float = side_zs[i]
		_build_mamak_column(unit, Vector3(x1, 0.0, pz), 0.40, gf_h, m, green_ext, cream_ext, plinth_mat)

	# 3. HERO GREEN FASCIA SIGNBOARDS (Backlit acrylic lightbox wrapping corner!)
	var fas_y := gf_h + fas_h * 0.5 - 0.04
	var fas_proj := 0.24
	# Main structural green lightbox housing
	m.box(unit, Vector3(cx + fas_proj * 0.5, fas_y, z1 + fas_proj * 0.5), Vector3(uw + fas_proj + 0.16, fas_h + 0.04, 0.32), green_dark)
	m.box(unit, Vector3(x1 + fas_proj * 0.5, fas_y, cz + fas_proj * 0.5), Vector3(0.32, fas_h + 0.04, ud + fas_proj + 0.16), green_dark)
	# Crisp metallic top/bottom trim molding on fascia
	m.box(unit, Vector3(cx + fas_proj * 0.5, fas_y + fas_h * 0.5 + 0.03, z1 + fas_proj + 0.04), Vector3(uw + fas_proj + 0.24, 0.05, 0.36), green_ext)
	m.box(unit, Vector3(x1 + fas_proj + 0.04, fas_y + fas_h * 0.5 + 0.03, cz + fas_proj * 0.5), Vector3(0.36, 0.05, ud + fas_proj + 0.24), green_ext)

	# Front backlit face: "KEDAI MAMAK | BUKA 24 JAM"
	var front_sign_mat := m.sign_mat("sign_kedai_mamak_front.png", 0.78)
	var front_q := m.quad(unit, Vector3(cx + fas_proj * 0.5, fas_y, z1 + fas_proj + 0.165), Vector2(uw + fas_proj + 0.14, fas_h), front_sign_mat, false)
	front_q.rotation.y = 0.0

	# Side backlit face: "ROTI CANAI | TEH TARIK"
	var side_sign_mat := m.sign_mat("sign_kedai_mamak_side.png", 0.78)
	var side_q := m.quad(unit, Vector3(x1 + fas_proj + 0.165, fas_y, cz + fas_proj * 0.5), Vector2(ud + fas_proj + 0.14, fas_h), side_sign_mat, false)
	side_q.rotation.y = PI * 0.5

	# Subtle corner edge cap strip so front and side signs join with a crisp miter
	m.box(unit, Vector3(x1 + fas_proj + 0.15, fas_y, z1 + fas_proj + 0.15), Vector3(0.05, fas_h + 0.05, 0.05), green_dark)
	# Gentle warm-white fascia spillover onto corner five-foot way & zebra crossing at night
	m.add_omni(unit, Vector3(cx + 1.2, gf_h - 0.15, z1 + 1.35), Color("fff0d0"), 1.35, 9.5, m.shop_lights, false)
	m.add_omni(unit, Vector3(x1 + 1.35, gf_h - 0.15, z1 + 1.35), Color("ffedd0"), 1.45, 10.5, m.shop_lights, false)

	# 4. UPPER FLOOR (2nd Storey: cream plaster + green structural pilasters + parapet + windows + AC units)
	var uf_base := gf_h + fas_h - 0.02
	var uf_cy := uf_base + uf_h * 0.5
	var uf_top := uf_base + uf_h

	# Main upper floor box core (cream exterior plaster)
	m.box(unit, Vector3(cx, uf_cy, cz), Vector3(uw + 0.1, uf_h, ud + 0.1), cream_ext)

	# Green upper cornice band & stepped parapet (iconic Malaysian corner shophouse crown!)
	var band_h := 0.52
	m.box(unit, Vector3(cx, uf_top - band_h * 0.5, z1 + 0.06), Vector3(uw + 0.24, band_h, 0.22), green_ext)
	m.box(unit, Vector3(x1 + 0.06, uf_top - band_h * 0.5, cz), Vector3(0.22, band_h, ud + 0.24), green_ext)
	# Parapet stepped coping cap with drip ledge
	m.box(unit, Vector3(cx, uf_top + 0.16, z1 + 0.08), Vector3(uw + 0.36, 0.22, 0.34), green_ext)
	m.box(unit, Vector3(x1 + 0.08, uf_top + 0.16, cz), Vector3(0.34, 0.22, ud + 0.36), green_ext)
	# Raised corner parapet block (matches the slightly stepped corner crown in the concept photo!)
	m.box(unit, Vector3(x1 + 0.05, uf_top + 0.24, z1 + 0.05), Vector3(0.76, 0.36, 0.76), green_ext)
	# Flat roof slab hidden behind parapet
	m.box(unit, Vector3(cx, uf_top - 0.08, cz), Vector3(uw - 0.2, 0.16, ud - 0.2), m.solid_mat("roof_conc", Color("666967"), 0.0, 0.92))

	# Green vertical pilasters on upper floor (hero corner pilaster + intermediate framing ribs)
	m.box(unit, Vector3(x1 + 0.04, uf_cy, z1 + 0.04), Vector3(0.66, uf_h + 0.1, 0.66), green_ext)
	m.box(unit, Vector3(x0 + 0.14, uf_cy, z1 + 0.05), Vector3(0.34, uf_h, 0.22), green_ext)
	m.box(unit, Vector3(cx, uf_cy, z1 + 0.05), Vector3(0.30, uf_h, 0.20), green_ext)
	# Side pilasters
	for spz in [z0 + 0.18, z0 + ud * 0.34, z0 + ud * 0.67]:
		m.box(unit, Vector3(x1 + 0.05, uf_cy, spz), Vector3(0.20, uf_h, 0.28), green_ext)
	# Green sill belt right above fascia
	m.box(unit, Vector3(cx, uf_base + 0.12, z1 + 0.07), Vector3(uw + 0.22, 0.20, 0.20), green_ext)
	m.box(unit, Vector3(x1 + 0.07, uf_base + 0.12, cz), Vector3(0.20, 0.20, ud + 0.22), green_ext)

	# Upper-floor recessed louvre windows with concrete sun-shades & steel security grilles!
	var win_y := uf_base + 1.62
	# Front: 2 wide 3-bay windows
	_build_louvre_window(unit, Vector3(x0 + uw * 0.27, win_y, z1 + 0.05), 4.35, 1.48, 0.0, m, cream_ext, steel_mat, dark_metal, false)
	_build_louvre_window(unit, Vector3(x0 + uw * 0.72, win_y, z1 + 0.05), 4.35, 1.48, 0.0, m, cream_ext, steel_mat, dark_metal, true)
	# Side: 3 windows along side street
	_build_louvre_window(unit, Vector3(x1 + 0.05, win_y, z1 - 1.68), 2.25, 1.44, PI * 0.5, m, cream_ext, steel_mat, dark_metal, true)
	_build_louvre_window(unit, Vector3(x1 + 0.05, win_y, z1 - 4.65), 2.35, 1.44, PI * 0.5, m, cream_ext, steel_mat, dark_metal, false)
	_build_louvre_window(unit, Vector3(x1 + 0.05, win_y, z1 - 7.45), 2.15, 1.44, PI * 0.5, m, cream_ext, steel_mat, dark_metal, false)

	# Wall-mounted AC outdoor condenser units (iconic Malaysian shophouse detail!)
	var ac_y := uf_base + 0.54
	_build_ac_unit(unit, Vector3(x0 + 0.88, ac_y, z1 + 0.24), 0.0, m, steel_mat, dark_metal)
	_build_ac_unit(unit, Vector3(cx + 0.12, ac_y + 0.10, z1 + 0.24), 0.0, m, steel_mat, dark_metal)
	_build_ac_unit(unit, Vector3(x1 - 1.35, ac_y + 0.16, z1 + 0.24), 0.0, m, steel_mat, dark_metal)
	# Side wall AC units
	_build_ac_unit(unit, Vector3(x1 + 0.24, ac_y - 0.04, z1 - 1.45), PI * 0.5, m, steel_mat, dark_metal)
	_build_ac_unit(unit, Vector3(x1 + 0.24, ac_y + 0.04, z1 - 6.85), PI * 0.5, m, steel_mat, dark_metal)

	# Rainwater downpipe at back corner of side wall
	m.cyl(unit, Vector3(x1 + 0.14, (gf_h + uf_h + fas_h) * 0.5, z0 + 0.22), 0.052, gf_h + fas_h + uf_h, green_ext, -1.0, 12)

	# 5. STRIPED GREEN/YELLOW SIDE AWNING along the right (+x) street!
	_build_side_awning(unit, m, cfg, steel_mat)


func _build_mamak_column(
	parent: Node3D,
	base_pos: Vector3,
	width: float,
	height: float,
	m: Mats,
	green_mat: Material,
	cream_mat: Material,
	plinth_mat: Material
) -> void:
	var band_h := 1.38
	var plinth_h := 0.09
	# Dark green base plinth
	m.chamfer_column(parent, base_pos + Vector3(0, plinth_h * 0.5, 0), width + 0.04, width + 0.04, plinth_h, 0.02, plinth_mat)
	# Painted green lower band
	m.chamfer_column(parent, base_pos + Vector3(0, plinth_h + (band_h - plinth_h) * 0.5, 0), width, width, band_h - plinth_h, 0.025, green_mat)
	# Cream upper column shaft
	m.chamfer_column(parent, base_pos + Vector3(0, band_h + (height - band_h) * 0.5, 0), width, width, height - band_h, 0.025, cream_mat)
	# Subtle capital collar at top
	m.box(parent, base_pos + Vector3(0, height - 0.06, 0), Vector3(width + 0.06, 0.12, width + 0.06), cream_mat)


func _build_ceiling_fan(parent: Node3D, ceiling_pos: Vector3, m: Mats, dark_metal: Material) -> void:
	var fan := Node3D.new()
	fan.position = ceiling_pos
	parent.add_child(fan)
	m.cyl(fan, Vector3(0, -0.04, 0), 0.075, 0.08, dark_metal, 0.04, 12, false)
	m.cyl(fan, Vector3(0, -0.24, 0), 0.016, 0.38, dark_metal, -1.0, 8, false)
	m.cyl(fan, Vector3(0, -0.43, 0), 0.11, 0.06, dark_metal, 0.10, 14, false)
	for i in range(4):
		var a := i * PI * 0.5 + 0.35
		var blade := m.box(fan, Vector3(cos(a) * 0.34, -0.43, sin(a) * 0.34), Vector3(0.56, 0.012, 0.11), dark_metal, false)
		blade.rotation.y = -a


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

	# Concrete eyebrow sun-shade above window (protrudes +0.36m in local +Z)
	m.box(wnode, Vector3(0, height * 0.5 + 0.08, 0.18), Vector3(width + 0.28, 0.11, 0.40), wall_mat)
	# Protruding sill ledge below
	m.box(wnode, Vector3(0, -height * 0.5 - 0.05, 0.10), Vector3(width + 0.20, 0.09, 0.24), wall_mat)
	# Side jambs
	for sx in [-1.0, 1.0]:
		m.box(wnode, Vector3(sx * (width * 0.5 + 0.05), 0, 0.07), Vector3(0.10, height + 0.12, 0.16), wall_mat)

	# Recessed louvre glass panel
	var wmat := m.pbr_mat(
		"window_louvre_lit" if warm_lit else "window_louvre_dark",
		"window_louvre_albedo.png",
		"window_louvre_normal.png",
		"",
		Color(1.0, 0.96, 0.88) if warm_lit else Color.WHITE,
		0.15,
		0.22,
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

	# Physical aluminum mullions + dark steel exterior security grille bars!
	var bays := maxi(2, int(roundf(width / 0.72)))
	for b in range(bays + 1):
		var bx := -width * 0.5 + (float(b) / float(bays)) * width
		m.box(wnode, Vector3(bx, 0, 0.045), Vector3(0.036, height, 0.04), frame_mat, false)
	# Horizontal exterior iron security grille bars
	for r in range(1, 6):
		var gy := -height * 0.5 + (float(r) / 6.0) * height
		m.box(wnode, Vector3(0, gy, 0.072), Vector3(width - 0.04, 0.018, 0.018), grille_mat, false)
	# Outer frame perimeter
	m.box(wnode, Vector3(0, height * 0.5 - 0.02, 0.05), Vector3(width, 0.04, 0.05), frame_mat, false)
	m.box(wnode, Vector3(0, -height * 0.5 + 0.02, 0.05), Vector3(width, 0.04, 0.05), frame_mat, false)


func _build_ac_unit(parent: Node3D, pos: Vector3, rot_y: float, m: Mats, steel_mat: Material, dark_metal: Material) -> void:
	var ac := Node3D.new()
	ac.position = pos
	ac.rotation.y = rot_y
	parent.add_child(ac)

	var body_mat := m.solid_mat("ac_body", Color("d8d6ce"), 0.06, 0.55)
	var pipe_mat := m.solid_mat("ac_pipe", Color("cfc9be"), 0.0, 0.72)

	# Main outdoor condenser chassis
	m.box(ac, Vector3(0, 0, 0), Vector3(0.76, 0.54, 0.28), body_mat)
	# Top cap lip
	m.box(ac, Vector3(0, 0.275, 0), Vector3(0.79, 0.025, 0.30), body_mat)
	# Circular recessed fan cavity on front face
	var fan_bg := m.cyl(ac, Vector3(-0.11, 0.0, 0.142), 0.20, 0.018, dark_metal, -1.0, 18, false)
	fan_bg.rotation.x = PI * 0.5
	# Protective grille bars over fan
	for k in range(-2, 3):
		m.box(ac, Vector3(-0.11, k * 0.065, 0.155), Vector3(0.36, 0.010, 0.008), body_mat, false)
	m.box(ac, Vector3(-0.11, 0.0, 0.157), Vector3(0.014, 0.36, 0.008), body_mat, false)
	# Side service cover panel
	m.box(ac, Vector3(0.24, 0.0, 0.144), Vector3(0.18, 0.44, 0.012), steel_mat, false)
	# L-shaped mounting brackets anchored to wall
	for sx in [-0.26, 0.26]:
		m.box(ac, Vector3(sx, -0.29, -0.02), Vector3(0.035, 0.035, 0.36), dark_metal)
		m.box(ac, Vector3(sx, -0.42, -0.17), Vector3(0.035, 0.30, 0.035), dark_metal)
		# Diagonal strut
		var strut := m.box(ac, Vector3(sx, -0.37, -0.06), Vector3(0.022, 0.022, 0.26), dark_metal)
		strut.rotation.x = 0.65
	# Insulated copper/PVC refrigerant pipe curving into wall
	m.cyl(ac, Vector3(0.41, -0.04, -0.05), 0.022, 0.38, pipe_mat, -1.0, 8, false)
	var pipe_in := m.cyl(ac, Vector3(0.41, 0.14, -0.14), 0.022, 0.20, pipe_mat, -1.0, 8, false)
	pipe_in.rotation.x = PI * 0.5


func _build_side_awning(parent: Node3D, m: Mats, cfg: Dictionary, steel_mat: Material) -> void:
	var x1: float = cfg.unit_max_x
	var z0: float = cfg.unit_back_z
	var z1: float = cfg.unit_front_z
	var gf_h: float = cfg.ground_floor_height
	var awn_d: float = cfg.awning_depth

	var awn := Node3D.new()
	awn.name = "SideAwning"
	parent.add_child(awn)

	var z_start := z0 + 0.15
	var z_end := z1 - 0.05
	var length := z_end - z_start
	var z_mid := (z_start + z_end) * 0.5

	var y_high := gf_h - 0.08
	var y_low := gf_h - 0.84
	var x_in := x1 + 0.10
	var x_out := x1 + awn_d

	# Custom UV-mapped sloped striped canvas canopy (stripes run perpendicular to side wall!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u_rep := length / 1.45 # crisp green/yellow stripe cadence matching photo!
	var v0 := Vector3(x_in, y_high, z_start)
	var v1 := Vector3(x_in, y_high, z_end)
	var v2 := Vector3(x_out, y_low, z_end)
	var v3 := Vector3(x_out, y_low, z_start)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
	st.set_uv(Vector2(u_rep, 0.0)); st.add_vertex(v1)
	st.set_uv(Vector2(u_rep, 1.0)); st.add_vertex(v2)
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(v0)
	st.set_uv(Vector2(u_rep, 1.0)); st.add_vertex(v2)
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(v3)
	st.generate_normals()
	var awn_mat := m.awning_mat()
	m.part(awn, st.commit(), Vector3.ZERO, awn_mat, true)

	# Front hanging valance flap along outer edge (with same stripe UVs!)
	var val_h := 0.24
	var vst := SurfaceTool.new()
	vst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f0 := Vector3(x_out, y_low, z_start)
	var f1 := Vector3(x_out, y_low, z_end)
	var f2 := Vector3(x_out, y_low - val_h, z_end)
	var f3 := Vector3(x_out, y_low - val_h, z_start)
	vst.set_uv(Vector2(0.0, 0.0)); vst.add_vertex(f0)
	vst.set_uv(Vector2(u_rep, 0.0)); vst.add_vertex(f1)
	vst.set_uv(Vector2(u_rep, 0.25)); vst.add_vertex(f2)
	vst.set_uv(Vector2(0.0, 0.0)); vst.add_vertex(f0)
	vst.set_uv(Vector2(u_rep, 0.25)); vst.add_vertex(f2)
	vst.set_uv(Vector2(0.0, 0.25)); vst.add_vertex(f3)
	vst.generate_normals()
	m.part(awn, vst.commit(), Vector3.ZERO, awn_mat, true)

	# Galvanized steel frame: front roller bar, wall mount bar, rafters, diagonal braces to columns
	var front_bar := m.cyl(awn, Vector3(x_out - 0.03, y_low - 0.02, z_mid), 0.024, length + 0.08, steel_mat, -1.0, 10)
	front_bar.rotation.x = PI * 0.5
	var back_bar := m.cyl(awn, Vector3(x_in, y_high - 0.03, z_mid), 0.022, length + 0.08, steel_mat, -1.0, 10)
	back_bar.rotation.x = PI * 0.5

	var slope_vec := Vector3(x_out - x_in, y_low - y_high, 0.0)
	var slope_len := slope_vec.length()
	var slope_ang := atan2(slope_vec.y, slope_vec.x)
	var side_zs := _sample_line(z0, z1, cfg.column_spacing_side)
	for bz in side_zs:
		var zc := clampf(bz, z_start + 0.1, z_end - 0.1)
		# Sloping rafter
		var rafter := m.box(awn, Vector3((x_in + x_out) * 0.5, (y_high + y_low) * 0.5 - 0.03, zc), Vector3(slope_len, 0.035, 0.035), steel_mat)
		rafter.rotation.z = slope_ang
		# Diagonal brace strut from column back up to awning underside (just like photo!)
		var p_col := Vector3(x1 + 0.16, 2.38, zc)
		var p_awn := Vector3(x_in + awn_d * 0.70, lerpf(y_high, y_low, 0.70) - 0.04, zc)
		var bvec := p_awn - p_col
		var brace := m.box(awn, (p_col + p_awn) * 0.5, Vector3(bvec.length(), 0.028, 0.028), steel_mat)
		brace.rotation.z = atan2(bvec.y, bvec.x)

	# Warm under-awning fluorescent strips lighting the side-street walkway at dusk/night!
	var tube_mat := m.emissive_mat("awning_tube", Color("fff9e8"), Color("ffebb8"), 2.2, m.tube_bulb_materials)
	for lz in [z_start + 1.8, z_mid, z_end - 1.8]:
		m.box(awn, Vector3(x_in + awn_d * 0.45, lerpf(y_high, y_low, 0.45) - 0.06, lz), Vector3(0.08, 0.04, 1.15), steel_mat, false)
		m.box(awn, Vector3(x_in + awn_d * 0.45, lerpf(y_high, y_low, 0.45) - 0.085, lz), Vector3(0.03, 0.03, 1.08), tube_mat, false)
		m.add_omni(awn, Vector3(x_in + awn_d * 0.55, y_low - 0.15, lz), Color("ffebc2"), 1.65, 8.5, m.shop_lights, false)


func _build_neighbour_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var row := Node3D.new()
	row.name = "NeighbourRow"
	parent.add_child(row)

	var x_cursor: float = cfg.unit_min_x
	var z0: float = cfg.unit_back_z
	var z1: float = cfg.unit_front_z
	var ud := z1 - z0
	var gf_h: float = cfg.ground_floor_height
	var fas_h: float = cfg.fascia_height
	var uf_h: float = cfg.upper_floor_height
	var unit_w: float = cfg.neighbour_unit_width
	var count: int = cfg.neighbour_count

	var concrete_aged := m.pbr_mat(
		"concrete_aged",
		"concrete_aged_albedo.png",
		"concrete_aged_normal.png",
		"",
		Color.WHITE,
		0.0,
		0.88,
		Vector3(0.24, 0.24, 0.24),
		true,
		0.85
	)
	var concrete_trim := m.solid_mat("concrete_trim", Color("b5b6b0"), 0.0, 0.85)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var glass := m.glass_mat("shop_glass", Color(0.76, 0.86, 0.92, 0.22))
	var tube_mat := m.emissive_mat("fivefoot_tube", Color("fffef8"), Color("fff2d4"), 2.1, m.tube_bulb_materials)
	var paving_mat := m.pbr_mat(
		"paving_grey",
		"paving_grey_albedo.png",
		"paving_grey_normal.png",
		"paving_grey_rough.png",
		Color.WHITE,
		0.0,
		0.82,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.85
	)

	var specs := [
		{"name": "FARMASI", "sign": "sign_farmasi.png", "shelf": "shelf_pharmacy_albedo.png", "light": Color("e8f4ff"), "kind": "pharmacy"},
		{"name": "KEDAI RUNCIT", "sign": "sign_kedai_runcit.png", "shelf": "shelf_grocery_albedo.png", "light": Color("fff0cc"), "kind": "grocery"},
		{"name": "DOBI", "sign": "sign_dobi.png", "shelf": "", "light": Color("e2f2ff"), "kind": "laundry"},
		{"name": "BAKERI", "sign": "sign_bakeri.png", "shelf": "shelf_bakery_albedo.png", "light": Color("ffe4b5"), "kind": "bakery"},
		{"name": "SHUTTERED", "sign": "", "shelf": "", "light": Color("fff0d4"), "kind": "closed"},
	]

	var total_units := mini(count + 1, specs.size())
	var recess_z := z1 - 1.75 # 1.75m covered five-foot way tucked directly under neighbour 2nd floor!

	for i in range(total_units):
		var spec: Dictionary = specs[i]
		var ux1 := x_cursor - i * unit_w
		var ux0 := ux1 - unit_w
		var ucx := (ux0 + ux1) * 0.5

		# Covered five-foot way floor (+4mm clean transition) & ceiling under 2nd floor
		m.box(row, Vector3(ucx, -0.056, (recess_z + z1) * 0.5), Vector3(unit_w + 0.04, 0.12, z1 - recess_z + 0.08), paving_mat, false)
		m.box(row, Vector3(ucx, gf_h + 0.06, (z0 + z1) * 0.5), Vector3(unit_w + 0.02, 0.20, ud), concrete_trim)

		# Front pier separating units along z = z1 (creates authentic five-foot way colonnade!)
		m.box(row, Vector3(ux0, gf_h * 0.5, z1 - 0.14), Vector3(0.36, gf_h, 0.36), concrete_aged)
		# Five-foot way overhead fluorescent light
		if spec.kind != "closed":
			m.box(row, Vector3(ucx, gf_h - 0.05, recess_z + 0.9), Vector3(1.1, 0.04, 0.10), steel_mat, false)
			m.box(row, Vector3(ucx, gf_h - 0.08, recess_z + 0.9), Vector3(1.04, 0.025, 0.03), tube_mat, false)

		# Ground-floor recessed shopfront & lit interior (z from z0 to recess_z)
		var shop_d := recess_z - z0
		var shop_cz := (z0 + recess_z) * 0.5
		if spec.kind == "closed":
			# Closed corrugated steel roller shutter unit at the far left end
			var shutter_mat := m.solid_mat("shutter_grey", Color("7a7e7c"), 0.25, 0.65)
			m.box(row, Vector3(ucx, gf_h * 0.5, recess_z), Vector3(unit_w - 0.2, gf_h, 0.18), shutter_mat)
			for slat in range(14):
				m.box(row, Vector3(ucx, 0.2 + slat * 0.22, recess_z + 0.095), Vector3(unit_w - 0.3, 0.025, 0.03), dark_metal, false)
		else:
			# Interior floor, back wall, side walls
			var int_wall := m.solid_mat("shop_int_" + spec.kind, Color("f0ece2") if spec.kind != "pharmacy" else Color("eef6fa"), 0.0, 0.85)
			m.box(row, Vector3(ucx, -0.05, shop_cz), Vector3(unit_w - 0.1, 0.10, shop_d), int_wall, false)
			m.box(row, Vector3(ucx, gf_h * 0.5, z0 + 0.1), Vector3(unit_w, gf_h, 0.2), int_wall)
			m.box(row, Vector3(ux0 + 0.08, gf_h * 0.5, shop_cz), Vector3(0.16, gf_h, shop_d), int_wall)
			m.box(row, Vector3(ux1 - 0.08, gf_h * 0.5, shop_cz), Vector3(0.16, gf_h, shop_d), int_wall)

			# Interior shelves / washers!
			if spec.kind == "laundry":
				var mach_body := m.solid_mat("washer_body", Color("e4e8ec"), 0.2, 0.35)
				var mach_door := m.solid_mat("washer_door", Color("2d4c64"), 0.2, 0.15)
				for widx in range(4):
					var wx := ux0 + 0.9 + widx * 1.15
					m.box(row, Vector3(wx, 0.62, z0 + 1.2), Vector3(0.88, 1.24, 0.78), mach_body)
					var drum := m.cyl(row, Vector3(wx, 0.64, z0 + 1.60), 0.26, 0.05, mach_door, -1.0, 16, false)
					drum.rotation.x = PI * 0.5
					var ring := m.cyl(row, Vector3(wx, 0.64, z0 + 1.58), 0.31, 0.03, steel_mat, -1.0, 16, false)
					ring.rotation.x = PI * 0.5
			else:
				var smat := m.pbr_mat("shelf_" + spec.kind, spec.shelf, "", "", Color.WHITE, 0.0, 0.65, Vector3(2.4, 1.4, 1.0), false)
				smat.emission_enabled = true
				smat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				smat.emission_texture = m.load_tex(spec.shelf)
				smat.emission = spec.light
				smat.emission_energy_multiplier = 0.55
				smat.set_meta("base_energy", 0.55)
				m.window_glow_materials.append(smat)
				# Back stocked shelf rack
				m.box(row, Vector3(ucx, 1.38, z0 + 0.55), Vector3(unit_w - 0.6, 2.55, 0.45), smat)
				# Side stocked shelf racks + clean matte end-caps so narrow ends don't stretch shelf UVs
				var end_cap := m.solid_mat("shelf_end_cap", Color("e4e6e8"), 0.05, 0.65)
				m.box(row, Vector3(ux0 + 0.46, 1.28, shop_cz + 0.2), Vector3(0.42, 2.35, shop_d - 1.4), smat)
				m.box(row, Vector3(ux0 + 0.46, 1.28, shop_cz + 0.2 + (shop_d - 1.4) * 0.5 + 0.015), Vector3(0.44, 2.36, 0.03), end_cap)
				m.box(row, Vector3(ux1 - 0.46, 1.28, shop_cz + 0.2), Vector3(0.42, 2.35, shop_d - 1.4), smat)
				m.box(row, Vector3(ux1 - 0.46, 1.28, shop_cz + 0.2 + (shop_d - 1.4) * 0.5 + 0.015), Vector3(0.44, 2.36, 0.03), end_cap)
				# Center low display gondola / bakery counter
				m.box(row, Vector3(ucx, 0.68, shop_cz + 0.45), Vector3(1.65, 1.25, 0.72), smat)

			# Shopfront glass / aluminum doorway framing at recess_z
			if spec.kind == "pharmacy" or spec.kind == "laundry" or spec.kind == "bakery":
				m.box(row, Vector3(ucx, gf_h - 0.35, recess_z), Vector3(unit_w - 0.2, 0.70, 0.14), steel_mat)
				m.box(row, Vector3(ux0 + 0.18, gf_h * 0.5, recess_z), Vector3(0.08, gf_h, 0.08), steel_mat)
				m.box(row, Vector3(ux1 - 0.18, gf_h * 0.5, recess_z), Vector3(0.08, gf_h, 0.08), steel_mat)
				m.box(row, Vector3(ucx - 0.75, 1.45, recess_z), Vector3(0.06, 2.9, 0.06), steel_mat)
				m.box(row, Vector3(ucx + 0.75, 1.45, recess_z), Vector3(0.06, 2.9, 0.06), steel_mat)
				# Glass display windows on left & right of open doorway
				m.quad(row, Vector3(ux0 + 1.10, 1.45, recess_z + 0.02), Vector2(1.75, 2.8), glass, false)
				m.quad(row, Vector3(ux1 - 1.10, 1.45, recess_z + 0.02), Vector2(1.75, 2.8), glass, false)
			else:
				# Kedai Runcit: rolled-up shutter housing + wide open entrance + plastic stool/crates
				m.box(row, Vector3(ucx, gf_h - 0.24, recess_z), Vector3(unit_w - 0.2, 0.44, 0.34), dark_metal)
				var crate_red := m.solid_mat("crate_red", Color("c4322a"), 0.0, 0.45)
				var crate_blue := m.solid_mat("crate_blue", Color("2662a8"), 0.0, 0.45)
				m.box(row, Vector3(ux0 + 0.65, 0.20, recess_z + 0.35), Vector3(0.42, 0.40, 0.32), crate_red)
				m.box(row, Vector3(ux0 + 0.65, 0.60, recess_z + 0.35), Vector3(0.42, 0.40, 0.32), crate_blue)

			# Real interior light spilling brightly onto the covered five-foot way!
			m.add_omni(row, Vector3(ucx, gf_h - 0.45, recess_z - 0.6), spec.light, 2.1, 8.5, m.shop_lights, false)

		# Backlit Shop Fascia Signboard (flush with upper facade, slightly shorter than hero Mamak sign!)
		if not String(spec.sign).is_empty():
			var sy := gf_h + 0.46
			m.box(row, Vector3(ucx, sy, z1 + 0.08), Vector3(unit_w - 0.32, 0.92, 0.20), dark_metal)
			var smat_sign := m.sign_mat(spec.sign, 0.86)
			m.quad(row, Vector3(ucx, sy, z1 + 0.186), Vector2(unit_w - 0.38, 0.86), smat_sign, false)

		# Upper floor (aged weathered Malaysian concrete, slightly lower/older than hero Mamak parapet!)
		var n_uf_base := gf_h + 0.94
		var n_uf_h := uf_h + 0.08
		var n_uf_cy := n_uf_base + n_uf_h * 0.5
		m.box(row, Vector3(ucx, n_uf_cy, (z0 + z1) * 0.5), Vector3(unit_w, n_uf_h, ud), concrete_aged)
		# Projecting vertical party wall fin between units (super authentic Malaysian terrace detail!)
		m.box(row, Vector3(ux0, n_uf_cy + 0.15, z1 + 0.16), Vector3(0.24, n_uf_h + 0.45, 0.44), concrete_aged)
		if i == 0:
			# Dividing concrete fin right between FARMASI and KEDAI MAMAK (visible in photo!)
			m.box(row, Vector3(ux1 - 0.10, n_uf_cy + 0.18, z1 + 0.18), Vector3(0.24, n_uf_h + 0.55, 0.48), concrete_aged)
		# Horizontal weathered concrete ledge below windows + parapet coping
		m.box(row, Vector3(ucx, n_uf_base + 0.10, z1 + 0.14), Vector3(unit_w, 0.14, 0.32), concrete_aged)
		m.box(row, Vector3(ucx, n_uf_base + n_uf_h + 0.10, z1 + 0.10), Vector3(unit_w, 0.24, 0.32), concrete_aged)
		# Upper louvre windows (2 windows per neighbour unit)
		for wx_off in [-1.25, 1.25]:
			_build_louvre_window(
				row,
				Vector3(ucx + wx_off, n_uf_base + 1.55, z1 + 0.04),
				1.95,
				1.38,
				0.0,
				m,
				concrete_aged,
				steel_mat,
				dark_metal,
				(i == 1 and wx_off > 0.0)
			)
		# Wall-mounted AC units under neighbour windows (matches photo!)
		_build_ac_unit(row, Vector3(ucx - 1.35, n_uf_base + 0.52, z1 + 0.22), 0.0, m, steel_mat, dark_metal)
		if i % 2 == 0:
			_build_ac_unit(row, Vector3(ucx + 1.45, n_uf_base + 0.48, z1 + 0.22), 0.0, m, steel_mat, dark_metal)


func _build_across_side_street_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Shophouse row across the right (+x) side street — directly visible down the road in concept photo!
	var row := Node3D.new()
	row.name = "AcrossSideStreetRow"
	parent.add_child(row)

	var x_face: float = cfg.unit_max_x + cfg.five_foot_width + cfg.side_street_width + 2.2
	var depth := 7.0
	var unit_len := 5.8
	var gf_h := 3.45
	var uf_h := 3.45

	var concrete_aged := m.pbr_mat("concrete_aged", "concrete_aged_albedo.png", "concrete_aged_normal.png", "", Color.WHITE, 0.0, 0.88, Vector3(0.24, 0.24, 0.24), true, 0.85)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var cream_ext := m.pbr_mat("plaster_cream", "plaster_cream_albedo.png", "plaster_normal.png", "plaster_rough.png", Color.WHITE, 0.0, 0.82, Vector3(0.28, 0.28, 0.28), true, 0.75)

	var shops := [
		{"sign": "sign_bakeri.png", "shelf": "shelf_bakery_albedo.png", "light": Color("ffe2ae")},
		{"sign": "sign_dobi.png", "shelf": "shelf_pharmacy_albedo.png", "light": Color("dff0ff")},
		{"sign": "sign_kedai_telefon.png", "shelf": "shelf_pharmacy_albedo.png", "light": Color("e2f2ff")},
		{"sign": "sign_kedai_runcit.png", "shelf": "shelf_grocery_albedo.png", "light": Color("ffebc2")},
		{"sign": "sign_farmasi.png", "shelf": "shelf_pharmacy_albedo.png", "light": Color("e4f3ff")},
		{"sign": "sign_kedai_buku.png", "shelf": "shelf_grocery_albedo.png", "light": Color("ffeac4")},
		{"sign": "sign_dobi.png", "shelf": "shelf_pharmacy_albedo.png", "light": Color("dff0ff")},
		{"sign": "sign_bakeri.png", "shelf": "shelf_bakery_albedo.png", "light": Color("ffe2ae")},
	]

	for i in range(shops.size()):
		var sp: Dictionary = shops[i]
		# Start at z = -4.2 going down side street toward -z so BAKERI / DOBI / KEDAI TELEFON line up with concept photo!
		var cz := -4.2 - i * unit_len
		var wall_m := concrete_aged if i % 2 == 1 else cream_ext

		# Main 2-storey block
		m.box(row, Vector3(x_face + depth * 0.5, (gf_h + uf_h) * 0.5 + 0.4, cz), Vector3(depth, gf_h + uf_h + 0.8, unit_len - 0.04), wall_m)
		# Recessed glowing shopfront interior mural
		var smat := m.pbr_mat("opp_shelf_%d" % (i % 3), sp.shelf, "", "", Color.WHITE, 0.0, 0.65, Vector3(1, 1, 1), false)
		smat.emission_enabled = true
		smat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		smat.emission_texture = m.load_tex(sp.shelf)
		smat.emission = sp.light
		smat.emission_energy_multiplier = 0.72
		smat.set_meta("base_energy", 0.72)
		m.window_glow_materials.append(smat)
		var front_q := m.quad(row, Vector3(x_face - 0.02, 1.48, cz), Vector2(unit_len - 0.65, 2.75), smat, false)
		front_q.rotation.y = -PI * 0.5
		# Ground floor piers
		m.box(row, Vector3(x_face - 0.35, gf_h * 0.5, cz - unit_len * 0.5), Vector3(0.75, gf_h, 0.38), wall_m)

		# Glowing fascia signboard facing -x toward the side street!
		var sy := gf_h + 0.42
		m.box(row, Vector3(x_face - 0.14, sy, cz), Vector3(0.24, 0.92, unit_len - 0.24), dark_metal)
		var sign_q := m.quad(row, Vector3(x_face - 0.27, sy, cz), Vector2(unit_len - 0.30, 0.86), m.sign_mat(sp.sign, 0.88), false)
		sign_q.rotation.y = -PI * 0.5

		# Upper floor louvre windows
		for dz in [-1.3, 1.3]:
			_build_louvre_window(row, Vector3(x_face - 0.03, gf_h + 2.35, cz + dz), 1.85, 1.35, -PI * 0.5, m, wall_m, steel_mat, dark_metal, i % 3 == 0)
		# Sloped Malaysian metal/terracotta roof eave above parapet
		var eave := m.box(row, Vector3(x_face + 1.4, gf_h + uf_h + 0.95, cz), Vector3(3.6, 0.16, unit_len), roof_red)
		eave.rotation.z = 0.22

		# Warm light spill on first 4 shops closest to camera
		if i < 4:
			m.add_omni(row, Vector3(x_face - 1.35, 2.6, cz), sp.light, 1.75, 9.0, m.shop_lights, false)


func _build_across_main_street_row(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Background shophouses across the main street (behind hero camera, visible in five-foot-way & reflections)
	var row := Node3D.new()
	row.name = "AcrossMainStreetRow"
	parent.add_child(row)

	var z_face: float = cfg.unit_front_z + cfg.five_foot_width + cfg.main_street_width + 4.8
	var concrete_aged := m.pbr_mat("concrete_aged", "concrete_aged_albedo.png", "concrete_aged_normal.png", "", Color.WHITE, 0.0, 0.88, Vector3(0.24, 0.24, 0.24), true, 0.85)
	var cream_ext := m.pbr_mat("plaster_cream", "plaster_cream_albedo.png", "plaster_normal.png", "plaster_rough.png", Color.WHITE, 0.0, 0.82, Vector3(0.28, 0.28, 0.28), true, 0.75)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var steel_mat := m.solid_mat("galv_steel", Color("9ca3a6"), 0.65, 0.38)
	var signs := ["sign_kedai_runcit.png", "sign_farmasi.png", "sign_bakeri.png", "sign_dobi.png", "sign_kedai_telefon.png"]
	var shelves := ["shelf_grocery_albedo.png", "shelf_pharmacy_albedo.png", "shelf_bakery_albedo.png"]
	for i in range(11):
		var cx := -24.0 + i * 6.2
		var wm := concrete_aged if i % 2 == 0 else cream_ext
		m.box(row, Vector3(cx, 3.8, z_face + 3.5), Vector3(6.15, 7.6, 7.0), wm)
		# Lit ground-floor shopfront + piers
		var smat := m.pbr_mat("main_opp_shelf_%d" % (i % 3), shelves[i % 3], "", "", Color.WHITE, 0.0, 0.65, Vector3(1, 1, 1), false)
		smat.emission_enabled = true
		smat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		smat.emission_texture = m.load_tex(shelves[i % 3])
		smat.emission = Color("fff0d4")
		smat.emission_energy_multiplier = 0.58
		smat.set_meta("base_energy", 0.58)
		m.window_glow_materials.append(smat)
		var fq := m.quad(row, Vector3(cx, 1.5, z_face - 0.02), Vector2(5.4, 2.75), smat, false)
		fq.rotation.y = PI
		m.box(row, Vector3(cx - 3.05, 1.75, z_face - 0.22), Vector3(0.42, 3.5, 0.48), wm)
		# Backlit signboard
		m.box(row, Vector3(cx, 3.85, z_face - 0.12), Vector3(5.6, 0.92, 0.22), dark_metal)
		var sq := m.quad(row, Vector3(cx, 3.85, z_face - 0.24), Vector2(5.5, 0.85), m.sign_mat(signs[i % signs.size()], 0.72), false)
		sq.rotation.y = PI
		# Upper louvre windows & sloped eave
		for dx in [-1.4, 1.4]:
			_build_louvre_window(row, Vector3(cx + dx, 5.75, z_face - 0.03), 1.9, 1.35, PI, m, wm, steel_mat, dark_metal, i % 3 == 1)
		var eave := m.box(row, Vector3(cx, 7.75, z_face + 1.4), Vector3(6.2, 0.16, 3.4), roof_red)
		eave.rotation.x = 0.22
	# Distant corner block continuing east along the main street across the side street (frames five-foot-way vista!)
	var x_east: float = cfg.unit_max_x + cfg.five_foot_width + cfg.side_street_width + 2.2
	for j in range(3):
		var ex := x_east + 3.2 + j * 6.2
		m.box(row, Vector3(ex, 3.8, 2.2), Vector3(6.15, 7.6, 7.0), concrete_aged)
		m.box(row, Vector3(ex, 3.85, 5.82), Vector3(5.6, 0.92, 0.22), dark_metal)
		m.quad(row, Vector3(ex, 3.85, 5.95), Vector2(5.5, 0.85), m.sign_mat(signs[(j + 2) % signs.size()], 0.76), false)


func _build_distant_apartments(parent: Node3D, m: Mats, _cfg: Dictionary) -> void:
	# Subtle Malaysian mid-rise flat blocks far in the distance down the side street (like concept photo!)
	var bg := Node3D.new()
	bg.name = "DistantSkyline"
	parent.add_child(bg)

	var block_mat := m.solid_mat("distant_flat", Color("bcc4cf"), 0.0, 0.94)
	var block_trim := m.solid_mat("distant_flat_trim", Color("9aa4b2"), 0.0, 0.94)
	var win_dark := m.solid_mat("distant_win_dark", Color("667280"), 0.0, 0.65)
	var win_lit := m.emissive_mat("distant_win_lit", Color("ffe8b8"), Color("ffca78"), 0.55, m.window_glow_materials)

	var blocks := [
		{"pos": Vector3(16.0, 10.5, -96.0), "size": Vector3(13.5, 21.0, 10.0)},
		{"pos": Vector3(31.5, 8.5, -88.0), "size": Vector3(11.5, 17.0, 10.0)},
		{"pos": Vector3(-2.5, 9.0, -104.0), "size": Vector3(14.0, 18.0, 11.0)},
	]
	for b in blocks:
		var p: Vector3 = b.pos
		var s: Vector3 = b.size
		m.box(bg, p, s, block_mat, false)
		m.box(bg, p + Vector3(0, s.y * 0.5 + 0.45, 0), Vector3(s.x + 0.3, 0.9, s.z + 0.3), block_trim, false)
		# Roof water tank / elevator penthouse silhouette
		m.box(bg, p + Vector3(-s.x * 0.18, s.y * 0.5 + 1.6, 0), Vector3(3.4, 2.1, 3.2), block_trim, false)
		# Horizontal balcony ledges + compact apartment windows
		var floors := int(s.y / 2.8)
		for fl in range(2, floors):
			var fy := p.y - s.y * 0.5 + fl * 2.8
			m.box(bg, Vector3(p.x, fy - 0.55, p.z + s.z * 0.5 + 0.18), Vector3(s.x + 0.2, 0.16, 0.36), block_trim, false)
			for col in range(-2, 3):
				var is_lit := ((fl * 7 + col * 5 + int(p.x)) % 7 == 0)
				m.box(bg, Vector3(p.x + col * 2.25, fy + 0.05, p.z + s.z * 0.5 + 0.05), Vector3(1.15, 0.85, 0.06), win_lit if is_lit else win_dark, false)


func _sample_line(a: float, b: float, spacing: float) -> Array[float]:
	var span := absf(b - a)
	var segs := maxi(1, int(roundf(span / maxf(1.0, spacing))))
	var pts: Array[float] = []
	for i in range(segs + 1):
		pts.append(lerpf(a, b, float(i) / float(segs)))
	return pts
