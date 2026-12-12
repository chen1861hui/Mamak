extends RefCounted

# Single source of truth for the V3 corner shophouse layout ("V3 busy 24-hour mamak").
# World axes: +Z toward main street, -Z toward service lane, +X toward side street,
# -X toward neighbour units along the solid party wall. Cook works at z≈-1.5 facing +Z.

# Building envelope (ground-floor interior)
const SHOP_X_MIN := -6.0
const SHOP_X_MAX := 6.0
const SHOP_Z_MIN := -3.12
const SHOP_Z_MAX := 6.48
const CEILING_Y := 3.30
const UPPER_TOP_Y := 6.85

# Back door in back wall (near right end, opening to service lane)
const BACK_DOOR_X_MIN := 4.55
const BACK_DOOR_X_MAX := 5.75
const BACK_DOOR_CENTER := Vector3(5.15, 0.0, -3.12)
const BACK_DOOR_HEIGHT := 2.35

# Five-foot way (kaki lima), kerbs, expansion zone, service lane, streets
const FIVE_FOOT_FRONT_Z := 8.48   # z = 6.48 .. 8.48 (2.00 m wide)
const FIVE_FOOT_SIDE_X := 8.10    # x = 6.00 .. 8.10 (2.10 m wide)
const EXPANSION_X_MIN := 8.10
const EXPANSION_X_MAX := 10.50
const EXPANSION_Z_MIN := -2.20
const EXPANSION_Z_MAX := 6.40
const MAIN_KERB_Z := 8.60
const SIDE_KERB_X := 10.65
const SERVICE_LANE_Z_MIN := -8.60
const SERVICE_LANE_Z_MAX := -3.20

# Player centre limits. Each exclusion is inset by the capsule radius to
# produce the actual solid box. Network checks use those same rounded corners.
const PLAYER_RADIUS := 0.29
const PLAYER_X_MIN := -30.0
const PLAYER_X_MAX := 20.95
const PLAYER_Z_MIN := -33.0
const PLAYER_Z_MAX := 19.35
const MAIN_FAR := MAIN_KERB_Z + 9.2
const SIDE_FAR := SIDE_KERB_X + 8.9
const MAIN_CROSS := 7.85
const SIDE_CROSS := 5.80
const CROSS_HALF := 1.15
const LANE_LIMIT := -7.45
const STREET_BLOCKS := {
	"NeighbourUnits": Rect2(-32, -3.48, 26.30, 10.36),
	"RearBlock": Rect2(-32, -35, 40.50, 35 + LANE_LIMIT),
	"MainWest": Rect2(-32, MAIN_KERB_Z, 32 + MAIN_CROSS - CROSS_HALF, MAIN_FAR - MAIN_KERB_Z),
	"MainEast": Rect2(MAIN_CROSS + CROSS_HALF, MAIN_KERB_Z, 14, MAIN_FAR - MAIN_KERB_Z),
	"SideNorth": Rect2(SIDE_KERB_X, -35, SIDE_FAR - SIDE_KERB_X, 35 + SIDE_CROSS - CROSS_HALF),
	"SideSouth": Rect2(SIDE_KERB_X, SIDE_CROSS + CROSS_HALF, SIDE_FAR - SIDE_KERB_X, 14),
	"Corner": Rect2(9.75, 7.70, 3, 3),
}

static func valid_street_position(p: Vector3, tolerance := 0.04) -> bool:
	if p.x < PLAYER_X_MIN - tolerance or p.x > PLAYER_X_MAX + tolerance or p.z < PLAYER_Z_MIN - tolerance or p.z > PLAYER_Z_MAX + tolerance:
		return false
	var point := Vector2(p.x, p.z)
	for rect: Rect2 in STREET_BLOCKS.values():
		var box := rect.grow(-PLAYER_RADIUS)
		if point.distance_to(point.clamp(box.position, box.end)) < PLAYER_RADIUS - tolerance:
			return false
	return true

# Left-side staff aisle & stations (party wall inner face at x = -5.88)
const STAFF_AISLE_X := -5.35
const TILL_POS := Vector3(-4.48, 0.49, 4.75)
const TILL_SIZE := Vector3(1.30, 0.98, 0.70)
const TILL_STAND := Vector3(-5.35, 0.87, 4.75)
const TILL_SPOT := Vector3(-3.55, 0.0, 4.75)
const TILL_QUEUE_STEP := Vector3(0.0, 0.0, -0.78)
const SIGN_POS := Vector3(-5.05, 2.15, 6.28)
const SIGN_STAND := Vector3(-5.35, 0.87, 5.20)
const DRINKS_BAR_POS := Vector3(-4.48, 0.49, 0.85)
const DRINKS_BAR_SIZE := Vector3(0.70, 0.98, 1.85)
const CURRY_DISPLAY_POS := Vector3(-4.48, 0.49, 2.85)
const CURRY_DISPLAY_SIZE := Vector3(0.70, 0.98, 1.95)
const COMPUTER_DESK_BASE := Vector3(-3.9, 0.0, -2.72)

# Solid structural walls and open-side square columns (each: [pos, size, tag])
const WALLS := [
	[Vector3(-0.725, 1.65, -3.12), Vector3(10.55, 3.30, 0.16), "wall"], # back wall left of back door
	[Vector3(5.875, 1.65, -3.12), Vector3(0.25, 3.30, 0.16), "wall"],   # back wall right of back door
	[Vector3(-6.00, 1.65, 1.68), Vector3(0.24, 3.30, 9.76), "wall"],    # left solid party wall
	[Vector3(6.00, 1.65, -1.46), Vector3(0.24, 3.30, 3.32), "wall"],    # right kitchen-end wall
]

const COLUMNS := [
	[Vector3(-5.88, 1.65, 6.48), Vector3(0.36, 3.30, 0.38)], # front-left party pier
	[Vector3(-2.10, 1.65, 6.48), Vector3(0.38, 3.30, 0.38)], # front column 1
	[Vector3(2.10, 1.65, 6.48), Vector3(0.38, 3.30, 0.38)],  # front column 2
	[Vector3(6.00, 1.65, 6.48), Vector3(0.38, 3.30, 0.38)],  # front-right corner column
	[Vector3(6.00, 1.65, 3.34), Vector3(0.38, 3.30, 0.38)],  # right side column
]

# Neighbour units extending left (-x) along the shophouse row
const NEIGHBOURS := [
	{"name": "FARMASI", "x": -9.12, "width": 6.0, "sign_color": "1e4f8a", "wall_tint": "c9c5b8"},
	{"name": "KEDAI RUNCIT", "x": -15.12, "width": 6.0, "sign_color": "9e3129", "wall_tint": "bfb9a8"},
]

# Service-lane delivery route (lorry drives behind the shop, drops outside back door)
const DELIVERY_LANE_Z := -6.20
const DELIVERY_STOP_X := 6.20
const DELIVERY_FAR_X := 42.0
const DELIVERY_TAIL := Vector3(5.20, 0.0, -5.30)
const DELIVERY_DROP_SPOTS := [
	Vector3(5.15, 0.0, -4.05), Vector3(4.45, 0.0, -4.05), Vector3(5.85, 0.0, -4.05),
	Vector3(5.15, 0.0, -4.75), Vector3(4.45, 0.0, -4.75), Vector3(5.85, 0.0, -4.75),
	Vector3(3.75, 0.0, -4.05), Vector3(6.55, 0.0, -4.05),
]

# Two street entrances for walk-in customers
const ENTRIES := {
	"main": {
		"spawn": Vector3(0.15, 0.0, 10.60),
		"path": [Vector3(0.15, 0.0, 6.90), Vector3(-0.35, 0.0, 5.65)],
		"wait_yaw": PI,
		"exit": [Vector3(0.15, 0.0, 6.90), Vector3(0.15, 0.0, 10.60)],
	},
	"side": {
		"spawn": Vector3(12.20, 0.0, 6.45),
		"path": [Vector3(7.80, 0.0, 6.45), Vector3(7.80, 0.0, 5.65), Vector3(5.45, 0.0, 5.65)],
		"wait_yaw": -PI / 2,
		"exit": [Vector3(7.80, 0.0, 5.65), Vector3(7.80, 0.0, 6.45), Vector3(12.20, 0.0, 6.45)],
	},
}

const TILL_EXIT_PATH := [Vector3(-3.55, 0.0, 6.90), Vector3(-3.55, 0.0, 10.60)]

# Table definitions: 01-06 indoor, 07-08 five-foot way, 09-11 locked awning expansion.
const TABLE_SIZE := Vector3(1.30, 0.80, 0.85)
const TABLES := {
	1: {
		"pos": Vector3(-1.85, 0.4, 2.25), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(-0.93, 0.0, 2.25), "seat_yaw": -PI / 2,
		"stand": Vector3(-1.85, 0.87, 1.20), "aim": Vector3(-1.85, 0.80, 2.25),
		"to_seat": [Vector3(-0.35, 0.0, 5.65), Vector3(-0.35, 0.0, 2.25), Vector3(-0.93, 0.0, 2.25)],
		"from_seat": [Vector3(-0.35, 0.0, 2.25), Vector3(-0.35, 0.0, 5.65)],
		"nearest_exit": "main",
	},
	2: {
		"pos": Vector3(1.15, 0.4, 2.25), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(2.07, 0.0, 2.25), "seat_yaw": -PI / 2,
		"stand": Vector3(1.15, 0.87, 1.20), "aim": Vector3(1.15, 0.80, 2.25),
		"to_seat": [Vector3(2.65, 0.0, 5.65), Vector3(2.65, 0.0, 2.25), Vector3(2.07, 0.0, 2.25)],
		"from_seat": [Vector3(2.65, 0.0, 2.25), Vector3(2.65, 0.0, 5.65)],
		"nearest_exit": "main",
	},
	3: {
		"pos": Vector3(4.15, 0.4, 2.25), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(5.07, 0.0, 2.25), "seat_yaw": -PI / 2,
		"stand": Vector3(4.15, 0.87, 1.20), "aim": Vector3(4.15, 0.80, 2.25),
		"to_seat": [Vector3(5.45, 0.0, 5.65), Vector3(5.45, 0.0, 2.25), Vector3(5.07, 0.0, 2.25)],
		"from_seat": [Vector3(5.45, 0.0, 2.25), Vector3(5.45, 0.0, 5.65)],
		"nearest_exit": "side",
	},
	4: {
		"pos": Vector3(-1.85, 0.4, 4.55), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(-0.93, 0.0, 4.55), "seat_yaw": -PI / 2,
		"stand": Vector3(-1.85, 0.87, 3.45), "aim": Vector3(-1.85, 0.80, 4.55),
		"to_seat": [Vector3(-0.35, 0.0, 5.65), Vector3(-0.35, 0.0, 4.55), Vector3(-0.93, 0.0, 4.55)],
		"from_seat": [Vector3(-0.35, 0.0, 4.55), Vector3(-0.35, 0.0, 5.65)],
		"nearest_exit": "main",
	},
	5: {
		"pos": Vector3(1.15, 0.4, 4.55), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(2.07, 0.0, 4.55), "seat_yaw": -PI / 2,
		"stand": Vector3(1.15, 0.87, 3.45), "aim": Vector3(1.15, 0.80, 4.55),
		"to_seat": [Vector3(2.65, 0.0, 5.65), Vector3(2.65, 0.0, 4.55), Vector3(2.07, 0.0, 4.55)],
		"from_seat": [Vector3(2.65, 0.0, 4.55), Vector3(2.65, 0.0, 5.65)],
		"nearest_exit": "main",
	},
	6: {
		"pos": Vector3(4.15, 0.4, 4.55), "rot_y": 0.0, "zone": "indoor", "locked": false,
		"seat": Vector3(5.07, 0.0, 4.55), "seat_yaw": -PI / 2,
		"stand": Vector3(4.15, 0.87, 3.45), "aim": Vector3(4.15, 0.80, 4.55),
		"to_seat": [Vector3(5.45, 0.0, 5.65), Vector3(5.45, 0.0, 4.55), Vector3(5.07, 0.0, 4.55)],
		"from_seat": [Vector3(5.45, 0.0, 4.55), Vector3(5.45, 0.0, 5.65)],
		"nearest_exit": "side",
	},
	7: {
		"pos": Vector3(3.85, 0.4, 7.55), "rot_y": 0.0, "zone": "five_foot", "locked": false,
		"seat": Vector3(2.93, 0.0, 7.55), "seat_yaw": PI / 2,
		"stand": Vector3(3.85, 0.87, 6.45), "aim": Vector3(3.85, 0.80, 7.55),
		"to_seat": [Vector3(2.65, 0.0, 5.65), Vector3(2.65, 0.0, 7.55), Vector3(2.93, 0.0, 7.55)],
		"from_seat": [Vector3(2.65, 0.0, 7.55), Vector3(2.65, 0.0, 5.65)],
		"nearest_exit": "main",
	},
	8: {
		"pos": Vector3(7.15, 0.4, 1.85), "rot_y": PI / 2, "zone": "five_foot", "locked": false,
		"seat": Vector3(7.15, 0.0, 2.77), "seat_yaw": PI,
		"stand": Vector3(6.05, 0.87, 1.85), "aim": Vector3(7.15, 0.80, 1.85),
		"to_seat": [Vector3(5.45, 0.0, 5.65), Vector3(5.45, 0.0, 2.77), Vector3(7.15, 0.0, 2.77)],
		"from_seat": [Vector3(5.45, 0.0, 2.77), Vector3(5.45, 0.0, 5.65)],
		"nearest_exit": "side",
	},
	9: {
		"pos": Vector3(9.30, 0.4, -0.35), "rot_y": PI / 2, "zone": "expansion", "locked": true,
		"seat": Vector3(9.30, 0.0, 0.57), "seat_yaw": PI,
		"stand": Vector3(8.20, 0.87, -0.35), "aim": Vector3(9.30, 0.80, -0.35),
		"to_seat": [Vector3(7.80, 0.0, 5.65), Vector3(8.20, 0.0, 5.65), Vector3(8.20, 0.0, 0.57), Vector3(9.30, 0.0, 0.57)],
		"from_seat": [Vector3(8.20, 0.0, 0.57), Vector3(8.20, 0.0, 5.65), Vector3(7.80, 0.0, 5.65)], "nearest_exit": "side",
	},
	10: {
		"pos": Vector3(9.30, 0.4, 2.25), "rot_y": PI / 2, "zone": "expansion", "locked": true,
		"seat": Vector3(9.30, 0.0, 3.17), "seat_yaw": PI,
		"stand": Vector3(8.20, 0.87, 2.25), "aim": Vector3(9.30, 0.80, 2.25),
		"to_seat": [Vector3(7.80, 0.0, 5.65), Vector3(8.20, 0.0, 5.65), Vector3(8.20, 0.0, 3.17), Vector3(9.30, 0.0, 3.17)],
		"from_seat": [Vector3(8.20, 0.0, 3.17), Vector3(8.20, 0.0, 5.65), Vector3(7.80, 0.0, 5.65)], "nearest_exit": "side",
	},
	11: {
		"pos": Vector3(9.30, 0.4, 4.85), "rot_y": PI / 2, "zone": "expansion", "locked": true,
		"seat": Vector3(9.30, 0.0, 5.77), "seat_yaw": PI,
		"stand": Vector3(8.20, 0.87, 4.85), "aim": Vector3(9.30, 0.80, 4.85),
		"to_seat": [Vector3(7.80, 0.0, 5.77), Vector3(9.30, 0.0, 5.77)],
		"from_seat": [Vector3(8.20, 0.0, 5.77), Vector3(7.80, 0.0, 5.65)], "nearest_exit": "side",
	},
}

static func active_table_numbers(expanded := false) -> Array[int]:
	var ids: Array[int] = []
	for number in TABLES:
		if expanded or not TABLES[number].locked:
			ids.append(number)
	ids.sort()
	return ids

static func is_locked_table(number: int) -> bool:
	return TABLES.has(number) and bool(TABLES[number].locked)

static func path_to_till(table_number: int, till_spot: Vector3) -> Array:
	var route: Array = TABLES[table_number].from_seat.duplicate()
	var lane_x := till_spot.x + 0.55
	route.append(Vector3(lane_x, 0.0, 5.65))
	route.append(Vector3(lane_x, 0.0, till_spot.z))
	route.append(till_spot)
	return route

static func walkout_path(table_number: int, entry_name: String) -> Array:
	if table_number > 0 and TABLES.has(table_number):
		var spec: Dictionary = TABLES[table_number]
		var route: Array = spec.from_seat.duplicate()
		var exit_key: String = spec.nearest_exit
		route.append_array(ENTRIES[exit_key].exit)
		return route
	var key := entry_name if ENTRIES.has(entry_name) else "main"
	return ENTRIES[key].exit.duplicate()
