extends Node3D

# --- Parametric Exterior Dimensions (change here if layout-v3.md adjusts) ---
@export var unit_min_x := -6.0
@export var unit_max_x := 6.0
@export var unit_back_z := -3.1
@export var unit_front_z := 6.0

@export var ground_floor_height := 3.55
@export var fascia_height := 1.18
@export var upper_floor_height := 3.35

@export var column_spacing_front := 4.0
@export var column_spacing_side := 3.03

@export var five_foot_width := 2.0
@export var kerb_height := 0.16
@export var corner_kerb_radius := 1.75
@export var awning_depth := 2.25

@export var main_street_width := 13.0
@export var side_street_width := 12.0
@export var service_lane_width := 5.0

@export var neighbour_unit_width := 5.5
@export var neighbour_count := 4
# ----------------------------------------------------------------------------

const Mats = preload("res://street/street_materials.gd")
const Arch = preload("res://street/street_architecture.gd")
const Props = preload("res://street/street_props.gd")

var mats: Mats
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
		"kerb_height": kerb_height,
		"corner_kerb_radius": corner_kerb_radius,
		"awning_depth": awning_depth,
		"main_street_width": main_street_width,
		"side_street_width": side_street_width,
		"service_lane_width": service_lane_width,
		"neighbour_unit_width": neighbour_unit_width,
		"neighbour_count": neighbour_count,
	}


func build() -> void:
	if _built:
		return
	_built = true
	mats = Mats.new()
	var cfg := get_config()
	Arch.new().build_all(self, mats, cfg)
	Props.new().build_all(self, mats, cfg)
	set_time_of_day(19.0 * 60.0)


func set_time_of_day(minutes: float) -> void:
	if mats == null:
		return
	var hour := fposmod(minutes, 1440.0) / 60.0
	var elevation := sin((hour - 7.0) * TAU / 24.0)
	var night_factor := clampf(1.0 - smoothstep(-0.08, 0.28, elevation), 0.0, 1.0)
	mats.set_practical_factor(night_factor)
