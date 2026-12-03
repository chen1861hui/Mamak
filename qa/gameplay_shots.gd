extends SceneTree

# Windowed review capture for gameplay features:
# Default (v6): Computer OS (desktop at 1280x720 & 1920x1080, Purchasing with
#   mixed cart & in-transit ETA, Staff hired, Expansion before/after awning,
#   Ledger after shift close), In-world (hired NPC cashier & dishwasher on duty,
#   tables 09-11 under awning before/after unlock), and Cashier (staff-side till
#   view with POS screen & QR stand, open POS overlay with change tray, open
#   drawer & queued guests at floor marker, receipt slip popping with guest
#   saying Terima kasih).
# Optional (--include-v5 / --v5): v5 griddle, two-sided ticket rail & gesture
#   dough shots at 1664x936.
#
# Usage:
#   MAMAK_SAVE=<temp> MAMAK_SHOTS=<dir> <godot> --path game --resolution 1280x720 --script "$PWD\qa\gameplay_shots.gd"

const SIZE_720 := Vector2i(1280, 720)
const SIZE_1080 := Vector2i(1920, 1080)
const SIZE_V5 := Vector2i(1664, 936)
const Stage = preload("res://diner.gd").Stage
const Layout = preload("res://layout_v3.gd")

var target_size := SIZE_720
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


func _set_viewport_size(sz: Vector2i) -> void:
	target_size = sz
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, sz.y >= 1000)
	DisplayServer.window_set_size(sz)
	if sz.y >= 1000:
		DisplayServer.window_set_position(Vector2i(0, 0))
	root.size = sz
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _render_frames(6)


func _capture(filename: String) -> void:
	await _render_frames(8)
	var img := root.get_texture().get_image()
	_check(img.get_size() == target_size, "native capture %dx%d for %s (got %dx%d)" % [target_size.x, target_size.y, filename, img.get_width(), img.get_height()])
	if img.get_size() != target_size:
		img.resize(target_size.x, target_size.y, Image.INTERPOLATE_LANCZOS)
	var path := out_dir.path_join(filename)
	var err := img.save_png(path)
	_check(err == OK, "saved %s (%dx%d)" % [path, img.get_width(), img.get_height()])


func _press_key(shop, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	shop._input(ev)
	await _frames(2)


func _click_button(button: Button) -> void:
	button.pressed.emit()
	await _frames(2)


func _aim(shop, pos: Vector3, look: Vector3) -> void:
	shop.player.position = pos
	shop.player.velocity = Vector3.ZERO
	shop.cam.look_at(look)
	await _frames(2)


func _place_at_till_queue(s, ticket_no: int, table_no: int):
	var g = s._make_guest(s.next_uid)
	s.next_uid += 1
	g.number = ticket_no
	g.table = table_no
	s.till_turns += 1
	g.till_turn = s.till_turns
	g.stage = Stage.PAYMENT
	g.position = s._till_spot(g)
	g.path = []
	g.settle(s._till_yaw(g))
	return g


func _run() -> void:
	var user_args := OS.get_cmdline_user_args()
	var run_v5_only := "--v5" in user_args
	var include_v5 := "--include-v5" in user_args or run_v5_only
	var run_v6 := not run_v5_only

	out_dir = OS.get_environment("MAMAK_SHOTS")
	if out_dir == "":
		var repo_dir := ProjectSettings.globalize_path("res://").simplify_path().get_base_dir()
		out_dir = repo_dir.path_join("build").path_join("review-v5" if run_v5_only else "review-v6")
	DirAccess.make_dir_recursive_absolute(out_dir)

	if run_v6:
		await _set_viewport_size(SIZE_720)
		await _capture_computer_and_inworld()
		await _capture_cashier_flow()

	if include_v5:
		await _set_viewport_size(SIZE_V5)
		await _capture_business_griddle_and_tickets()
		await _capture_practice_gesture_dough()

	quit(1 if failed else 0)


func _set_temp_save(tag: String) -> String:
	var path := OS.get_temp_dir().path_join("mamak-gameplay-v6-%s-%d.txt" % [tag, OS.get_process_id()])
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	OS.set_environment("MAMAK_SAVE", path)
	return path


func _capture_computer_and_inworld() -> void:
	var save_path := _set_temp_save("comp")
	var shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	shop.controls_file = ""
	shop.save_file = save_path
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	shop.start.pressed.emit()
	await _frames(10)

	var s = shop.service
	var app = shop.computer_os

	# Close a realistic Day 1 so the ledger has a completed shift row, then enter Day 2.
	s.wallet_sen = 1000
	s.opening_wallet_sen = 1000
	s.revenue_sen = 600
	s.spend_sen = 480
	s.paid_today = 3
	s.wallet_sen = 1120
	s._close_day()
	await _frames(2)
	shop._summary_continue()
	await _frames(6)
	s.wallet_sen = 5600
	s.opening_wallet_sen = 5600
	shop.art.daylight.set_minutes(17.0 * 60.0 + 45.0)
	s.refresh()
	await _frames(4)

	# 1. In-world: tables 09-11 under the awning BEFORE unlock.
	var ext_cam := Camera3D.new()
	ext_cam.near = 0.05
	ext_cam.fov = 52.0
	shop.add_child(ext_cam)
	shop.canvas.hide()
	ext_cam.current = true
	ext_cam.look_at_from_position(Vector3(11.45, 2.35, 8.20), Vector3(8.95, 0.85, 1.85), Vector3.UP)
	_check(s.table_locked(9) and s.table_locked(10) and s.table_locked(11), "tables 09-11 locked before awning unlock")
	await _capture("inworld-awning-before.png")
	ext_cam.current = false
	shop.cam.current = true
	shop.canvas.show()
	await _frames(2)

	# 2. Computer: open desktop at 1280x720 and 1920x1080.
	await _aim(shop, Vector3(-3.9, 0.87, -1.90), s.computer.global_position)
	await _press_key(shop, KEY_E)
	_check(app.visible and app.screen == "", "kitchen computer opens to desktop")
	app.update_display(s, shop.art.daylight.clock_text())
	await _capture("computer-desktop-1280x720.png")

	await _set_viewport_size(SIZE_1080)
	app.update_display(s, shop.art.daylight.clock_text())
	await _capture("computer-desktop-1920x1080.png")
	await _set_viewport_size(SIZE_720)

	# 3. Computer: Purchasing with a mixed cart AND an in-transit ETA.
	await _click_button(app.app_buttons.shop)
	await _click_button(app.add_buttons.crate)
	await _click_button(app.add_buttons.premade)
	await _click_button(app.add_buttons.plates)
	await _click_button(app.add_buttons.plates)
	await _click_button(app.checkout)
	_check(s.delivery.in_transit() == 3, "mixed order checked out and in transit")
	# Populate a second mixed cart while #001 is in transit.
	await _click_button(app.add_buttons.crate)
	await _click_button(app.add_buttons.premade)
	await _click_button(app.add_buttons.plates)
	await _click_button(app.add_buttons.plates)
	app.update_display(s, shop.art.daylight.clock_text())
	_check(s.cart == {"crate": 1, "premade": 1, "plates": 2} and app.transit.text.contains("#001"), "purchasing shows mixed cart and in-transit ETA")
	await _capture("computer-purchasing.png")

	# 4. Computer: Staff app with cashier and dishwasher hired.
	await _click_button(app.desktop)
	await _click_button(app.app_buttons.staff)
	await _click_button(app.hire_buttons.cashier)
	await _click_button(app.hire_buttons.dishwasher)
	app.update_display(s, shop.art.daylight.clock_text())
	_check(s.staff.hired.has("cashier") and s.staff.hired.has("dishwasher"), "both NPC cashier and dishwasher hired")
	await _capture("computer-staff.png")

	# 5. Computer: Expansion app before and after buying the awning.
	await _click_button(app.desktop)
	await _click_button(app.app_buttons.expansion)
	app.update_display(s, shop.art.daylight.clock_text())
	_check(not s.awning_open and not app.buy_awning.disabled, "expansion app shows locked awning before purchase")
	await _capture("computer-expansion-before.png")

	await _click_button(app.buy_awning)
	app.update_display(s, shop.art.daylight.clock_text())
	_check(s.awning_open and app.buy_awning.disabled, "expansion app unlocks awning after purchase")
	await _capture("computer-expansion-after.png")

	# Close computer to capture unlocked awning and hired NPCs on duty.
	await _press_key(shop, KEY_ESCAPE)
	_check(not app.visible and s.computer_owner == 0, "Esc closes computer desktop cleanly")

	# 6. In-world: tables 09-11 under the awning AFTER unlock (same camera).
	shop.canvas.hide()
	ext_cam.current = true
	ext_cam.look_at_from_position(Vector3(11.45, 2.35, 8.20), Vector3(8.95, 0.85, 1.85), Vector3.UP)
	_check(not s.table_locked(9) and not s.table_locked(10) and not s.table_locked(11), "tables 09-11 unlocked after buying awning")
	await _capture("inworld-awning-after.png")

	# 7. In-world: hired NPC cashier on duty behind BAYAR with paying guests queued.
	shop.art.daylight.set_minutes(18.0 * 60.0 + 30.0)
	_place_at_till_queue(s, 1, 1)
	_place_at_till_queue(s, 2, 2)
	await _frames(4)
	_check(s.staff.cashier != null and s.staff.cashier.visible and s.sale_owner_station() == s.NPC_CASHIER_STATION,
		"hired NPC cashier is on duty and actively working BAYAR")
	shop.set_physics_process(false)
	ext_cam.fov = 52.0
	ext_cam.look_at_from_position(Vector3(-2.15, 1.62, 6.40), Vector3(-4.55, 1.10, 4.55), Vector3.UP)
	await _capture("inworld-npc-cashier.png")

	# 8. In-world: hired NPC dishwasher on duty scrubbing a dirty plate at the sink.
	shop.set_physics_process(true)
	shop.dishwash.put_plate()
	s.staff.dishwasher.position = s.staff.SINK_STAND
	s.staff.dishwasher.rotation.y = PI
	s.staff.path.clear()
	s.staff.plate_id = 0
	await _frames(8)
	_check(s.staff.dishwasher != null and s.staff.dishwasher.visible and shop.dishwash.has_plate and shop.dishwash.scrubs >= 1,
		"hired NPC dishwasher is on duty scrubbing at the sink")
	shop.set_physics_process(false)
	ext_cam.fov = 50.0
	ext_cam.look_at_from_position(Vector3(2.25, 1.58, -1.05), Vector3(3.85, 1.02, -2.35), Vector3.UP)
	await _capture("inworld-npc-dishwasher.png")

	# 9. Computer: Ledger after Day 2 shift closes (showing wages, revenue, spend & opening balance).
	shop.set_physics_process(true)
	ext_cam.current = false
	ext_cam.queue_free()
	shop.cam.current = true
	shop.canvas.show()
	for g in s.guests:
		g.queue_free()
	s.guests.clear()
	s.active_sale = {}
	s.revenue_sen = 1600
	s.paid_today = 8
	s.walked_out = 1
	s.wallet_sen += 1600
	s._close_day()
	await _frames(2)
	shop._summary_continue()
	await _frames(6)
	await _aim(shop, Vector3(-3.9, 0.87, -1.90), s.computer.global_position)
	await _press_key(shop, KEY_E)
	await _click_button(app.app_buttons.ledger)
	app.update_display(s, shop.art.daylight.clock_text())
	_check(app.screen == "ledger" and app.ledger_rows.size() == 3 and app.ledger_rows[1].wages == s.STAFF_WAGES.cashier + s.STAFF_WAGES.dishwasher,
		"ledger shows closed shift with revenue, spend, wages and rolled-over balance")
	await _capture("computer-ledger.png")

	shop.queue_free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


func _capture_cashier_flow() -> void:
	var save_path := _set_temp_save("cashier")
	var shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	shop.controls_file = ""
	shop.save_file = save_path
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	shop.start.pressed.emit()
	await _frames(10)

	var s = shop.service
	shop.art.daylight.set_minutes(18.0 * 60.0 + 30.0)
	var g1 = _place_at_till_queue(s, 1, 1) # cash: RM 5.00 tendered -> RM 3.00 change
	_place_at_till_queue(s, 2, 2) # e-wallet
	_place_at_till_queue(s, 3, 3) # cash
	s.refresh()
	await _frames(4)

	# 1. Staff-side till view with in-world POS screen and DuitNow QR stand.
	shop.cam.fov = 72.0
	await _aim(shop, Layout.TILL_STAND, Vector3(-4.48, 1.24, 4.88))
	_check(s.receipt.text.contains("#001") and s.waiting_at_till_count() == 3 and not s.staff.hired.has("cashier"),
		"staff-side till view displays live POS bill and queue")
	await _capture("cashier-till-staff-view.png")

	# 2. Open POS overlay with change tray, cash drawer slid open, and guests queued at floor marker.
	await _aim(shop, Layout.TILL_STAND, s.till.to_global(Vector3(0, 0.79, 0)))
	await _press_key(shop, KEY_E)
	_check(shop.pos_ui.is_open() and s.is_sale_active() and s.sale_owner_station() == 1,
		"pressing E at BAYAR opens POS overlay for cash sale")
	# Select RM 1.00 + RM 1.00 + RM 0.50 + RM 0.50 = RM 3.00 exact change.
	await _press_key(shop, KEY_4)
	await _press_key(shop, KEY_4)
	await _press_key(shop, KEY_3)
	await _press_key(shop, KEY_3)
	await _frames(18)
	_check(s.drawer_open_amount > 0.95 and int(s.active_sale.get("change_given_sen", 0)) == 300,
		"cash drawer slid open with RM 3.00 exact change selected")
	# Frame from +Z looking down the till/queue corridor so the slid-open cash drawer sits in the
	# uncovered left third and the floor marker + 3 queued guests sit in the uncovered right third.
	var pos_cam := Camera3D.new()
	pos_cam.near = 0.05
	pos_cam.fov = 52.0
	shop.add_child(pos_cam)
	pos_cam.current = true
	pos_cam.look_at_from_position(Vector3(-4.24, 1.60, 6.02), Vector3(-4.18, 0.68, 4.42), Vector3.UP)
	shop.set_physics_process(false)
	await _capture("cashier-pos-overlay.png")

	# 3. Complete sale: receipt slip popping out of printer + guest saying Terima kasih!
	shop.set_physics_process(true)
	pos_cam.current = false
	shop.cam.current = true
	await _press_key(shop, KEY_E)
	await _frames(18)
	_check(not shop.pos_ui.is_open() and s.paid_today == 1 and s.slip_anim_left > 0.0 and g1.thanks_label.visible,
		"completing sale pops receipt slip and guest says Terima kasih!")
	shop.set_physics_process(false)
	pos_cam.fov = 58.0
	pos_cam.current = true
	pos_cam.look_at_from_position(Vector3(-5.42, 1.50, 4.12), Vector3(-3.92, 1.44, 4.68), Vector3.UP)
	await _capture("cashier-receipt-thanks.png")

	pos_cam.queue_free()
	shop.queue_free()
	await process_frame
	await process_frame
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)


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
