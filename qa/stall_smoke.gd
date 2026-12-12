extends SceneTree
var scene
var failed := false
func _initialize():
	call_deferred("exercise")
func check(ok, label):
	if not ok:
		printerr("FAIL: ",label)
		failed = true
	else:
		print("PASS: ",label)
func aim(point: Vector3):
	scene.cam.look_at(point)
	await physics_frame
	await physics_frame
func use_key(code):
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	scene._input(ev)
	await physics_frame
	await physics_frame
func hold_key(code: Key, pressed: bool):
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
func swipe(points: Array):
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	scene._input(click)
	for point in points:
		var motion := InputEventMouseMotion.new()
		motion.relative = point
		scene._input(motion)
	click.pressed = false
	scene._input(click)
	await physics_frame
	await physics_frame
const Stage = preload("res://diner.gd").Stage
const Layout = preload("res://layout_v3.gd")
func guest():
	return scene.service.guests[0] if scene.service and not scene.service.guests.is_empty() else null
func stock_up():
	# Buy one crate on the kitchen computer, wait for abang in the service lane, carry it to the bowl, open the shop.
	scene.player.position = Vector3(-3.9,0.87,-1.75)
	await aim(scene.service.computer.global_position)
	check(scene._tag()=="computer","purchase computer reachable from kitchen")
	await use_key(KEY_E)
	var app = scene.computer_os
	app.app_buttons.shop.pressed.emit()
	await physics_frame
	app.add_buttons.crate.pressed.emit()
	app.checkout.pressed.emit()
	await use_key(KEY_ESCAPE)
	check(scene.service.wallet_sen==scene.Service.START_WALLET_SEN-scene.Service.CRATE_PRICE_SEN and scene.service.delivery.in_transit()==1,"crate bought and in transit")
	for i in range(1500):
		if not get_nodes_in_group("dishes").is_empty(): break
		await physics_frame
	var crate = get_nodes_in_group("dishes")[0]
	check(crate.get_meta("item")=="crate" and crate.global_position.z<-3.2,"abang dropped the crate outside the back door")
	scene.player.position = crate.global_position + Vector3(0,0.87,-0.95)
	await aim(crate.global_position)
	await use_key(KEY_E)
	check(scene.hand=="crate","carried crate")
	scene.player.position = Vector3(2.65,0.87,1.25)
	await aim(Vector3(2.65,1.08,0.26))
	await use_key(KEY_E)
	check(scene.hand=="" and scene.service.bowl_stock==scene.Service.CRATE_PORTIONS,"crate poured into bowl")
	scene.player.position = Layout.SIGN_STAND
	await aim(scene.service.sign_board.global_position)
	await use_key(KEY_E)
	check(scene.service.opened_today,"BUKA sign opens the shop")
func exercise():
	scene = load("res://stall.tscn").instantiate()
	scene.tips_file = OS.get_environment("MAMAK_QA_TIPS")
	scene.controls_file = ""
	root.add_child(scene)
	var centre = scene.grill_slots[0]
	await process_frame
	scene.gestures = true
	var order_run := "--order" in OS.get_cmdline_user_args()
	if order_run:
		scene.start.pressed.emit()
	else:
		scene.practice.pressed.emit()
	# Let the Windows mouse-capture event settle before aiming the test camera.
	for i in range(30): await physics_frame
	var preview_start: float = scene.art.daylight.minutes
	await use_key(KEY_T)
	var preview_enabled := not order_run and OS.has_feature("editor")
	check(absf(scene.art.daylight.minutes-preview_start-(60.0 if preview_enabled else 0.0)) < 0.2,"T previews an hour only in editor practice")
	scene.art.daylight.set_minutes(preview_start)
	if "--frontage" in OS.get_cmdline_user_args():
		# Stand on the public edge of the forecourt looking through the front bays.
		scene.player.position = Vector3(6.7,0.87,8.70)
		await aim(Vector3(-0.95,1.78,3.70))
		scene.art.daylight.set_minutes(17*60)
		scene.canvas.hide()
		for frame in range(8): await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("shopfront.jpg"),0.94)==OK,"captured shop frontage")
		quit(int(failed))
		return
	if order_run:
		await stock_up()
		for i in range(900):
			if guest() and guest().stage==Stage.GREETING: break
			await physics_frame
		await use_key(KEY_E)
		check(not scene.service.open and scene.service.spawned == 1,"TUTUP pauses tutorial after first arrival")
		scene.player.position = Layout.TABLES[1].stand
		await aim(Layout.TABLES[1].seat + Vector3(0,1.02,0))
		check(scene._tag()=="guest","customer target at table 01")
		await use_key(KEY_E)
		check(guest().stage==Stage.HEARD,"guest speaks before writing")
		await use_key(KEY_E)
		check(guest().stage==Stage.CARRY_NOTE,"paper note carried")
		scene.player.position = Vector3(-0.8,0.87,-1.25)
		await aim(scene.service.ticket.global_position)
		await use_key(KEY_E)
		check(guest().stage==Stage.COOKING and scene.service.ticket_cards[0].visible,"order clipped beside grill")
	scene.player.position = Vector3(1.75,0.87,-1.55)
	await aim(Vector3(2.1,1,-0.13))
	check(scene._tag()=="counter","empty work surface")
	await use_key(KEY_E)
	check(scene.hand=="" and scene.portions==0,"empty counter dispenses nothing")
	await aim(Vector3(2.65,1.16,0.26))
	await use_key(KEY_E)
	check(scene.hand=="mix","bowl supplies ingredients")
	await aim(Vector3(2.1,1,-0.13))
	await use_key(KEY_E)
	await aim(Vector3(2.1,1.08,-0.13))
	check(is_instance_valid(scene.prep_ball),"placed dough can be worked")
	check(scene.tips.has_section_key("shown","knead_mouse"),"first kneading lesson seen")
	if "--returning" in OS.get_cmdline_user_args():
		check(scene.tip_left==0.0,"previous run's lesson stays dismissed")
	else:
		check(scene.prompt.text.contains("松手"),"new player's kneading instruction is visible")
	await aim(Vector3(2.65,1.16,0.26))
	await aim(Vector3(2.1,1.08,-0.13))
	check(scene.tip_left==0.0 and not scene.prompt.text.contains("松手"),"knead lesson stays dismissed on returning")
	await use_key(KEY_E)
	await swipe([Vector2(0,-60)])
	check(scene.prep_ball.folds==0 and scene.portions==1,"gesture setting rejects E and incomplete kneading strokes")
	var neutral: Vector3 = scene.prep_ball.position
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var move := InputEventMouseMotion.new()
	scene._input(click)
	move.relative = Vector2(0,-42)
	scene._input(move)
	var pushed: Vector3 = scene.prep_ball.position
	var squashed: float = scene.prep_ball.scale.y
	move.relative = Vector2(0,36)
	scene._input(move)
	var folded: Vector3 = scene.prep_ball.position
	check((folded-pushed).dot(scene.cam.global_basis.z)>0.0 and scene.prep_ball.scale.y>squashed and not pushed.is_equal_approx(neutral),"knead preview pushes away then folds back before release")
	scene._end_drag()
	for stroke in range(scene.PrepDough.FOLDS):
		await swipe([Vector2(0,-60),Vector2(0,45)])
		check(scene.prep_ball.folds==stroke+1,"push and fold advances once")
		for frame in range(29): await physics_frame
		if stroke==0:
			await use_key(KEY_Q)
			check(scene.hand=="mix" and scene.local_worker.dough_folds==1,"partly kneaded dough lifted")
			scene.player.position=Vector3(-1.6,0.87,-1.55)
			await aim(Vector3(-1.72,1,-0.13))
			await use_key(KEY_E)
			await aim(Vector3(-1.72,1.08,-0.13))
			check(scene.prep_ball.folds==1,"kneading continues on other counter")
			if "--counter-photo" in OS.get_cmdline_user_args():
				await RenderingServer.frame_post_draw
				check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("shared-worktop.jpg"),0.94)==OK,"captured shared worktop")
	await use_key(KEY_E)
	check(scene.hand=="","E cannot stretch in gesture mode")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	scene._input(press)
	var motion := InputEventMouseMotion.new()
	var unstretched: Vector3 = scene.prep_ball.scale
	motion.relative = Vector2(80,0)
	scene._input(motion)
	check(scene.prep_ball.scale.x>unstretched.x and scene.prep_ball.scale.y<unstretched.y and scene.hand=="","stretch widens and thins before release")
	press.pressed = false
	scene._input(press)
	await physics_frame
	await physics_frame
	check(scene.hand=="raw","horizontal mouse gesture stretches dough")
	scene.player.position = Vector3(-1.6,0.87,-1.55)
	await aim(Vector3(-1.72,1,-0.15))
	await use_key(KEY_E)
	check(scene.hand=="","raw roti rests on second counter")
	await aim(Vector3(-1.72,1.06,-0.15))
	await use_key(KEY_E)
	check(scene.hand=="raw" and scene.delivered==0,"retrieve same raw roti without serving")
	scene.player.position = Vector3(0,0.87,-1.5)
	await aim(Vector3(0,1,-0.1))
	await use_key(KEY_E)
	check(is_instance_valid(centre.bread),"raw roti placed on grill")
	check(scene.spatula.visible,"spatula at ready beside grill")
	for i in range(250): await physics_frame
	await use_key(KEY_E)
	check(not centre.flipping,"E cannot flip in gesture mode")
	press.pressed = true
	scene._input(press)
	motion.relative = Vector2(0,-80)
	scene._input(motion)
	press.pressed = false
	scene._input(press)
	await physics_frame
	await physics_frame
	check(centre.flipping,"vertical swipe starts spatula stroke")
	await use_key(KEY_E)
	for i in range(12): await physics_frame
	check(centre.bread.position.y > centre.surface.y,"spatula lifts bread off griddle")
	if "--capture" in OS.get_cmdline_user_args():
		for i in range(5): await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_FLIP_PREVIEW"))
	for i in range(28): await physics_frame
	check(not centre.flipping and centre.face==1,"one stroke turns once despite repeated input")
	for i in range(250): await physics_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_FLIP_PREVIEW").get_base_dir().path_join("stove.jpg"))
	if "--daylight" in OS.get_cmdline_user_args():
		scene.player.position = Vector3(-0.24,0.87,-1.07)
		await aim(Vector3(-0.05,1.03,0))
		scene.set_physics_process(false)
		var clock = scene.art.daylight
		var afternoon_sun := 0.0
		var afternoon_tube := 0.0
		for sample in [["afternoon",16*60],["dusk",18*60+50],["night",21*60]]:
			clock.set_minutes(sample[1])
			if sample[0]=="afternoon":
				afternoon_sun = clock.sun.light_energy
				afternoon_tube = clock.tubes[1].light_energy
			scene._update_hud()
			for frame in range(5): await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join(sample[0]+".jpg"),0.94)==OK,"captured "+sample[0])
		check(clock.sun.light_energy<afternoon_sun*0.1 and clock.tubes[1].light_energy>afternoon_tube,"night work lights")
		var before = clock.minutes
		await use_key(KEY_T)
		check(is_equal_approx(clock.minutes,before+(60 if preview_enabled else 0)),"clock hour preview via T")
		scene.set_physics_process(true)
	if "--bare" in OS.get_cmdline_user_args() or "--plate-later" in OS.get_cmdline_user_args():
		await use_key(KEY_E)
		check(scene.hand=="cooked" and centre.bread==null and scene.carry_model.get_child_count()==1,"picked cooked roti without plate")
		if "--bare" in OS.get_cmdline_user_args():
			await finish_order(true)
			quit(int(failed))
			return
		scene.player.position = Vector3(-2.55,0.87,-1.45)
		await aim(Vector3(-2.55,1,0.24))
		await use_key(KEY_E)
		check(scene.hand=="meal","can put held roti onto stack plate")
		await finish_order()
		quit(int(failed))
		return
	scene.player.position = Vector3(-1.5,0.87,-1.55)
	await aim(Vector3(-2.55,1.08,0.24))
	await use_key(KEY_E)
	check(scene.hand=="plate","automatic plate pickup")
	check(not scene.spatula.visible,"spatula put away when picking up plate")
	await aim(Vector3(0,1,-0.13))
	await use_key(KEY_E)
	check(scene.hand=="meal","two cooked faces plated")
	if order_run:
		await finish_order()
		quit(int(failed))
		return
	if "--daylight" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("plated.jpg"),0.94)==OK,"captured loaded plate")
	var t2: Dictionary = Layout.TABLES[2]
	scene.player.position = t2.stand
	await aim(t2.aim + Vector3(0.25,0,0))
	await use_key(KEY_F)
	await use_key(KEY_R)
	check(scene.placing and scene.ghost.visible,"free placement previews valid surface")
	await use_key(KEY_E)
	check(scene.hand=="" and scene.delivered==1,"placed dish registers delivery")
	var dish = get_nodes_in_group("dishes")[0]
	check(abs(dish.rotation.y)>0.1,"free rotation persists")
	await aim(dish.global_position)
	await use_key(KEY_E)
	check(scene.hand=="meal","served dish picked back up")
	await aim(t2.aim + Vector3(-0.25,0,0.05))
	await use_key(KEY_E)
	check(scene.delivered==1 and scene.hand=="","automatic placement avoids scoring twice")
	scene.player.position = Vector3(1.8,0.87,-1.55)
	await aim(Vector3(2.1,1,-0.13))
	scene.gestures = false
	await aim(Vector3(2.65,1.16,0.26))
	await use_key(KEY_E)
	await aim(Vector3(2.1,1,-0.13))
	await use_key(KEY_E)
	await aim(Vector3(2.1,1.08,-0.13))
	await swipe([Vector2(0,-60),Vector2(0,60)])
	check(scene.prep_ball.folds==0,"press setting ignores a complete mouse stroke")
	await aim(Vector3(2.1,1,-0.13))
	for stroke in range(scene.PrepDough.FOLDS):
		await use_key(KEY_E)
		for frame in range(28): await physics_frame
	await use_key(KEY_E)
	scene.player.position = Vector3(0,0.87,-1.55)
	await aim(Vector3(0,1,-0.1))
	await use_key(KEY_E)
	var other = scene.grill_slots[1]
	var other_point: Vector3 = scene.grill_point(1)
	scene._set_hand("raw")
	await aim(other_point)
	await use_key(KEY_E)
	check(centre.bread!=null and other.bread!=null and centre.heat[0]>other.heat[0] and other.heat[0]>0.0,"two griddle spots heat independently")
	other.heat[0] = 2.0
	await aim(other_point)
	check(scene.meter.visible and scene.meter.value>=50.0 and scene.meter.value<60.0,"heat meter follows the aimed roti")
	await aim(scene.grill_point(2))
	check(not scene.meter.visible,"heat meter hides over an empty spot")
	await aim(scene.grill_point(0))
	await use_key(KEY_E)
	check(centre.flipping and not other.flipping and other.face==0,"E flips the aimed roti only")
	scene._pause(true)
	var frozen = centre.flip_time
	for i in range(4): await physics_frame
	check(centre.flip_time==frozen,"pausing freezes stroke")
	scene._pause(false)
	for i in range(42): await physics_frame
	check(centre.face==1 and not centre.flipping and other.face==0 and other.heat[1]==0.0,"flip completes without turning or heating the other roti's upper side")
	centre.heat[centre.face] = 10.99
	await physics_frame
	await physics_frame
	check(centre.ruined and not other.ruined,"overcooking burns only one roti")
	scene._set_hand("plate")
	await use_key(KEY_E)
	check(scene.lost==1 and centre.bread==null and other.bread!=null and scene.portions==2 and scene.hand=="plate","burned portion discarded without losing the held plate or touching the other roti")
	await movement_checks()
	quit(int(failed))

func walk_distance(sprint: bool, crate: bool) -> float:
	scene.player.position = Vector3(7.50,0.87,-4.50)
	scene.player.rotation.y = 0.0
	scene._set_hand("crate" if crate else "",0,4)
	for i in range(4): await physics_frame
	var start: Vector3 = scene.player.position
	hold_key(KEY_SHIFT,sprint)
	hold_key(KEY_W,true)
	for i in range(12): await physics_frame
	hold_key(KEY_W,false)
	hold_key(KEY_SHIFT,false)
	return start.z-scene.player.position.z

func jump_toward(start: Vector3, target_yaw: float, move: bool) -> Vector2:
	scene.player.position = start
	scene.player.rotation.y = target_yaw
	for i in range(4): await physics_frame
	var peak: float = scene.player.position.y
	hold_key(KEY_W,move)
	hold_key(KEY_SPACE,true)
	for i in range(36):
		await physics_frame
		peak = maxf(peak,scene.player.position.y)
		if i==6:
			hold_key(KEY_SPACE,false)
			hold_key(KEY_SPACE,true)
	hold_key(KEY_SPACE,false)
	hold_key(KEY_W,false)
	return Vector2(peak,scene.player.position.y)

func movement_checks() -> void:
	var walk := await walk_distance(false,false)
	check(scene.bob_offset.length()>0.001,"view bobs during walking")
	var run := await walk_distance(true,false)
	check(walk>0.4 and is_equal_approx(snappedf(run/walk,0.01),1.60),"Shift sprints at 1.6 times walk speed")
	var carry := await walk_distance(false,true)
	var carry_shift := await walk_distance(true,true)
	check(carry>0.3 and is_equal_approx(carry,carry_shift),"carrying a crate blocks sprint")
	scene._set_hand("")
	for i in range(45): await physics_frame
	check(scene.bob_offset.length()<0.0001 and absf(scene.cam.rotation.z)<0.0001,"camera bob and roll settle after stopping")
	scene._set_hand("mix")
	scene._set_place(true)
	hold_key(KEY_W,true)
	for i in range(10): await physics_frame
	check(scene.bob_offset==Vector2.ZERO and scene.cam.rotation.z==0.0,"free placement holds the camera steady while walking")
	scene._set_hand("")
	scene.drag_action = "stretch"
	for i in range(10): await physics_frame
	check(scene.bob_offset==Vector2.ZERO and scene.cam.rotation.z==0.0,"a held gesture suppresses bob and roll")
	hold_key(KEY_W,false)
	scene._end_drag()
	var jump := await jump_toward(Vector3(7.50,0.87,-4.50),0.0,false)
	check(jump.x>1.16 and jump.x<1.35 and jump.y<0.88 and scene.player.is_on_floor(),"Space jumps once and returns to the floor")
	var view: Transform3D = scene.avatar_view()
	view.origin.y += jump.x-jump.y
	check(scene.network._valid_pose(view),"network accepts a camera at jump height")
	jump = await jump_toward(Vector3(0,0.87,8.24),PI,true)
	check(jump.x>1.16 and scene.player.position.z>8.5 and scene.player.position.z<=Layout.PLAYER_Z_MAX and scene.player.get_slide_collision_count()>0,"jump collides with the invisible main kerb wall")
	jump = await jump_toward(Vector3(0.6,0.87,-1.20),PI,true)
	check(jump.x>1.16 and scene.player.position.z< -0.72,"jump cannot cross the griddle counter")
	var table: Dictionary = Layout.TABLES[2]
	jump = await jump_toward(table.stand,PI,true)
	check(jump.x>1.16 and scene.player.position.z<1.72,"jump cannot cross a dining table")
	scene._pause(true)
	await use_key(KEY_SPACE)
	scene._pause(false)
	await physics_frame
	check(scene.player.is_on_floor() and not scene.jump_requested,"paused Space does not queue a jump")
	var config_path := OS.get_temp_dir().path_join("mamak-controls-%d.cfg" % OS.get_process_id())
	scene.controls_file = config_path
	scene.bob_toggle.button_pressed = false
	scene.audio_sliders["Master"].value = 0.65
	scene.audio_sliders["SFX"].value = 0.50
	scene.audio_sliders["Ambience"].value = 0.35
	await walk_distance(false,false)
	check(not scene.view_bob and scene.bob_offset==Vector2.ZERO,"view bob can be disabled in settings")
	check(scene.audio.streams.size()==24 and AudioServer.get_bus_index("SFX")>=0 and AudioServer.get_bus_index("Ambience")>=0,"all 24 CC0 audio streams loaded and SFX/Ambience buses created")
	check(scene.audio.event_counts.get("dough_knead",0)>=3 and scene.audio.event_counts.get("dough_slap",0)>=1 and scene.audio.event_counts.get("sizzle_drop",0)>=1 and scene.audio.event_counts.get("spatula_flip",0)>=1,"practice bench triggers dough knead, slap, sizzle drop and spatula flip audio")
	scene.art.daylight.set_minutes(16.5*60.0)
	await physics_frame
	var day_insects: bool = scene.audio.insects_player.playing
	scene.art.daylight.set_minutes(21.0*60.0)
	await physics_frame
	check(not day_insects and scene.audio.insects_player.playing and scene.audio.tv_player.playing and scene.audio.fan_players[0].playing and scene.audio.traffic_player.playing,"ambience layers run fans, wall TV, street traffic and night insects after dusk")
	var reopened = load("res://stall.tscn").instantiate()
	reopened.controls_file = config_path
	root.add_child(reopened)
	check(not reopened.view_bob and not reopened.bob_toggle.button_pressed,"view bob setting survives reopening")
	check(is_equal_approx(reopened.audio.get_bus_volume("Master"),0.65) and is_equal_approx(reopened.audio.get_bus_volume("SFX"),0.50) and is_equal_approx(reopened.audio.get_bus_volume("Ambience"),0.35),"audio volume sliders survive reopening in controls.cfg")
	reopened.queue_free()
	DirAccess.remove_absolute(config_path)

func finish_order(bare := false):
	var t2: Dictionary = Layout.TABLES[2]
	var t1: Dictionary = Layout.TABLES[1]
	scene.player.position = t2.stand
	await aim(t2.aim)
	await use_key(KEY_E)
	check(scene.hand==("cooked" if bare else "meal") and scene.delivered==0,"wrong table keeps food in hand")
	scene.player.position = t1.stand
	await aim(t1.aim + Vector3(-0.2,0,0))
	await use_key(KEY_F)
	await use_key(KEY_E)
	check(scene.delivered==1 and guest().stage==Stage.EATING,"correct table accepts free placement")
	var dish = scene.find_dish(guest().served_id)
	if not is_instance_valid(dish):
		return
	await aim(dish.global_position)
	await use_key(KEY_E)
	check(scene.hand=="" and dish.get_meta("eating"),"dining guest retains meal")
	if "--order-photo" in OS.get_cmdline_user_args():
		await aim(t1.seat + Vector3(0,1.02,0))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("table01.jpg"),0.94)
	var till = scene.service.till
	scene.player.position = Layout.TILL_STAND
	await aim(till.global_position+Vector3.UP*0.42)
	var staff_corner := Vector3(Layout.STAFF_AISLE_X,0.9,-1.45)
	var from_grill := Transform3D(Basis.IDENTITY,Vector3(0,0.9,-1.45))
	check(not scene.player.test_move(from_grill,staff_corner-from_grill.origin),"clear staff aisle from grill to side wall")
	check(not scene.player.test_move(Transform3D(Basis.IDENTITY,staff_corner),Vector3(0,0,6.65)),"cashier can reach keys along inside aisle")
	await use_key(KEY_E)
	check(scene.service.wallet_sen==scene.Service.START_WALLET_SEN-scene.Service.CRATE_PRICE_SEN,"cannot collect before guest arrives")
	for i in range(900):
		if guest().stage==Stage.PAYMENT and guest().position.is_equal_approx(scene.service.TILL_SPOT): break
		await physics_frame
	check(guest().stage==Stage.PAYMENT,"guest walks to checkout")
	var facing: Vector3 = guest().global_basis.z
	var towards_till: Vector3 = till.global_position-guest().global_position
	check(facing.dot(towards_till.slide(Vector3.UP).normalized())>0.99,"diner faces register across the countertop")
	scene.player.position=till.to_global(Vector3(0.57,0.38,1.0))
	await aim(till.global_position+Vector3.UP*0.42)
	check(scene._tag()=="till","checkout accessible from front for signage")
	await use_key(KEY_E)
	check(scene.service.revenue_sen==0 and not scene.service.is_sale_active() and guest().stage==Stage.PAYMENT,"customer side cannot settle the receipt")
	scene.player.position=Layout.TILL_STAND
	await aim(till.to_global(Vector3(0,0.79,0)))
	check(scene._tag()=="till" and scene.prompt.text.contains("RM 2.00") and scene.prompt.text.contains("排队 1"),"register screen offers payment and queue count on staff side")
	check(scene.service.receipt.text.contains("#001") and scene.service.receipt.text.contains("Roti kosong") and scene.service.receipt.text.contains("RM 2.00"),"in-world POS screen shows ticket, line item and total")
	if "--cashier-photo" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("checkout.jpg"),0.93)==OK,"cashier view captured")
	check(is_instance_valid(dish) and dish.get_meta("item")=="dirty" and scene.service.plate_stock == scene.Service.PLATE_COUNT-1,"tutorial always leaves a dirty plate, including bare pickup")
	# Open POS in gesture mode, test mouse-button change tray + over-change correction + exact confirm.
	await use_key(KEY_E)
	check(scene.service.is_sale_active() and scene.pos_ui.is_open(),"pressing E on till opens POS overlay")
	check(scene.tips.has_section_key("shown","cashier_mouse"),"gesture-mode cashier tutorial recorded once")
	for i in range(15): await physics_frame
	check(scene.service.drawer_node.position.z < scene.service.DRAWER_CLOSED_Z - 0.06,"cash drawer opens for cash sale")
	# Guest #001 tenders RM 5.00 for RM 2.00 -> RM 3.00 change due. Click RM 5.00 (over-change), confirm refused, undo, then exact RM 3.00.
	scene.pos_ui.denom_buttons[500].pressed.emit()
	await physics_frame
	scene.pos_ui.confirm_button.pressed.emit()
	await physics_frame
	check(scene.service.is_sale_active() and scene.service.revenue_sen==0 and scene.service.active_sale.feedback.contains("多了"),"over-change refused in gesture mode until corrected")
	scene.pos_ui.undo_button.pressed.emit()
	await physics_frame
	for _c in range(3):
		scene.pos_ui.denom_buttons[100].pressed.emit()
		await physics_frame
	scene.pos_ui.confirm_button.pressed.emit()
	await physics_frame
	await physics_frame
	check(not scene.pos_ui.is_open() and scene.service.revenue_sen==200,"exact change closes sale and charges once")
	check(scene.service.slip_anim_left>0.0 and guest().thanks_label.visible,"receipt slip pops and guest says Terima kasih")
	await use_key(KEY_E)
	check(scene.service.revenue_sen==200,"pressing till again after sale takes nothing")
	for i in range(600):
		if scene.service.guests.is_empty(): break
		await physics_frame
	scene.service._close_day()
	scene.service.start_next_day()
	check(scene.service.guests.is_empty() and not scene.service.closed and scene.service.day == 1,"one payment cannot finish day one")
	check(scene.service.wallet_sen==scene.Service.START_WALLET_SEN-scene.Service.CRATE_PRICE_SEN+200,"cash box = start - crate + one roti")
	check(not scene.summary_panel.visible and scene.service.objective().contains("BUKA"),"reopening prompt replaces early summary")
	scene.art.daylight.set_minutes(22*60+30)
	scene.player.position = Layout.SIGN_STAND
	await aim(scene.service.sign_board.global_position)
	await use_key(KEY_E)
	check(scene.service.open and scene.service.day == 1,"tutorial can resume after 22:00")
