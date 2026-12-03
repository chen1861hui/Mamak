extends MeshInstance3D

const FOLDS := 3
const STROKE_TIME := 0.42
var folds := 0
var remaining := 0.0

func _ready() -> void:
	var ball := SphereMesh.new()
	ball.radial_segments = 56
	ball.rings = 28
	mesh = ball
	var dough := ShaderMaterial.new()
	dough.shader = preload("res://prep_dough.gdshader")
	material_override = dough
	pose()

func knead() -> void:
	if remaining <= 0.0 and folds < FOLDS:
		folds += 1
		remaining = STROKE_TIME
		pose()

func advance(dt: float) -> void:
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - dt)
		pose()

func pose() -> void:
	var t := 1.0 - remaining / STROKE_TIME
	var push := smoothstep(0.0,0.34,t) * (1.0-smoothstep(0.34,0.83,t))
	var fold := smoothstep(0.34,0.69,t) * (1.0-smoothstep(0.69,1.0,t))
	_knead_pose(push,fold,0.0)

func preview_knead(push: float, fold: float, yaw: float) -> void:
	_knead_pose(push,fold,yaw)

func _knead_pose(push: float, fold: float, yaw: float) -> void:
	var formed := (float(folds) - remaining / STROKE_TIME) / FOLDS
	material_override.set_shader_parameter("formed", formed)
	material_override.set_shader_parameter("fold", fold)
	var tall := lerpf(0.095, 0.16, formed)
	scale = Vector3(0.30 - formed*0.08 + push*0.055, tall*(1.0-0.45*push+0.15*fold), 0.27 - formed*0.05 + push*0.13-fold*0.035)
	var facing := Basis(Vector3.UP,yaw)
	rotation = Vector3(fold*0.19,yaw,0.0)
	position = facing * Vector3(0,scale.y*0.42,-push*0.075+fold*0.042)

func preview_stretch(pull: float, yaw: float) -> void:
	var amount := absf(pull)
	material_override.set_shader_parameter("fold", 0.0)
	scale = Vector3(0.22+0.26*amount,0.16-0.113*amount,0.22+0.08*amount)
	rotation = Vector3(0.0,yaw,0.0)
	position = Basis(Vector3.UP,yaw) * Vector3(0.10*pull,scale.y*0.42,0.0)
