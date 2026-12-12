extends RefCounted

const Layout = preload("res://layout_v3.gd")
const MAIN := 1
const SIDE := 2
const Mats = preload("res://street/street_materials.gd")
const Person = preload("res://people/person_mh.gd")
const Traffic = preload("res://art/traffic.gd")

const DRAIN_GRILLE_PATH := "res://art/props/drain_grille.glb"
const STREETLIGHT_PATH := "res://art/props/streetlight.glb"
const STEP_THROUGH_PATH := "res://art/props/step_through.glb"
const DINING_TABLE_PATH := "res://art/props/dining_table.glb"
const CHAIR_RED_PATH := "res://art/props/chair_red.glb"
const CHAIR_GREEN_PATH := "res://art/props/chair_green.glb"
const CONDIMENTS_PATH := "res://art/props/condiments.glb"

var _moving_cars: Array[Dictionary] = []
var _walking_peds: Array[Dictionary] = []
var crossing_mask := 0


func build_all(root: Node3D, m: Mats, cfg: Dictionary) -> void:
	_moving_cars.clear()
	_walking_peds.clear()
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


func tick(dt: float, occupied := 0) -> void:
	if dt <= 0.0 or dt > 0.25:
		return
	crossing_mask = occupied
	_tick_cars(dt, occupied)
	_tick_pedestrians(dt)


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

	# Continuous road asphalt base plane (top at y = -kerb_h, spans all 4 T-junction cross-streets)
	m.box(parent, Vector3(2.0, -kerb_h - 0.10, 0.0), Vector3(156.0, 0.20, 160.0), asphalt_mat, false)
	# Matte urban ground skirt beneath distant skyline rings so zero world edges ever appear
	var skirt_mat := m.solid_mat("urban_ground_skirt", Color("2b3033"), 0.0, 0.98)
	m.box(parent, Vector3(0.0, -kerb_h - 0.34, 0.0), Vector3(340.0, 0.20, 340.0), skirt_mat, false)

	# Corner five-foot-way & sidewalk slab (z = sl_z1 .. z_kerb, x = -55 .. x_kerb) with smooth curved corner!
	# Ends cleanly at sl_z1 (-3.20) so the rear service lane (z = -8.60..-3.20) is flush for the delivery lorry!
	_build_rounded_sidewalk(parent, -55.0, x_kerb, sl_z1, z_kerb, r, kerb_h, paving_mat, m)

	# Side-street sidewalk block continuing past the rear service lane (z = -60 .. sl_z0)
	m.box(parent, Vector3((-55.0 + x_kerb) * 0.5, -kerb_h * 0.5, (-60.0 + sl_z0) * 0.5), Vector3(x_kerb - (-55.0), kerb_h, sl_z0 - (-60.0)), paving_mat, false)

	# Service lane rear tarmac strip (y = -0.035, x = -48 .. x_kerb, smooth ramp for lorry & abang!)
	m.box(parent, Vector3((-48.0 + x_kerb) * 0.5, -0.075, (sl_z0 + sl_z1) * 0.5), Vector3(x_kerb - (-48.0), 0.08, sl_z1 - sl_z0 + 0.12), lane_mat, false)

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

	# Opposite sidewalks across side street & east main street (NE quadrant, z = -60 .. z_kerb)
	var x_opp := x_kerb + side_w # 19.55
	var z_opp := z_kerb + main_w # 17.80
	m.box(parent, Vector3(x_opp + 5.5, -kerb_h * 0.5, (-60.0 + z_kerb) * 0.5), Vector3(11.0, kerb_h, z_kerb - (-60.0)), paving_mat, false)
	m.box(parent, Vector3((x_opp + 58.0) * 0.5, -kerb_h * 0.5, (5.5 + z_kerb) * 0.5), Vector3(58.0 - x_opp, kerb_h, z_kerb - 5.5), paving_mat, false)

	# Opposite sidewalk across main street, West of intersection (x = -55 .. x_kerb, z = z_opp .. 26.8) + South Side Street West sidewalk
	m.box(parent, Vector3((-55.0 + x_kerb) * 0.5, -kerb_h * 0.5, z_opp + 4.5), Vector3(x_kerb - (-55.0), kerb_h, 9.0), paving_mat, false)
	m.box(parent, Vector3((1.5 + x_kerb) * 0.5, -kerb_h * 0.5, (26.8 + 58.0) * 0.5), Vector3(x_kerb - 1.5, kerb_h, 58.0 - 26.8), paving_mat, false)

	# Opposite sidewalk across main street, East of intersection (x = x_opp .. 58, z = z_opp .. 26.8) + South Side Street East sidewalk
	m.box(parent, Vector3((x_opp + 58.0) * 0.5, -kerb_h * 0.5, z_opp + 4.5), Vector3(58.0 - x_opp, kerb_h, 9.0), paving_mat, false)
	m.box(parent, Vector3(x_opp + 4.5, -kerb_h * 0.5, (26.8 + 58.0) * 0.5), Vector3(9.0, kerb_h, 58.0 - 26.8), paving_mat, false)

	# Yellow tactile paving warning strip right at the corner ramp facing the zebra crossing!
	for z in [z_kerb - 0.52, z_opp + 0.52]:
		m.box(parent, Vector3(Layout.MAIN_CROSS, 0.005, z), Vector3(2.30, 0.010, 0.56), tactile_mat, false)
	for x in [x_kerb - 0.52, x_opp + 0.52]:
		m.box(parent, Vector3(x, 0.005, Layout.SIDE_CROSS), Vector3(0.56, 0.010, 2.30), tactile_mat, false)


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

	# 5b. Continuous concrete kerb strips along far street extensions (low draw calls!)
	var far_kerb := m.solid_mat("far_kerb_conc", Color("aeb2b0"), 0.0, 0.88)
	var z_opp: float = z_kerb + float(cfg.main_street_width)
	m.box(parent, Vector3(-44.5, -kerb_h * 0.5 + 0.008, z_kerb - kw * 0.42), Vector3(21.0, kerb_h + 0.016, kw), far_kerb, false)
	m.box(parent, Vector3(x_kerb - kw * 0.42, -kerb_h * 0.5 + 0.008, -53.0), Vector3(kw, kerb_h + 0.016, 14.0), far_kerb, false)
	m.box(parent, Vector3(x_opp + kw * 0.42, -kerb_h * 0.5 + 0.008, -53.0), Vector3(kw, kerb_h + 0.016, 14.0), far_kerb, false)
	m.box(parent, Vector3((x_opp + 58.0) * 0.5, -kerb_h * 0.5 + 0.008, z_kerb - kw * 0.42), Vector3(58.0 - x_opp, kerb_h + 0.016, kw), far_kerb, false)
	m.box(parent, Vector3((-55.0 + x_kerb) * 0.5, -kerb_h * 0.5 + 0.008, z_opp + kw * 0.42), Vector3(x_kerb - (-55.0), kerb_h + 0.016, kw), far_kerb, false)
	m.box(parent, Vector3((x_opp + 58.0) * 0.5, -kerb_h * 0.5 + 0.008, z_opp + kw * 0.42), Vector3(58.0 - x_opp, kerb_h + 0.016, kw), far_kerb, false)
	m.box(parent, Vector3(x_kerb - kw * 0.42, -kerb_h * 0.5 + 0.008, 38.0), Vector3(kw, kerb_h + 0.016, 40.0), far_kerb, false)
	m.box(parent, Vector3(x_opp + kw * 0.42, -kerb_h * 0.5 + 0.008, 38.0), Vector3(kw, kerb_h + 0.016, 40.0), far_kerb, false)

	# 6. Concrete gutter channels + Art Library cast-iron storm drain grilles (drain_grille.glb)!
	var gutter_y := -kerb_h + 0.005
	m.box(parent, Vector3(-22.0, gutter_y, z_kerb + 0.18), Vector3(64.0, 0.012, 0.36), drain_conc, false)
	m.box(parent, Vector3(x_kerb + 0.18, gutter_y, -26.0), Vector3(0.36, 0.012, 64.0), drain_conc, false)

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

	# Raised crossing tables bring the road surface up to the walking plane.
	var width := 2.0 * (Layout.CROSS_HALF + Layout.PLAYER_RADIUS)
	var top := m.solid_mat("crossing_table", Color("515456"), 0.0, 0.89)
	var table_width := width + 0.52
	m.box(parent, Vector3(Layout.MAIN_CROSS, -kerb_h / 2, z_kerb + main_w / 2), Vector3(table_width, kerb_h, main_w), top, false)
	m.box(parent, Vector3(x_kerb + side_w / 2, -kerb_h / 2, Layout.SIDE_CROSS), Vector3(side_w, kerb_h, table_width), top, false)
	for sign_dir in [-1, 1]:
		var offset: float = sign_dir * (table_width / 2 + 0.49)
		m.box(parent, Vector3(Layout.MAIN_CROSS + offset, -kerb_h, z_kerb + main_w / 2), Vector3(1.02, kerb_h, main_w), top, false).rotation.z = -sign_dir * kerb_h
		m.box(parent, Vector3(x_kerb + side_w / 2, -kerb_h, Layout.SIDE_CROSS + offset), Vector3(side_w, kerb_h, 1.02), top, false).rotation.x = sign_dir * kerb_h
	for i in range(10):
		var t := (i + 0.5) / 10.0
		m.box(parent, Vector3(Layout.MAIN_CROSS, 0.004, z_kerb + t * main_w), Vector3(width, 0.006, 0.48), paint_white, false)
		m.box(parent, Vector3(x_kerb + t * side_w, 0.004, Layout.SIDE_CROSS), Vector3(0.48, 0.006, width), paint_white, false)

	# 3. Dashed center lane lines down both legs of the side street (north & south of main road)
	var x_mid := x_kerb + side_w * 0.5
	for i in range(14):
		var lz := 2.2 - i * 4.4
		m.box(parent, Vector3(x_mid, py, lz), Vector3(0.16, 0.006, 2.2), paint_white, false)
	for i in range(9):
		var lz_s := z_kerb + main_w + 3.0 + i * 4.4
		m.box(parent, Vector3(x_mid, py, lz_s), Vector3(0.16, 0.006, 2.2), paint_white, false)

	# 4. Dashed center lane lines along both legs of main street (skipping intersection)
	var z_mid := z_kerb + main_w * 0.5
	for i in range(22):
		var lx := -50.0 + i * 4.8
		if lx > Layout.MAIN_CROSS - 2.6 and lx < x_kerb + side_w + 1.0:
			continue
		m.box(parent, Vector3(lx, py, z_mid), Vector3(2.3, 0.006, 0.16), paint_white, false)

	# 5. Crisp yellow no-parking gutter line curving around corner & down side street
	var y_off := 0.44
	m.box(parent, Vector3(-22.0, py, z_kerb + y_off), Vector3(61.0, 0.006, 0.11), paint_yellow, false)
	m.box(parent, Vector3(x_kerb + y_off, py, -26.0), Vector3(0.11, 0.006, 64.0), paint_yellow, false)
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


# Newly accessible street furniture needs collision at the trunk/post, leaving
# the rest of each walk clear. The low tree pits are flush enough to walk over.
func _post(parent: Node3D, at: Vector3, width: float) -> void:
	if at.x < Layout.PLAYER_X_MIN - 1 or at.x > Layout.PLAYER_X_MAX + 1 or at.z < Layout.PLAYER_Z_MIN - 1 or at.z > Layout.PLAYER_Z_MAX + 1:
		return
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = at + Vector3.UP
	body.set_meta("tag", "fixture")
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(width, 2.0, width)
	collider.shape = box
	body.add_child(collider)


func _build_streetlights(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var side_w: float = cfg.side_street_width
	var x_opp := x_kerb + side_w
	var z_opp: float = z_kerb + float(cfg.main_street_width)
	var sl_z0: float = cfg.service_lane_z_min

	var bulb_mat := m.emissive_mat("streetlight_bulb", Color("fff4d6"), Color("ffb85c"), 6.5, m.lamp_bulb_materials)

	# Keep all poles outside the service lane (z < sl_z0) and clear of walk-in customer paths!
	# Distant poles (spot: false) use emissive bulbs only for zero extra dynamic-light GPU cost.
	var specs := [
		{"pos": Vector3(x_kerb - 0.34, 0.0, sl_z0 - 1.2), "rot": PI * 0.5, "spot": true},
		{"pos": Vector3(x_kerb - 0.34, 0.0, -24.5), "rot": PI * 0.5, "spot": true},
		{"pos": Vector3(x_kerb - 0.34, 0.0, -44.0), "rot": PI * 0.5, "spot": false},
		{"pos": Vector3(x_opp + 0.34, 0.0, -11.5), "rot": -PI * 0.5, "spot": true},
		{"pos": Vector3(x_opp + 0.34, 0.0, -29.0), "rot": -PI * 0.5, "spot": false},
		{"pos": Vector3(x_opp + 0.34, 0.0, -47.0), "rot": -PI * 0.5, "spot": false},
		{"pos": Vector3(-16.5, 0.0, z_kerb - 0.34), "rot": 0.0, "spot": true},
		{"pos": Vector3(-38.0, 0.0, z_kerb - 0.34), "rot": 0.0, "spot": false},
		{"pos": Vector3(2.8, 0.0, z_opp + 0.34), "rot": PI, "spot": true},
		{"pos": Vector3(-24.0, 0.0, z_opp + 0.34), "rot": PI, "spot": false},
		{"pos": Vector3(34.0, 0.0, z_kerb - 0.34), "rot": 0.0, "spot": false},
		{"pos": Vector3(42.0, 0.0, z_opp + 0.34), "rot": PI, "spot": false},
		{"pos": Vector3(x_opp + 0.35, 0.0, 4.2), "rot": -PI * 0.5, "spot": true},
		{"pos": Vector3(x_kerb - 0.34, 0.0, 34.0), "rot": PI * 0.5, "spot": false},
		{"pos": Vector3(x_opp + 0.34, 0.0, 44.0), "rot": -PI * 0.5, "spot": false},
	]
	for sp in specs:
		_post(parent, sp.pos, 0.16)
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
	var z_opp: float = z_kerb + float(cfg.main_street_width)
	var sl_z0: float = cfg.service_lane_z_min

	var bark_mat := m.ph_pbr_mat("tree_bark", "bark_brown_02", Color("9a8b7d"), 0.0, 0.94, Vector3(1.2, 1.2, 1.2), false, 0.95)
	var soil_mat := m.solid_mat("tree_soil", Color("332b22"), 0.0, 0.96)
	var rim_mat := m.solid_mat("tree_rim", Color("8d918e"), 0.0, 0.85)
	var leaf_mat_1 := m.foliage_mat("foliage_1", Color(0.72, 0.84, 0.64))
	var leaf_mat_2 := m.foliage_mat("foliage_2", Color(0.60, 0.74, 0.54))

	# Strictly outside the service lane (z < sl_z0) and clear of walk-in paths & cameras!
	var trees := [
		{"pos": Vector3(-18.6, 0.0, z_kerb - 0.68), "scale": 1.15, "seed": 11, "pit": true},
		{"pos": Vector3(-35.5, 0.0, z_kerb - 0.68), "scale": 1.20, "seed": 17, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, sl_z0 - 2.6), "scale": 1.22, "seed": 23, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, -22.5), "scale": 1.18, "seed": 37, "pit": true},
		{"pos": Vector3(x_kerb - 0.68, 0.0, -36.5), "scale": 1.12, "seed": 53, "pit": true},
		{"pos": Vector3(x_opp + 0.58, 0.0, -8.5), "scale": 1.06, "seed": 71, "pit": true},
		{"pos": Vector3(x_opp + 0.58, 0.0, -24.5), "scale": 1.12, "seed": 89, "pit": true},
		{"pos": Vector3(4.8, 0.0, z_opp + 0.58), "scale": 1.18, "seed": 103, "pit": true},
		{"pos": Vector3(-22.0, 0.0, z_opp + 0.58), "scale": 1.15, "seed": 113, "pit": true},
		{"pos": Vector3(31.5, 0.0, z_opp + 0.85), "scale": 1.16, "seed": 127, "pit": true},
		{"pos": Vector3(x_kerb - 0.75, 0.0, 39.5), "scale": 1.15, "seed": 139, "pit": true},
		{"pos": Vector3(x_opp + 0.75, 0.0, 33.5), "scale": 1.14, "seed": 149, "pit": true},
	]
	for t in trees:
		_post(parent, t.pos, 0.26)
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
# VEHICLES — Moving Malaysian traffic turning behind T-junction occluders + parked bikes
# ==============================================================================
func _build_vehicles(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var kerb_h: float = cfg.kerb_height
	var road_y := -kerb_h

	# Malaysian left-hand driving tracks! Every track begins and ends tucked behind
	# a T-junction corner shophouse block so cars NEVER pop into view at a world edge.
	var track_side_n: Array[Vector3] = [
		Vector3(-2.0, road_y, 59.5),
		Vector3(x_kerb + 2.45, road_y, 59.5),
		Vector3(x_kerb + 2.45, road_y, -61.0),
		Vector3(-2.0, road_y, -61.0),
	]
	var track_side_s: Array[Vector3] = [
		Vector3(34.0, road_y, -62.5),
		Vector3(x_kerb + 6.65, road_y, -62.5),
		Vector3(x_kerb + 6.65, road_y, 60.5),
		Vector3(34.0, road_y, 60.5),
	]
	var track_main_e: Array[Vector3] = [
		Vector3(-58.5, road_y, 32.0),
		Vector3(-58.5, road_y, z_kerb + 2.50),
		Vector3(59.5, road_y, z_kerb + 2.50),
		Vector3(59.5, road_y, -8.0),
	]
	var track_main_w: Array[Vector3] = [
		Vector3(59.5, road_y, 34.0),
		Vector3(59.5, road_y, z_kerb + 6.90),
		Vector3(-58.5, road_y, z_kerb + 6.90),
		Vector3(-58.5, road_y, -10.0),
	]

	# Initial distances keep cars nicely composed in all preview views and clear of corner camera (13.2, 19.6)
	_spawn_moving_car(parent, Traffic.Kind.SEDAN, track_side_n, 86.5, 6.4, "side", m)
	_spawn_moving_car(parent, Traffic.Kind.SUV, track_side_n, 110.0, 6.4, "side", m)
	_spawn_moving_car(parent, Traffic.Kind.HATCHBACK, track_side_s, 55.0, 6.1, "side", m)
	_spawn_moving_car(parent, Traffic.Kind.SEDAN, track_side_s, 114.0, 6.1, "side", m)
	_spawn_moving_car(parent, Traffic.Kind.SEDAN, track_main_e, 60.0, 6.8, "main", m)
	_spawn_moving_car(parent, Traffic.Kind.SUV, track_main_w, 46.0, 6.6, "main", m)

	# Parked hatchback outside KEDAI RUNCIT (far main street kerb, lights off)
	_spawn_car(parent, Traffic.Kind.HATCHBACK, Vector3(-22.5, road_y, z_kerb + 1.15), PI * 0.5, false, m)

	# Parked Malaysian scooters & motorbikes along side-street kerb (strictly south of z=5.0, clear of side-street diner entry & service lane!)
	var bike_specs := [
		{"z": -3.2, "yaw": -0.92, "scooter": true},
		{"z": 2.4, "yaw": -1.04, "scooter": false},
		{"z": 1.0, "yaw": -0.84, "scooter": true},
		{"z": -0.4, "yaw": -0.96, "scooter": true},
		{"z": -1.8, "yaw": -0.88, "scooter": false},
	]
	for b in bike_specs:
		_spawn_motorbike(parent, b.scooter, Vector3(x_kerb + 0.92, road_y, b.z), b.yaw, m)

	# Parked commuter step-through motorbike near front kerb outside FARMASI (clear of main entry x=0.15 & BAYAR exit x=-3.55!)
	_spawn_motorbike(parent, true, Vector3(-9.65, road_y, z_kerb + 0.88), 0.78, m)


func _spawn_car(parent: Node3D, kind: Traffic.Kind, pos: Vector3, rot_y: float, lights_on: bool, m: Mats) -> Node3D:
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
	return car


func _spawn_moving_car(
	parent: Node3D,
	kind: Traffic.Kind,
	waypoints: Array[Vector3],
	initial_dist: float,
	speed: float,
	corridor: String,
	m: Mats
) -> void:
	var seg_lengths: Array[float] = []
	var total := 0.0
	for i in range(waypoints.size() - 1):
		var l := waypoints[i].distance_to(waypoints[i + 1])
		seg_lengths.append(l)
		total += l
	var car := _spawn_car(parent, kind, waypoints[0], 0.0, true, m)
	var entry := {
		"node": car,
		"waypoints": waypoints,
		"seg_lengths": seg_lengths,
		"total": total,
		"dist": fposmod(initial_dist, total),
		"speed": speed,
		"corridor": corridor,
	}
	_pose_car(entry)
	_moving_cars.append(entry)


func _pose_car(entry: Dictionary) -> void:
	var wps: Array[Vector3] = entry.waypoints
	var segs: Array[float] = entry.seg_lengths
	var d: float = entry.dist
	for i in range(segs.size()):
		if d <= segs[i] or i == segs.size() - 1:
			var t := clampf(d / maxf(0.001, segs[i]), 0.0, 1.0)
			var p0 := wps[i]
			var p1 := wps[i + 1]
			var car: Node3D = entry.node
			car.position = p0.lerp(p1, t)
			var dir := p1 - p0
			if dir.length_squared() > 0.0001:
				car.rotation.y = atan2(dir.x, dir.z)
				var distance := absf(_crossing_gap(entry))
				car.position.y += -p0.y * (1.0 - smoothstep(1.45, 3.5, distance))
			return
		d -= segs[i]


func _in_intersection(p: Vector3, pad := 0.0) -> bool:
	return p.x >= 7.5 - pad and p.x <= 22.5 + pad and p.z >= 5.8 - pad and p.z <= 20.5 + pad


# The host sends six path distances alongside the regular worker snapshot.
func traffic_state() -> PackedFloat32Array:
	var distances := PackedFloat32Array()
	for entry in _moving_cars:
		distances.append(entry.dist)
	return distances


func apply_traffic(distances: PackedFloat32Array) -> void:
	if distances.size() != _moving_cars.size():
		return
	for i in distances.size():
		_moving_cars[i].dist = distances[i]
		_pose_car(_moving_cars[i])


func crossings_at(p: Vector3) -> int:
	# Trigger from the tactile strip so cars brake before the first footfall.
	var mask := 0
	if absf(p.x - Layout.MAIN_CROSS) <= 1.55 and p.z >= Layout.MAIN_KERB_Z - 0.9 and p.z <= Layout.MAIN_FAR + 0.9:
		mask |= MAIN
	if absf(p.z - Layout.SIDE_CROSS) <= 1.55 and p.x >= Layout.SIDE_KERB_X - 0.9 and p.x <= Layout.SIDE_FAR + 0.9:
		mask |= SIDE
	return mask


func _crossing_gap(entry: Dictionary) -> float:
	var p: Vector3 = entry.node.position
	var fwd: Vector3 = entry.node.basis.z
	if entry.corridor == "main":
		return (Layout.MAIN_CROSS - p.x) * fwd.x if absf(fwd.x) > 0.9 else INF
	return (Layout.SIDE_CROSS - p.z) * fwd.z if absf(fwd.z) > 0.9 else INF


# Cars already straddling the paint clear it before players step off the kerb.
func crossing_busy(mask: int) -> bool:
	for entry in _moving_cars:
		if mask & (MAIN if entry.corridor == "main" else SIDE) and absf(_crossing_gap(entry)) < 3.75:
			return true
	return false


func _tick_cars(dt: float, occupied: int) -> void:
	for i in range(_moving_cars.size()):
		var entry: Dictionary = _moving_cars[i]
		var car: Node3D = entry.node
		if not is_instance_valid(car):
			continue
		var cur_pos := car.position
		var fwd := Vector3(sin(car.rotation.y), 0.0, cos(car.rotation.y))
		var yield_stop := false
		var travel := float(entry.speed) * dt
		if occupied & (MAIN if entry.corridor == "main" else SIDE):
			var gap := _crossing_gap(entry)
			# Longest vehicle is 4.48 m. Leave clearance beyond the white bars.
			if gap >= 3.75:
				travel = minf(travel, maxf(0.0, gap - 4.2))

		# Yield before entering intersection if a perpendicular vehicle is currently crossing
		if not _in_intersection(cur_pos, 0.0) and _in_intersection(cur_pos + fwd * 5.2, 0.0):
			for j in range(_moving_cars.size()):
				if j == i:
					continue
				var other: Dictionary = _moving_cars[j]
				if other.corridor != entry.corridor and _in_intersection(other.node.position):
					yield_stop = true
					break

		# Keep safe following gap from vehicles ahead in the same lane
		if not yield_stop:
			for j in range(_moving_cars.size()):
				if j == i:
					continue
				var other_node: Node3D = _moving_cars[j].node
				var delta := other_node.position - cur_pos
				var ahead := delta.dot(fwd)
				if ahead > 0.0 and ahead < 8.5 and absf(delta.cross(fwd).y) < 1.6:
					yield_stop = true
					break

		if not yield_stop:
			entry.dist = fposmod(float(entry.dist) + travel, float(entry.total))
			_pose_car(entry)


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
# PEDESTRIANS — Patrolling street pedestrians outside Mamak playable bounds & diner routes
# ==============================================================================
func _build_pedestrians(parent: Node3D, _m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	var x_opp: float = x_kerb + float(cfg.side_street_width)
	var z_opp: float = z_kerb + float(cfg.main_street_width)

	# Continuous out-and-back patrols share the walks. No endpoint teleport or respawn.
	var patrol_specs := [
		# Woman strolling along front five-foot way outside FARMASI & KEDAI RUNCIT
		{"a": Vector3(-7.6, 0.0, 7.35), "b": Vector3(-32.0, 0.0, 7.35), "t": 0.06, "speed": 1.05, "body": Person.Body.SHORT_OLDER_WOMAN, "shirt": "965c66"},
		# Opposite side-street pedestrians strolling along east sidewalk
		{"a": Vector3(x_opp + 0.95, 0.0, 4.5), "b": Vector3(x_opp + 0.95, 0.0, -34.0), "t": 0.21, "speed": 1.15, "body": Person.Body.SLIM_YOUNG_MAN, "shirt": "d4c8b4"},
		{"a": Vector3(x_opp + 1.25, 0.0, -30.0), "b": Vector3(x_opp + 1.25, 0.0, 3.5), "t": 0.56, "speed": 1.02, "body": Person.Body.YOUNG_WOMAN, "shirt": "486a82"},
		# Opposite main-street sidewalk pedestrians (south side of road)
		{"a": Vector3(-26.0, 0.0, z_opp + 1.05), "b": Vector3(7.5, 0.0, z_opp + 1.05), "t": 0.72, "speed": 1.10, "body": Person.Body.HEAVY_UNCLE, "shirt": "c4ced8"},
		{"a": Vector3(8.0, 0.0, z_opp + 1.35), "b": Vector3(-28.0, 0.0, z_opp + 1.35), "t": 0.35, "speed": 0.98, "body": Person.Body.OFFICE_WORKER, "shirt": "5b6c5e"},
	]
	for p in patrol_specs:
		var rig := _spawn_pedestrian(parent, p.a.lerp(p.b, p.t), 0.0, p.body, p.shirt, true)
		var dir: Vector3 = (p.b - p.a).normalized()
		rig.rotation.y = atan2(dir.x, dir.z)
		_walking_peds.append({
			"rig": rig,
			"a": p.a,
			"b": p.b,
			"t": float(p.t),
			"dir": 1.0,
			"speed": float(p.speed) / maxf(0.1, p.a.distance_to(p.b)),
		})

	# Man browsing statically outside KEDAI RUNCIT
	_spawn_pedestrian(parent, Vector3(-14.2, 0.0, 7.15), 2.90, Person.Body.OLDER_MAN, "2d4964", false)


func _spawn_pedestrian(parent: Node3D, pos: Vector3, rot_y: float, body_kind: Person.Body, shirt_tint: String, walking: bool) -> Person:
	var rig := Person.new()
	rig.body = body_kind
	rig.position = pos
	rig.rotation.y = rot_y
	parent.add_child(rig)
	rig.build(null, shirt_tint)
	rig.pose(false, 0.016 if walking else 0.0)
	return rig


func _tick_pedestrians(dt: float) -> void:
	for p in _walking_peds:
		var rig: Person = p.rig
		if not is_instance_valid(rig):
			continue
		var next_t: float = float(p.t) + float(p.dir) * float(p.speed) * dt
		if next_t >= 1.0:
			next_t = 1.0
			p.dir = -1.0
		elif next_t <= 0.0:
			next_t = 0.0
			p.dir = 1.0
		p.t = next_t
		var a: Vector3 = p.a
		var b: Vector3 = p.b
		rig.position = a.lerp(b, next_t)
		var heading := (b - a) * float(p.dir)
		rig.rotation.y = atan2(heading.x, heading.z)
		rig.pose(false, dt)


func _build_street_furniture(parent: Node3D, m: Mats, cfg: Dictionary) -> void:
	var x_kerb: float = cfg.side_kerb_x
	var z_kerb: float = cfg.main_kerb_z
	# Malaysian municipal hooded dustbins along the kerb edge (strictly clear of walk-in routes & tables!)
	_build_street_dustbin(parent, Vector3(-7.20, 0.0, z_kerb - 0.44), 0.0, m)
	_build_street_dustbin(parent, Vector3(x_kerb - 0.48, 0.0, -2.72), PI * 0.5, m)


func _build_street_dustbin(parent: Node3D, pos: Vector3, rot_y: float, m: Mats) -> void:
	_post(parent, pos, 0.44)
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
		m.box(parent, Vector3(x1 - 4.5, 3.7, cz), Vector3(9.0, 7.4, 6.04), concrete_aged)
		m.box(parent, Vector3(x1 + 0.12, 3.75, cz), Vector3(0.22, 0.88, 5.5), dark_metal)
		var sq := m.quad(parent, Vector3(x1 + 0.24, 3.75, cz), Vector2(5.4, 0.82), m.sign_mat(signs[i % signs.size()], 0.72), false)
		sq.rotation.y = PI * 0.5
		m.box(parent, Vector3(x1 - 0.06, 1.55, cz), Vector3(0.22, 3.0, 5.1), shutter)
		var eave := m.box(parent, Vector3(x1 - 1.2, 7.65, cz), Vector3(3.4, 0.16, 6.04), roof_red)
		eave.rotation.z = -0.20
