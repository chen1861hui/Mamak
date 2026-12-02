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

func pose(preview := 0.0) -> void:
	var t := 1.0 - remaining / STROKE_TIME
	var push := sin(PI * t)
	var formed := (float(folds) - remaining / STROKE_TIME) / FOLDS
	material_override.set_shader_parameter("formed", formed)
	material_override.set_shader_parameter("fold", sin(PI * smoothstep(0.42, 1.0, t)))
	push = maxf(preview, push)
	var tall := lerpf(0.095, 0.16, formed)
	scale = Vector3(0.30 - formed*0.08 + push*0.055, tall*(1.0-0.45*push), 0.27 - formed*0.05 + push*0.13)
	position = Vector3(0,scale.y*0.42,-push*0.075)
