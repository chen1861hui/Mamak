extends Node3D

# The model faces +Z. Leg and arm pivots are shared by the walking and seated poses.
var hips := Node3D.new()
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var arms: Array[Node3D] = []
var stride := 0.0

func pivot(parent: Node3D, offset: Vector3) -> Node3D:
	var joint := Node3D.new()
	parent.add_child(joint)
	joint.position = offset
	return joint

func oval(parent: Node3D, center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 24
	mesh.rings = 12
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	parent.add_child(part)
	part.position = center
	part.scale = size
	return part

func build(art, shirt_tint := "456365") -> void:
	add_child(hips)
	var shirt: Material = art.material(shirt_tint)
	var denim: Material = art.material("34444c")
	var skin: Material = art.material("aa7858")
	var hair: Material = art.material("342c28")
	var sole: Material = art.material("443e38")
	var collar: Material = art.material("364e50")
	var torso = art.disc(hips,Vector3(0,0.25,0),0.185,0.43,shirt,0.229)
	torso.scale.z = 0.60
	oval(hips,Vector3(0,0.46,0),Vector3(0.44,0.105,0.255),shirt)
	oval(hips,Vector3(0,0.48,0.005),Vector3(0.16,0.06,0.15),collar)
	art.disc(hips,Vector3(0,0.518,0),0.061,0.092,skin)
	oval(hips,Vector3(0,0.634,0.005),Vector3(0.166,0.232,0.185),skin)
	oval(hips,Vector3(0,0.696,-0.011),Vector3(0.179,0.137,0.19),hair)
	oval(hips,Vector3(0,0.625,0.092),Vector3(0.032,0.045,0.032),skin)
	oval(hips,Vector3(0,0.589,0.082),Vector3(0.051,0.006,0.005),art.material("835345"))
	for side in [-1,1]:
		oval(hips,Vector3(side*0.085,0.634,0),Vector3(0.023,0.052,0.034),skin)
		oval(hips,Vector3(side*0.034,0.652,0.088),Vector3(0.017,0.009,0.007),hair)
		var arm := pivot(hips,Vector3(side*0.205,0.437,0))
		arms.append(arm)
		var sleeve = art.disc(arm,Vector3(side*0.012,-0.074,0),0.069,0.153,shirt,0.076)
		sleeve.rotation.z = side*0.13
		oval(arm,Vector3(side*0.021,-0.238,0.010),Vector3(0.089,0.23,0.088),skin)
		oval(arm,Vector3(side*0.021,-0.365,0.019),Vector3(0.070,0.105,0.052),skin)
		var hip := pivot(hips,Vector3(side*0.093,0,0))
		legs.append(hip)
		art.disc(hip,Vector3(0,-0.19,0),0.071,0.39,denim,0.095)
		var knee := pivot(hip,Vector3(0,-0.38,0))
		knees.append(knee)
		oval(knee,Vector3.ZERO,Vector3(0.146,0.14,0.145),denim)
		art.disc(knee,Vector3(0,-0.18,0),0.055,0.365,denim,0.072)
		oval(knee,Vector3(0,-0.368,0.046),Vector3(0.120,0.092,0.225),sole)
	oval(hips,Vector3(0,0.023,0),Vector3(0.362,0.19,0.221),denim)
	pose(false,0.0)

func pose(seated: bool, walk_dt: float) -> void:
	stride += walk_dt*7.5
	var swing := sin(stride) if walk_dt>0.0 else 0.0
	hips.position.y = 0.52 if seated else 0.80+absf(swing)*0.018
	for i in range(2):
		var step := swing*(1 if i==0 else -1)
		legs[i].rotation.x = -1.45 if seated else step*0.37
		knees[i].rotation.x = 1.40 if seated else maxf(0,step)*0.35
		arms[i].rotation.x = -0.62 if seated else -step*0.28
