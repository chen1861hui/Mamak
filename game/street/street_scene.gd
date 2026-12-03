extends Node3D

const Layout = preload("res://layout_v3.gd")

# --- Parametric Exterior Dimensions (synced to game/layout_v3.gd) ---
@export var unit_min_x := Layout.SHOP_X_MIN
@export var unit_max_x := Layout.SHOP_X_MAX
@export var unit_back_z := Layout.SHOP_Z_MIN
@export var unit_front_z := Layout.SHOP_Z_MAX

@export var ground_floor_height := Layout.CEILING_Y
@export var fascia_height := 1.05
@export var upper_floor_height := 2.95

@export var column_spacing_front := 4.0
@export var column_spacing_side := 3.14

@export var five_foot_width := 2.00
@export var five_foot_front_z := Layout.FIVE_FOOT_FRONT_Z
@export var five_foot_side_x := Layout.FIVE_FOOT_SIDE_X
@export var expansion_x_min := Layout.EXPANSION_X_MIN
@export var expansion_x_max := Layout.EXPANSION_X_MAX
@export var expansion_z_min := Layout.EXPANSION_Z_MIN
@export var expansion_z_max := Layout.EXPANSION_Z_MAX

@export var main_kerb_z := Layout.MAIN_KERB_Z
@export var side_kerb_x := Layout.SIDE_KERB_X
@export var kerb_height := 0.14
@export var corner_kerb_radius := 1.65

@export var main_street_width := 9.2
@export var side_street_width := 8.9
@export var service_lane_z_min := Layout.SERVICE_LANE_Z_MIN
@export var service_lane_z_max := Layout.SERVICE_LANE_Z_MAX

@export var neighbour_unit_width := 6.0
@export var neighbour_count := 4

@export var integrated_mode := true
# --------------------------------------------------------------------

const Mats = preload("res://street/street_materials.gd")
const Arch = preload("res://street/street_architecture.gd")
const Props = preload("res://street/street_props.gd")

var mats: Mats
var arch: Arch
var props: Props
var _built := false


func get_config() -> Dictionary:
	return {
		"unit_min_x": unit_min_x,
		"unit_max_x": unit_max_x,
		"unit_back_z": unit_back_z,
		"unit_front_z": unit_front_z,
		"ground_floor_height": ground_floor_height,
		"fascia_height": fascia_height,
		"upper_floor_height": upper_floor_height,
		"column_spacing_front": column_spacing_front,
		"column_spacing_side": column_spacing_side,
		"five_foot_width": five_foot_width,
		"five_foot_front_z": five_foot_front_z,
		"five_foot_side_x": five_foot_side_x,
		"expansion_x_min": expansion_x_min,
		"expansion_x_max": expansion_x_max,
		"expansion_z_min": expansion_z_min,
		"expansion_z_max": expansion_z_max,
		"main_kerb_z": main_kerb_z,
		"side_kerb_x": side_kerb_x,
		"kerb_height": kerb_height,
		"corner_kerb_radius": corner_kerb_radius,
		"main_street_width": main_street_width,
		"side_street_width": side_street_width,
		"service_lane_z_min": service_lane_z_min,
		"service_lane_z_max": service_lane_z_max,
		"neighbour_unit_width": neighbour_unit_width,
		"neighbour_count": neighbour_count,
		"integrated_mode": integrated_mode,
	}


func build(daylight_node: Node3D = null) -> void:
	if _built:
		return
	_built = true
	mats = Mats.new()
	arch = Arch.new()
	props = Props.new()
	var cfg := get_config()
	arch.build_all(self, mats, cfg)
	props.build_all(self, mats, cfg)
	_build_playable_bounds(cfg)
	if daylight_node != null and "listeners" in daylight_node:
		daylight_node.listeners.append(Callable(self, "_on_daylight_changed"))
		_on_daylight_changed(daylight_node.minutes, 0.5)
	else:
		set_time_of_day(19.0 * 60.0)


func _build_playable_bounds(cfg: Dictionary) -> void:
	# Invisible StaticBody3D perimeter walls (no mesh, collision layer 1) enclosing the
	# playable footprint: shop interior, five-foot way, awning expansion, kerb strips,
	# and service lane behind the shop. Inner faces sit PLAYER_RADIUS (0.29 m) beyond
	# Layout.PLAYER_* so the CharacterBody3D center stops cleanly right at the kerb line.
	var bounds := Node3D.new()
	bounds.name = "PlayableBounds"
	add_child(bounds)

	const PLAYER_RADIUS := 0.29
	const WALL_H := 3.60
	const WALL_Y := WALL_H * 0.5
	const THICK := 0.40

	var x_west_in := Layout.PLAYER_X_MIN - PLAYER_RADIUS  # -5.94 (player center min -5.65)
	var x_east_in := Layout.PLAYER_X_MAX + PLAYER_RADIUS  # +10.95 (player center max +10.66, side kerb 10.65)
	var z_north_in := Layout.PLAYER_Z_MIN - PLAYER_RADIUS # -7.49 (player center min -7.20, service lane)
	var z_south_in := Layout.PLAYER_Z_MAX + PLAYER_RADIUS # +8.90 (player center max +8.61, main kerb 8.60)

	var span_x := (x_east_in + THICK) - (x_west_in - THICK)
	var mid_x := (x_west_in + x_east_in) * 0.5
	var span_z := (z_south_in + THICK) - (z_north_in - THICK)
	var mid_z := (z_north_in + z_south_in) * 0.5

	# Main street kerb (+Z)
	_add_invisible_wall(bounds, "BoundMainKerb", Vector3(mid_x, WALL_Y, z_south_in + THICK * 0.5), Vector3(span_x, WALL_H, THICK))
	# Side street kerb (+X)
	_add_invisible_wall(bounds, "BoundSideKerb", Vector3(x_east_in + THICK * 0.5, WALL_Y, mid_z), Vector3(THICK, WALL_H, span_z))
	# West neighbour boundary (-X: seals front five-foot way & service lane past party wall)
	_add_invisible_wall(bounds, "BoundWestEdge", Vector3(x_west_in - THICK * 0.5, WALL_Y, mid_z), Vector3(THICK, WALL_H, span_z))
	# North service-lane boundary (-Z: keeps players behind shop/crates, out of far alley edge)
	_add_invisible_wall(bounds, "BoundServiceLaneNorth", Vector3(mid_x, WALL_Y, z_north_in - THICK * 0.5), Vector3(span_x, WALL_H, THICK))

	# SE corner 45-deg chamfer hugging the rounded corner kerb arc (radius 1.65 m)
	var r: float = float(cfg.corner_kerb_radius)
	var cx: float = float(cfg.side_kerb_x) - r
	var cz: float = float(cfg.main_kerb_z) - r
	var diag_offset := r + (x_east_in - float(cfg.side_kerb_x)) + THICK * 0.5
	var inv_sqrt2 := 0.70710678
	_add_invisible_wall(
		bounds,
		"BoundCornerKerb",
		Vector3(cx + diag_offset * inv_sqrt2, WALL_Y, cz + diag_offset * inv_sqrt2),
		Vector3(3.2, WALL_H, THICK),
		PI * 0.25
	)


func _add_invisible_wall(parent: Node3D, wall_name: String, pos: Vector3, size: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = wall_name
	body.position = pos
	body.rotation.y = rot_y
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("tag", "boundary")
	body.set_meta("size", size)
	body.add_to_group("playable_bounds")
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	parent.add_child(body)
	return body


func dress_column(parent: Node3D, col_size: Vector3) -> void:
	if mats == null:
		mats = Mats.new()
	if arch == null:
		arch = Arch.new()
	arch.dress_column_in_body(parent, col_size, mats)


func dress_exterior_table(table_body: Node3D, table_number: int, locked: bool) -> void:
	if mats == null:
		mats = Mats.new()
	if props == null:
		props = Props.new()
	props.dress_exterior_table(table_body, table_number, locked, mats)


func interior_floor_material() -> Material:
	if mats == null:
		mats = Mats.new()
	return mats.weather_mat(
		"mamak_interior_floor",
		"floor_tiles_06",
		Color("ebe3cf"),
		0.55,
		0.65,
		0.48,
		0.02,
		0.07,
		0.0,
		0.0,
		3.3
	)


func _on_daylight_changed(minutes: float, _practical: float) -> void:
	set_time_of_day(minutes)


func _physics_process(delta: float) -> void:
	if props == null:
		return
	var p := get_parent()
	if p != null:
		if not p.is_physics_processing():
			return
		if "paused" in p and p.paused:
			return
	props.tick(delta)


func set_time_of_day(minutes: float) -> void:
	if mats == null:
		return
	var hour := fposmod(minutes, 1440.0) / 60.0
	var elevation := sin((hour - 7.0) * TAU / 24.0)
	var night_factor := clampf(1.0 - smoothstep(-0.08, 0.28, elevation), 0.0, 1.0)
	mats.set_practical_factor(night_factor)
