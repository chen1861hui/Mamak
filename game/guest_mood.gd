extends Node3D

# Compact mood bar above a waiting guest: green -> yellow -> red as patience
# runs down. Kept in its own file so customer.gd stays untouched.
var bar_back: MeshInstance3D
var bar_fill: MeshInstance3D
var gem: MeshInstance3D
var mat_green: StandardMaterial3D
var mat_yellow: StandardMaterial3D
var mat_red: StandardMaterial3D
var mood_state := "none"

func build(art) -> void:
	mat_green = _mood_material(Color("46b85a"))
	mat_yellow = _mood_material(Color("e8be3a"))
	mat_red = _mood_material(Color("db3f30"))
	var backing := StandardMaterial3D.new()
	backing.albedo_color = Color("18201e")
	backing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar_back = art.box(self, Vector3.ZERO, Vector3(0.36, 0.064, 0.030), backing)
	bar_fill = art.box(self, Vector3.ZERO, Vector3(0.32, 0.042, 0.040), mat_green)
	gem = art.disc(self, Vector3(0, 0.072, 0), 0.032, 0.032, mat_green)
	visible = false

func _mood_material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func refresh(elapsed: float, limit: float, is_seated: bool) -> void:
	position.y = 1.62 if is_seated else 1.88
	if limit <= 0.0:
		visible = false
		mood_state = "none"
		return
	visible = true
	var ratio := clampf(1.0 - elapsed / limit, 0.0, 1.0)
	bar_fill.scale.x = maxf(0.05, ratio)
	var mat := mat_green
	if ratio > 0.5:
		mood_state = "green"
		mat = mat_green
	elif ratio > 0.25:
		mood_state = "yellow"
		mat = mat_yellow
	else:
		mood_state = "red"
		mat = mat_red
	bar_fill.material_override = mat
	gem.material_override = mat
