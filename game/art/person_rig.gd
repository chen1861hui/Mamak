extends Node3D
## Drop-in visual for customer.gd. Origin is between the feet, forward is +Z.
## Select the body before build(). Network transforms and guest colliders stay with the caller.

enum Body { MAN, WOMAN }
@export var body := Body.MAN
const MODELS := [preload("res://art/models/man.glb"), preload("res://art/models/woman.glb")]
const MODEL_SCALE := 0.36
var model: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var clips := {}
var current := ""

func build(_art, shirt_tint := "456365") -> void:
	if model:
		return
	model = MODELS[body].instantiate()
	add_child(model)
	model.scale = Vector3.ONE * MODEL_SCALE
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0]
	player = model.find_children("*", "AnimationPlayer", true, false)[0]
	for clip in player.get_animation_list():
		var action := clip.get_slice("_", 1)
		clips[action] = clip
		if action in ["Walk", "Idle"]:
			player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	for instance: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in instance.mesh.get_surface_count():
			var source := instance.mesh.surface_get_material(i) as StandardMaterial3D
			if not source:
				continue
			var tint := ""
			match source.resource_name:
				"Shirt": tint = shirt_tint
				"Skin": tint = "ab795c" if body == Body.MAN else "bc896c"
				"Hair", "HairBase": tint = "362d29"
				"Pants": tint = "3b4850"
			if not tint.is_empty():
				var recolored := source.duplicate() as StandardMaterial3D
				recolored.albedo_color = Color(tint)
				instance.set_surface_override_material(i, recolored)
	pose(false, 0.0)

func pose(seated: bool, walk_dt: float) -> void:
	if not player:
		return
	var next := "Sitting" if seated else ("Walk" if walk_dt > 0.0 else "Idle")
	if current == next:
		return
	current = next
	# The source sit clip moves the hips back. Place them over the seat datum.
	model.position = Vector3(0, 0.067, 0.20) if seated else Vector3.ZERO
	player.play(clips[next], 0.0 if seated else 0.12)
	if seated:
		player.seek(2.0, true)
		player.pause()
		for side in ["L", "R"]:
			_rest_forearm(side)

func _rest_forearm(side: String) -> void:
	# On the chair the source clip leaves both hands at the hips. Bend each
	# elbow toward the knee, preserving the wrist and finger poses in the rig.
	var elbow := skeleton.find_bone("LowerArm." + side)
	var wrist := skeleton.find_bone("Palm." + side)
	var origin := skeleton.get_bone_global_pose(elbow)
	var forearm := skeleton.get_bone_global_pose(wrist).origin - origin.origin
	var to_model := skeleton.transform.basis
	var ancestor := skeleton.get_parent() as Node3D
	while ancestor and ancestor != model:
		to_model = ancestor.transform.basis * to_model
		ancestor = ancestor.get_parent() as Node3D
	var inward := -0.27 if side == "L" else 0.27
	var toward_knee := to_model.inverse() * Vector3(inward, -0.37, 1.0)
	var bend := Quaternion(forearm.normalized(), toward_knee.normalized())
	var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(elbow))
	var local := parent.basis.orthonormalized().inverse() * Basis(bend) * origin.basis.orthonormalized()
	skeleton.set_bone_pose_rotation(elbow, local.get_rotation_quaternion())
