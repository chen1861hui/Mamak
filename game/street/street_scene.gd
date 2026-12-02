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
	if daylight_node != null and "listeners" in daylight_node:
		daylight_node.listeners.append(Callable(self, "_on_daylight_changed"))
		_on_daylight_changed(daylight_node.minutes, 0.5)
	else:
		set_time_of_day(19.0 * 60.0)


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


func set_time_of_day(minutes: float) -> void:
	if mats == null:
		return
	var hour := fposmod(minutes, 1440.0) / 60.0
	var elevation := sin((hour - 7.0) * TAU / 24.0)
	var night_factor := clampf(1.0 - smoothstep(-0.08, 0.28, elevation), 0.0, 1.0)
	mats.set_practical_factor(night_factor)
