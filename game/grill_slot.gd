extends RefCounted

const FLIP_DURATION := 0.66
const FLIP_SCOOP := 0.20
const FLIP_LAND := 0.53
const FLIP_TURNOVER := (FLIP_SCOOP + FLIP_LAND) / 2.0

var surface: Vector3
var bread: Node3D
var heat := [0.0, 0.0]
var face := 0
var ruined := false
var tool: Node3D
var flipping := false
var flip_time := 0.0
var flip_start: Transform3D
var scoop_pose: Transform3D

func _init(at: Vector3, spatula: Node3D) -> void:
	surface = at
	tool = spatula
	tool.hide()

func put(roti: Node3D) -> void:
	bread = roti
	bread.position = surface

func clear() -> void:
	if bread:
		bread.queue_free()
		bread = null
	heat = [0.0, 0.0]
	face = 0
	ruined = false
	flipping = false
	tool.hide()

func cooked(ready: float) -> bool:
	return bread != null and not ruined and minf(heat[0],heat[1]) >= ready

func color_bread(ready: float) -> void:
	var crust: ShaderMaterial = bread.get_child(0).material_override
	crust.set_shader_parameter("toast",clampf(heat[1-face]/ready,0,1))
	crust.set_shader_parameter("char_amount",1.0 if ruined else 0.0)

static func spatula_rest(view: Transform3D) -> Transform3D:
	return Transform3D(view.basis * Basis(Vector3.UP,0.55) * Basis(Vector3.RIGHT,0.22),
		view * Vector3(0.19,-0.16,-0.73))

func flip(view: Transform3D) -> void:
	flipping = true
	flip_time = 0.0
	flip_start = spatula_rest(view)
	tool.global_transform = flip_start
	tool.show()
	var approach := view.origin - bread.global_position
	var basis := Basis(Vector3.UP,atan2(approach.x,approach.z) + 0.68)
	scoop_pose = Transform3D(basis,bread.global_position + basis.z*0.032)

func advance(dt: float, ready: float, burn: float) -> void:
	if not bread:
		return
	if flipping:
		_animate_flip(dt)
	elif not ruined:
		heat[face] += dt
		ruined = heat[face] >= burn
	color_bread(ready)

func _animate_flip(dt: float) -> void:
	var previous := flip_time
	flip_time = minf(flip_time + dt, FLIP_DURATION)
	if flip_time < FLIP_SCOOP:
		tool.global_transform = flip_start.interpolate_with(scoop_pose,smoothstep(0.0,FLIP_SCOOP,flip_time))
	elif flip_time <= FLIP_LAND:
		var flight := inverse_lerp(FLIP_SCOOP,FLIP_LAND,flip_time)
		var arc := sin(PI*flight)
		bread.rotation.x = PI*flight
		bread.position.y = surface.y + 0.25*arc + 0.014*(1.0-cos(PI*flight))
		tool.global_transform = scoop_pose
		tool.global_position += (Vector3.UP*0.105 + scoop_pose.basis.z*0.13)*arc
		tool.rotate_object_local(Vector3.RIGHT,0.40*arc)
	else:
		bread.position = surface
		bread.rotation.x = 0.0
		tool.global_transform = scoop_pose.interpolate_with(flip_start,smoothstep(FLIP_LAND,FLIP_DURATION,flip_time))
	if previous < FLIP_TURNOVER and flip_time >= FLIP_TURNOVER:
		face = 1-face
	if flip_time >= FLIP_DURATION:
		flipping = false
		tool.hide()

func capture(live: bool) -> Dictionary:
	# A saved stroke lands on the face it was turning to. Live snapshots keep the pose.
	var settled_face := 1-face if flipping and flip_time < FLIP_TURNOVER and not live else face
	var state := {"bread":bread != null,"heat":heat.duplicate(),"face":settled_face,"ruined":ruined}
	if live and flipping:
		state["stroke"] = {"bread":bread.transform,"tool":tool.global_transform}
	return state

func apply(state: Dictionary, ready: float) -> void:
	if not state.get("bread", false):
		clear()
		return
	heat = state.heat.duplicate()
	face = state.face
	ruined = state.ruined
	var stroke: Dictionary = state.get("stroke",{})
	flipping = not stroke.is_empty()
	tool.visible = flipping
	if flipping:
		bread.transform = stroke.bread
		tool.global_transform = stroke.tool
	else:
		bread.position = surface
		bread.rotation = Vector3.ZERO
	color_bread(ready)
