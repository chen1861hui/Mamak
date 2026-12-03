extends Node3D
## MakeHuman actor. Its origin is between the feet and it faces +Z.

enum Body {
	REGULAR,
	YOUNG_WOMAN,
	OLDER_MAN,
	SLIM_YOUNG_MAN,
	HEAVY_UNCLE,
	SHORT_OLDER_WOMAN,
	OFFICE_WORKER,
}
@export var body := Body.REGULAR

const MODELS := [
	preload("res://people/regular.glb"),
	preload("res://people/young_woman.glb"),
	preload("res://people/older_man.glb"),
	preload("res://people/slim_young_man.glb"),
	preload("res://people/heavy_uncle.glb"),
	preload("res://people/short_older_woman.glb"),
	preload("res://people/office_worker.glb"),
]
const SHIRT_MASKS := [
	preload("res://people/regular_shirt_mask.png"),
	preload("res://people/young_woman_shirt_mask.png"),
	preload("res://people/older_man_shirt_mask.png"),
	preload("res://people/slim_young_man_shirt_mask.png"),
	preload("res://people/heavy_uncle_shirt_mask.png"),
	preload("res://people/short_older_woman_shirt_mask.png"),
	preload("res://people/office_worker_shirt_mask.png"),
]
const SHIRT_SHADER := preload("res://people/shirt_tint.gdshader")
const HAIR_SHADER := preload("res://people/hair_cutout.gdshader")
# Lift the sampled Sit hips onto the 0.46 m plastic seat; LimbPose keeps soles on the floor.
const SEAT_LIFTS := [0.048, 0.079, 0.031, 0.027, 0.057, 0.082, 0.049]
# Measured front chest/belly depth so co-op aprons sit flush across slim to heavy builds.
const APRON_DEPTHS := [0.200, 0.177, 0.192, 0.182, 0.248, 0.208, 0.182]
# Station badge height (~10 cm above each variant's crown).
const BADGE_HEIGHTS := [1.79, 1.72, 1.77, 1.89, 1.82, 1.66, 1.84]
const SHIRTS := ["526b68", "9b6256", "576b86", "8c805f", "754b54", "516950"]

var model: Node3D
var player: AnimationPlayer
var limbs: LimbPose
var current := &""
var reaching := false

func build(_art, shirt_tint := "") -> void:
	if model:
		return
	model = MODELS[body].instantiate()
	add_child(model)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	limbs = LimbPose.new()
	limbs.actor = self
	limbs.active = false
	skeleton.add_child(limbs)
	_apply_materials(shirt_tint)
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in [&"Idle", &"Walk", &"Sit"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.animation_finished.connect(_on_animation_finished)
	pose(false, 0.0)

func _apply_materials(tint: String) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
			if source == null:
				continue
			if source.resource_name == "Character":
				var material := ShaderMaterial.new()
				material.shader = SHIRT_SHADER
				material.set_shader_parameter("atlas", source.albedo_texture)
				material.set_shader_parameter("shirt_mask", SHIRT_MASKS[body])
				material.set_shader_parameter("shirt_tint", Color(tint) if not tint.is_empty() else Color.WHITE)
				material.set_shader_parameter("tint_amount", 0.0 if tint.is_empty() else 1.0)
				mesh.set_surface_override_material(i, material)
			elif source.resource_name == "Hair and Brows":
				var hair_mat := ShaderMaterial.new()
				hair_mat.shader = HAIR_SHADER
				hair_mat.set_shader_parameter("atlas", source.albedo_texture)
				mesh.set_surface_override_material(i, hair_mat)

func pose(seated: bool, walk_dt: float) -> void:
	if player == null:
		return
	var next := &"Sit" if seated else (&"Walk" if walk_dt > 0.0 else &"Idle")
	if next == current:
		return
	current = next
	reaching = false
	limbs.seat_lift = SEAT_LIFTS[body] if seated else 0.0
	limbs.active = seated or limbs.carrying
	model.position.y = limbs.seat_lift
	player.play(next, 0.0 if seated else 0.12)
	if seated:
		player.advance(0.0)

func carry_crate(carrying: bool) -> void:
	limbs.carrying = carrying
	limbs.active = carrying or current == &"Sit"

# The modifier runs after animation so the carry pose keeps its walking legs
# and the raised seated pose can keep both soles on the floor.
class LimbPose extends SkeletonModifier3D:
	var actor: Node3D
	var seat_lift := 0.0
	var carrying := false

	func _process_modification_with_delta(_delta: float) -> void:
		var skeleton := get_skeleton()
		for side in ["_l", "_r"]:
			if carrying:
				var sign_x := 1.0 if side == "_l" else -1.0
				var wrist := skeleton.to_local(actor.to_global(Vector3(sign_x * 0.249, 0.96, 0.28)))
				var elbow_dir := skeleton.global_basis.inverse() * actor.global_basis * Vector3(sign_x * 0.4, -1, 0)
				_place_limb(skeleton, "upperarm" + side, "lowerarm" + side, "hand" + side, wrist, elbow_dir)
			elif seat_lift > 0.0:
				var foot := skeleton.find_bone("foot" + side)
				var shoe := skeleton.get_bone_global_pose(foot)
				var lift := skeleton.global_basis.inverse() * Vector3.UP * seat_lift
				var forward := skeleton.global_basis.inverse() * actor.global_basis * Vector3.BACK
				_place_limb(skeleton, "thigh" + side, "calf" + side, "foot" + side, shoe.origin - lift, forward)
				_set_global_rotation(skeleton, foot, shoe.basis)

	func _place_limb(skeleton: Skeleton3D, first: String, second: String, end: String, target: Vector3, bend: Vector3) -> void:
		var upper := skeleton.find_bone(first)
		var lower := skeleton.find_bone(second)
		var tip := skeleton.find_bone(end)
		var start := skeleton.get_bone_global_pose(upper).origin
		var joint := skeleton.get_bone_global_pose(lower).origin
		var a := start.distance_to(joint)
		var b := joint.distance_to(skeleton.get_bone_global_pose(tip).origin)
		var direction := start.direction_to(target)
		var length := clampf(start.distance_to(target), absf(a - b) + 0.001, a + b - 0.001)
		var along := (a * a + length * length - b * b) / (2.0 * length)
		var out := (bend - direction * bend.dot(direction)).normalized()
		var elbow := start + direction * along + out * sqrt(maxf(0.0, a * a - along * along))
		_aim_bone(skeleton, upper, lower, elbow)
		_aim_bone(skeleton, lower, tip, target)

	func _aim_bone(skeleton: Skeleton3D, bone: int, child: int, target: Vector3) -> void:
		var pose := skeleton.get_bone_global_pose(bone)
		var direction := pose.origin.direction_to(skeleton.get_bone_global_pose(child).origin)
		var rotation := Basis(Quaternion(direction, pose.origin.direction_to(target)))
		_set_global_rotation(skeleton, bone, rotation * pose.basis)

	func _set_global_rotation(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
		var parent := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone))
		var local := parent.basis.inverse() * basis
		skeleton.set_bone_pose_rotation(bone, local.orthonormalized().get_rotation_quaternion())

func reach() -> void:
	if player == null or current != &"Idle" or reaching:
		return
	reaching = true
	player.play(&"Reach", 0.12)

func _on_animation_finished(clip: StringName) -> void:
	if clip == &"Reach" and reaching:
		reaching = false
		player.play(current, 0.12)
