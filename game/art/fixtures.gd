extends RefCounted
## Self-contained prop constructors. Every returned node is unattached, in metres.
## Models face +Z. See LIBRARY.md for dimensions and mounting offsets.

const FAN := preload("res://art/props/ceiling_fan.glb")
const AWNING := preload("res://art/props/awning.glb")
const SIGN := preload("res://art/props/shop_sign.glb")
const MENU := preload("res://art/props/menu_board.glb")
const TV := preload("res://art/props/wall_tv.glb")

class CeilingFan extends Node3D:
	var rotor: Node3D
	var rpm := 78.0

	func _process(delta: float) -> void:
		rotor.rotate_y(delta * TAU * rpm / 60.0)

class ShopAwning extends Node3D:
	var canopy: Node3D
	var valance: Node3D
	var fraction := 1.0
	var target := 1.0

	func set_deployed(deployed: bool, instant := false) -> void:
		target = 1.0 if deployed else 0.0
		if instant:
			fraction = target
			_update_meshes()
		set_process(fraction != target)

	func _process(delta: float) -> void:
		fraction = move_toward(fraction, target, delta * 0.7)
		_update_meshes()
		set_process(fraction != target)

	func _update_meshes() -> void:
		var reach := lerpf(0.055, 1.0, fraction)
		canopy.scale = Vector3(1, reach, reach)
		canopy.position.y = 0.61 * (1.0 - reach)
		valance.position = Vector3(0, 0.46 * (1.0 - reach), -1.93 * (1.0 - reach))

static func ceiling_fan() -> CeilingFan:
	var fan := CeilingFan.new()
	var housing := FAN.instantiate()
	fan.add_child(housing)
	fan.rotor = housing.find_child("Rotor", true, false)
	return fan

static func awning(deployed := true) -> ShopAwning:
	var fixture := ShopAwning.new()
	var fabric := AWNING.instantiate()
	fixture.add_child(fabric)
	fixture.canopy = fabric.find_child("Canopy", true, false)
	fixture.valance = fabric.find_child("Valance", true, false)
	fixture.set_deployed(deployed, true)
	return fixture

static func _printed_face(scene: PackedScene, graphic: Texture2D, center: Vector3, size: Vector2, glow: float) -> Node3D:
	var prop: Node3D = scene.instantiate()
	var face := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = size
	face.mesh = mesh
	var ink := StandardMaterial3D.new()
	ink.albedo_texture = graphic
	ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	ink.roughness = 0.45
	ink.emission_enabled = true
	ink.emission_texture = graphic
	ink.emission_energy_multiplier = glow
	face.material_override = ink
	face.position = center
	prop.add_child(face)
	return prop

static func shop_sign() -> Node3D:
	return _printed_face(SIGN, preload("res://art/print/fascia.png"), Vector3(0,0.351,0.002), Vector2(3.96,0.553), 0.42)

static func side_sign() -> Node3D:
	return _printed_face(SIGN, preload("res://art/print/side_fascia.png"), Vector3(0,0.351,0.002), Vector2(3.96,0.553), 0.42)

static func menu_board() -> Node3D:
	return _printed_face(MENU, preload("res://art/print/menu.png"), Vector3(0,0.276,0.003), Vector2(1.356,0.514), 0.24)

static func wall_tv() -> Node3D:
	return _printed_face(TV, preload("res://art/print/football.png"), Vector3(0,0.292,-0.038), Vector2(0.953,0.533), 0.74)
