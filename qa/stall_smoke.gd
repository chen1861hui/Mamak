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
	root.add_child(scene)
	await process_frame
	scene.gestures = true
	var order_run := "--order" in OS.get_cmdline_user_args()
	if order_run:
		scene.start.pressed.emit()
	else:
		scene.practice.pressed.emit()
	# Let the Windows mouse-capture event settle before aiming the test camera.
	for i in range(30): await physics_frame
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
		scene.service.target_guests = 1
		await stock_up()
		for i in range(900):
			if guest() and guest().stage==Stage.GREETING: break
			await physics_frame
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
		check(guest().stage==Stage.COOKING and scene.service.ticket.get_node("Paper").visible,"order clipped beside grill")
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
	motion.relative = Vector2(80,0)
	scene._input(motion)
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
	check(is_instance_valid(scene.bread),"raw roti placed on grill")
	check(scene.spatula.visible,"spatula at ready beside grill")
	for i in range(250): await physics_frame
	await use_key(KEY_E)
	check(not scene.flipping,"E cannot flip in gesture mode")
	press.pressed = true
	scene._input(press)
	motion.relative = Vector2(0,-80)
	scene._input(motion)
	press.pressed = false
	scene._input(press)
	await physics_frame
	await physics_frame
	check(scene.flipping,"vertical swipe starts spatula stroke")
	await use_key(KEY_E)
	for i in range(12): await physics_frame
	check(scene.bread.position.y > scene.GRILL_SURFACE.y,"spatula lifts bread off griddle")
	if "--capture" in OS.get_cmdline_user_args():
		for i in range(5): await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_FLIP_PREVIEW"))
	for i in range(28): await physics_frame
	check(not scene.flipping and scene.face==1,"one stroke turns once despite repeated input")
	for i in range(250): await physics_frame
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_FLIP_PREVIEW").get_base_dir().path_join("stove.jpg"))
	if "--daylight" in OS.get_cmdline_user_args():
		scene.player.position = Vector3(-0.24,0.87,-1.07)
		await aim(Vector3(-0.05,1.03,0))
		scene.set_physics_process(false)
		var clock = scene.art.daylight
		for sample in [["afternoon",16*60],["dusk",18*60+50],["night",21*60]]:
			clock.set_minutes(sample[1])
			scene._update_hud()
			for frame in range(5): await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join(sample[0]+".jpg"),0.94)==OK,"captured "+sample[0])
		check(clock.sun.light_energy<0.01 and clock.tubes[1].light_energy>2.0,"night work lights")
		var before = clock.minutes
		await use_key(KEY_T)
		check(is_equal_approx(clock.minutes,before+60),"clock hour preview via T")
		scene.set_physics_process(true)
	if "--bare" in OS.get_cmdline_user_args() or "--plate-later" in OS.get_cmdline_user_args():
		await use_key(KEY_E)
		check(scene.hand=="cooked" and scene.bread==null and scene.carry_model.get_child_count()==1,"picked cooked roti without plate")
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
	await use_key(KEY_E)
	check(scene.flipping,"E starts same spatula stroke")
	scene._pause(true)
	var frozen = scene.flip_time
	for i in range(4): await physics_frame
	check(scene.flip_time==frozen,"pausing freezes stroke")
	scene._pause(false)
	for i in range(42): await physics_frame
	check(scene.face==1 and not scene.flipping,"E completes spatula stroke after resume")
	scene.heat[scene.face] = 10.99
	await physics_frame
	await physics_frame
	check(scene.ruined,"overcooking burns meal")
	await use_key(KEY_E)
	check(scene.lost==1 and scene.bread==null and scene.portions==2,"burned portion discarded")
	quit(int(failed))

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
	check(scene.service.revenue_sen==0 and guest().stage==Stage.PAYMENT,"customer side cannot settle the receipt")
	scene.player.position=Layout.TILL_STAND
	await aim(till.to_global(Vector3(0,0.79,0)))
	check(scene._tag()=="till" and scene.prompt.text.contains("RM 2.00"),"register screen offers payment on staff side")
	if "--cashier-photo" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_jpg(OS.get_environment("MAMAK_SHOTS").path_join("checkout.jpg"),0.93)==OK,"cashier view captured")
	check(not is_instance_valid(dish) if bare else dish.get_meta("item")=="dirty","table retains only a dirty plate that was actually used")
	await use_key(KEY_E)
	await use_key(KEY_E)
	check(scene.service.revenue_sen==200,"exactly one receipt paid")
	for i in range(600):
		if scene.service.closed: break
		await physics_frame
	check(scene.service.closed and scene.art.daylight.clock_text()=="22:00","first shift closes after payment")
	check(scene.service.wallet_sen==scene.Service.START_WALLET_SEN-scene.Service.CRATE_PRICE_SEN+200,"cash box = start - crate + one roti")
	check(scene.summary_panel.visible and scene.summary_text.text.contains("RM 2.00"),"closing count shown")
