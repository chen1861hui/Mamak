extends SceneTree

# Windowed review capture for the expanded gameplay features:
# (a) 3-slot griddle from the cook position with raw, one-side-done (mid-flip & settled),
#     and both-sides-done roti;
# (b) two-sided ticket rail with 4 clipped tickets seen from the cook side and pass side;
# (c) practice mode with gestures on: dough mid-push, mid-fold, and mid-horizontal-stretch
#     while a simulated mouse drag is held.
#
# Usage:
#   MAMAK_SAVE=<temp> MAMAK_SHOTS=<dir> <godot> --path game --resolution 1664x936 --script "$PWD\qa\gameplay_shots.gd"

const TARGET_SIZE := Vector2i(1664, 936)
const Stage = preload("res://diner.gd").Stage

var out_dir := ""
var failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ", label)
	else:
		printerr("FAIL: ", label)
		failed = true


func _frames(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _render_frames(count: int) -> void:
	for _i in range(count):
		await RenderingServer.frame_post_draw


func _capture(filename: String) -> void:
	await _render_frames(8)
	var img := root.get_texture().get_image()
	if img.get_size() != TARGET_SIZE:
		img.resize(TARGET_SIZE.x, TARGET_SIZE.y, Image.INTERPOLATE_LANCZOS)
	var path := out_dir.path_join(filename)
	var err := img.save_png(path)
	_check(err == OK, "saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _press_key(shop, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	shop._input(ev)
	await _frames(2)


func _aim(shop, pos: Vector3, look: Vector3) -> void:
	shop.player.position = pos
	shop.player.velocity = Vector3.ZERO
	shop.cam.look_at(look)
	await _frames(2)


func _run() -> void:
	out_dir = OS.get_environment("MAMAK_SHOTS")
	if out_dir == "":
		var repo_dir := ProjectSettings.globalize_path("res://").simplify_path().get_base_dir()
		out_dir = repo_dir.path_join("build").path_join("review-v5")
	DirAccess.make_dir_recursive_absolute(out_dir)

	DisplayServer.window_set_size(TARGET_SIZE)
	root.size = TARGET_SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED

	await _capture_business_griddle_and_tickets()
	await _capture_practice_gesture_dough()

	quit(1 if failed else 0)


func _capture_business_griddle_and_tickets() -> void:
	var shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	shop.controls_file = ""
	if OS.get_environment("MAMAK_SAVE") == "":
		shop.save_file = OS.get_temp_dir().path_join("mamak-gameplay-shots-%d.txt" % OS.get_process_id())
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	shop.start.pressed.emit()
	await _frames(15)
	shop.art.daylight.set_minutes(18.0 * 60.0 + 45.0)
	shop.service.bowl_stock = 6
	shop.service.refresh()

	# Clip 4 active orders onto the two-sided ticket rail.
	var service = shop.service
	for number in [1, 2, 4, 6]:
		service._spawn()
		var g = service.guests.back()
		g.table = number
		g.stage = Stage.CARRY_NOTE
	service.read_ticket()
	var visible_cards := 0
	for card in service.ticket_cards:
		if card.visible:
			visible_cards += 1
	_check(visible_cards == 4, "ticket rail displays 4 clipped tickets")

	# Populate all 3 griddle slots at distinct stages:
	# slot 2 (cook's left, x=+0.64): raw
	# slot 0 (center, x=0.0): one side done, then flipped mid-air
	# slot 1 (cook's right, x=-0.64): both sides done
	for slot in shop.grill_slots:
		slot.clear()
		slot.put(shop.art.roti(shop.stations.grill))
	var center = shop.grill_slots[0]
	var right_slot = shop.grill_slots[1]
	var left_slot = shop.grill_slots[2]

	left_slot.face = 0
	left_slot.heat = [0.35, 0.0]
	left_slot.color_bread(shop.READY)

	center.face = 0
	center.heat = [shop.READY + 0.15, 0.0]
	center.color_bread(shop.READY)

	right_slot.face = 1
	right_slot.heat = [shop.READY + 0.4, shop.READY + 0.35]
	right_slot.color_bread(shop.READY)

	_check(not left_slot.cooked(shop.READY) and left_slot.heat[0] < 1.0, "left griddle roti is raw")
	_check(not center.cooked(shop.READY) and center.heat[0] >= shop.READY and center.heat[1] == 0.0, "center griddle roti has one side done")
	_check(right_slot.cooked(shop.READY), "right griddle roti has both sides done")

	# Stand at the cook position, aim at center roti and trigger a real flip.
	await _aim(shop, Vector3(0.0, 0.87, -1.48), shop.grill_point(0))
	shop.cam.fov = 64.0
	await _press_key(shop, KEY_E)
	_check(center.flipping, "center roti starts flipping from cook input")

	# Advance into the peak of the flip arc just past turnover so the cooked underside faces up mid-air.
	for _i in range(21):
		await physics_frame
	_check(center.flipping and center.bread.position.y > center.surface.y + 0.15, "center roti captured mid-flip in the air")
	shop.set_physics_process(false)
	shop.cam.look_at(Vector3(0.0, 1.12, 0.02))
	await _capture("gameplay-griddle-flip.png")

	# Let the flip finish so all three stages also appear settled with the live heat HUD.
	shop.set_physics_process(true)
	for _i in range(30):
		await physics_frame
	_check(not center.flipping and center.face == 1, "center roti lands cleanly on second face")
	center.heat = [shop.READY + 0.15, shop.READY * 0.42]
	center.color_bread(shop.READY)
	await _aim(shop, Vector3(0.0, 0.87, -1.48), shop.grill_point(0))
	shop.set_physics_process(false)
	await _capture("gameplay-griddle-three-stages.png")

	# (b) Two-sided ticket rail views: cook side and pass side (4 tickets visible on both).
	shop.canvas.hide()
	var rail_cam := Camera3D.new()
	rail_cam.near = 0.05
	rail_cam.fov = 46.0
	shop.add_child(rail_cam)
	rail_cam.current = true

	var rail_target := Vector3(-0.36, 1.41, 0.50)
	rail_cam.look_at_from_position(Vector3(-0.24, 1.54, -0.82), rail_target, Vector3.UP)
	await _capture("gameplay-tickets-cook-side.png")

	rail_cam.look_at_from_position(Vector3(-0.32, 1.54, 1.78), rail_target, Vector3.UP)
	await _capture("gameplay-tickets-pass-side.png")

	rail_cam.queue_free()
	shop.queue_free()
	await process_frame
	await process_frame


func _capture_practice_gesture_dough() -> void:
	var shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	shop.controls_file = ""
	root.add_child(shop)
	await process_frame
	shop.gestures = true
	shop.practice.pressed.emit()
	await _frames(15)
	shop.art.daylight.set_minutes(18.0 * 60.0 + 30.0)

	# Take a portion of dough from the bowl and place it on the prep worktop.
	await _aim(shop, Vector3(1.85, 0.87, -1.45), Vector3(2.65, 1.16, 0.26))
	await _press_key(shop, KEY_E)
	_check(shop.hand == "mix", "practice mode picked dough from bowl")

	var dough_spot := Vector3(2.05, 1.0, -0.15)
	await _aim(shop, Vector3(1.85, 0.87, -1.45), dough_spot)
	await _press_key(shop, KEY_E)
	_check(shop.hand == "", "dough placed on prep worktop")

	# Frame the dough closely from the cook's prep stance while keeping aim on the dough.
	var prep_stand := Vector3(2.05, 0.87, -0.96)
	var dough_aim := Vector3(2.05, 1.05, -0.15)
	await _aim(shop, prep_stand, dough_aim)
	shop.cam.fov = 46.0
	_check(is_instance_valid(shop.prep_ball), "prep dough aimed in gesture mode")

	var neutral_pos: Vector3 = shop.prep_ball.position
	var neutral_y: float = shop.prep_ball.scale.y

	# 1. Mid-push while holding simulated left mouse drag forward.
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	shop._input(click)

	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(0.0, -54.0)
	shop._input(motion)
	var pushed_pos: Vector3 = shop.prep_ball.position
	var pushed_y: float = shop.prep_ball.scale.y
	_check(shop.drag_action == "knead" and pushed_y < neutral_y and not pushed_pos.is_equal_approx(neutral_pos), "dough deforms mid-push while drag is held")
	await _capture("gameplay-dough-mid-push.png")

	# 2. Mid-fold while continuing the same held drag back toward the cook.
	motion = InputEventMouseMotion.new()
	motion.relative = Vector2(0.0, 44.0)
	shop._input(motion)
	var folded_pos: Vector3 = shop.prep_ball.position
	var folded_y: float = shop.prep_ball.scale.y
	_check(shop.drag_action == "knead" and (folded_pos - pushed_pos).dot(shop.cam.global_basis.z) > 0.0 and folded_y > pushed_y, "dough folds back mid-fold while drag is held")
	await _capture("gameplay-dough-mid-fold.png")

	# Release to commit fold 1, then complete folds 2 and 3 via real gesture swipes.
	click.pressed = false
	shop._input(click)
	await _frames(30)
	_check(shop.prep_ball.folds == 1, "releasing fold commits stroke 1")

	for target_fold in [2, 3]:
		click.pressed = true
		shop._input(click)
		for delta in [Vector2(0.0, -60.0), Vector2(0.0, 46.0)]:
			motion = InputEventMouseMotion.new()
			motion.relative = delta
			shop._input(motion)
		click.pressed = false
		shop._input(click)
		await _frames(30)
		_check(shop.prep_ball.folds == target_fold, "gesture swipe commits stroke %d" % target_fold)

	# 3. Mid-horizontal-stretch while holding simulated horizontal drag.
	var unstretched_scale: Vector3 = shop.prep_ball.scale
	click.pressed = true
	shop._input(click)
	motion = InputEventMouseMotion.new()
	motion.relative = Vector2(70.0, 0.0)
	shop._input(motion)
	_check(shop.drag_action == "stretch" and shop.prep_ball.scale.x > unstretched_scale.x * 1.8 and shop.prep_ball.scale.y < unstretched_scale.y * 0.5, "dough widens and thins mid-horizontal-stretch while drag is held")
	await _capture("gameplay-dough-mid-stretch.png")

	# Release to confirm the stretch converts into a raw roti in hand.
	click.pressed = false
	shop._input(click)
	await _frames(2)
	_check(shop.hand == "raw", "releasing horizontal stretch produces raw roti in hand")

	shop.queue_free()
	await process_frame
