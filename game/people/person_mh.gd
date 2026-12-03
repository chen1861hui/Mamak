extends Node3D
## MakeHuman guest sample. Its origin is between the feet and it faces +Z.

enum Body { REGULAR, YOUNG_WOMAN, OLDER_MAN }
@export var body := Body.REGULAR

const MODELS := [
	preload("res://people/regular.glb"),
	preload("res://people/young_woman.glb"),
	preload("res://people/older_man.glb"),
]

var model: Node3D
var player: AnimationPlayer
var current := &""
var reaching := false

# Each sample has its own outfit baked into the GLB texture atlas.
func build(_art, _shirt_tint := "456365") -> void:
	if model:
		return
	model = MODELS[body].instantiate()
	add_child(model)
	player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	for clip in [&"Idle", &"Walk", &"Sit"]:
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	player.animation_finished.connect(_on_animation_finished)
	pose(false, 0.0)

func pose(seated: bool, walk_dt: float) -> void:
	if player == null:
		return
	var next := &"Sit" if seated else (&"Walk" if walk_dt > 0.0 else &"Idle")
	if next == current:
		return
	current = next
	reaching = false
	player.play(next, 0.12)

func reach() -> void:
	if player == null or current != &"Idle" or reaching:
		return
	reaching = true
	player.play(&"Reach", 0.12)

func _on_animation_finished(clip: StringName) -> void:
	if clip == &"Reach" and reaching:
		reaching = false
		player.play(current, 0.12)
