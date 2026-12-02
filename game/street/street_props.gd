extends RefCounted

const Mats = preload("res://street/street_materials.gd")


func build_all(root: Node3D, m: Mats, cfg: Dictionary) -> void:
	var props := Node3D.new()
	props.name = "StreetProps"
	root.add_child(props)

	_build_roads_and_paving(props, m, cfg)
	_build_kerbs_and_drains(props, m, cfg)
	_build_road_markings(props, m, cfg)
	_build_streetlights(props, m, cfg)
	_build_trees(props, m, cfg)
	_build_vehicles(props, m, cfg)
	_build_pedestrians(props, m, cfg)
	_build_side_street_continuation(props, m, cfg)


func _build_roads_and_paving(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width
	var main_w: float = cfg.main_street_width

	var asphalt_mat := m.ph_pbr_mat(
		"asphalt",
		"asphalt_02",
		Color("b2b6bc"),
		0.0,
		0.90,
		Vector3(0.24, 0.24, 0.24),
		true,
		0.85
	)
	var paving_mat := m.pbr_mat(
		"paving_grey",
		"paving_grey_albedo.png",
		"paving_grey_normal.png",
		"paving_grey_rough.png",
		Color.WHITE,
		0.0,
		0.80,
		Vector3(0.45, 0.45, 0.45),
		true,
		0.85
	)
	var tactile_mat := m.pbr_mat(
		"tactile_yellow",
		"tactile_yellow_albedo.png",
		"tactile_yellow_normal.png",
		"",
		Color.WHITE,
		0.0,
		0.68,
		Vector3(2.2, 2.2, 2.2),
		true,
		1.25
	)

	# Continuous road asphalt base plane (top at y = -kerb_h)
	m.box(parent, Vector3(4.0, -kerb_h - 0.10, -18.0), Vector3(135.0, 0.20, 145.0), asphalt_mat, false)

	# Corner five-foot-way & sidewalk slab with smooth curved corner (top at y = 0.0)
	_build_rounded_sidewalk(parent, -36.0, x_kerb, -48.0, z_kerb, r, kerb_h, paving_mat, m)

	# Opposite sidewalk across the side street (x >= x_kerb + side_w)
	var x_opp := x_kerb + side_w
	m.box(parent, Vector3(x_opp + 5.5, -kerb_h * 0.5, -22.0), Vector3(11.0, kerb_h, 64.0), paving_mat, false)

	# Opposite sidewalk across the main street (z >= z_kerb + main_w)
	var z_opp := z_kerb + main_w
	m.box(parent, Vector3(-4.0, -kerb_h * 0.5, z_opp + 5.5), Vector3(68.0, kerb_h, 11.0), paving_mat, false)

	# Yellow tactile paving warning strip right at the corner ramp facing the zebra crossing!
	m.box(parent, Vector3(x_kerb - 2.35, 0.005, z_kerb - 0.52), Vector3(2.25, 0.010, 0.56), tactile_mat, false)
	m.box(parent, Vector3(x_kerb - 0.52, 0.005, z_kerb - 2.35), Vector3(0.56, 0.010, 1.85), tactile_mat, false)


func _build_rounded_sidewalk(
	parent: Node3D,
	x_min: float,
	x_max: float,
	z_min: float,
	z_max: float,
	radius: float,
	height: float,
	mat: Material,
	m: Mats
) -> void:
	# Build clean rounded-corner polygon at (+x_max, +z_max)
	var pts: Array[Vector2] = []
	pts.append(Vector2(x_min, z_min))
	pts.append(Vector2(x_max, z_min))
	var cx := x_max - radius
	var cz := z_max - radius
	var segs := 10
	for i in range(segs + 1):
		var a := lerpf(0.0, PI * 0.5, float(i) / float(segs))
		pts.append(Vector2(cx + cos(a) * radius, cz + sin(a) * radius))
	pts.append(Vector2(x_min, z_max))

	# Triangulate fan from interior pivot point (x_min + 2, z_min + 2)
	var pivot := Vector2(x_min + 1.0, z_min + 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_top := 0.0
	var y_bot := -height
	for i in range(pts.size()):
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		# Top face (+Y normal: clockwise from above in Godot front-face winding -> pivot, p0, p1)
		st.set_uv(pivot * 0.45); st.add_vertex(Vector3(pivot.x, y_top, pivot.y))
		st.set_uv(p0 * 0.45); st.add_vertex(Vector3(p0.x, y_top, p0.y))
		st.set_uv(p1 * 0.45); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		# Outer skirt edge
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(p0.x, y_bot, p0.y))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(p1.x, y_bot, p1.y))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(p0.x, y_bot, p0.y))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(p0.x, y_top, p0.y))
	st.generate_normals()
	m.part(parent, st.commit(), Vector3.ZERO, mat, false)


func _build_kerbs_and_drains(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width

	var kerb_white := m.solid_mat("kerb_white", Color("e4e2d8"), 0.0, 0.78)
	var kerb_black := m.solid_mat("kerb_black", Color("222528"), 0.0, 0.82)
	var drain_conc := m.solid_mat("drain_concrete", Color("505456"), 0.0, 0.88)
	var drain_iron := m.solid_mat("drain_iron", Color("2b2f33"), 0.55, 0.52)
	var drain_pit := m.solid_mat("drain_pit", Color("0d0f11"), 0.0, 0.98)

	var kw := 0.22
	var seg_len := 0.58
	var idx := 0

	# 1. Front main-street black/white alternating kerb (from x = -34 to x_kerb - r)
	var x := -34.0
	while x < x_kerb - r - 0.05:
		var sl := minf(seg_len, (x_kerb - r) - x)
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x + sl * 0.5, -kerb_h * 0.5 + 0.008, z_kerb - kw * 0.42), Vector3(sl - 0.01, kerb_h + 0.016, kw), mat, false)
		x += sl
		idx += 1

	# 2. Smooth curved corner kerb segments around (x_kerb - r, z_kerb - r)
	var cx := x_kerb - r
	var cz := z_kerb - r
	var arc_segs := 7
	for i in range(arc_segs):
		var a0 := lerpf(PI * 0.5, 0.0, float(i) / float(arc_segs))
		var a1 := lerpf(PI * 0.5, 0.0, float(i + 1) / float(arc_segs))
		var am := (a0 + a1) * 0.5
		var p0 := Vector2(cx + cos(a0) * (r - kw * 0.42), cz + sin(a0) * (r - kw * 0.42))
		var p1 := Vector2(cx + cos(a1) * (r - kw * 0.42), cz + sin(a1) * (r - kw * 0.42))
		var pm := (p0 + p1) * 0.5
		var chord := p0.distance_to(p1) + 0.02
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		var kb := m.box(parent, Vector3(pm.x, -kerb_h * 0.5 + 0.008, pm.y), Vector3(chord, kerb_h + 0.016, kw), mat, false)
		kb.rotation.y = am + PI * 0.5
		idx += 1

	# 3. Side street black/white alternating kerb (from z = z_kerb - r down to -46)
	var z := z_kerb - r
	while z > -46.0:
		var sl := minf(seg_len, z - (-46.0))
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x_kerb - kw * 0.42, -kerb_h * 0.5 + 0.008, z - sl * 0.5), Vector3(kw, kerb_h + 0.016, sl - 0.01), mat, false)
		z -= sl
		idx += 1

	# 4. Opposite side-street kerb (x = x_kerb + side_w)
	var x_opp := x_kerb + side_w
	z = 6.0
	var oidx := 0
	while z > -46.0:
		var sl := minf(0.75, z - (-46.0))
		var mat := kerb_white if oidx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x_opp + kw * 0.42, -kerb_h * 0.5 + 0.008, z - sl * 0.5), Vector3(kw, kerb_h + 0.016, sl - 0.01), mat, false)
		z -= sl
		oidx += 1

	# 5. Concrete gutter drain channels along kerb + recessed cast-iron storm drain grilles!
	var gutter_y := -kerb_h + 0.005
	m.box(parent, Vector3(-13.0, gutter_y, z_kerb + 0.18), Vector3(40.0, 0.012, 0.36), drain_conc, false)
	m.box(parent, Vector3(x_kerb + 0.18, gutter_y, -20.0), Vector3(0.36, 0.012, 52.0), drain_conc, false)

	# Storm drain grilles (front corner matching photo + along side street!)
	_build_drain_grate(parent, Vector3(3.2, -kerb_h + 0.008, z_kerb + 0.18), 0.0, m, drain_iron, drain_pit)
	_build_drain_grate(parent, Vector3(-6.2, -kerb_h + 0.008, z_kerb + 0.18), 0.0, m, drain_iron, drain_pit)
	_build_drain_grate(parent, Vector3(x_kerb + 0.18, -kerb_h + 0.008, 3.0), PI * 0.5, m, drain_iron, drain_pit)
	_build_drain_grate(parent, Vector3(x_kerb + 0.18, -kerb_h + 0.008, -7.0), PI * 0.5, m, drain_iron, drain_pit)


func _build_drain_grate(parent: Node3D, pos: Vector3, rot_y: float, m: Mats, iron_mat: Material, pit_mat: Material) -> void:
	var g := Node3D.new()
	g.position = pos
	g.rotation.y = rot_y
	parent.add_child(g)
	m.box(g, Vector3(0, 0.0, 0), Vector3(0.96, 0.008, 0.34), pit_mat, false)
	# Perimeter iron frame
	m.box(g, Vector3(0, 0.006, 0.155), Vector3(0.96, 0.012, 0.03), iron_mat, false)
	m.box(g, Vector3(0, 0.006, -0.155), Vector3(0.96, 0.012, 0.03), iron_mat, false)
	# Slotted metal grille bars
	for i in range(11):
		var bx := -0.44 + i * 0.088
		m.box(g, Vector3(bx, 0.007, 0), Vector3(0.028, 0.014, 0.32), iron_mat, false)


func _build_road_markings(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width
	var main_w: float = cfg.main_street_width

	var paint_white := m.solid_mat("road_paint_white", Color("d8d7cf"), 0.0, 0.85)
	var paint_yellow := m.solid_mat("road_paint_yellow", Color("d8a932"), 0.0, 0.80)
	var py := -kerb_h + 0.008

	# 1. Zebra crossing in front of the corner (matches concept photo foreground!)
	var z_cross_center := z_kerb + 2.35
	for i in range(7):
		var zx := -3.2 + i * 1.12
		m.box(parent, Vector3(zx, py, z_cross_center), Vector3(0.56, 0.006, 3.35), paint_white, false)

	# 2. Side street L-shaped stop/junction line (cleanly aligned with side-street lane!)
	m.box(parent, Vector3(x_kerb + side_w * 0.25, py, z_kerb + 0.35), Vector3(side_w * 0.46, 0.006, 0.28), paint_white, false)
	m.box(parent, Vector3(x_kerb + side_w * 0.50, py, z_kerb - 1.25), Vector3(0.22, 0.006, 3.45), paint_white, false)

	# 3. Dashed center lane lines down the side street!
	var x_mid := x_kerb + side_w * 0.5
	for i in range(13):
		var lz := 2.2 - i * 4.4
		m.box(parent, Vector3(x_mid, py, lz), Vector3(0.16, 0.006, 2.2), paint_white, false)

	# 4. Dashed center lane lines along the main street!
	var z_mid := z_kerb + main_w * 0.5
	for i in range(12):
		var lx := -30.0 + i * 4.8
		m.box(parent, Vector3(lx, py, z_mid), Vector3(2.3, 0.006, 0.16), paint_white, false)

	# 5. Crisp yellow no-parking gutter line curving around corner & down side street (matches photo!)
	var y_off := 0.44
	m.box(parent, Vector3(-13.0, py, z_kerb + y_off), Vector3(38.0, 0.006, 0.11), paint_yellow, false)
	m.box(parent, Vector3(x_kerb + y_off, py, -20.0), Vector3(0.11, 0.006, 52.0), paint_yellow, false)
	var cx := x_kerb - r
	var cz := z_kerb - r
	var yr := r + y_off
	for i in range(8):
		var a0 := lerpf(PI * 0.5, 0.0, float(i) / 8.0)
		var a1 := lerpf(PI * 0.5, 0.0, float(i + 1) / 8.0)
		var am := (a0 + a1) * 0.5
		var p0 := Vector2(cx + cos(a0) * yr, cz + sin(a0) * yr)
		var p1 := Vector2(cx + cos(a1) * yr, cz + sin(a1) * yr)
		var pm := (p0 + p1) * 0.5
		var seg := m.box(parent, Vector3(pm.x, py, pm.y), Vector3(p0.distance_to(p1) + 0.02, 0.006, 0.11), paint_yellow, false)
		seg.rotation.y = am + PI * 0.5


func _build_streetlights(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var side_w: float = cfg.side_street_width
	var x_opp := x_kerb + side_w

	var pole_mat := m.solid_mat("streetlight_pole", Color("80888e"), 0.72, 0.36)
	var head_mat := m.solid_mat("streetlight_head", Color("484e54"), 0.55, 0.42)
	var bulb_mat := m.emissive_mat("streetlight_bulb", Color("fff4d6"), Color("ffb85c"), 6.5, m.lamp_bulb_materials)

	# Side street streetlights (left side facing +x, opposite side facing -x)
	var specs := [
		{"pos": Vector3(x_kerb - 0.32, 0.0, -5.0), "rot": 0.0, "spot": true},
		{"pos": Vector3(x_kerb - 0.32, 0.0, -23.5), "rot": 0.0, "spot": true},
		{"pos": Vector3(x_opp + 0.32, 0.0, -13.5), "rot": PI, "spot": true},
		{"pos": Vector3(x_opp + 0.32, 0.0, -32.0), "rot": PI, "spot": false},
		# Main street streetlights
		{"pos": Vector3(-17.4, 0.0, z_kerb - 0.32), "rot": -PI * 0.5, "spot": true},
		{"pos": Vector3(2.2, 0.0, z_kerb + cfg.main_street_width + 0.32), "rot": PI * 0.5, "spot": true},
		# Corner-opposite main street light providing warm intersection fill at night
		{"pos": Vector3(x_opp + 0.35, 0.0, z_kerb + 2.5), "rot": PI, "spot": true},
	]
	for sp in specs:
		_build_one_streetlight(parent, sp.pos, sp.rot, sp.spot, m, pole_mat, head_mat, bulb_mat)


func _build_one_streetlight(
	parent: Node3D,
	base_pos: Vector3,
	rot_y: float,
	add_light: bool,
	m: Mats,
	pole_mat: Material,
	head_mat: Material,
	bulb_mat: Material
) -> void:
	var sl := Node3D.new()
	sl.position = base_pos
	sl.rotation.y = rot_y
	parent.add_child(sl)

	# Base flange & tapered galvanized steel pole (7.4m tall)
	m.cyl(sl, Vector3(0, 0.32, 0), 0.13, 0.64, pole_mat, 0.10, 12)
	m.cyl(sl, Vector3(0, 3.65, 0), 0.095, 6.2, pole_mat, 0.062, 12)
	# Graceful 3-segment curved gooseneck overhang extending +2.1m in local +X
	var seg1 := m.cyl(sl, Vector3(0.32, 7.12, 0), 0.056, 0.92, pole_mat, 0.048, 10)
	seg1.rotation.z = -0.68
	var seg2 := m.cyl(sl, Vector3(1.08, 7.56, 0), 0.048, 0.92, pole_mat, 0.042, 10)
	seg2.rotation.z = -1.24
	var seg3 := m.cyl(sl, Vector3(1.85, 7.70, 0), 0.042, 0.72, pole_mat, 0.036, 10)
	seg3.rotation.z = -1.48
	# Cobra-head luminaire housing + glowing amber-gold diffuser
	m.box(sl, Vector3(2.26, 7.72, 0), Vector3(0.58, 0.11, 0.24), head_mat)
	m.box(sl, Vector3(2.28, 7.64, 0), Vector3(0.46, 0.045, 0.18), bulb_mat, false)

	if add_light:
		# Working downward warm sodium/LED streetlight pool!
		m.add_spot(sl, Vector3(2.28, 7.50, 0), Vector3(-90.0, 0.0, 0.0), Color("ffc372"), 7.5, 16.5, 58.0, m.street_lights, false)


func _build_trees(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var side_w: float = cfg.side_street_width
	var x_opp := x_kerb + side_w

	var bark_mat := m.ph_pbr_mat("tree_bark", "bark_brown_02", Color("9a8b7d"), 0.0, 0.94, Vector3(1.2, 1.2, 1.2), false, 0.95)
	var soil_mat := m.solid_mat("tree_soil", Color("332b22"), 0.0, 0.96)
	var rim_mat := m.solid_mat("tree_rim", Color("8d918e"), 0.0, 0.85)
	var leaf_mat_1 := m.foliage_mat("foliage_1", Color(0.72, 0.84, 0.64))
	var leaf_mat_2 := m.foliage_mat("foliage_2", Color(0.60, 0.74, 0.54))

	# Carefully placed tropical roadside trees (matching photo composition!)
	var trees := [
		# Far-left framing tree on main sidewalk
		{"pos": Vector3(-15.8, 0.0, z_kerb - 0.68), "scale": 1.15, "seed": 11, "pit": true},
		# Side street avenue trees (past our awning!)
		{"pos": Vector3(x_kerb - 0.65, 0.0, -7.8), "scale": 1.24, "seed": 23, "pit": true},
		{"pos": Vector3(x_kerb - 0.65, 0.0, -21.0), "scale": 1.18, "seed": 37, "pit": true},
		{"pos": Vector3(x_kerb - 0.65, 0.0, -35.5), "scale": 1.12, "seed": 53, "pit": true},
		# Opposite side-street trees
		{"pos": Vector3(x_opp + 0.72, 0.0, -10.5), "scale": 1.06, "seed": 71, "pit": true},
		{"pos": Vector3(x_opp + 0.72, 0.0, -26.5), "scale": 1.12, "seed": 89, "pit": true},
		# Opposite main-street sidewalk tree (neatly on sidewalk, never in road!)
		{"pos": Vector3(x_opp + 1.4, 0.0, z_kerb + cfg.main_street_width + 1.1), "scale": 1.25, "seed": 103, "pit": true},
	]
	for t in trees:
		_build_tropical_tree(parent, t.pos, t.scale, t.seed, t.pit, m, bark_mat, soil_mat, rim_mat, leaf_mat_1, leaf_mat_2)


func _build_tropical_tree(
	parent: Node3D,
	pos: Vector3,
	sc: float,
	seed_val: int,
	with_pit: bool,
	m: Mats,
	bark_mat: Material,
	soil_mat: Material,
	rim_mat: Material,
	leaf_mat_1: Material,
	leaf_mat_2: Material
) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	if with_pit:
		m.box(tree, Vector3(0, 0.018, 0), Vector3(1.18, 0.036, 1.18), rim_mat, false)
		m.box(tree, Vector3(0, 0.025, 0), Vector3(0.96, 0.032, 0.96), soil_mat, false)

	var glb_path := "res://street/models/tropical_tree_a.glb" if seed_val % 2 == 0 else "res://street/models/tropical_tree_b.glb"
	var lmat := leaf_mat_1 if seed_val % 3 != 0 else leaf_mat_2
	var yaw := fmod(float(seed_val) * 1.73, TAU)
	m.spawn_glb(tree, glb_path, Vector3.ZERO, yaw, Vector3.ONE * sc, {
		"tree_bark": bark_mat,
		"tree_foliage": lmat,
	})


func _build_vehicles(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var kerb_h: float = cfg.kerb_height
	var road_y := -kerb_h

	# 1. Sleek Malaysian sedans/hatchbacks (matches silver sedan driving down side street in photo!)
	_build_car(parent, Vector3(x_kerb + 7.6, road_y, -10.5), PI, Color("aeb6be"), true, m) # Silver sedan heading -z
	_build_car(parent, Vector3(x_kerb + 3.4, road_y, -23.5), PI, Color("3c4b5c"), true, m) # Dark metallic sedan further down
	_build_car(parent, Vector3(x_kerb + 9.2, road_y, -28.5), 0.0, Color("6c2c2e"), true, m) # Maroon sedan further back opposite lane
	_build_car(parent, Vector3(-18.5, road_y, z_kerb + 1.6), PI * 0.5, Color("dcdcd6"), false, m) # White hatchback parked along main street

	# 2. Cluster of Malaysian parked motorbikes / scooters along side-street kerb (natural varied angles!)
	var bike_colors := [
		Color("b52624"),
		Color("22252a"),
		Color("244a7a"),
		Color("3a3f46"),
		Color("8f2026"),
	]
	var bike_yaws := [-0.88, -1.02, -0.78, -0.95, -0.84]
	for i in range(bike_colors.size()):
		var bz := 1.6 - i * 1.32
		var bx := x_kerb + 0.95 + float(i % 2) * 0.08
		_build_motorbike(parent, Vector3(bx, road_y, bz), bike_yaws[i], bike_colors[i], m)


func _build_car(parent: Node3D, pos: Vector3, rot_y: float, body_col: Color, lights_on: bool, m: Mats) -> void:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = rot_y
	parent.add_child(car)

	var paint := m.solid_mat("car_paint_%s" % body_col.to_html(false), body_col, 0.38, 0.28, 0.50)
	var head_mat := m.emissive_mat("car_headlight_%s" % str(lights_on), Color("fff9ea"), Color("ffefc8"), 3.6 if lights_on else 0.08, m.headlight_materials)
	var tail_mat := m.emissive_mat("car_taillight_%s" % str(lights_on), Color("b81818"), Color("ff241c"), 3.8 if lights_on else 0.08, m.taillight_materials)

	m.spawn_glb(car, "res://street/models/car_sedan.glb", Vector3.ZERO, 0.0, Vector3.ONE, {
		"car_paint": paint,
		"car_headlight": head_mat,
		"car_taillight": tail_mat,
	})

	if lights_on:
		# Subtle red taillight glow on road behind moving/idling cars
		m.add_omni(car, Vector3(0, 0.65, -2.45), Color("ff3222"), 0.55, 3.8, m.street_lights, false)


func _build_motorbike(parent: Node3D, pos: Vector3, rot_y: float, fairing_col: Color, m: Mats) -> void:
	var bike := Node3D.new()
	bike.position = pos
	bike.rotation.y = rot_y
	bike.rotation.z = 0.09
	parent.add_child(bike)

	var paint := m.solid_mat("bike_paint_%s" % fairing_col.to_html(false), fairing_col, 0.42, 0.26, 0.65)
	m.spawn_glb(bike, "res://street/models/motorbike.glb", Vector3.ZERO, 0.0, Vector3.ONE, {
		"bike_paint": paint,
	})


func _build_pedestrians(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.unit_max_x + cfg.five_foot_width
	var z_kerb: float = cfg.unit_front_z + cfg.five_foot_width
	var kerb_h: float = cfg.kerb_height
	var x_opp: float = x_kerb + float(cfg.side_street_width)

	# Note: strictly outside our empty interior (sidewalk, five-foot way, crossing, distant opposite sidewalk!)
	var folks := [
		# Foreground man walking across main street near zebra crossing (matches photo!)
		{"pos": Vector3(-3.9, -kerb_h, z_kerb + 1.45), "rot": 0.95, "shirt": Color("c8d0d8"), "pants": Color("2a2e34"), "skin": Color("b88864"), "hijab": Color(0, 0, 0, 0), "bag": false, "stride": 0.38},
		# Man with backpack walking down the right five-foot way under the awning (matches photo!)
		{"pos": Vector3(x_kerb - 1.05, 0.0, 2.1), "rot": PI + 0.06, "shirt": Color("6a7268"), "pants": Color("323532"), "skin": Color("a87a58"), "hijab": Color(0, 0, 0, 0), "bag": true, "stride": 0.34},
		# Woman in headscarf walking along five-foot way outside FARMASI
		{"pos": Vector3(-8.2, 0.0, 6.45), "rot": 1.35, "shirt": Color("8e5c64"), "pants": Color("2d2b30"), "skin": Color("bd8e6c"), "hijab": Color("d8c4bc"), "bag": false, "stride": 0.24},
		# Pedestrian browsing outside KEDAI RUNCIT
		{"pos": Vector3(-13.8, 0.0, 5.15), "rot": 2.95, "shirt": Color("2d425a"), "pants": Color("282a2e"), "skin": Color("9a6e4e"), "hijab": Color(0, 0, 0, 0), "bag": false, "stride": 0.04},
		# Distant pedestrians along opposite shophouse sidewalk
		{"pos": Vector3(x_opp + 1.15, 0.0, -5.8), "rot": -2.7, "shirt": Color("d6cbb8"), "pants": Color("32363e"), "skin": Color("b48462"), "hijab": Color(0, 0, 0, 0), "bag": false, "stride": 0.25},
		{"pos": Vector3(x_opp + 1.35, 0.0, -13.2), "rot": 0.2, "shirt": Color("406278"), "pants": Color("26282e"), "skin": Color("a87856"), "hijab": Color("3a4252"), "bag": false, "stride": 0.22},
	]
	for i in range(folks.size()):
		var f: Dictionary = folks[i]
		_build_person(parent, f.pos, f.rot, f.shirt, f.pants, f.skin, f.hijab, f.bag, f.stride, i, m)


func _build_person(
	parent: Node3D,
	pos: Vector3,
	rot_y: float,
	shirt_col: Color,
	pants_col: Color,
	skin_col: Color,
	hijab_col: Color,
	has_bag: bool,
	_stride: float,
	idx: int,
	m: Mats
) -> void:
	var shirt := m.solid_mat("ped_shirt_%d" % idx, shirt_col, 0.0, 0.82)
	var pants := m.solid_mat("ped_pants_%d" % idx, pants_col, 0.0, 0.85)
	var skin := m.solid_mat("ped_skin_%d" % idx, skin_col, 0.0, 0.62)
	var accent_col := hijab_col if hijab_col.a > 0.5 else Color("282c32")
	var accent := m.solid_mat("ped_accent_%d" % idx, accent_col, 0.0, 0.80)

	var glb_path := "res://street/models/pedestrian_walk.glb"
	if hijab_col.a > 0.5:
		glb_path = "res://street/models/pedestrian_hijab.glb"
	elif has_bag:
		glb_path = "res://street/models/pedestrian_backpack.glb"

	m.spawn_glb(parent, glb_path, pos, rot_y, Vector3.ONE, {
		"ped_shirt": shirt,
		"ped_pants": pants,
		"ped_skin": skin,
		"ped_accent": accent,
	})


func _build_side_street_continuation(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Shophouse block behind the back service lane (z < -8.0) so looking down the side street has realistic depth!
	var x1: float = cfg.unit_max_x
	var z_start: float = cfg.unit_back_z - cfg.service_lane_width
	var concrete_aged := m.ph_pbr_mat("concrete_aged", "concrete_wall_006", Color("aeb5bc"), 0.0, 0.92, Vector3(0.26, 0.26, 0.26), true, 0.90)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)

	var signs := ["sign_kedai_runcit.png", "sign_dobi.png", "sign_kedai_telefon.png", "sign_bakeri.png"]
	for i in range(4):
		var cz := z_start - 3.0 - i * 6.0
		m.box(parent, Vector3(x1 - 4.5, 3.8, cz), Vector3(9.0, 7.6, 5.96), concrete_aged)
		m.box(parent, Vector3(x1 + 0.12, 3.85, cz), Vector3(0.22, 0.90, 5.5), dark_metal)
		var sq := m.quad(parent, Vector3(x1 + 0.24, 3.85, cz), Vector2(5.4, 0.84), m.sign_mat(signs[i % signs.size()], 0.78), false)
		sq.rotation.y = PI * 0.5
		# Ground floor shuttered/lit recess
		m.box(parent, Vector3(x1 - 0.15, 1.6, cz), Vector3(0.35, 3.1, 5.2), dark_metal)
		var eave := m.box(parent, Vector3(x1 - 1.2, 7.85, cz), Vector3(3.4, 0.16, 6.0), roof_red)
		eave.rotation.z = -0.20
