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

	var asphalt_mat := m.pbr_mat(
		"asphalt",
		"asphalt_albedo.png",
		"asphalt_normal.png",
		"asphalt_rough.png",
		Color.WHITE,
		0.0,
		0.82,
		Vector3(0.22, 0.22, 0.22),
		true,
		0.9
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

	var bark_mat := m.solid_mat("tree_bark", Color("45372b"), 0.0, 0.92)
	var soil_mat := m.solid_mat("tree_soil", Color("332b22"), 0.0, 0.96)
	var rim_mat := m.solid_mat("tree_rim", Color("8d918e"), 0.0, 0.85)
	var leaf_mat_1 := m.foliage_mat("foliage_1", Color(0.68, 0.80, 0.60))
	var leaf_mat_2 := m.foliage_mat("foliage_2", Color(0.54, 0.68, 0.48))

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

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	# Slightly crooked natural tropical trunk
	var h1 := 2.35 * sc
	var h2 := 1.45 * sc
	m.cyl(tree, Vector3(0, h1 * 0.5, 0), 0.19 * sc, h1, bark_mat, 0.13 * sc, 10)
	var upper := m.cyl(tree, Vector3(0.06 * sc, h1 + h2 * 0.45, -0.04 * sc), 0.13 * sc, h2, bark_mat, 0.08 * sc, 9)
	upper.rotation.z = -0.08

	# 6 spreading main limbs with lush crossed alpha-cutout leaf-cluster canopies!
	var crown_base := Vector3(0.06 * sc, h1 + h2 * 0.72, -0.04 * sc)
	var branch_count := 6
	for i in range(branch_count):
		var a := (TAU * float(i) / float(branch_count)) + rng.randf_range(-0.22, 0.22)
		var blen := rng.randf_range(1.95, 2.75) * sc
		var pitch := rng.randf_range(0.62, 0.98)
		var dir := Vector3(cos(a) * sin(pitch), cos(pitch), sin(a) * sin(pitch))
		var mid := crown_base + dir * (blen * 0.5)
		var tip := crown_base + dir * blen

		var br := m.cyl(tree, mid, 0.075 * sc, blen, bark_mat, 0.032 * sc, 7)
		var up_axis := dir.normalized()
		var right_axis := up_axis.cross(Vector3.FORWARD)
		if right_axis.length_squared() < 0.01:
			right_axis = up_axis.cross(Vector3.RIGHT)
		right_axis = right_axis.normalized()
		var fwd_axis := right_axis.cross(up_axis).normalized()
		br.basis = Basis(right_axis, up_axis, fwd_axis)

		# Cluster of multi-angled crossed leaf cards around each branch tip & mid-branch
		for cl in range(3):
			var cpos := tip.lerp(mid, float(cl) * 0.28) + Vector3(
				rng.randf_range(-0.55, 0.55) * sc,
				rng.randf_range(-0.22, 0.42) * sc,
				rng.randf_range(-0.55, 0.55) * sc
			)
			var card_sz := rng.randf_range(1.75, 2.45) * sc
			var lmat := leaf_mat_1 if (i + cl) % 2 == 0 else leaf_mat_2
			# 3 intersecting angled cards per cluster = full volumetric lush canopy from every angle!
			for k in range(3):
				var q := m.quad(tree, cpos, Vector2(card_sz, card_sz), lmat, true)
				q.rotation = Vector3(
					rng.randf_range(-0.48, 0.48),
					float(k) * (PI / 3.0) + rng.randf_range(-0.2, 0.2),
					rng.randf_range(-0.25, 0.25)
				)
	# Top crown cap cluster
	for k in range(4):
		var q := m.quad(tree, crown_base + Vector3(0, 1.55 * sc, 0), Vector2(2.45 * sc, 2.45 * sc), leaf_mat_1, true)
		q.rotation = Vector3(rng.randf_range(-0.35, 0.35), float(k) * (PI * 0.25), rng.randf_range(-0.2, 0.2))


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

	var paint := m.solid_mat("car_paint_%s" % body_col.to_html(false), body_col, 0.32, 0.36, 0.35)
	var trim_dark := m.solid_mat("car_trim", Color("1c1f22"), 0.15, 0.58)
	var glass := m.solid_mat("car_glass", Color("1b242c"), 0.18, 0.16, 0.45)
	var tyre := m.solid_mat("car_tyre", Color("18191b"), 0.0, 0.88)
	var rim := m.solid_mat("car_rim", Color("9aa0a6"), 0.75, 0.30)
	var plate_bg := m.solid_mat("car_plate", Color("121416"), 0.0, 0.5)
	var head_mat := m.emissive_mat("car_headlight", Color("fff9ea"), Color("ffefc8"), 3.6 if lights_on else 0.1, m.headlight_materials)
	var tail_mat := m.emissive_mat("car_taillight", Color("b81818"), Color("ff241c"), 3.8 if lights_on else 0.1, m.taillight_materials)
	var rev_mat := m.solid_mat("car_reverse", Color("dce0e4"), 0.1, 0.22)

	# Smooth sculpted car silhouette extruded along X width (local +Z = front, -Z = rear!)
	var body_mesh := _make_car_body_mesh(1.74)
	m.part(car, body_mesh, Vector3.ZERO, paint, true)

	# Upper cabin glasshouse slightly narrower for realistic tumblehome!
	var cabin_mesh := _make_car_cabin_mesh(1.48)
	m.part(car, cabin_mesh, Vector3.ZERO, glass, false)
	# Painted roof cap & flush side pillars framing the glass windows!
	m.box(car, Vector3(0, 1.375, -0.26), Vector3(1.42, 0.055, 1.50), paint)
	for sx in [-0.715, 0.715]:
		m.box(car, Vector3(sx, 1.13, -0.20), Vector3(0.05, 0.44, 0.09), trim_dark)

	# Lower dark bumper valances & grille
	m.box(car, Vector3(0, 0.32, 2.08), Vector3(1.66, 0.24, 0.14), trim_dark)
	m.box(car, Vector3(0, 0.52, 2.13), Vector3(0.92, 0.20, 0.05), trim_dark)
	m.box(car, Vector3(0, 0.32, -2.06), Vector3(1.66, 0.24, 0.14), trim_dark)
	# License plates (front & rear)
	m.box(car, Vector3(0, 0.44, 2.155), Vector3(0.42, 0.10, 0.02), plate_bg, false)
	m.box(car, Vector3(0, 0.58, -2.125), Vector3(0.42, 0.10, 0.02), plate_bg, false)

	# Glowing headlights & taillights (with reverse light accents)!
	for sx in [-0.62, 0.62]:
		m.box(car, Vector3(sx, 0.64, 2.08), Vector3(0.32, 0.14, 0.10), head_mat, false)
		m.box(car, Vector3(sx, 0.73, -2.06), Vector3(0.36, 0.13, 0.09), tail_mat, false)
		m.box(car, Vector3(sx * 0.72, 0.73, -2.07), Vector3(0.11, 0.07, 0.08), rev_mat, false)
		# Side mirrors
		m.box(car, Vector3(sx * 1.46, 0.96, 0.62), Vector3(0.18, 0.10, 0.12), paint)

	# 4 Wheels (rubber tyres + recessed metallic alloy rims)
	for sx in [-0.82, 0.82]:
		for sz in [-1.26, 1.28]:
			var w := m.cyl(car, Vector3(sx, 0.31, sz), 0.31, 0.21, tyre, -1.0, 20)
			w.rotation.z = PI * 0.5
			var hub := m.cyl(car, Vector3(sx + signf(sx) * 0.015, 0.31, sz), 0.17, 0.19, rim, -1.0, 14, false)
			hub.rotation.z = PI * 0.5

	if lights_on:
		# Subtle red taillight glow on road behind moving/idling cars
		m.add_omni(car, Vector3(0, 0.65, -2.45), Color("ff3222"), 0.55, 3.8, m.street_lights, false)


func _make_car_body_mesh(width: float) -> ArrayMesh:
	# Side profile (z, y) from rear bumper over hood and back along underbody (CCW in ZY)
	var prof := PackedVector2Array([
		Vector2(-2.08, 0.24),
		Vector2(-2.11, 0.58),
		Vector2(-2.02, 0.88),
		Vector2(-1.55, 0.95),
		Vector2(-1.05, 1.38),
		Vector2(0.45, 1.38),
		Vector2(1.06, 0.94),
		Vector2(1.94, 0.80),
		Vector2(2.14, 0.56),
		Vector2(2.10, 0.24),
	])
	return _extrude_zy_profile(prof, width)


func _make_car_cabin_mesh(width: float) -> ArrayMesh:
	var prof := PackedVector2Array([
		Vector2(-1.46, 0.91),
		Vector2(-1.02, 1.35),
		Vector2(0.42, 1.35),
		Vector2(1.02, 0.91),
	])
	return _extrude_zy_profile(prof, width)


func _extrude_zy_profile(prof: PackedVector2Array, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := width * 0.5
	var n := prof.size()
	# Extruded perimeter band
	for i in range(n):
		var p0 := prof[i]
		var p1 := prof[(i + 1) % n]
		var a := Vector3(-hx, p0.y, p0.x)
		var b := Vector3(hx, p0.y, p0.x)
		var c := Vector3(hx, p1.y, p1.x)
		var d := Vector3(-hx, p1.y, p1.x)
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
		st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
	# Side caps (left -hx, right +hx) via fan from centroid
	var cen := Vector2.ZERO
	for p in prof:
		cen += p
	cen /= float(n)
	for i in range(n):
		var p0 := prof[i]
		var p1 := prof[(i + 1) % n]
		# Right side (+hx)
		st.add_vertex(Vector3(hx, cen.y, cen.x))
		st.add_vertex(Vector3(hx, p0.y, p0.x))
		st.add_vertex(Vector3(hx, p1.y, p1.x))
		# Left side (-hx)
		st.add_vertex(Vector3(-hx, cen.y, cen.x))
		st.add_vertex(Vector3(-hx, p1.y, p1.x))
		st.add_vertex(Vector3(-hx, p0.y, p0.x))
	st.generate_normals()
	return st.commit()


func _build_motorbike(parent: Node3D, pos: Vector3, rot_y: float, fairing_col: Color, m: Mats) -> void:
	var bike := Node3D.new()
	bike.position = pos
	bike.rotation.y = rot_y
	bike.rotation.z = 0.09 # Slight realistic kickstand lean!
	parent.add_child(bike)

	var paint := m.solid_mat("bike_paint_%s" % fairing_col.to_html(false), fairing_col, 0.42, 0.28, 0.65)
	var black := m.solid_mat("bike_black", Color("181a1d"), 0.1, 0.78)
	var seat_mat := m.solid_mat("bike_seat", Color("222326"), 0.0, 0.78)
	var alloy := m.solid_mat("bike_alloy", Color("464c52"), 0.75, 0.32)
	var chrome := m.solid_mat("bike_chrome", Color("9aa2a8"), 0.85, 0.25)
	var tail_mat := m.solid_mat("bike_tail", Color("9c1c1c"), 0.1, 0.25)
	var head_mat := m.solid_mat("bike_head", Color("cfd8de"), 0.2, 0.18)

	# Front & rear wheels (realistic dark gunmetal alloy hubs inside matte black tyres!)
	for wz in [-0.60, 0.64]:
		var w := m.cyl(bike, Vector3(0, 0.27, wz), 0.27, 0.095, black, -1.0, 18)
		w.rotation.z = PI * 0.5
		var rim := m.cyl(bike, Vector3(0, 0.27, wz), 0.15, 0.098, alloy, -1.0, 12, false)
		rim.rotation.z = PI * 0.5
		var hub := m.cyl(bike, Vector3(0, 0.27, wz), 0.055, 0.115, chrome, -1.0, 10, false)
		hub.rotation.z = PI * 0.5

	# Front forks & mudguard
	for sx in [-0.085, 0.085]:
		var fork := m.cyl(bike, Vector3(sx, 0.56, 0.54), 0.018, 0.64, chrome, -1.0, 8)
		fork.rotation.x = 0.34
	m.box(bike, Vector3(0, 0.49, 0.64), Vector3(0.13, 0.045, 0.34), paint)

	# Front leg-shield & sleek angled cowling fairing + smoked visor
	var cowl := m.box(bike, Vector3(0, 0.66, 0.42), Vector3(0.32, 0.44, 0.22), paint)
	cowl.rotation.x = 0.30
	m.box(bike, Vector3(0, 0.92, 0.40), Vector3(0.24, 0.14, 0.20), paint)
	var visor := m.box(bike, Vector3(0, 1.03, 0.42), Vector3(0.20, 0.14, 0.04), black)
	visor.rotation.x = -0.35
	m.box(bike, Vector3(0, 0.92, 0.50), Vector3(0.15, 0.09, 0.04), head_mat, false)

	# Handlebars + grips + mirrors
	var bar := m.cyl(bike, Vector3(0, 0.98, 0.36), 0.015, 0.66, black, -1.0, 8)
	bar.rotation.z = PI * 0.5
	for sx in [-0.26, 0.26]:
		m.cyl(bike, Vector3(sx, 1.07, 0.36), 0.008, 0.16, black, -1.0, 6, false)
		m.box(bike, Vector3(sx * 1.12, 1.15, 0.36), Vector3(0.11, 0.065, 0.025), black, false)

	# Step-through body frame & engine casing
	m.box(bike, Vector3(0, 0.46, -0.05), Vector3(0.28, 0.26, 0.72), black)
	m.box(bike, Vector3(0, 0.60, -0.26), Vector3(0.32, 0.24, 0.68), paint)
	# Contoured black seat
	var seat := m.box(bike, Vector3(0, 0.76, -0.22), Vector3(0.27, 0.11, 0.66), seat_mat)
	seat.rotation.x = -0.05
	# Rear mudguard + taillight + chrome exhaust muffler
	var mud := m.box(bike, Vector3(0, 0.56, -0.74), Vector3(0.16, 0.24, 0.08), black)
	mud.rotation.x = 0.38
	m.box(bike, Vector3(0, 0.68, -0.68), Vector3(0.16, 0.09, 0.06), tail_mat, false)
	var exhaust := m.cyl(bike, Vector3(0.17, 0.34, -0.44), 0.045, 0.68, chrome, 0.032, 10)
	exhaust.rotation.x = PI * 0.5 + 0.14
	# Kickstand
	var stand := m.cyl(bike, Vector3(-0.14, 0.17, -0.10), 0.012, 0.34, black, -1.0, 6, false)
	stand.rotation.z = 0.32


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
	stride: float,
	idx: int,
	m: Mats
) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = rot_y
	parent.add_child(p)

	var shirt := m.solid_mat("ped_shirt_%d" % idx, shirt_col, 0.0, 0.82)
	var pants := m.solid_mat("ped_pants_%d" % idx, pants_col, 0.0, 0.85)
	var skin := m.solid_mat("ped_skin_%d" % idx, skin_col, 0.0, 0.65)
	var hair := m.solid_mat("ped_hair", Color("1a1817"), 0.0, 0.72)
	var shoe := m.solid_mat("ped_shoe", Color("262220"), 0.0, 0.65)
	var bag_mat := m.solid_mat("ped_bag", Color("282c32"), 0.0, 0.78)

	# Legs in natural walking stride
	for side in [-1.0, 1.0]:
		var leg_piv := Node3D.new()
		leg_piv.position = Vector3(side * 0.10, 0.88, 0)
		leg_piv.rotation.x = side * stride
		p.add_child(leg_piv)
		m.cyl(leg_piv, Vector3(0, -0.40, 0), 0.068, 0.80, pants, 0.088, 10)
		m.box(leg_piv, Vector3(0, -0.82, 0.05), Vector3(0.11, 0.08, 0.22), shoe)

	# Torso & shoulders
	m.cyl(p, Vector3(0, 1.15, 0), 0.16, 0.56, shirt, 0.19, 12)
	m.sphere(p, Vector3(0, 1.40, 0), 0.195, 0.16, shirt)

	# Arms swinging opposite to legs
	for side in [-1.0, 1.0]:
		var arm_piv := Node3D.new()
		arm_piv.position = Vector3(side * 0.22, 1.38, 0)
		arm_piv.rotation.x = -side * stride * 0.85
		arm_piv.rotation.z = side * 0.08
		p.add_child(arm_piv)
		m.cyl(arm_piv, Vector3(0, -0.14, 0), 0.052, 0.28, shirt, 0.062, 8)
		m.cyl(arm_piv, Vector3(0, -0.36, 0), 0.040, 0.26, skin, 0.048, 8)

	# Neck & head
	m.cyl(p, Vector3(0, 1.48, 0), 0.052, 0.10, skin, -1.0, 8)
	m.sphere(p, Vector3(0, 1.60, 0), 0.115, 0.24, skin)
	if hijab_col.a > 0.5:
		var hmat := m.solid_mat("ped_hijab_%d" % idx, hijab_col, 0.0, 0.82)
		m.sphere(p, Vector3(0, 1.61, -0.02), 0.128, 0.26, hmat)
		m.cyl(p, Vector3(0, 1.43, -0.01), 0.15, 0.22, hmat, 0.12, 10)
	else:
		m.sphere(p, Vector3(0, 1.64, -0.015), 0.118, 0.17, hair)

	if has_bag:
		m.box(p, Vector3(0, 1.20, -0.19), Vector3(0.28, 0.40, 0.15), bag_mat)


func _build_side_street_continuation(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Shophouse block behind the back service lane (z < -8.0) so looking down the side street has realistic depth!
	var x1: float = cfg.unit_max_x
	var z_start: float = cfg.unit_back_z - cfg.service_lane_width
	var concrete_aged := m.pbr_mat("concrete_aged", "concrete_aged_albedo.png", "concrete_aged_normal.png", "", Color.WHITE, 0.0, 0.88, Vector3(0.24, 0.24, 0.24), true, 0.85)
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
