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

@export var main_street_width := Layout.MAIN_FAR - Layout.MAIN_KERB_Z
@export var side_street_width := Layout.SIDE_FAR - Layout.SIDE_KERB_X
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
	_build_playable_bounds()
	if daylight_node != null and "listeners" in daylight_node:
		daylight_node.listeners.append(Callable(self, "_on_daylight_changed"))
		_on_daylight_changed(daylight_node.minutes, 0.5)
	else:
		set_time_of_day(19.0 * 60.0)


func _build_playable_bounds() -> void:
	var bounds := Node3D.new()
	bounds.name = "PlayableBounds"
	add_child(bounds)
	var outer := Rect2(Layout.PLAYER_X_MIN, Layout.PLAYER_Z_MIN,
		Layout.PLAYER_X_MAX - Layout.PLAYER_X_MIN, Layout.PLAYER_Z_MAX - Layout.PLAYER_Z_MIN).grow(Layout.PLAYER_RADIUS)
	var mid := outer.get_center()
	for side in [-1.0, 1.0]:
		var x: float = mid.x + side * (outer.size.x + 0.4) * 0.5
		var z: float = mid.y + side * (outer.size.y + 0.4) * 0.5
		_add_invisible_wall(bounds, "West" if side < 0 else "East", Vector3(x, 1.8, mid.y), Vector3(0.4, 3.6, outer.size.y + 1))
		_add_invisible_wall(bounds, "North" if side < 0 else "South", Vector3(mid.x, 1.8, z), Vector3(outer.size.x + 1, 3.6, 0.4))
	for key in Layout.STREET_BLOCKS:
		var box: Rect2 = Layout.STREET_BLOCKS[key].grow(-Layout.PLAYER_RADIUS)
		var c := box.get_center()
		_add_invisible_wall(bounds, key, Vector3(c.x, 1.8, c.y), Vector3(box.size.x, 3.6, box.size.y))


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
		if "paused" in p and p.paused and not ("network" in p and p.network.active):
			return
	var occupied := 0
	if p and "player" in p and p.player:
		occupied = props.crossings_at(p.player.global_position)
		if p.network.is_guest():
			occupied |= p.network.host_crossings
		elif p.network.active:
			for worker in p.network.stations:
				if worker.peer:
					occupied |= props.crossings_at(worker.view.global_position)
	props.tick(delta, occupied)


func set_time_of_day(minutes: float) -> void:
	if mats == null:
		return
	var hour := fposmod(minutes, 1440.0) / 60.0
	var elevation := sin((hour - 7.0) * TAU / 24.0)
	var night_factor := clampf(1.0 - smoothstep(-0.08, 0.28, elevation), 0.0, 1.0)
	mats.set_practical_factor(night_factor)
