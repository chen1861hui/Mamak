extends RefCounted

const Mats = preload("res://street/street_materials.gd")
const Traffic = preload("res://art/traffic.gd")
enum PedestrianBody { MAN, WOMAN }

const DRAIN_GRILLE_PATH := "res://art/props/drain_grille.glb"
const STREETLIGHT_PATH := "res://art/props/streetlight.glb"
const STEP_THROUGH_PATH := "res://art/props/step_through.glb"
const DINING_TABLE_PATH := "res://art/props/dining_table.glb"
const CHAIR_RED_PATH := "res://art/props/chair_red.glb"
const CHAIR_GREEN_PATH := "res://art/props/chair_green.glb"
const CONDIMENTS_PATH := "res://art/props/condiments.glb"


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
	_build_street_furniture(props, m, cfg)
	_build_side_street_continuation(props, m, cfg)


func dress_exterior_table(table_body: Node3D, table_number: int, locked: bool, m: Mats) -> void:
	# table_body origin is at y = 0.40 (center of 0.80m collider), so floor is local y = -0.40.
	# Never alter table_body's position, rotation, collider, tag, or metadata!
	var floor_y := -0.40
	var tbl := m.spawn_glb(table_body, DINING_TABLE_PATH, Vector3(0.0, floor_y, 0.0), 0.0, Vector3(1.06, 1.05, 1.12))
	if locked and tbl != null:
		# Subtle muted top tint so locked expansion tables 09-11 stay visually distinguishable
		var muted := m.solid_mat("locked_table_top", Color("969b96"), 0.18, 0.52)
		_tint_first_top_surface(tbl, muted)

	# Chairs at local x = +-0.92 facing inward toward table (+X on left, -X on right -> +Z faces table!)
	var chair_l_path := CHAIR_GREEN_PATH if locked else CHAIR_RED_PATH
	var chair_r_path := CHAIR_GREEN_PATH if locked else (CHAIR_RED_PATH if table_number % 2 == 0 else CHAIR_GREEN_PATH)
	m.spawn_glb(table_body, chair_l_path, Vector3(-0.92, floor_y, 0.0), PI * 0.5, Vector3.ONE)
	m.spawn_glb(table_body, chair_r_path, Vector3(0.92, floor_y, 0.0), -PI * 0.5, Vector3.ONE)

	# Condiments caddy on active five-foot-way tables 07-08 (keep center surface clean for plated roti!)
	if not locked:
		m.spawn_glb(table_body, CONDIMENTS_PATH, Vector3(0.0, 0.39, -0.27), 0.0, Vector3.ONE)


func _tint_first_top_surface(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var smat := mi.mesh.surface_get_material(0)
			if smat != null and smat.resource_name.to_lower().find("top") != -1:
				mi.set_surface_override_material(0, mat)
	for child in node.get_children():
		_tint_first_top_surface(child, mat)


func _build_roads_and_paving(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width
	var main_w: float = cfg.main_street_width
	var sl_z0: float = cfg.service_lane_z_min
	var sl_z1: float = cfg.service_lane_z_max

	# Real Poly Haven CC0 asphalt_02 + world-space patchy wear variation!
	var asphalt_mat := m.weather_mat(
		"asphalt_w",
		"asphalt_02",
		Color("adb2b8"),
		0.24,
		0.88,
		0.92,
		0.0,
		0.18,
		0.0,
		0.0,
		0.0
	)
	# Crisp light-grey concrete sidewalk tiles (Poly Haven floor_tiles_06 + weather wear shader!)
	var paving_mat := m.weather_mat(
		"paving_w",
		"floor_tiles_06",
		Color("d6d8d4"),
		0.55,
		0.72,
		0.82,
		0.0,
		0.14,
		0.0,
		0.0,
		0.0
	)
	# Expansion pad warm-stone concrete finish (under awning for tables 09-11)
	var expansion_mat := m.weather_mat(
		"expansion_pad_w",
		"floor_tiles_06",
		Color("e0d8c4"),
		0.58,
		0.68,
		0.78,
		0.0,
		0.12,
		0.0,
		0.0,
		0.0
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
	var lane_mat := m.weather_mat(
		"service_lane_w",
		"asphalt_02",
		Color("95999d"),
		0.30,
		0.85,
		0.94,
		0.0,
		0.20,
		0.0,
		0.0,
		0.0
	)

	# Continuous road asphalt base plane (top at y = -kerb_h)
	m.box(parent, Vector3(4.0, -kerb_h - 0.10, -18.0), Vector3(135.0, 0.20, 145.0), asphalt_mat, false)

	# Corner five-foot-way & sidewalk slab (z = sl_z1 .. z_kerb, x = -36 .. x_kerb) with smooth curved corner!
	# Ends cleanly at sl_z1 (-3.20) so the rear service lane (z = -8.60..-3.20) is flush for the delivery lorry!
	_build_rounded_sidewalk(parent, -36.0, x_kerb, sl_z1, z_kerb, r, kerb_h, paving_mat, m)

	# Side-street sidewalk block continuing past the rear service lane (z = -48 .. sl_z0)
	m.box(parent, Vector3(-12.5, -kerb_h * 0.5, (-48.0 + sl_z0) * 0.5), Vector3(46.3, kerb_h, sl_z0 - (-48.0)), paving_mat, false)

	# Service lane rear tarmac strip (y = -0.035, smooth ramp for lorry & abang!)
	m.box(parent, Vector3(-4.0, -0.075, (sl_z0 + sl_z1) * 0.5), Vector3(36.0, 0.08, sl_z1 - sl_z0 + 0.12), lane_mat, false)

	# Awning expansion area pad visual inset + subtle painted border markers (x = 8.10..10.50, z = -2.20..6.40)
	var exp_cx: float = (cfg.expansion_x_min + cfg.expansion_x_max) * 0.5
	var exp_cz: float = (cfg.expansion_z_min + cfg.expansion_z_max) * 0.5
	var exp_w: float = cfg.expansion_x_max - cfg.expansion_x_min
	var exp_d: float = cfg.expansion_z_max - cfg.expansion_z_min
	m.box(parent, Vector3(exp_cx, -0.045, exp_cz), Vector3(exp_w, 0.094, exp_d), expansion_mat, false)
	var mark := m.solid_mat("expansion_mark", Color("c86e33"), 0.0, 0.72)
	m.box(parent, Vector3(exp_cx, 0.005, cfg.expansion_z_min), Vector3(exp_w - 0.04, 0.006, 0.06), mark, false)
	m.box(parent, Vector3(exp_cx, 0.005, cfg.expansion_z_max), Vector3(exp_w - 0.04, 0.006, 0.06), mark, false)
	m.box(parent, Vector3(cfg.expansion_x_min + 0.03, 0.005, exp_cz), Vector3(0.06, 0.006, exp_d), mark, false)
	m.box(parent, Vector3(cfg.expansion_x_max - 0.03, 0.005, exp_cz), Vector3(0.06, 0.006, exp_d), mark, false)

	# Opposite sidewalk across the side street (x >= x_kerb + side_w)
	var x_opp := x_kerb + side_w
	m.box(parent, Vector3(x_opp + 5.5, -kerb_h * 0.5, -20.0), Vector3(11.0, kerb_h, 58.0), paving_mat, false)

	# Opposite sidewalk across the main street (z >= z_kerb + main_w, stopping west of intersection!)
	var z_opp := z_kerb + main_w
	m.box(parent, Vector3(-11.0, -kerb_h * 0.5, z_opp + 5.5), Vector3(40.0, kerb_h, 11.0), paving_mat, false)

	# Yellow tactile paving warning strip right at the corner ramp facing the zebra crossing!
	m.box(parent, Vector3(x_kerb - 2.35, 0.005, z_kerb - 0.52), Vector3(2.20, 0.010, 0.56), tactile_mat, false)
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

	var pivot := Vector2(x_min + 1.0, z_min + 1.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y_top := 0.0
	var y_bot := -height
	for i in range(pts.size()):
		var p0 := pts[i]
		var p1 := pts[(i + 1) % pts.size()]
		st.set_uv(pivot * 0.45); st.add_vertex(Vector3(pivot.x, y_top, pivot.y))
		st.set_uv(p0 * 0.45); st.add_vertex(Vector3(p0.x, y_top, p0.y))
		st.set_uv(p1 * 0.45); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(p0.x, y_bot, p0.y))
		st.set_uv(Vector2(1, 0)); st.add_vertex(Vector3(p1.x, y_bot, p1.y))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		st.set_uv(Vector2(0, 0)); st.add_vertex(Vector3(p0.x, y_bot, p0.y))
		st.set_uv(Vector2(1, 1)); st.add_vertex(Vector3(p1.x, y_top, p1.y))
		st.set_uv(Vector2(0, 1)); st.add_vertex(Vector3(p0.x, y_top, p0.y))
	st.generate_normals()
	m.part(parent, st.commit(), Vector3.ZERO, mat, false)


func _build_kerbs_and_drains(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width
	var sl_z0: float = cfg.service_lane_z_min
	var sl_z1: float = cfg.service_lane_z_max

	# Weathered painted kerb concrete materials (Poly Haven painted_plaster_wall + grime shader!)
	var kerb_white := m.weather_mat("kerb_white_w", "painted_plaster_wall", Color("e4e2d8"), 0.55, 0.55, 0.80, 0.0, 0.14, 0.25, 0.0, 0.2)
	var kerb_black := m.weather_mat("kerb_black_w", "painted_plaster_wall", Color("22262a"), 0.55, 0.55, 0.84, 0.0, 0.12, 0.20, 0.0, 0.2)
	var drain_conc := m.solid_mat("drain_concrete", Color("4d5154"), 0.0, 0.88)

	var kw := 0.22
	var seg_len := 0.62
	var idx := 0

	# 1. Front main-street black/white alternating kerb (x = -34 .. x_kerb - r)
	var x := -34.0
	while x < x_kerb - r - 0.05:
		var sl := minf(seg_len, (x_kerb - r) - x)
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x + sl * 0.5, -kerb_h * 0.5 + 0.008, z_kerb - kw * 0.42), Vector3(sl - 0.01, kerb_h + 0.016, kw), mat, false)
		x += sl
		idx += 1

	# 2. Smooth curved corner kerb segments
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

	# 3. Side street kerb from corner to service lane (z = z_kerb - r .. sl_z1), leaving service lane open!
	var z := z_kerb - r
	while z > sl_z1 + 0.05:
		var sl := minf(seg_len, z - sl_z1)
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x_kerb - kw * 0.42, -kerb_h * 0.5 + 0.008, z - sl * 0.5), Vector3(kw, kerb_h + 0.016, sl - 0.01), mat, false)
		z -= sl
		idx += 1

	# 4. Side street kerb continuing past service lane (z = sl_z0 .. -46)
	z = sl_z0
	while z > -46.0:
		var sl := minf(seg_len, z - (-46.0))
		var mat := kerb_white if idx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x_kerb - kw * 0.42, -kerb_h * 0.5 + 0.008, z - sl * 0.5), Vector3(kw, kerb_h + 0.016, sl - 0.01), mat, false)
		z -= sl
		idx += 1

	# 5. Opposite side-street kerb (x = x_kerb + side_w)
	var x_opp := x_kerb + side_w
	z = 5.0
	var oidx := 0
	while z > -46.0:
		var sl := minf(0.75, z - (-46.0))
		var mat := kerb_white if oidx % 2 == 0 else kerb_black
		m.box(parent, Vector3(x_opp + kw * 0.42, -kerb_h * 0.5 + 0.008, z - sl * 0.5), Vector3(kw, kerb_h + 0.016, sl - 0.01), mat, false)
		z -= sl
		oidx += 1

	# 6. Concrete gutter channels + Art Library cast-iron storm drain grilles (drain_grille.glb)!
	var gutter_y := -kerb_h + 0.005
	m.box(parent, Vector3(-12.0, gutter_y, z_kerb + 0.18), Vector3(42.0, 0.012, 0.36), drain_conc, false)
	m.box(parent, Vector3(x_kerb + 0.18, gutter_y, -20.0), Vector3(0.36, 0.012, 52.0), drain_conc, false)

	var grate_y := -kerb_h - 0.030
	m.spawn_glb(parent, DRAIN_GRILLE_PATH, Vector3(5.6, grate_y, z_kerb + 0.18), 0.0, Vector3.ONE)
	m.spawn_glb(parent, DRAIN_GRILLE_PATH, Vector3(-5.8, grate_y, z_kerb + 0.18), 0.0, Vector3.ONE)
	m.spawn_glb(parent, DRAIN_GRILLE_PATH, Vector3(x_kerb + 0.18, grate_y, 3.6), PI * 0.5, Vector3.ONE)
	m.spawn_glb(parent, DRAIN_GRILLE_PATH, Vector3(x_kerb + 0.18, grate_y, -10.5), PI * 0.5, Vector3.ONE)


func _build_road_markings(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var r: float = cfg.corner_kerb_radius
	var side_w: float = cfg.side_street_width
	var main_w: float = cfg.main_street_width

	var paint_white := m.solid_mat("road_paint_white", Color("d8d7cf"), 0.0, 0.85)
	var paint_yellow := m.solid_mat("road_paint_yellow", Color("d8a932"), 0.0, 0.80)
	var py := -kerb_h + 0.008

	# 1. Zebra crossing right at the main-street corner approach (matches layout-v3.md & concept photo!)
	var z_cross_center := z_kerb + 2.15
	for i in range(7):
		var zx := 1.4 + i * 1.15
		m.box(parent, Vector3(zx, py, z_cross_center), Vector3(0.56, 0.006, 3.15), paint_white, false)

	# 2. Side street L-shaped stop/junction line
	m.box(parent, Vector3(x_kerb + side_w * 0.25, py, z_kerb + 0.35), Vector3(side_w * 0.46, 0.006, 0.26), paint_white, false)
	m.box(parent, Vector3(x_kerb + side_w * 0.50, py, z_kerb - 1.25), Vector3(0.22, 0.006, 3.45), paint_white, false)

	# 3. Dashed center lane lines down the side street
	var x_mid := x_kerb + side_w * 0.5
	for i in range(13):
		var lz := 2.2 - i * 4.4
		m.box(parent, Vector3(x_mid, py, lz), Vector3(0.16, 0.006, 2.2), paint_white, false)

	# 4. Dashed center lane lines along the main street
	var z_mid := z_kerb + main_w * 0.5
	for i in range(12):
		var lx := -30.0 + i * 4.8
		m.box(parent, Vector3(lx, py, z_mid), Vector3(2.3, 0.006, 0.16), paint_white, false)

	# 5. Crisp yellow no-parking gutter line curving around corner & down side street
	var y_off := 0.44
	m.box(parent, Vector3(-12.0, py, z_kerb + y_off), Vector3(41.0, 0.006, 0.11), paint_yellow, false)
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
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var side_w: float = cfg.side_street_width
	var x_opp := x_kerb + side_w
	var sl_z0: float = cfg.service_lane_z_min

	var bulb_mat := m.emissive_mat("streetlight_bulb", Color("fff4d6"), Color("ffb85c"), 6.5, m.lamp_bulb_materials)

	# Keep all poles outside the service lane (z < sl_z0) and clear of walk-in customer paths!
	var specs := [
		{"pos": Vector3(x_kerb - 0.34, 0.0, sl_z0 - 1.2), "rot": PI * 0.5, "spot": true},
		{"pos": Vector3(x_kerb - 0.34, 0.0, -24.5), "rot": PI * 0.5, "spot": true},
		{"pos": Vector3(x_opp + 0.34, 0.0, -11.5), "rot": -PI * 0.5, "spot": true},
		{"pos": Vector3(x_opp + 0.34, 0.0, -29.0), "rot": -PI * 0.5, "spot": false},
		{"pos": Vector3(-16.5, 0.0, z_kerb - 0.34), "rot": 0.0, "spot": true},
		{"pos": Vector3(2.8, 0.0, z_kerb + cfg.main_street_width + 0.34), "rot": PI, "spot": true},
		{"pos": Vector3(x_opp + 0.35, 0.0, 4.2), "rot": -PI * 0.5, "spot": true},
	]
	for sp in specs:
		_spawn_streetlight(parent, sp.pos, sp.rot, sp.spot, m, bulb_mat)


func _spawn_streetlight(parent: Node3D, pos: Vector3, rot_y: float, add_light: bool, m: Mats, bulb_mat: Material) -> void:
	var sl := Node3D.new()
	sl.position = pos
	sl.rotation.y = rot_y
	parent.add_child(sl)

	# Art library curved streetlight pole (5.27m scaled 1.32x -> 6.95m Malaysian road lamp!)
	# In art/props/streetlight.glb, the arm projects along +Z.
	m.spawn_glb(sl, STREETLIGHT_PATH, Vector3.ZERO, 0.0, Vector3.ONE * 1.32)
	m.box(sl, Vector3(0.0, 6.82, 1.52), Vector3(0.24, 0.05, 0.44), bulb_mat, false)

	if add_light:
		# Warm 2700K Malaysian sodium streetlight pool illuminating asphalt, kerb & trees
		m.add_spot(sl, Vector3(0.0, 6.68, 1.55), Vector3(-90.0, 0.0, 0.0), Color("ffbe68"), 8.5, 17.5, 62.0, m.street_lights, false)


func _build_trees(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var side_w: float = cfg.side_street_width
	var x_opp := x_kerb + side_w
	var sl_z0: float = cfg.service_lane_z_min

	var bark_mat := m.ph_pbr_mat("tree_bark", "bark_brown_02", Color("9a8b7d"), 0.0, 0.94, Vector3(1.2, 1.2, 1.2), false, 0.95)
	var soil_mat := m.solid_mat("tree_soil", Color("332b22"), 0.0, 0.96)
	var rim_mat := m.solid_mat("tree_rim", Color("8d918e"), 0.0, 0.85)
	var leaf_mat_1 := m.foliage_mat("foliage_1", Color(0.72, 0.84, 0.64))
	var leaf_mat_2 := m.foliage_mat("foliage_2", Color(0.60, 0.74, 0.54))

	# Strictly outside the service lane (z < sl_z0) and clear of walk-in paths!
	var trees := [
		{"pos": Vector3(-18.6, 0.0, z_kerb - 0.68), "scale": 1.15, "seed": 11, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, sl_z0 - 2.6), "scale": 1.22, "seed": 23, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, -22.5), "scale": 1.18, "seed": 37, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, -36.5), "scale": 1.12, "seed": 53, "pit": true},
		{"pos": Vector3(x_opp + 0.72, 0.0, -8.5), "scale": 1.06, "seed": 71, "pit": true},
		{"pos": Vector3(x_opp + 0.72, 0.0, -24.5), "scale": 1.12, "seed": 89, "pit": true},
		{"pos": Vector3(4.8, 0.0, z_kerb + cfg.main_street_width + 0.85), "scale": 1.18, "seed": 103, "pit": true},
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


# ==============================================================================
# VEHICLES — Single-function spawners using the Art Library (game/art/traffic.gd & step_through.glb)
# ==============================================================================
func _build_vehicles(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var road_y := -kerb_h

	# Moving/idling traffic along the side street & parked hatchback on far main street
	_spawn_car(parent, Traffic.Kind.SEDAN, Vector3(x_kerb + 6.4, road_y, -11.5), PI, true, m)
	_spawn_car(parent, Traffic.Kind.SUV, Vector3(x_kerb + 2.8, road_y, -23.5), PI, true, m)
	_spawn_car(parent, Traffic.Kind.HATCHBACK, Vector3(x_kerb + 7.0, road_y, -28.0), 0.0, true, m)
	_spawn_car(parent, Traffic.Kind.HATCHBACK, Vector3(-19.5, road_y, z_kerb + 1.55), PI * 0.5, false, m)

	# Parked Malaysian scooters & motorbikes along side-street kerb (strictly south of z=5.0, clear of side-street diner entry & service lane!)
	var bike_specs := [
		{"z": 3.8, "yaw": -0.92, "scooter": true},
		{"z": 2.4, "yaw": -1.04, "scooter": false},
		{"z": 1.0, "yaw": -0.84, "scooter": true},
		{"z": -0.4, "yaw": -0.96, "scooter": true},
		{"z": -1.8, "yaw": -0.88, "scooter": false},
	]
	for b in bike_specs:
		_spawn_motorbike(parent, b.scooter, Vector3(x_kerb + 0.92, road_y, b.z), b.yaw, m)

	# Parked commuter step-through motorbike near front kerb outside FARMASI (clear of main entry x=0.15 & BAYAR exit x=-3.55!)
	_spawn_motorbike(parent, true, Vector3(-9.65, road_y, z_kerb + 0.88), 0.78, m)


func _spawn_car(parent: Node3D, kind: Traffic.Kind, pos: Vector3, rot_y: float, lights_on: bool, m: Mats) -> void:
	var car := Traffic.vehicle(kind)
	car.position = pos
	car.rotation.y = rot_y
	parent.add_child(car)

	if lights_on:
		var half_len: float = float(Traffic.LENGTHS[kind]) * 0.5
		var tail_mat := m.emissive_mat("art_car_tail", Color("b81818"), Color("ff261c"), 4.2, m.taillight_materials)
		var head_mat := m.emissive_mat("art_car_head", Color("fff8e6"), Color("ffecc2"), 3.8, m.headlight_materials)
		for sx in [-0.56, 0.56]:
			m.box(car, Vector3(sx, 0.72, -half_len + 0.04), Vector3(0.26, 0.10, 0.05), tail_mat, false)
			m.box(car, Vector3(sx, 0.64, half_len - 0.04), Vector3(0.24, 0.10, 0.05), head_mat, false)
		m.add_omni(car, Vector3(0, 0.62, -half_len - 0.35), Color("ff3222"), 0.60, 4.2, m.street_lights, false)


func _spawn_motorbike(parent: Node3D, is_scooter: bool, pos: Vector3, rot_y: float, m: Mats) -> void:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.rotation.z = 0.08
	parent.add_child(holder)

	if is_scooter:
		m.spawn_glb(holder, STEP_THROUGH_PATH, Vector3.ZERO, 0.0, Vector3.ONE)
	else:
		var bike := Traffic.vehicle(Traffic.Kind.MOTORBIKE)
		holder.add_child(bike)


# ==============================================================================
# PEDESTRIANS
# ==============================================================================
func _build_pedestrians(parent: Node3D, _m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var x_opp: float = x_kerb + float(cfg.side_street_width)

	# Keep all street pedestrians strictly outside walk-in routes & dining tables!
	var folks := [
		# Man crossing main street on the zebra crossing
		{"pos": Vector3(2.8, -kerb_h, z_kerb + 1.65), "rot": 0.95, "body": PedestrianBody.MAN, "shirt": "c4ced8", "walking": true},
		# Man walking along right side-street five-foot way / kerb
		{"pos": Vector3(7.65, 0.0, 5.15), "rot": PI + 0.06, "body": PedestrianBody.MAN, "shirt": "5b6c5e", "walking": true},
		# Woman walking along front five-foot way outside FARMASI
		{"pos": Vector3(-8.4, 0.0, 7.35), "rot": 1.38, "body": PedestrianBody.WOMAN, "shirt": "965c66", "walking": true},
		# Man browsing outside KEDAI RUNCIT
		{"pos": Vector3(-14.2, 0.0, 7.15), "rot": 2.90, "body": PedestrianBody.MAN, "shirt": "2d4964", "walking": false},
		# Opposite side-street pedestrians
		{"pos": Vector3(x_opp + 0.95, 0.0, -3.5), "rot": -2.75, "body": PedestrianBody.MAN, "shirt": "d4c8b4", "walking": true},
		{"pos": Vector3(x_opp + 1.15, 0.0, -11.2), "rot": 0.18, "body": PedestrianBody.WOMAN, "shirt": "486a82", "walking": true},
	]
	for f in folks:
		_spawn_pedestrian(parent, f.pos, f.rot, f.body, f.shirt, f.walking)


func _spawn_pedestrian(parent: Node3D, pos: Vector3, rot_y: float, body_kind: PedestrianBody, shirt_tint: String, walking: bool) -> void:
	const Person = preload("res://people/person_mh.gd")
	var rig := Person.new()
	if body_kind == PedestrianBody.WOMAN:
		rig.body = Person.Body.YOUNG_WOMAN
	elif pos.x < 0.0 or rot_y < 0.0:
		rig.body = Person.Body.OLDER_MAN
	rig.position = pos
	rig.rotation.y = rot_y
	parent.add_child(rig)
	rig.build(null, shirt_tint)
	if walking:
		# Stay close to the authored crossing or pavement position.
		var step := Vector3(sin(rot_y), 0.0, cos(rot_y)) * 0.8
		rig.position = pos - step
		rig.pose(false, 0.016)
		var route := rig.create_tween().set_loops()
		route.tween_callback(rig.set_rotation.bind(Vector3(0.0, rot_y, 0.0)))
		route.tween_property(rig, "position", pos + step, 1.6).from(pos - step)
		route.tween_callback(rig.set_rotation.bind(Vector3(0.0, rot_y + PI, 0.0)))
		route.tween_property(rig, "position", pos - step, 1.6).from(pos + step)


func _build_street_furniture(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	# Malaysian municipal hooded dustbins along the kerb edge (strictly clear of walk-in routes & tables!)
	_build_street_dustbin(parent, Vector3(-7.20, 0.0, z_kerb - 0.44), 0.0, m)
	_build_street_dustbin(parent, Vector3(x_kerb - 0.48, 0.0, -2.72), PI * 0.5, m)


func _build_street_dustbin(parent: Node3D, pos: Vector3, rot_y: float, m: Mats) -> void:
	var bin := Node3D.new()
	bin.position = pos
	bin.rotation.y = rot_y
	parent.add_child(bin)

	var conc := m.solid_mat("bin_base", Color("6e7270"), 0.0, 0.90)
	var green := m.solid_mat("bin_green", Color("21663c"), 0.08, 0.55)
	var dark := m.solid_mat("bin_liner", Color("1c1f20"), 0.10, 0.72)
	var stripe := m.solid_mat("bin_stripe", Color("e4c03c"), 0.0, 0.45)

	# Concrete plinth pad + tapered green body + reflective yellow band + hooded top with dark opening
	m.box(bin, Vector3(0.0, 0.03, 0.0), Vector3(0.50, 0.06, 0.46), conc, false)
	m.box(bin, Vector3(0.0, 0.42, 0.0), Vector3(0.42, 0.72, 0.38), green)
	m.box(bin, Vector3(0.0, 0.58, 0.0), Vector3(0.43, 0.06, 0.39), stripe, false)
	m.box(bin, Vector3(0.0, 0.86, 0.0), Vector3(0.40, 0.16, 0.34), dark, false)
	m.box(bin, Vector3(0.0, 0.98, 0.0), Vector3(0.46, 0.10, 0.42), green)
	m.box(bin, Vector3(0.0, 1.04, 0.0), Vector3(0.36, 0.05, 0.32), green, false)


func _build_side_street_continuation(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	# Shophouse block continuing north down the side street past the rear service lane (z < -8.60)
	var x1: float = cfg.unit_max_x + 2.1
	var z_start: float = cfg.service_lane_z_min - 0.6
	var concrete_aged := m.weather_mat("concrete_aged_w", "concrete_wall_006", Color("d6dade"), 0.26, 0.88, 0.88, 0.0, 0.05, 0.09, 0.06, 7.2, 0.35)
	var dark_metal := m.solid_mat("dark_metal", Color("262a2c"), 0.45, 0.48)
	var roof_red := m.solid_mat("roof_terracotta", Color("8f4536"), 0.05, 0.72)
	var shutter := m.ph_pbr_mat("shutter_corrugated", "corrugated_iron", Color("8e9498"), 0.55, 0.62, Vector3(0.45, 0.45, 0.45), true, 0.95)

	var signs := ["sign_kedai_runcit.png", "sign_dobi.png", "sign_kedai_telefon.png", "sign_bakeri.png"]
	for i in range(4):
		var cz := z_start - 3.0 - i * 6.0
		m.box(parent, Vector3(x1 - 4.5, 3.7, cz), Vector3(9.0, 7.4, 5.96), concrete_aged)
		m.box(parent, Vector3(x1 + 0.12, 3.75, cz), Vector3(0.22, 0.88, 5.5), dark_metal)
		var sq := m.quad(parent, Vector3(x1 + 0.24, 3.75, cz), Vector2(5.4, 0.82), m.sign_mat(signs[i % signs.size()], 0.72), false)
		sq.rotation.y = PI * 0.5
		m.box(parent, Vector3(x1 - 0.06, 1.55, cz), Vector3(0.22, 3.0, 5.1), shutter)
		var eave := m.box(parent, Vector3(x1 - 1.2, 7.65, cz), Vector3(3.4, 0.16, 6.0), roof_red)
		eave.rotation.z = -0.20
