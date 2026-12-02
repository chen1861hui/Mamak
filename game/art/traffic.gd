extends RefCounted
## Normalises the downloaded display models to a centred footprint and road height.
enum Kind { SEDAN, HATCHBACK, SUV, MOTORBIKE }
const MODELS := [preload("res://art/models/sedan.glb"), preload("res://art/models/hatchback.glb"),
	preload("res://art/models/suv.glb"), preload("res://art/models/motorbike.glb")]
const LENGTHS := [4.24, 3.65, 4.48, 1.78]

static func vehicle(kind: Kind) -> Node3D:
	var vehicle_root := Node3D.new()
	var model: Node3D = MODELS[kind].instantiate()
	vehicle_root.add_child(model)
	var bounds := AABB()
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var local := mesh.transform
		var ancestor := mesh.get_parent() as Node3D
		while ancestor and ancestor != model:
			local = ancestor.transform * local
			ancestor = ancestor.get_parent() as Node3D
		var box := local * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_volume() else box
	var factor: float = LENGTHS[kind] / bounds.size.z
	model.scale = Vector3.ONE * factor
	var center := bounds.get_center()
	model.position = -Vector3(center.x, bounds.position.y, center.z) * factor
	return vehicle_root
