extends SceneTree

# Business-day regression. Run from the project root with MAMAK_SAVE pointing at
# a scratch save file and MAMAK_QA_DIR at a scratch folder.
#   --day                 purchase → three guests → close → day 2 → TUTUP → close
#   --stop=<checkpoint>   play until the checkpoint, then quit through the game's
#                         own "存档并退出" path (add --crash to kill the process
#                         instead and rely on the autosave)
#   --resume=<checkpoint> relaunch, continue the save, verify, finish the day
#   --limits              cash, transit and bankruptcy boundaries
const Stage = preload("res://diner.gd").Stage
const Layout = preload("res://layout_v3.gd")
var shop
var bot
var failed := false
var qa_dir := OS.get_environment("MAMAK_QA_DIR")

func _initialize():
	call_deferred("run")

func arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=",1)
	return ""

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ",label)
	else:
		printerr("FAIL: ",label)
		failed = true

func load_shop():
	shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	bot = load(get_script().resource_path.get_base_dir().path_join("autopilot.gd")).new(self,shop)

func finish():
	if failed:
		print("--- autopilot trace ---\n" + "\n".join(bot.trace.slice(-40)))
	quit(int(failed))

func run():
	await load_shop()
	if arg("stop") != "":
		await stop_at(arg("stop"))
	elif arg("resume") != "":
		await resume_from(arg("resume"))
	elif "--limits" in OS.get_cmdline_user_args():
		await limits()
	elif "--plates" in OS.get_cmdline_user_args():
		await plates_and_washing()
	elif "--patience" in OS.get_cmdline_user_args():
		await patience_checks()
	elif "--layout" in OS.get_cmdline_user_args():
		await corner_layout_checks()
	elif "--griddle" in OS.get_cmdline_user_args():
		await griddle_and_ticket_checks()
	elif "--cashier" in OS.get_cmdline_user_args():
		await cashier_checks()
	elif "--computer" in OS.get_cmdline_user_args():
		await computer_checks()
	elif "--economy" in OS.get_cmdline_user_args():
		await economy_checks()
	elif "--rush" in OS.get_cmdline_user_args():
		await rush_checks()
	else:
		await full_days()
	finish()

# ---------------------------------------------------------------- checkpoints

func checkpoint_reached(name: String) -> bool:
	var s = shop.service
	match name:
		"transit": return s.delivery.state == s.delivery.State.LEAD
		"unloading": return s.delivery.state == s.delivery.State.UNLOAD and s.delivery.t > 0.5 and s.delivery.unloaded == 0
		"apron": return bot.dishes("crate").size() > 0 and bot.dishes("crate")[0].global_position.y < 0.5 and s.bowl_stock == 0 and shop.hand == ""
		"stocked": return s.bowl_stock == s.CRATE_PORTIONS and not s.opened_today
		"knead":
			for d in bot.dishes("mix"):
				var dough = d.get_node("Item/Dough")
				if dough.folds == 1 and dough.remaining <= 0.0:
					return true
			return false
		"one_side":
			var slot = shop.grill_slots[0]
			return slot.bread != null and not slot.flipping and slot.face == 1 and slot.heat[0] >= shop.READY and slot.heat[1] > 0.8 and slot.heat[1] < 2.6
		"await_pay": return s._paying_guest() != null and s.paid_today == 0
		"mid_sale": return s.is_sale_active() and int(s.active_sale.get("change_given_sen", 0)) == 100 and s.paid_today == 0
		"paid": return not bot.guests_in([Stage.LEAVING]).is_empty() and s.paid_today == 1
		"sink_half": return shop.dishwash.has_plate and shop.dishwash.scrubs == 1 and shop.dishwash.remaining <= 0.0
		"day2": return s.day == 2 and s.opened_today and s.spawned >= 1 and not s.closed
		"patience_low":
			if s.day != 2:
				return false
			for g in s.guests:
				if g.stage == Stage.GREETING and g.patience_limit > 0.0 and g.patience >= g.patience_limit - 3.0:
					return true
			return false
	return false

func stop_at(name: String):
	shop.start.pressed.emit()
	await bot.frames(3)
	if name in ["day2","patience_low"]:
		await play_day_one()
		shop._summary_continue()
	var reached := false
	if name == "patience_low":
		# Open day 2, let the first diner sit down, then leave them waiting until ~3 s remain.
		var seated: bool = await bot.run_until(func(): return not bot.guests_in([Stage.GREETING]).is_empty(),30000)
		if seated:
			for i in range(4000):
				if checkpoint_reached(name):
					reached = true
					break
				await bot.frames(1)
	elif name == "mid_sale":
		var at_till: bool = await bot.run_until(func(): return shop.service._paying_guest() != null and shop.service.paid_today == 0,60000)
		if at_till:
			await bot.stand(Layout.TILL_STAND,shop.service.till.to_global(Vector3(0,0.79,0)))
			await bot.press(KEY_E)
			await bot.press(KEY_4) # partial change RM 1.00 of RM 3.00
			await bot.frames(4)
			reached = checkpoint_reached(name)
	else:
		reached = await bot.run_until(checkpoint_reached.bind(name),60000)
	check(reached,"reached checkpoint " + name)
	if not reached:
		return
	var state: Dictionary = shop.capture_state()
	state["checkpoint"] = name
	var file := FileAccess.open(qa_dir.path_join("expect-%s.txt" % name),FileAccess.WRITE)
	file.store_string(var_to_str(state))
	file.close()
	print("checkpoint %s at %s · wallet RM %.2f" % [name,shop.art.daylight.clock_text(),shop.service.wallet_sen/100.0])
	if "--crash" in OS.get_cmdline_user_args():
		# No "save and quit": the last autosave (at most a second old) must carry on.
		OS.kill(OS.get_process_id())
		return
	shop.quit_game()
	await process_frame

func near(a, b, tolerance := 0.002) -> bool:
	if a is Vector3:
		return a.distance_to(b) <= tolerance
	if a is float or b is float:
		return absf(float(a)-float(b)) <= tolerance
	return a == b

func compare_dishes(expected: Array, label: String) -> void:
	var now := {}
	for d in bot.dishes():
		now[int(d.get_meta("id"))] = shop.dish_state(d)
	check(now.size() == expected.size(),"%s: same number of items (%d)" % [label,expected.size()])
	for e in expected:
		var n = now.get(int(e.id))
		var ok: bool = n != null and n.item == e.item and near(n.pos,e.pos) and near(n.yaw,e.yaw) and n.folds == e.folds and near(n.remaining,e.remaining,0.02) and n.stock == e.stock and n.served == e.served and n.eating == e.eating
		check(ok,"%s: item #%d %s at %s" % [label,e.id,e.item,e.pos])

func check_griddle(expected: Array) -> void:
	check(expected.size()==shop.grill_slots.size(),"every griddle spot stored in the save")
	for i in range(shop.grill_slots.size()):
		var slot = shop.grill_slots[i]
		var pan: Dictionary = expected[i]
		check(near(slot.heat[0],pan.heat[0]) and near(slot.heat[1],pan.heat[1]) and slot.face==pan.face and slot.ruined==pan.ruined and (slot.bread!=null)==pan.bread,"griddle spot %d restores both sides, face and burn state" % (i+1))

func visible_tickets() -> Array:
	return shop.service.ticket_cards.filter(func(card): return card.visible).map(func(card): return card.get_node("Ink").text)

func griddle_and_ticket_checks() -> void:
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	for number in [1,2,3,4]:
		s._spawn()
		var g = s.guests.back()
		g.table = number
		g.position = Layout.TABLES[number].seat
		g.stage = Stage.GREETING
		g.settle(Layout.TABLES[number].seat_yaw)
	# Clip #2 first to verify the rail follows clip order, and add a fourth paper.
	for number in [2,1,3,4]:
		var g = s.guests[number-1]
		s.take_order(g)
		s.take_order(g)
		await bot.stand(Vector3(0,0.87,-1.50),s.ticket.global_position)
		await bot.press()
	var words := visible_tickets()
	check(words.size()==4 and words[0].begins_with("#002  T02") and words[1].begins_with("#001  T01") and words[2].begins_with("#003  T03") and words[3].begins_with("#004  T04"),"four separate papers appear in the order they were clipped")
	shop.art.daylight.set_minutes(21*60)
	await bot.stand(Vector3(0,0.87,1.35),s.ticket.global_position)
	var card: Node3D = s.ticket_cards[0]
	var front_ink: Label3D = card.get_node("Ink")
	var back_ink: Label3D = card.get_node("BackInk")
	check(shop._tag()=="ticket" and front_ink.text==back_ink.text and front_ink.basis.z.dot(back_ink.basis.z)<-0.99 and not front_ink.shaded and not back_ink.shaded,"night tickets have legible two-sided ink and can be read from the pass")
	for index in [0,1]:
		shop._set_hand("raw")
		await bot.stand_at_grill(index)
		await bot.press()
	var a = shop.grill_slots[0]
	var b = shop.grill_slots[1]
	check(a.bread!=null and b.bread!=null and a.heat[0]>b.heat[0],"two raw roti cook independently in one business shift")
	a.heat = [4.1,0.3]
	b.heat = [1.1,2.0]
	b.face = 1
	# Run the host's ray-checked action path for two friend stations in the same tick.
	for index in [0,1]:
		var w = shop.network.stations[index*2]
		w.peer = 101+index
		var point: Vector3 = shop.grill_point(index)
		var eye := Vector3(point.x,1.57,-1.45)
		var view := Transform3D(Basis.looking_at(point-eye),eye)
		shop.network._apply_action({"station":w.station,"action":"flip","view":view,"tag":"grill","id":0,"grill_slot":index,"hand":"","free":false,"yaw":0.0})
		w.peer = 0
	check(a.flipping and b.flipping and a.tool.visible and b.tool.visible,"stations 2 and 4 can flip separate roti simultaneously")
	check(shop.claims[-1].station == 2 and shop.claims[-2].station == 4,"friends can take over both host griddle claims")
	await bot.frames(15)
	var snapshot: Dictionary = shop.network._snapshot()
	check(snapshot.claims[-1].station == 2 and not shop.capture_state().has("claims"),"claims replicate without persisting across restart")
	check(snapshot.grill[0].has("stroke") and snapshot.grill[1].has("stroke"),"network snapshot carries both live flip poses")
	shop.save_business()
	var saved: Dictionary = shop.read_save()
	check(saved.grill[0].face==1 and saved.grill[1].face==0,"save settles both in-flight roti onto their turned faces")
	shop.queue_free()
	await process_frame
	await load_shop()
	shop.start.pressed.emit()
	check_griddle(saved.grill)
	check(visible_tickets()==words,"all papers and their clip order survive save and resume")
	shop.apply_shared(snapshot,0.075)
	check(shop.claim_badges[-2].text == "4" and shop.claim_badges[-2].outline_modulate == Color(shop.network.APRONS[3]),"snapshot shows apron colour and station on the correct griddle slot")
	shop.network.stations[0].peer = 101
	shop.network._peer_left(101)
	check(not shop.claims.has(-1) and shop.claims.has(-2),"disconnect clears only the departed station's claim")
	shop._tick_claims(shop.CLAIM_SECONDS)
	check(shop.claim_badges.is_empty() and shop.claims.is_empty(),"soft claims expire without clearing the food")
	a = shop.grill_slots[0]
	b = shop.grill_slots[1]
	check(a.flipping and b.flipping and a.bread.transform==snapshot.grill[0].stroke.bread and b.tool.global_transform.is_equal_approx(snapshot.grill[1].stroke.tool),"shared state restores independent live bread and tool transforms")
	shop.restore_state(saved)
	var old_save := saved.duplicate(true)
	old_save.grill = saved.grill[0]
	old_save.service.erase("clipped_orders")
	shop.restore_state(old_save)
	check(a.bread!=null and b.bread==null and visible_tickets().size()==4,"old round-pan save restores to the centre and reconstructs its tickets")
	shop.restore_state(saved)
	s = shop.service
	var served_table: Dictionary = Layout.TABLES[1]
	shop._set_hand("meal")
	await bot.stand(served_table.stand,served_table.aim)
	await bot.press()
	check(visible_tickets()==[words[0],words[2],words[3]],"serving removes only that guest's paper")
	s._walk_out(s.guests[1])
	await bot.frames(2)
	check(visible_tickets()==[words[2],words[3]],"walk-out removes only that guest's paper")
	var landing: Transform3D = shop.avatar_view()
	shop.network._avatar(4,landing,"",0,0.075)
	var running := landing.translated(Vector3(shop.SPRINT_SPEED*0.075,0.35,0.0))
	shop.network._avatar(4,running,"",0,0.075)
	var avatar = shop.network.avatars[4]
	check(avatar.player.speed_scale>1.5 and avatar.position.y>0.33,"friend avatar shows sprint cadence and jump height from pose updates")
	shop._set_hand("mix")
	await bot.stand(Vector3(1.75,0.87,-1.55),bot.PREP_SPOTS[0])
	await bot.press()
	var dough = bot.dishes("mix")[0]
	var id: int = dough.get_meta("id")
	check(shop.claims[id].station == 1,"placing dough marks the worktop portion")
	shop.staff_interact(shop.network.stations[1],dough,"knead")
	check(shop.claims[id].station == 3 and dough.get_node("Item/Dough").folds == 1,"a teammate can knead and take over the dough")
	s.closed = true
	await bot.press(KEY_SPACE)
	check(shop.player.is_on_floor() and not shop.jump_requested,"summary ignores Space")

func resume_from(name: String):
	var expected = str_to_var(FileAccess.get_file_as_string(qa_dir.path_join("expect-%s.txt" % name)))
	var crash := "--crash" in OS.get_cmdline_user_args()
	check(shop.start.text.begins_with("继续营业"),"menu offers to continue the saved shift")
	shop.start.pressed.emit()
	await bot.frames(1)
	var s = shop.service
	var e_service: Dictionary = expected.service
	var tolerance := 1.2 if crash else 0.002
	label_check("clock", near(shop.art.daylight.minutes,expected.clock,tolerance), "%s vs %s" % [shop.art.daylight.minutes,expected.clock])
	check(s.wallet_sen == e_service.wallet and s.revenue_sen == e_service.revenue and s.spend_sen == e_service.spend,"cash box, takings and spend restored (RM %.2f)" % (s.wallet_sen/100.0))
	var transit: Dictionary = e_service.delivery
	check(s.bowl_stock == e_service.bowl and s.delivery.in_transit() == transit.pending_packages.size() + transit.cargo.size() - transit.unloaded,"bowl stock and goods in transit restored")
	check(s.plate_stock == int(e_service.get("plates", s.PLATE_COUNT)),"plate stack count restored (%d)" % s.plate_stock)
	check(s.day == e_service.day and s.opened_today == e_service.opened and s.spawned == e_service.spawned,"day, sign history and arrivals restored")
	check(shop.local_worker.hand == expected.workers[0].hand and shop.local_worker.stock == expected.workers[0].stock,"hand restored (%s)" % expected.workers[0].hand)
	if not crash:
		compare_dishes(expected.dishes,name)
		check_griddle(expected.grill)
		if expected.has("sink"):
			check(shop.dishwash.has_plate == expected.sink.has_plate and shop.dishwash.scrubs == int(expected.sink.scrubs),"sink plate and scrubs restored (%s, %d)" % [shop.dishwash.has_plate, shop.dishwash.scrubs])
		check(s.delivery.state == e_service.delivery.state and near(s.delivery.t,e_service.delivery.t),"delivery truck phase restored")
		for g in e_service.guests:
			var live = s.guest_by_uid(g.uid)
			check(live != null and live.stage == g.stage and near(live.position,g.pos) and live.table == g.table and live.number == g.number and near(live.patience,float(g.get("patience",0.0))) and near(live.patience_limit,float(g.get("patience_limit",0.0))),"guest #%03d restored in stage %s (patience %.1f/%.0f)" % [g.number,Stage.keys()[g.stage],live.patience if live else -1.0,live.patience_limit if live else 0.0])
	await bot.frames(2)
	# After a hard kill only money-bearing events are guaranteed to the frame;
	# the rest is up to one autosave old, so skip the frame-exact follow-ups.
	match name if not crash or name in ["paid","transit"] else "":
		"knead":
			var dough_body = null
			for d in bot.dishes("mix"):
				dough_body = d
			var id: int = dough_body.get_meta("id")
			await bot.stand(Vector3(dough_body.global_position.x-0.35,0.87,-1.55),dough_body.global_position+Vector3.UP*0.06)
			await bot.press()
			check(shop.find_dish(id) and shop.find_dish(id).get_node("Item/Dough").folds == 2,"same dough continues from fold 1 to 2")
		"one_side":
			var slot = shop.grill_slots[0]
			var before: float = slot.heat[1]
			await bot.frames(30)
			check(slot.heat[1] > before and slot.heat[0] >= shop.READY and slot.face == 1,"second side keeps browning, first side stays done")
		"await_pay":
			var g = s._paying_guest()
			check(g != null,"diner still waiting at BAYAR")
			var paid_ok: bool = await bot.run_until(func(): return s.paid_today == 1,500)
			check(paid_ok and s.revenue_sen == e_service.revenue + s.PRICE_SEN and s.paid_today == 1,"payment taken once after resume")
			await bot.stand(Layout.TILL_STAND,s.till.to_global(Vector3(0,0.79,0)))
			await bot.press()
			check(s.revenue_sen == e_service.revenue + s.PRICE_SEN,"pressing the till again takes nothing")
		"mid_sale":
			check(s.is_sale_active() and int(s.active_sale.get("change_given_sen",0)) == 100 and shop.pos_ui.is_open(),"mid-sale state and partial change restored into POS")
			check(s.paid_today == 0 and s.revenue_sen == e_service.revenue,"mid-sale has not charged before completion")
			var paid_ok: bool = await bot.run_until(func(): return s.paid_today == 1,500)
			check(paid_ok and s.revenue_sen == e_service.revenue + s.PRICE_SEN and s.paid_today == 1,"resumed mid-sale finishes and charges once")
			await bot.stand(Layout.TILL_STAND,s.till.to_global(Vector3(0,0.79,0)))
			await bot.press()
			check(s.revenue_sen == e_service.revenue + s.PRICE_SEN,"pressing till again after resumed sale takes nothing")
		"paid":
			await bot.stand(Layout.TILL_STAND,s.till.to_global(Vector3(0,0.79,0)))
			await bot.press()
			check(s.revenue_sen == e_service.revenue and s.paid_today == 1,"already-paid diner is not charged again")
			await bot.frames(60)
			var leaving = bot.guests_in([Stage.LEAVING])
			check(leaving.is_empty() or leaving[0].position.z > expected.service.guests.filter(func(x): return x.stage == Stage.LEAVING)[0].pos.z,"paid diner keeps walking out")
		"transit", "unloading":
			var before_wallet: int = s.wallet_sen
			var reached: bool = await bot.run_until(func(): return not bot.dishes("crate").is_empty(),4000)
			check(reached and s.wallet_sen == before_wallet,"crate arrives without another charge")
		"apron":
			check(bot.dishes("crate")[0].get_meta("stock") == s.CRATE_PORTIONS,"crate on the apron still holds %d portions" % s.CRATE_PORTIONS)
		"sink_half":
			check(shop.dishwash.has_plate and shop.dishwash.scrubs == 1,"half-scrubbed plate still in sink")
			await bot.stand(bot.SINK_STAND,shop.dishwash.aim_point())
			await bot.press()
			check(shop.dishwash.scrubs == 2,"same plate continues scrubbing from 1 to 2")
		"patience_low":
			var waiting = bot.guests_in([Stage.GREETING])
			check(not waiting.is_empty() and waiting[0].mood.mood_state == "red","impatient diner restored in red mood")
			var impatient = waiting[0] if not waiting.is_empty() else null
			var impatient_uid: int = impatient.uid if impatient else 0
			var impatient_table: int = impatient.table if impatient else 0
			var box_before: int = s.wallet_sen
			await bot.frames(300)
			var after_impatient = s.guest_by_uid(impatient_uid)
			var taken_by_next: bool = s.guests.any(func(other): return other.uid != impatient_uid and other.table == impatient_table)
			check(s.walked_out >= 1 and (after_impatient == null or after_impatient.stage == Stage.LEAVING),"impatient diner runs out of patience after resume and walks out")
			check(impatient_table > 0 and (s.table_free(impatient_table) or taken_by_next),"walked-out diner freed table %d" % impatient_table)
			check(s.wallet_sen == box_before,"walk-out changed no money")
	if name == "mid_sale" and crash:
		check(s.paid_today == 0 and s.revenue_sen == 0,"hard kill mid-sale never pre-charges")
		var paid_ok: bool = await bot.run_until(func(): return s.paid_today == 1,800)
		check(paid_ok and s.revenue_sen == s.PRICE_SEN and s.paid_today == 1,"hard-killed mid-sale resumes or rolls back cleanly with single charge")
	if name == "patience_low" and crash:
		var waiting = bot.guests_in([Stage.GREETING])
		check(not waiting.is_empty() and waiting[0].patience > s.PATIENCE_GREET - 6.0 and waiting[0].mood.mood_state == "red","hard-killed impatient diner restored close to walking out")
		var box_before: int = s.wallet_sen
		await bot.frames(360)
		check(s.walked_out >= 1 and s.wallet_sen == box_before,"impatient diner still walks out after hard kill with no money change")
	if name in ["day2","patience_low"]:
		await finish_day_two()
		return
	await finish_day_one()

func label_check(what: String, ok: bool, detail: String) -> void:
	check(ok,"%s restored (%s)" % [what,detail])

# ---------------------------------------------------------------- whole days

func play_day_one():
	var ok: bool = await bot.run_until(func(): return shop.service.closed,90000)
	check(ok,"day 1 reaches closing")

func finish_day_one():
	await play_day_one()
	var s = shop.service
	await bot.frames(2)
	check(s.paid_today == s.TUTORIAL_GUESTS and s.revenue_sen == s.TUTORIAL_GUESTS*s.PRICE_SEN,"three diners each paid exactly once (RM %.2f)" % (s.revenue_sen/100.0))
	check(s.wallet_sen == s.START_WALLET_SEN - s.spend_sen + s.revenue_sen,"cash box = start − purchases + takings (RM %.2f)" % (s.wallet_sen/100.0))
	check(s.guests.is_empty() and shop.art.daylight.clock_text() == "22:00","shop empty at 22:00")
	check(shop.summary_panel.visible and shop.summary_title.text == "第 1 天收档" and shop.summary_text.text.contains("服务 3") and shop.summary_text.text.contains("盘叠") and shop.summary_text.text.contains("沥水架"),"closing count panel")
	var ledger: Dictionary = s.summary
	check(ledger.bowl + ledger.crate_portions + shop.portions == s.CRATE_PORTIONS*(s.spend_sen/s.CRATE_PRICE_SEN),"every bought portion is either used or still in stock")
	if "--trace" in OS.get_cmdline_user_args():
		print("
".join(bot.trace))
	print("day 1: served %d · takings RM %.2f · spend RM %.2f · box RM %.2f · bowl %d · lost %d · %d actions" % [ledger.served,ledger.revenue/100.0,ledger.spend/100.0,ledger.wallet/100.0,ledger.bowl,ledger.lost,bot.actions])

func full_days():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	check(s.objective().contains("采购电脑"),"day starts by pointing at the purchase computer")
	check(shop.objective_label.visible and not shop.objective_collapsed,"day 1 tutorial objective is visible")
	await bot.press(KEY_TAB)
	check(shop.objective_collapsed and shop.objective_label.text.contains("目标"),"Tab collapses day 1 objective")
	await bot.press(KEY_TAB)
	check(not shop.objective_collapsed,"Tab expands day 1 objective again")
	check(s.bowl_stock == 0,"dough bowl starts empty")
	await bot.stand(Vector3(1.75,0.87,-1.55),bot.BOWL)
	await bot.press()
	check(shop.hand == "","empty bowl gives nothing")
	await bot.run_until(func(): return s.delivery.in_transit() > 0,2000)
	check(s.wallet_sen == s.START_WALLET_SEN - s.CRATE_PRICE_SEN,"crate charged on order")
	await bot.run_until(func(): return s.delivery.state == s.delivery.State.UNLOAD,3000)
	check(s.delivery.abang.visible and s.delivery.truck.visible,"abang and lorry in the service lane")
	await bot.run_until(func(): return not bot.dishes("crate").is_empty(),2000)
	check(bot.dishes("crate")[0].global_position.z < -3.2,"crate dropped outside the back door")
	await bot.run_until(func(): return shop.hand == "crate",4000)
	check(shop.hand == "crate","crate lifted from the service lane")
	await bot.run_until(func(): return s.bowl_stock > 0,500)
	check(s.bowl_stock == s.CRATE_PORTIONS and bot.dishes("crate").is_empty(),"crate emptied into bowl")
	# Day 1 receives guests from both main street and side street.
	var seen := {"main":false,"side":false,"overlap":false,"wash":false}
	await bot.run_until(func():
		if s.clipped_orders.size() == 2 and shop.grill_slots.filter(func(slot): return slot.bread != null).size() == 2:
			seen.overlap = s.objective().contains("两张")
		if shop.dishwash.has_plate and s.objective().contains("水槽"):
			seen.wash = true
		for g in s.guests:
			if g.entry == "main":
				seen.main = true
			elif g.entry == "side":
				seen.side = true
		return s.closed,90000)
	check(seen.main and seen.side,"diners arrived from both main street and side street")
	check(seen.overlap and seen.wash and shop.dishwash.washed > 0,"guided wash and two tickets cooking on separate griddle slots in tutorial")
	await finish_day_one()
	# Day 2: carry-over stock, players choose when to stop.
	var wallet: int = s.wallet_sen
	var stock: int = s.bowl_stock
	shop._summary_continue()
	await bot.frames(2)
	check(s.day == 2 and not s.closed and shop.art.daylight.clock_text() == "16:30" and s.wallet_sen == wallet and s.bowl_stock == stock,"day 2 opens with yesterday's cash and stock")
	check(not shop.objective_label.visible,"tutorial objective hidden on day 2")
	check(shop.audio.event_counts.get("sign_flip", 0) >= 1 and shop.audio.event_counts.get("crate_thud", 0) >= 1 and shop.audio.event_counts.get("ticket_clip", 0) >= 1,"audio manager triggered sign flip, crate thud and ticket clip during day 1")
	check(not shop.summary_panel.visible,"closing panel dismissed")
	await bot.run_until(func(): return s.paid_today >= 2,60000)
	await finish_day_two()

func finish_day_two():
	var s = shop.service
	await bot.run_until(func(): return s.paid_today >= 2,60000)
	check(s.paid_today >= 2,"day 2 keeps receiving walk-ins")
	await bot.stand(bot.SIGN_STAND,s.sign_board.global_position)
	if s.open:
		await bot.press()
	if s.open:
		print("sign debug tag=",shop._tag()," pos=",shop.player.position," notice=",shop.notice," hit=",shop.hit.get("collider"))
	check(not s.open,"TUTUP stops new arrivals")
	var spawned: int = s.spawned
	var ok: bool = await bot.run_until(func(): return s.closed,40000)
	check(ok and s.spawned == spawned,"day 2 closes after the last diner, no one new admitted")
	check(s.summary.day == 2 and s.wallet_sen == s.summary.wallet,"day 2 count")
	print("day 2: served %d · takings RM %.2f · spend RM %.2f · box RM %.2f" % [s.summary.served,s.summary.revenue/100.0,s.summary.spend/100.0,s.summary.wallet/100.0])

func mouse_click(button: Button) -> void:
	var at := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion,true)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event,true)
	await bot.frames(2)

func computer_checks():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	check(await bot.open_computer(),"E at the kitchen computer opens the desktop")
	var app = shop.computer_os
	var before_clock: float = shop.art.daylight.minutes
	var before: Vector3 = shop.player.position
	var movement := InputEventKey.new()
	movement.physical_keycode = KEY_W
	movement.pressed = true
	Input.parse_input_event(movement)
	await bot.frames(65)
	movement.pressed = false
	Input.parse_input_event(movement)
	check(shop.art.daylight.minutes == before_clock and shop.player.position.distance_to(before) < 0.02,"before BUKA both clock and computer user stay put")
	await mouse_click(app.app_buttons.staff)
	check(app.screen == "staff" and app.hire_buttons.cashier.disabled,"desktop icons respond to the mouse and day one staff is locked")
	await mouse_click(app.close_button)
	check(not app.visible and s.computer_owner == 0,"close button releases the terminal")
	s.paid_today = s.TUTORIAL_GUESTS
	shop.dishwash.washed = 1
	s._close_day()
	shop._summary_continue()
	s.wallet_sen = 5000
	s.opening_wallet_sen = s.wallet_sen
	check(await bot.open_computer(),"the terminal can reopen on day two")
	await bot.click(app.app_buttons.staff)
	await bot.click(app.hire_buttons.cashier)
	await bot.click(app.hire_buttons.dishwasher)
	check(s.staff.hired.size() == 2 and s.wallet_sen == 5000,"both hires take effect and wages are deferred")
	await bot.click(app.desktop)
	await bot.click(app.app_buttons.shop)
	for i in range(s.MAX_PLATE_COUNT-s.PLATE_COUNT+1):
		app.add_buttons.plates.pressed.emit()
	check(s.cart.get("plates") == s.MAX_PLATE_COUNT-s.PLATE_COUNT and app.add_buttons.plates.disabled,"plate quantity is capped by available capacity")
	for i in range(s.MAX_PLATE_COUNT-s.PLATE_COUNT):
		app.remove_buttons.plates.pressed.emit()
	await bot.click(app.add_buttons.crate)
	await bot.click(app.add_buttons.premade)
	await bot.click(app.add_buttons.plates)
	await bot.click(app.add_buttons.plates)
	await bot.click(app.remove_buttons.plates)
	check(s.cart == {"crate":1,"premade":1,"plates":1},"quantity controls update the shared cart")
	var revision: int = s.cart_revision
	var price: int = s.CRATE_PRICE_SEN + s.PREMADE_CRATE_PRICE_SEN + s.EXTRA_PLATE_PRICE_SEN
	await mouse_click(app.checkout)
	check(s.cart.is_empty() and s.wallet_sen == 5000-price and s.delivery.in_transit() == 3,"mouse checkout charges the entire mixed cart once")
	check(app.transit.text.contains("#001") and s.delivery.transit_orders()[0].eta > 0,"purchasing lists the in-transit order and ETA")
	await bot.click(app.add_buttons.crate)
	shop.run_computer_action(1,shop.computer_session,"checkout","",revision)
	check(s.cart == {"crate":1} and s.wallet_sen == 5000-price and s.delivery.in_transit() == 3,"replaying checkout cannot charge an updated cart")
	shop.save_business()
	shop.queue_free()
	await process_frame
	await process_frame
	await load_shop()
	shop.start.pressed.emit()
	await bot.frames(3)
	s = shop.service
	app = shop.computer_os
	check(s.cart == {"crate":1} and s.delivery.in_transit() == 3 and s.wallet_sen == 5000-price,"relaunch restores the cart, typed in-transit order and cash")
	check(s.staff.hired.size() == 2 and s.staff.cashier.visible and s.staff.dishwasher.visible,"relaunch restores both employees")
	check(s.computer_owner == 0 and not app.visible,"relaunch starts with an available terminal")
	await bot.frames(1600)
	check(s.wallet_sen == 5000-price and s.delivery.in_transit() == 0,"abang delivers all three packages without charging again")
	for sku in ["crate","premade","plates"]:
		var boxes: Array = bot.dishes(sku)
		check(boxes.size() == 1 and boxes[0].global_position.z < -3.2,"%s package arrived outside the back door" % sku)
		if sku == "crate" or boxes.is_empty():
			continue
		var box: Node3D = boxes[0]
		await bot.stand(box.global_position * Vector3(1,0,1) + Vector3(0,0.87,-0.95),box.global_position)
		await bot.press()
		check(shop.hand == sku,"picked up the %s package" % sku)
		if sku == "plates":
			await bot.stand(Vector3(-2.55,0.87,-1.45),bot.STACK)
			await bot.press()
			check(s.plate_capacity == s.PLATE_COUNT+1 and s.plate_stock == s.plate_capacity and s.ordered_plates == 0,"restocking plates increases capacity and stock")
		else:
			await bot.stand(Vector3(2.65,0.87,1.25),bot.BOWL)
			await bot.press()
			await bot.press()
			check(shop.hand == "mix" and shop.local_worker.dough_folds == shop.PrepDough.FOLDS and s.premade_stock == s.CRATE_PORTIONS-1,"portion taken from premade shipment skips kneading")
			await bot.stand(Vector3(1.85,0.87,-1.55),Vector3(2.1,1.0,-0.13))
			await bot.press()
			check(shop.hand == "","premade portion can be placed on the worktop")

	check(await bot.open_computer(),"opened expansion with no items held")
	await bot.click(app.app_buttons.expansion)
	var before_awning: int = s.wallet_sen
	check(s.table_locked(9) and s.table_locked(10) and s.table_locked(11),"09–11 are initially locked")
	await bot.click(app.buy_awning)
	await bot.click(app.buy_awning)
	check(s.awning_open and s.wallet_sen == before_awning-s.AWNING_PRICE_SEN,"the awning unlocks with a single charge")
	await bot.press(KEY_ESCAPE)
	check(not app.visible and s.computer_owner == 0,"Esc releases the terminal")
	for number in range(1,9):
		var seated = s._make_guest(number)
		seated.table = number
		seated.stage = Stage.GREETING
	for number in [9,10,11]:
		var diner = s._make_guest(number)
		diner.entry = "side"
		diner.stage = Stage.QUEUE
		diner.position = Vector3(5.45,0,5.65)
		await bot.frames(2)
		check(diner.table == number and not diner.path.is_empty() and not shop.tables[number].get_meta("locked"),"new diners can use expansion table %02d" % number)
	for guest in s.guests:
		guest.queue_free()
	s.guests.clear()

	var dirty: StaticBody3D = shop.spawn_dish(Layout.TABLES[9].pos+Vector3.UP*0.45,"dirty",shop.next_dish_id)
	var dirty_id: int = shop.next_dish_id
	shop.next_dish_id += 1
	var plate_before: int = s.plate_stock
	s.plate_stock -= 1
	var payer = s._make_guest(99)
	payer.table = 9
	payer.number = 99
	payer.stage = Stage.PAYMENT
	payer.position = s.TILL_SPOT
	var before_takings: int = s.wallet_sen
	await bot.frames(3)
	check(s.is_sale_active() and s.sale_owner_station() == s.NPC_CASHIER_STATION and s.receipt.text.contains("#099") and s.receipt.text.contains("收银中"),"hired NPC cashier starts POS sale and shows bill on screen")
	check(s.till_prompt(Layout.TILL_STAND, 1).contains("收银中"),"player sees 收银中 while hired NPC cashier works the till")
	var player_try: Dictionary = s.start_sale(1, Layout.TILL_STAND)
	check(not player_try.ok and str(player_try.message).contains("收银中"),"player cannot interrupt or double-charge NPC cashier mid-sale")
	for _f in range(90):
		if s.paid_today >= 1:
			break
		await bot.frames(1)
	check(s.paid_today == 1 and s.wallet_sen == before_takings+s.PRICE_SEN and s.slip_anim_left > 0.0 and payer.thanks_label.visible,"cashier collected from BAYAR via POS, printed receipt and guest said Terima kasih")
	await bot.frames(2600)
	check(not is_instance_valid(dirty) and shop.find_dish(dirty_id) == null and s.plate_stock == plate_before and not shop.dishwash.has_plate,"dishwasher cleared expansion table, washed the plate and returned it")
	check(await bot.open_computer(),"terminal available after NPC service")
	await bot.click(app.app_buttons.staff)
	await bot.click(app.hire_buttons.cashier)
	check(not s.staff.hired.has("cashier") and not s.staff.cashier.visible,"cashier can be dismissed mid-shift")
	await bot.press(KEY_ESCAPE)
	var due: int = s.STAFF_WAGES.cashier + s.STAFF_WAGES.dishwasher
	var before_wages: int = s.wallet_sen
	s.opened_today = true
	await bot.frames(3)
	check(s.closed and s.wallet_sen == before_wages-due and s.summary.wages == due and shop.summary_text.text.contains("工资"),"closing pays both earned wages and reports the deduction")
	shop._summary_continue()
	check(await bot.open_computer(),"shop computer is available on day three")
	await bot.click(app.app_buttons.ledger)
	check(app.ledger_rows.size() == 3 and app.ledger_rows[1].wages == due and app.ledger_rows[1].wallet == before_wages-due,"ledger shows the current day plus prior cash, wages and takings")
	check(app.ledger_rows[0].opening == before_wages-due and s.wages_due() == s.STAFF_WAGES.dishwasher,"opening balance rolls forward with only the remaining employee")
	await bot.press(KEY_ESCAPE)
	shop.save_business()
	shop.queue_free()
	await process_frame
	await process_frame
	await load_shop()
	shop.start.pressed.emit()
	await bot.frames(3)
	s = shop.service
	check(s.awning_open and not s.table_locked(11) and s.plate_capacity == s.PLATE_COUNT+1 and s.ledger.size() == 2,"unlocked tables, upgraded capacity and ledger survive relaunch")
	var legacy: Dictionary = shop.capture_state()
	legacy.service.erase("computer")
	legacy.service.delivery = {"state":s.delivery.State.UNLOAD,"t":0.7,"pending":1,"load":2,"unloaded":1,"spot":s.delivery.DROP_SPOTS[0]}
	shop.restore_state(legacy)
	check(s.cart.is_empty() and s.staff.hired.is_empty() and s.plate_capacity == s.PLATE_COUNT and not s.awning_open,"a version 2 save without terminal data gets the defaults")
	check(s.delivery.in_transit() == 2 and s.delivery.transit_orders()[0].items.crate == 2,"a partially unloaded legacy shipment restores as dough-mix cargo")

func rush_checks():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	s.day = 2
	# With one clean diner at a time we should still visit the whole room.
	var before: Dictionary = shop.capture_state()
	var rotation := []
	for i in range(9):
		s._spawn()
		var guest = s.guests.back()
		guest.path.clear()
		s._tick_guest(guest,0.0)
		rotation.append(guest.table)
		s.guests.erase(guest)
		guest.queue_free()
		if i == 3:
			shop.restore_state(shop.capture_state())
	check(rotation == [1,2,3,4,5,6,7,8,1],"base rotation visits all eight seats, including after restoring")
	shop.restore_state(before)
	s.bowl_stock = 3
	s.wallet_sen = 1120 + s.AWNING_PRICE_SEN
	s.opening_wallet_sen = s.wallet_sen
	s._buy_awning()
	var tables := {}
	var peak := {"tickets":0,"slots":0}
	var done: bool = await bot.run_until(func():
		for g in s.guests:
			if g.table > 0:
				tables[g.table] = true
		peak.tickets = maxi(peak.tickets,s.clipped_orders.size())
		peak.slots = maxi(peak.slots,shop.grill_slots.filter(func(slot): return slot.bread != null).size())
		return s.closed or s.bankrupt,45000)
	check(done and s.closed and s.paid_today == 18 and s.walked_out == 0 and shop.lost == 0,"solo all-day shift: %d paid, %d walked, %d burnt" % [s.paid_today,s.walked_out,shop.lost])
	check(tables.size() == 11 and peak.tickets >= 2 and peak.slots >= 2,"expanded shift used %d tables, peak %d tickets and %d pans" % [tables.size(),peak.tickets,peak.slots])

func economy_checks():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	var app = shop.computer_os
	var initial: Dictionary = shop.capture_state()
	initial.clock = 22*60+30
	shop.restore_state(initial)
	check(shop.art.daylight.minutes == s.OPEN_MINUTE,"old unopened shift can still start after timeout")
	check(await bot.open_computer(),"open terminal for plate-only order")
	await bot.click(app.app_buttons.shop)
	for i in range(6):
		await bot.click(app.add_buttons.plates)
	await bot.click(app.checkout)
	check(s.wallet_sen == 1000 and s.cart.plates == 6 and app.status.text.contains("预留"),"first plate-only checkout protects the restock fund")
	s.pour_crate(6,true)
	await bot.click(app.checkout)
	check(s.wallet_sen == 400 and s.delivery.in_transit() == 1,"plate-only order succeeds with premade dough in bowl")
	await bot.press(KEY_ESCAPE)
	await bot.frames(1300)
	check(not s.bankrupt and not bot.dishes("plates").is_empty() and shop.art.daylight.minutes == s.OPEN_MINUTE,"plate delivery before BUKA does not bankrupt a stocked shop")
	shop.restore_state(initial)
	s.day = 2
	s.wallet_sen = 1120
	s.bowl_stock = 3
	check(await bot.open_computer(),"open terminal for day-two wages")
	await bot.click(app.app_buttons.staff)
	for role in s.STAFF_WAGES:
		await bot.click(app.hire_buttons[role])
	await bot.click(app.desktop)
	await bot.click(app.app_buttons.shop)
	await bot.click(app.add_buttons.premade)
	await bot.click(app.checkout)
	check(s.wallet_sen == 1120 and s.wages_due() == 550 and app.status.text.contains("工资") and s.delivery.in_transit() == 0,"dual hire protects wages from premade checkout")
	await bot.press(KEY_ESCAPE)
	s._set_staff("cashier",false)
	s.wallet_sen = s.AWNING_PRICE_SEN + 549
	check(s._buy_awning().contains("工资") and not s.awning_open,"firing a cashier cannot free wages for the awning")
	s.wallet_sen = 1120
	s._close_day()
	check(s.wallet_sen == 570 and s.wages_sen == 550,"short shift pays both commitments exactly once")
	s.start_next_day()
	s.bowl_stock = 0
	s.wallet_sen = 480
	s._close_day()
	s.start_next_day()
	check(s.wages_due() == 0 and s.staff.hired.is_empty(),"unaffordable automatic renewal stops")
	shop.restore_state(initial)
	s.day = 2
	s.wallet_sen = 720
	check(s._set_staff("cashier",true).contains("预留") and s.staff.hired.is_empty(),"hiring must leave the food reserve when empty")
	s._change_cart("premade",1)
	s._checkout(s.cart_revision)
	check(s.wallet_sen == 0 and not s.out_of_business(),"premade shipment keeps an empty till solvent")
	check(s._set_staff("dishwasher",true).contains("不够") and s.wages_due() == 0,"buying first cannot overcommit payroll either")
	s._close_day()
	var frozen: Dictionary = s.delivery.capture()
	s.tick(60.0)
	check(s.delivery.capture() == frozen and s.summary.transit == 1,"closing freezes the paid shipment")
	s.start_next_day()
	await bot.frames(1300)
	check(not bot.dishes("premade").is_empty() and not s.bankrupt,"premade delivery resumes the next day")
	shop.restore_state(initial)
	s.day = 2
	s.wallet_sen = s.AWNING_PRICE_SEN
	check(s._buy_awning().contains("预留") and not s.awning_open,"awning cannot consume the last restock fund")
	s.wallet_sen = 400
	s.delivery.order([{"sku":"plates","units":1,"order":1}])
	check(s.out_of_business(),"plate cargo alone cannot feed a guest")
	s.opened_today = true
	s.day = 1
	s.paid_today = 3
	shop.dishwash.put_plate()
	s._close_day()
	check(not s.closed,"even three paid guests still need one wash")
	shop.dishwash.scrub_complete()
	check(s.tutorial_complete(),"gesture scrub completes the washing lesson")
	shop.restore_state(initial)
	var legacy: Dictionary = shop.capture_state()
	legacy.service.opened = true
	legacy.service.closed = true
	legacy.service.spawned = 1
	legacy.service.paid = 1
	legacy.service.computer.ledger = [{"day":1}]
	legacy.sink.erase("washed")
	legacy.service.erase("last_table")
	shop.restore_state(legacy)
	check(not s.closed and s.paid_today == 1 and s.ledger.is_empty() and s.objective().contains("BUKA"),"old early summary resumes without a duplicate ledger entry")
	legacy.service.day = 2
	legacy.service.closed = false
	legacy.service.wallet = 400
	legacy.service.bowl = 3
	legacy.service.computer.wage_commitments = {"cashier":true,"dishwasher":true}
	shop.restore_state(legacy)
	s._close_day()
	check(s.wallet_sen >= 0 and s.wallet_sen + s.wages_sen == 400,"legacy overcommitted payroll cannot make closing cash negative")

func limits():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	await bot.stand(bot.SIGN_STAND,s.sign_board.global_position)
	await bot.press()
	await bot.press()
	check(s.open and shop.notice.contains("刚被翻过"),"a second press right after a flip does not flip the sign back")
	var opened_at: float = shop.art.daylight.minutes
	for i in range(6):
		await bot.press(KEY_T)
	check(s.open and shop.art.daylight.minutes-opened_at < 1.0,"six T presses cannot skip an open business day")
	await bot.frames(100)
	await bot.press()
	check(not s.open,"after the pause the sign flips again")
	check(await bot.order_crate(),"first crate ordered from desktop")
	check(await bot.order_crate(),"second crate ordered from desktop")
	check(await bot.open_computer(),"reopened desktop for the unaffordable checkout")
	var app = shop.computer_os
	await bot.click(app.app_buttons.shop)
	await bot.click(app.add_buttons.crate)
	await bot.click(app.checkout)
	check(s.delivery.in_transit() == 2 and s.wallet_sen == s.START_WALLET_SEN - 2*s.CRATE_PRICE_SEN,"third crate refused when the box is short (RM %.2f left)" % (s.wallet_sen/100.0))
	check(app.status.text.contains("不够"),"player told why while the desktop is open")
	await bot.press(KEY_ESCAPE)
	check(not s.out_of_business(),"crates in transit keep the shop alive")
	# Everything sold out, nothing owed, too little cash: the shop closes for good.
	s.delivery.pending.clear()
	s.delivery.state = s.delivery.State.IDLE
	s.wallet_sen = 300
	await bot.frames(3)
	check(s.bankrupt and shop.summary_panel.visible and shop.summary_title.text == "经营结束","bankruptcy when nothing to sell and no money to restock")
	check(shop.next_day.text.contains("重新开第一天"),"only option is a fresh start")
	shop.save_business()
	check(shop.read_save().service.bankrupt,"bankruptcy is saved, not escaped by restarting")
	# A diner who still owes money keeps the shop open.
	s.bankrupt = false
	s.summary = {}
	var g = s._make_guest(99)
	g.stage = Stage.PAYMENT
	await bot.frames(2)
	check(not s.bankrupt,"pending payment postpones bankruptcy")

func plate_total() -> int:
	var sink = shop.dishwash
	var total: int = shop.service.plate_stock + sink.queued + sink.racked + int(sink.has_plate)
	for worker in shop._workers() + [shop.service.staff.worker]:
		total += int(worker.hand in ["plate", "meal", "dirty"])
	for dish in get_nodes_in_group("dishes"):
		total += int(dish.get_meta("item") in ["plate", "meal", "dirty"])
	return total

func queued_washing():
	var s = shop.service
	var sink = shop.dishwash
	# A shop with extra purchased plates can saturate both sides of the sink.
	s.plate_capacity = 14
	s.plate_stock = 14
	await bot.stand(bot.SINK_STAND, sink.tub_body.global_position)
	check(shop._tag() == "tub", "dirty bus tub has its own interaction target")
	for i in 8:
		s.take_plate()
		shop._set_hand("dirty")
		await bot.press()
		check(plate_total() == 14, "conserved plates after drop %d" % (i + 1))
	check(sink.queued == 6 and sink.has_plate and shop.hand == "dirty" and shop.dirty_plate_count() == 8, "full tub refuses eighth plate without losing it")
	check(sink.dirty_stack.filter(func(p): return p.visible).size() == 6, "six visible dirty plates in bus tub")
	# Preserve the refused plate on a table while the first is washed.
	shop.spawn_dish(Layout.TABLES[1].pos + Vector3.UP * 0.445, "dirty", shop.next_dish_id)
	shop.next_dish_id += 1
	shop._set_hand("")
	shop.gestures = true
	await bot.stand(bot.SINK_STAND, sink.aim_point())
	await bot.swipe([Vector2(60,0),Vector2(-60,0),Vector2(60,0),Vector2(-60,0)])
	check(sink.racked == 1 and sink.has_plate and sink.queued == 5 and sink.scrubs == 0, "one gesture racks one and loads the next")
	shop.gestures = false
	await bot.press()
	await bot.frames(28)
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	check(shop.hand == "plate" and plate_total() == 14, "plate in hand alongside stock, tub, basin, rack and table")
	var live: Dictionary = shop.network._snapshot()
	shop.save_business()
	shop.queue_free()
	await process_frame
	await load_shop()
	shop.start.pressed.emit()
	await bot.frames(3)
	s = shop.service
	sink = shop.dishwash
	check(sink.queued == 5 and sink.racked == 1 and sink.has_plate and sink.scrubs == 1 and shop.hand == "plate" and s.plate_stock == 5 and shop.table_dishes(1).size() == 1 and plate_total() == 14, "resume with plates in every location and partially scrubbed basin")
	sink.apply({"has_plate":true,"scrubs":3,"remaining":0.0})
	check(sink.racked == 1 and sink.queued == 0 and not sink.has_plate, "legacy clean basin migrates to the rack")
	shop.apply_shared(live,0.075)
	check(sink.capture() == live.sink and plate_total() == 14, "shared snapshot restores all sink transfers")
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	await bot.stand(bot.SINK_STAND, sink.rack_body.global_position)
	check(shop._tag() == "rack", "rack can be targeted while basin is busy")
	# Replay two ray-checked co-op requests against the same last slot.
	for w in shop.network.stations.slice(0,2):
		w.peer = 100 + w.station
		shop.network._apply_action({"station":w.station, "action":"use", "view":shop.cam.global_transform, "tag":"rack", "id":0, "hand":"", "free":false, "yaw":0.0})
		w.peer = 0
	check(sink.racked == 0 and shop.network.stations[0].hand == "plate" and shop.network.stations[1].hand == "" and plate_total() == 14, "two simultaneous rack requests give out exactly one plate")
	shop.staff_interact(shop.network.stations[0], shop.stations.stack, "use")
	shop.gestures = true
	await bot.stand(bot.SINK_STAND,sink.aim_point())
	for i in 6:
		await bot.swipe([Vector2(60,0),Vector2(-60,0),Vector2(60,0),Vector2(-60,0)])
	check(sink.racked == 6 and sink.slots.all(func(p): return p.visible) and not sink.has_plate and plate_total() == 14, "all six drying slots fill without losing a plate")
	s.take_plate()
	shop._set_hand("dirty")
	await bot.press()
	await bot.swipe([Vector2(60,0),Vector2(-60,0),Vector2(60,0),Vector2(-60,0)])
	check(sink.racked == 6 and sink.has_plate and not sink.needs_scrub() and plate_total() == 14, "finished plate waits safely when rack is full")
	await bot.stand(bot.SINK_STAND, sink.rack_body.global_position)
	await bot.press()
	check(shop.hand == "plate" and sink.racked == 6 and not sink.has_plate and plate_total() == 14, "rack pickup frees a slot for the waiting plate")
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	for i in 3:
		s.take_plate()
		shop._set_hand("dirty")
		await bot.stand(bot.SINK_STAND, sink.tub_body.global_position)
		await bot.press()
	s.staff.set_hired("dishwasher",true)
	var conserved := true
	var saw_scrub := false
	var saw_pickup := false
	for frame in 6000:
		await physics_frame
		if plate_total() != 14:
			conserved = false
		saw_scrub = saw_scrub or sink.scrubs > 0
		saw_pickup = saw_pickup or s.staff.worker.hand == "dirty"
		if s.plate_stock == 14:
			break
	check(saw_scrub and saw_pickup and s.plate_stock == 14 and conserved, "NPC clears the queue, rack and remaining table, conserving all 14 plates each tick")

func plates_and_washing():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	var initial: Dictionary = shop.capture_state()
	# Physics check: sink at back right does not block kitchen worktops, grill or staff aisle.
	var grill_spot := Transform3D(Basis.IDENTITY,Vector3(0,0.9,-1.55))
	check(not shop.player.test_move(grill_spot,Vector3(2.1,0,0)),"cook can reach prep worktop from grill")
	check(not shop.player.test_move(grill_spot,Vector3(-2.1,0,0)),"cook can reach plate worktop from grill")
	check(not shop.player.test_move(Transform3D(Basis.IDENTITY,Vector3(2.1,0.9,-1.55)),Vector3(1.8,0,-0.2)),"cook can reach sink from prep worktop")
	check(not shop.player.test_move(Transform3D(Basis.IDENTITY,Vector3(Layout.STAFF_AISLE_X,0.9,-1.45)),Vector3(0,0,6.65)),"staff aisle remains clear")
	# Finite plate stack runs out.
	check(s.plate_stock == s.PLATE_COUNT and shop.dishwash.stack_plates.filter(func(p): return p.visible).size() == s.PLATE_COUNT,"plate stack starts with %d visible plates" % s.PLATE_COUNT)
	var drop_spots := [
		Vector3(-2.55,1.0,-0.32), Vector3(-1.90,1.0,-0.32), Vector3(-1.30,1.0,-0.32),
		Vector3(-1.30,1.0,0.28), Vector3(1.40,1.0,-0.30), Vector3(2.00,1.0,-0.30),
	]
	for i in range(s.PLATE_COUNT):
		await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
		await bot.press()
		check(shop.hand == "plate","took plate #%d off stack" % (i + 1))
		var spot: Vector3 = drop_spots[i]
		await bot.stand(Vector3(spot.x,0.87,-1.55),spot)
		await bot.press()
	check(s.plate_stock == 0 and shop.dishwash.stack_plates.filter(func(p): return p.visible).size() == 0,"stack reaches zero and hides all plates")
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	check(shop.hand == "" and shop.notice.contains("空") and shop.notice.contains("水槽"),"empty stack refuses pickup and points to sink")
	# Dirty plate rules: refused by stack and for plating, allowed on worktop.
	var dirty_a: StaticBody3D = shop.spawn_dish(Layout.TABLES[1].pos + Vector3(0,0.445,0),"dirty",shop.next_dish_id)
	shop.next_dish_id += 1
	var dirty_b: StaticBody3D = shop.spawn_dish(Layout.TABLES[2].pos + Vector3(0,0.445,0),"dirty",shop.next_dish_id)
	shop.next_dish_id += 1
	var cooked: StaticBody3D = shop.spawn_dish(Vector3(2.65,1.045,-0.30),"cooked",shop.next_dish_id)
	shop.next_dish_id += 1
	await bot.stand(Layout.TABLES[1].stand,dirty_a.global_position)
	await bot.press()
	check(shop.hand == "dirty","picked up dirty plate from table")
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	check(shop.hand == "dirty" and shop.notice.contains("脏盘"),"dirty plate refused by plate stack")
	await bot.stand(Vector3(2.65,0.87,-1.55),cooked.global_position)
	await bot.press()
	check(shop.hand == "dirty" and shop.notice.contains("脏盘"),"dirty plate refused for plating cooked roti on counter")
	# Also verify dirty plate cannot plate roti directly off the griddle.
	var slot = shop.grill_slots[0]
	slot.put(shop.art.roti(shop.stations.grill))
	slot.heat = [shop.READY, shop.READY]
	await bot.stand_at_grill(0)
	await bot.press()
	check(shop.hand == "dirty" and slot.bread != null and shop.notice.contains("脏盘"),"dirty plate refused for plating off griddle")
	slot.clear()
	# Set dirty plate down on worktop and pick it back up.
	var worktop_spot := Vector3(-1.90,1.0,0.28)
	await bot.stand(Vector3(-1.90,0.87,-1.55),worktop_spot)
	await bot.press()
	check(shop.hand == "" and bot.dishes("dirty").size() == 2,"dirty plate can be set down on worktop")
	var resting_dirty = bot.dishes("dirty").filter(func(d): return d.global_position.z < 1.0)[0]
	# Also verify holding cooked roti refuses to plate onto a dirty plate on counter.
	await bot.stand(Vector3(2.65,0.87,-1.55),cooked.global_position)
	await bot.press()
	check(shop.hand == "cooked","picked up cooked roti")
	await bot.stand(Vector3(resting_dirty.global_position.x,0.87,-1.55),resting_dirty.global_position)
	await bot.press()
	check(shop.hand == "cooked" and shop.notice.contains("脏盘"),"cooked roti refused by dirty plate on counter")
	await bot.stand(Vector3(2.65,0.87,-1.55),Vector3(2.65,1.0,-0.30))
	await bot.press()
	cooked = bot.dishes("cooked")[0]
	await bot.stand(Vector3(resting_dirty.global_position.x,0.87,-1.55),resting_dirty.global_position)
	await bot.press()
	check(shop.hand == "dirty","dirty plate picked back up from worktop")
	# Key-mode washing at the sink.
	shop.gestures = false
	await bot.stand(bot.SINK_STAND,shop.dishwash.aim_point())
	check(shop._tag() == "sink","sink is reachable from right kitchen back wall")
	await bot.press()
	check(shop.hand == "" and shop.dishwash.has_plate and shop.dishwash.scrubs == 0,"dirty plate placed in sink")
	await bot.frames(2)
	check(shop.tips.has_section_key("shown","wash_key"),"key-mode wash tutorial recorded once")
	await bot.swipe([Vector2(60,0),Vector2(-60,0),Vector2(60,0),Vector2(-60,0)])
	check(shop.dishwash.scrubs == 0,"key mode ignores mouse scrub gesture")
	for step_i in range(shop.Dishwash.SCRUBS):
		await bot.press()
		check(shop.dishwash.scrubs == step_i + 1,"key-mode scrub %d / %d" % [step_i + 1, shop.Dishwash.SCRUBS])
		await bot.frames(28)
	check(shop.dishwash.racked == 1 and not shop.dishwash.has_plate,"plate in rack after 3 key scrubs")
	check(shop.audio.event_counts.get("sink_scrub", 0) >= 3,"sink scrub audio triggered during washing")
	await bot.press()
	check(shop.hand == "plate" and not shop.dishwash.has_plate,"E takes out clean plate from sink")
	await bot.stand(Vector3(-1.5,0.87,-1.55),bot.STACK)
	await bot.press()
	check(shop.hand == "" and s.plate_stock == 1 and shop.dishwash.stack_plates[0].visible,"clean plate returned to stack")
	# Gesture-mode washing at the sink.
	await bot.stand(Layout.TABLES[2].stand,dirty_b.global_position)
	await bot.press()
	shop.gestures = true
	await bot.stand(bot.SINK_STAND,shop.dishwash.aim_point())
	await bot.press()
	check(shop.hand == "" and shop.dishwash.has_plate and shop.dishwash.scrubs == 0,"second dirty plate placed in sink")
	await bot.frames(2)
	check(shop.tips.has_section_key("shown","wash_mouse"),"gesture-mode wash tutorial recorded once")
	await bot.press()
	check(shop.dishwash.scrubs == 0,"gesture mode rejects E for scrubbing")
	await bot.swipe([Vector2(60,0),Vector2(-60,0)])
	check(shop.dishwash.scrubs == 0,"incomplete horizontal scrub rejected")
	await bot.swipe([Vector2(60,0),Vector2(-60,0),Vector2(60,0),Vector2(-60,0)])
	check(shop.dishwash.racked == 1 and not shop.dishwash.has_plate,"3 horizontal direction changes (>40px) wash plate clean")
	await bot.press()
	check(shop.hand == "plate" and not shop.dishwash.has_plate,"E takes out clean plate in gesture mode")
	# Verify clean plate from sink can directly plate cooked roti.
	await bot.stand(Vector3(2.65,0.87,-1.55),cooked.global_position)
	await bot.press()
	check(shop.hand == "meal","clean plate from sink can plate cooked roti directly")
	shop.restore_state(initial)
	await bot.frames(2)
	await queued_washing()

func patience_checks():
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	# Day 1: patience is OFF. Leave first seated guest waiting past PATIENCE_GREET (45 s).
	var seated: bool = await bot.run_until(func(): return not bot.guests_in([Stage.GREETING]).is_empty(),30000)
	check(seated,"day 1 first guest seated")
	var g1 = bot.guests_in([Stage.GREETING])[0]
	await bot.frames(3000)
	check(g1.stage == Stage.GREETING and g1.patience == 0.0 and g1.patience_limit == 0.0 and not g1.mood.visible and s.walked_out == 0,"day 1 patience is off: diner waits 50 s without leaving or showing mood")
	await play_day_one()
	shop._summary_continue()
	await bot.frames(2)
	check(s.day == 2 and s.patience_enabled(),"day 2 enables customer patience")
	# Day 2: open shop, let first diner arrive and order, clip ticket, then let them time out.
	var d2_seated: bool = await bot.run_until(func(): return not bot.guests_in([Stage.GREETING]).is_empty(),30000)
	check(d2_seated,"day 2 guest seated")
	var g = bot.guests_in([Stage.GREETING])[0]
	var watched_uid: int = g.uid
	var watched_table: int = g.table
	check(g.patience_limit == s.PATIENCE_GREET and g.mood.visible and g.mood.mood_state == "green","day 2 seated diner starts with green mood and %ds greet limit" % int(s.PATIENCE_GREET))
	# Take order and clip ticket; check patience switches to food limit (100 s) and carries across CARRY_NOTE -> COOKING.
	await bot.run_until(func():
		var live = s.guest_by_uid(watched_uid)
		return live != null and live.stage == Stage.COOKING,2000)
	var live_g = s.guest_by_uid(watched_uid)
	var watched_num: int = live_g.number if live_g else 0
	check(live_g != null and live_g.patience_limit == s.PATIENCE_FOOD and s.ticket_cards[0].visible,"clipped order switches to %ds food patience and shows ticket" % int(s.PATIENCE_FOOD))
	# Flip TUTUP while waiting so no second diner steals the table or overwrites the walk-out notice.
	await bot.stand(bot.SIGN_STAND,s.sign_board.global_position)
	if s.open:
		await bot.press()
	# Wait without serving watched_uid so we observe green -> yellow -> red -> walk-out.
	var box_before: int = s.wallet_sen
	var rev_before: int = s.revenue_sen
	var seen_yellow := false
	var seen_red := false
	for i in range(6600):
		var cur = s.guest_by_uid(watched_uid)
		if cur == null or cur.stage == Stage.LEAVING:
			break
		if cur.mood.mood_state == "yellow":
			seen_yellow = true
		elif cur.mood.mood_state == "red":
			seen_red = true
		await bot.frames(1)
	check(seen_yellow and seen_red,"mood indicator transitions green -> yellow -> red")
	var after_g = s.guest_by_uid(watched_uid)
	check(s.walked_out >= 1 and (after_g == null or after_g.stage == Stage.LEAVING),"guest walks out when food patience expires")
	check(s.table_free(watched_table),"walked-out guest frees table %d" % watched_table)
	check(not visible_tickets().any(func(wording): return wording.contains("#%03d" % watched_num)),"walked-out guest ticket removed from clip")
	check(s.wallet_sen == box_before and s.revenue_sen == rev_before,"walk-out changes no money")
	check(shop.notice.contains("等太久"),"walk-out announces short notice to everyone")
	# Serving a roti to the vacated table must be refused with a clear message.
	shop._set_hand("meal")
	var vacated: Dictionary = Layout.TABLES[watched_table]
	await bot.stand(vacated.stand,vacated.aim)
	await bot.press()
	check(shop.hand == "meal" and shop.notice.contains("没有等餐"),"roti served to vacated table is refused with clear message")
	shop._set_hand("")
	# Reopen BUKA before the leaving guest clears the street so a paying guest can arrive.
	await bot.stand(bot.SIGN_STAND,s.sign_board.global_position)
	if not s.open:
		await bot.press()
	# Guests who have been served and reach BAYAR never leave without paying (no dine-and-dash).
	var paid_ready: bool = await bot.run_until(func(): return s._paying_guest() != null,60000)
	check(paid_ready,"another day 2 guest served and waiting at BAYAR")
	var payer = s._paying_guest()
	await bot.frames(3900)
	check(s._paying_guest() == payer and not payer.mood.visible,"guest waiting at BAYAR for 65 s never leaves without paying")
	# Flip TUTUP, collect payment, close day 2 and verify 流失 count in closing summary.
	await bot.stand(bot.SIGN_STAND,s.sign_board.global_position)
	if s.open:
		await bot.press()
	var closed_ok: bool = await bot.run_until(func(): return s.closed,40000)
	check(closed_ok,"day 2 closes cleanly after TUTUP")
	check(s.summary.get("walked_out",0) >= 1 and shop.summary_text.text.contains("流失 %d" % s.summary.walked_out),"closing summary reports 流失 count (%d)" % s.summary.get("walked_out",0))

func route_clear(waypoints: Array, label: String) -> void:
	var ok := true
	for i in range(waypoints.size() - 1):
		var a: Vector3 = waypoints[i]
		var b: Vector3 = waypoints[i + 1]
		if shop.player.test_move(Transform3D(Basis.IDENTITY, a), b - a):
			ok = false
			break
	check(ok, label)

# Audit actual opaque shell triangles on a private collision layer. Decorative
# meshes, invisible player walls, traffic and distant skyline cannot mask holes.
func audit_street():
	var street = shop.art.street
	var faces := PackedVector3Array()
	for mesh: MeshInstance3D in street.find_children("*", "MeshInstance3D", true, false):
		var bounds := mesh.get_aabb()
		if mesh.get_parent().name != "StreetClosures" and not (mesh.mesh is BoxMesh and bounds.size.y >= 3.0 and maxf(bounds.size.x, bounds.size.z) >= 3.0):
			continue
		if mesh.get_parent().name == "DistantSkyline":
			continue
		faces.append_array(mesh.global_transform * mesh.mesh.get_faces())
	var shell := StaticBody3D.new()
	shell.collision_layer = 128
	shell.collision_mask = 0
	var collider := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	collider.shape = shape
	shell.add_child(collider)
	root.add_child(shell)
	await physics_frame
	var space = shop.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.RIGHT, 128)
	var misses := 0
	var exposed := 0
	var points := [Vector3(-30,0,7.5), Vector3(-30,0,-5.5), Vector3(-30,0,19),
		Vector3(9,0,-33), Vector3(20.8,0,-33), Vector3(20,0,8.4), Vector3(10,0,19),
		Vector3(7.85,0,13), Vector3(15,0,5.8), Vector3(8,0,8), Vector3(5,0,-6)]
	for point: Vector3 in points:
		for height in [1.57, 2.04]:
			ray.from = point + Vector3.UP * height
			for degree in 720:
				ray.to = ray.from + Vector3.RIGHT.rotated(Vector3.UP, degree * PI / 360) * 130.0
				if space.intersect_ray(ray).is_empty():
					misses += 1
			for car in street.props._moving_cars:
				for end in [car.waypoints.front(), car.waypoints.back()]:
					for dx in [-2.25, 2.25]:
						for dz in [-2.25, 2.25]:
							ray.to = end + Vector3(dx, 1.90, dz)
							if space.intersect_ray(ray).is_empty():
								if exposed < 5:
									print("Visible reset ", ray.from, " -> ", ray.to)
								exposed += 1
			ray.to = Vector3(-Layout.DELIVERY_FAR_X + 2, 1.8, Layout.DELIVERY_LANE_Z)
			if space.intersect_ray(ray).is_empty():
				exposed += 1
	check(misses == 0, "360-degree occlusion at 11 viewpoints, standing and jumping (15840 rays, %d gaps)" % misses)
	check(exposed == 0, "traffic resets hidden around both ends of every track (%d exposed)" % exposed)
	shell.queue_free()

func crossing_checks():
	var traffic = shop.art.street.props
	var initial: PackedFloat32Array = traffic.traffic_state()
	for car in traffic._moving_cars:
		var main: bool = car.corridor == "main"
		var crossing := Vector3(Layout.MAIN_CROSS, 0, 12) if main else Vector3(15, 0, Layout.SIDE_CROSS)
		var axis := Vector3.RIGHT if main else Vector3.BACK
		var start: Vector3 = car.waypoints[1]
		var dir: Vector3 = (car.waypoints[2] - start).normalized()
		car.dist = car.seg_lengths[0] + absf((crossing - start).dot(axis)) - 5
		traffic._pose_car(car)
		var before: Vector3 = car.node.position
		for i in 45:
			traffic._tick_cars(1.0 / 60, traffic.crossings_at(crossing))
		var stopped: Vector3 = car.node.position
		check((stopped - before).dot(dir) < 1.0 and (crossing - stopped).dot(dir) >= 4.1, "%s traffic yields before occupied zebra in direction %s" % [car.corridor, dir])
		for i in 180:
			traffic._tick_cars(1.0 / 60, 0)
		check((car.node.position - stopped).dot(dir) > 1, "%s traffic resumes when clear" % car.corridor)
		traffic.apply_traffic(initial)

func corner_layout_checks():
	# 1. Previous-layout saves (SAVE_VERSION = 1) are rejected cleanly with a notice.
	var old_path := ProjectSettings.globalize_path(shop.save_file)
	var f := FileAccess.open(old_path, FileAccess.WRITE)
	f.store_string(var_to_str({"version": 1, "service": {"day": 1, "wallet": 1000}}))
	f.close()
	var loaded: Dictionary = shop.read_save()
	check(loaded.is_empty() and shop.stale_save_notice.contains("不兼容"),"old SAVE_VERSION=1 save rejected with clear message")
	shop.discard_save()
	shop.start.pressed.emit()
	await bot.frames(3)
	var s = shop.service
	# 2. Physics test_move route verification across kitchen, staff aisle, back door, service lane and every active table.
	route_clear([Vector3(0,0.9,-1.55), Vector3(2.1,0.9,-1.55), Vector3(3.9,0.9,-1.75), Vector3(5.15,0.9,-1.75), Vector3(5.15,0.9,-4.50)], "cook/runner route grill -> prep -> sink -> back door -> service lane")
	route_clear([Vector3(0,0.9,-1.55), Vector3(-2.1,0.9,-1.55), Vector3(-3.9,0.9,-1.75), Vector3(Layout.STAFF_AISLE_X,0.9,-1.75), Vector3(Layout.STAFF_AISLE_X,0.9,4.75), Vector3(Layout.STAFF_AISLE_X,0.9,5.20)], "cashier route grill -> pass -> computer -> staff aisle -> till -> sign")
	route_clear([Vector3(0,0.9,1.20), Vector3(-1.85,0.9,1.20)], "runner pass -> table 01")
	route_clear([Vector3(0,0.9,1.20), Vector3(1.15,0.9,1.20)], "runner pass -> table 02")
	route_clear([Vector3(0,0.9,1.20), Vector3(4.15,0.9,1.20)], "runner pass -> table 03")
	route_clear([Vector3(0,0.9,1.20), Vector3(-0.35,0.9,1.20), Vector3(-0.35,0.9,3.45), Vector3(-1.85,0.9,3.45)], "runner pass -> table 04")
	route_clear([Vector3(0,0.9,1.20), Vector3(2.65,0.9,1.20), Vector3(2.65,0.9,3.45), Vector3(1.15,0.9,3.45)], "runner pass -> table 05")
	route_clear([Vector3(0,0.9,1.20), Vector3(5.45,0.9,1.20), Vector3(5.45,0.9,3.45), Vector3(4.15,0.9,3.45)], "runner pass -> table 06")
	route_clear([Vector3(0,0.9,1.20), Vector3(2.65,0.9,1.20), Vector3(2.65,0.9,6.45), Vector3(3.85,0.9,6.45)], "runner pass -> five-foot table 07")
	route_clear([Vector3(0,0.9,1.20), Vector3(5.45,0.9,1.20), Vector3(5.45,0.9,1.85), Vector3(6.05,0.9,1.85)], "runner pass -> five-foot table 08")
	route_clear([Vector3(5.45,0.9,5.65), Vector3(8.20,0.9,5.65), Vector3(8.20,0.9,4.85), Vector3(8.20,0.9,2.25), Vector3(8.20,0.9,-0.35)], "runner -> expansion tables 09-11")
	route_clear([Vector3(5.15,0.9,-4.50), Vector3(5.15,0.9,-5.70), Vector3(3.75,0.9,-5.70), Vector3(6.55,0.9,-5.70)], "service lane back door -> all crate drop pickup spots")
	route_clear([Vector3(0.0,0.9,8.35), Vector3(7.60,0.9,8.35), Vector3(8.20,0.9,5.65), Vector3(8.20,0.9,-4.50), Vector3(5.15,0.9,-4.50)], "five-foot way -> expansion -> service lane perimeter route")

	# 2b. Invisible perimeter walls hold at kerb lines & service lane without meshes, consistent with _valid_pose.
	var bound_walls := get_nodes_in_group("playable_bounds")
	var walls_valid := bound_walls.size() >= 5
	for w in bound_walls:
		if not (w is StaticBody3D) or w.collision_layer != 1 or not w.find_children("*", "MeshInstance3D", true, false).is_empty():
			walls_valid = false
	check(walls_valid, "invisible StaticBody3D perimeter walls exist on layer 1 with no meshes (%d walls)" % bound_walls.size())

	var col := KinematicCollision3D.new()
	for mx in [-22.0, -4.0, 0.0, 5.5]:
		var start := Vector3(mx, 0.9, 7.4)
		var hit_main: bool = shop.player.test_move(Transform3D(Basis.IDENTITY, start), Vector3(0, 0, 5.0), col)
		var stop_z := start.z + col.get_travel().z
		check(hit_main and stop_z >= Layout.MAIN_KERB_Z - 0.10 and stop_z <= Layout.MAIN_KERB_Z + 0.10,
			"main-street kerb wall stops player at x=%.1f (z=%.2f)" % [mx, stop_z])
	for sz in [3.55, 0.95, -1.5, -5.0, -28.0]:
		var start := Vector3(8.8 if sz < -8 else 8.3, 0.9, sz)
		var hit_side: bool = shop.player.test_move(Transform3D(Basis.IDENTITY, start), Vector3(5.0, 0, 0), col)
		var stop_x := start.x + col.get_travel().x
		check(hit_side and stop_x >= Layout.SIDE_KERB_X - 0.10 and stop_x <= Layout.SIDE_KERB_X + 0.10,
			"side-street kerb wall stops player at z=%.2f (x=%.2f)" % [sz, stop_x])
	var diag_start := Vector3(8.5, 0.9, 6.5)
	var hit_corner: bool = shop.player.test_move(Transform3D(Basis.IDENTITY, diag_start), Vector3(4.0, 0, 4.0), col)
	var diag_stop := diag_start + col.get_travel()
	check(hit_corner and (diag_stop.x + diag_stop.z) <= 18.45,
		"SE curved-kerb corner wall stops diagonal walk (%.2f, %.2f)" % [diag_stop.x, diag_stop.z])
	for wz in [7.5, -5.0]:
		var start := Vector3(-27, 0.9, wz)
		var hit_west: bool = shop.player.test_move(Transform3D(Basis.IDENTITY, start), Vector3(-5.0, 0, 0), col)
		var stop_x := start.x + col.get_travel().x
		check(hit_west and stop_x >= Layout.PLAYER_X_MIN - 0.10 and stop_x <= Layout.PLAYER_X_MIN + 0.10,
			"west boundary wall stops player at z=%.1f (x=%.2f)" % [wz, stop_x])
	for nx in [0.0, 5.15]:
		var start := Vector3(nx, 0.9, -5.5)
		var hit_north: bool = shop.player.test_move(Transform3D(Basis.IDENTITY, start), Vector3(0, 0, -5.0), col)
		var stop_z := start.z + col.get_travel().z
		check(hit_north and absf(stop_z - Layout.LANE_LIMIT) < 0.10,
			"service-lane north wall stops player at x=%.2f (z=%.2f)" % [nx, stop_z])

	# Verify multiplayer _valid_pose accepts every reachable corner and rejects middle-of-road positions.
	var reachable_poses := [
		Vector3(Layout.PLAYER_X_MIN, 1.61, Layout.PLAYER_Z_MAX),
		Vector3(Layout.PLAYER_X_MIN, 1.61, Layout.LANE_LIMIT),
		Vector3(9,1.61,Layout.PLAYER_Z_MIN),
		Vector3(Layout.MAIN_CROSS,1.61,13),
		Vector3(15,1.61,Layout.SIDE_CROSS),
		Vector3(Layout.PLAYER_X_MAX, 1.61, Layout.PLAYER_Z_MIN),
		Vector3(Layout.PLAYER_X_MAX, 1.61, 2.0),
		Vector3(9.50, 1.61, 8.12),
		Vector3(5.15, 1.61, -5.70),
	]
	var all_valid := true
	for p in reachable_poses:
		if not shop.network._valid_pose(Transform3D(Basis.IDENTITY, p)):
			all_valid = false
	check(all_valid, "multiplayer _valid_pose accepts every reachable boundary position")
	check(not shop.network._valid_pose(Transform3D(Basis.IDENTITY, Vector3(15.0, 1.61, 0.0)))
		and not shop.network._valid_pose(Transform3D(Basis.IDENTITY, Vector3(0.0, 1.61, 13.0))),
		"multiplayer _valid_pose rejects positions in middle of roads")

	route_clear([Vector3(-29.9,0.9,7.45), Vector3(0,0.9,7.45)], "walk past all main street neighbours")
	route_clear([Vector3(7.85,0.9,7.5), Vector3(7.85,0.9,18.95), Vector3(-29.9,0.9,18.95)], "main zebra and opposite pavement")
	route_clear([Vector3(8.3,0.9,5.8), Vector3(20.6,0.9,5.8), Vector3(20.6,0.9,-32.9)], "side zebra and opposite pavement")
	route_clear([Vector3(-29.9,0.9,-5.4), Vector3(9.1,0.9,-5.4), Vector3(9.1,0.9,-32.9)], "extended service lane and side street")
	for pair in [[Vector3(0,0.9,18.5), Vector3.FORWARD], [Vector3(20,0.9,-5), Vector3.LEFT],
			[Vector3(7.85,0.9,12), Vector3.LEFT], [Vector3(14,0.9,5.8), Vector3.BACK],
			[Vector3(9,0.9,-31), Vector3.FORWARD], [Vector3(-15,0.9,7.5), Vector3.FORWARD]]:
		var a: Vector3 = pair[0]
		var motion: Vector3 = pair[1] * 3
		var blocked: bool = shop.player.test_move(Transform3D(Basis.IDENTITY,a),motion,col)
		check(blocked and Layout.valid_street_position(a + col.get_travel()) and not Layout.valid_street_position(a + motion), "collision and network agree at %s" % a)
	crossing_checks()
	await audit_street()
	# Verify moving street traffic advances smoothly during unpaused physics ticks.
	var car_before: Vector3 = shop.art.street.props._moving_cars[0].node.position
	await bot.frames(30)
	var car_after: Vector3 = shop.art.street.props._moving_cars[0].node.position
	check(car_before.distance_to(car_after) > 0.5, "street traffic animates smoothly along road corridors")
	# 3. Crates arrive outside the back door in the service lane and can be carried into the bowl.
	await bot.order_crate()
	var delivered: bool = await bot.run_until(func(): return not bot.dishes("crate").is_empty(),3000)
	check(delivered,"crate ordered and delivered")
	if delivered:
		var crate: StaticBody3D = bot.dishes("crate")[0]
		check(crate.global_position.z < -3.2 and absf(crate.global_position.x - Layout.BACK_DOOR_CENTER.x) < 2.2,"crate arrived outside back door in service lane (%s)" % crate.global_position)
		await bot.stand(Vector3(crate.global_position.x,0.87,crate.global_position.z - 0.95),crate.global_position)
		await bot.press()
		check(shop.hand == "crate","player picked up crate in service lane")
		await bot.stand(Vector3(2.65,0.87,1.25),bot.BOWL)
		await bot.press()
		check(s.bowl_stock == s.CRATE_PORTIONS,"service-lane crate poured into bowl")
	# 4. Every active table (01-08) can be ordered, served, eaten and cleared.
	for number in Layout.active_table_numbers():
		var spec: Dictionary = Layout.TABLES[number]
		var g = s._make_guest(s.next_uid)
		s.next_uid += 1
		g.number = s.next_ticket
		s.next_ticket += 1
		g.table = number
		g.position = spec.seat
		g.stage = Stage.GREETING
		g.settle(spec.seat_yaw)
		await bot.stand(spec.stand,spec.seat + Vector3(0,1.02,0))
		await bot.press()
		await bot.press()
		check(g.stage == Stage.CARRY_NOTE,"table %02d order taken" % number)
		await bot.stand(Vector3(-0.8,0.87,-1.25),s.ticket.global_position)
		await bot.press()
		check(g.stage == Stage.COOKING,"table %02d ticket clipped" % number)
		shop.carried_served = false
		shop._set_hand("meal")
		await bot.serve(number)
		check(shop.hand == "" and g.stage == Stage.EATING,"table %02d served" % number)
		# Fast-forward meal finish so the table holds a dirty plate, then clear it.
		g.eating_time = s.EAT_TIME
		await bot.frames(3)
		var table_dirty: Array = shop.table_dishes(number)
		check(table_dirty.size() == 1 and table_dirty[0].get_meta("item") == "dirty","table %02d leaves dirty plate after meal" % number)
		await bot.stand(spec.stand,table_dirty[0].global_position)
		await bot.press()
		check(shop.hand == "dirty" and s.table_free(number),"table %02d dirty plate cleared and table freed" % number)
		shop._set_hand("")
		# Clear guest so till doesn't pile up during table loop.
		s.guests.erase(g)
		g.queue_free()
	# 5. Locked awning expansion tables (09-11) are excluded from seating and refuse meals.
	for locked_no in [9, 10, 11]:
		check(Layout.is_locked_table(locked_no) and not s.table_free(locked_no),"expansion table %02d is locked" % locked_no)
		var lspec: Dictionary = Layout.TABLES[locked_no]
		shop._set_hand("meal")
		await bot.stand(lspec.stand,lspec.aim)
		await bot.press()
		check(shop.hand == "meal" and shop.notice.contains("扩建区"),"locked table %02d refuses meal with clear message" % locked_no)
		shop._set_hand("")
	# 6. Customers arrive from both main street and side street; when all 8 tables are dirty, queued guest waits & HUD asks to clear.
	for number in Layout.active_table_numbers():
		shop.spawn_dish(Layout.TABLES[number].pos + Vector3(0,0.445,0),"dirty",shop.next_dish_id)
		shop.next_dish_id += 1
	check(s.free_table() == 0,"no free table when all 8 active tables hold dirty plates")
	s.spawned = 0
	s._spawn()
	var g_main = s.guests[-1]
	s._spawn()
	var g_side = s.guests[-1]
	check(g_main.entry == "main" and g_main.position.z > Layout.MAIN_KERB_Z,"main-street guest spawns on main street")
	check(g_side.entry == "side" and g_side.position.x > Layout.SIDE_KERB_X,"side-street guest spawns on side street")
	for i in range(600):
		if g_main.path.is_empty() and g_side.path.is_empty():
			break
		await bot.frames(1)
	check(g_main.stage == Stage.QUEUE and g_side.stage == Stage.QUEUE and s.objective().contains("脏盘"),"both-street guests wait inside entrances when all tables are dirty and HUD prompts to clear")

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

func cashier_checks() -> void:
	shop.start.pressed.emit()
	await bot.frames(3)
	shop.gestures = false
	var s = shop.service
	var start_wallet: int = s.wallet_sen

	# 1. Queue of 3 guests lined up visibly with front-of-queue marker & HUD/screen queue info.
	var g1 = _place_at_till_queue(s, 1, 1) # cash: RM 5.00 tendered -> RM 3.00 change
	var g2 = _place_at_till_queue(s, 2, 2) # e-wallet: instant QR
	var g3 = _place_at_till_queue(s, 3, 3) # cash: RM 10.00 tendered -> RM 8.00 change
	s.refresh()
	await bot.frames(2)

	var marker: Node3D = s.get_node_or_null("TillQueueMarker")
	check(marker != null and marker.position.distance_to(Vector3(Layout.TILL_SPOT.x, marker.position.y, Layout.TILL_SPOT.z)) < 0.05 and marker.find_children("*", "StaticBody3D", true, false).is_empty(),
		"front-of-queue floor marker exists at TILL_SPOT with no collider")
	check(g1.position.is_equal_approx(Layout.TILL_SPOT) and g2.position.is_equal_approx(Layout.TILL_SPOT + Layout.TILL_QUEUE_STEP) and g3.position.is_equal_approx(Layout.TILL_SPOT + Layout.TILL_QUEUE_STEP * 2.0),
		"queue of 3 guests lines up in order behind TILL_SPOT")
	check(g1.position.x < -2.6 and g2.position.x < -2.6 and g3.position.x < -2.6,
		"queue stays clear of dining table 04")
	check(s.waiting_at_till_count() == 3,"waiting_at_till_count reports 3")
	check(s.receipt.text.contains("#001") and s.receipt.text.contains("T01") and s.receipt.text.contains("Roti kosong") and s.receipt.text.contains("RM 2.00") and s.receipt.text.contains("#002") and s.receipt.text.contains("#003"),
		"in-world POS screen shows current bill, line item, total and waiting queue")

	# 2. Wrong-side protection on both till and QR stand.
	await bot.stand(s.till.to_global(Vector3(0.45, 0.38, 1.0)), s.till.global_position + Vector3.UP * 0.42)
	await bot.press(KEY_E)
	check(not s.is_sale_active() and s.revenue_sen == 0,"customer side cannot start sale at till")
	await bot.stand(s.till.to_global(Vector3(-0.44, 0.38, 1.0)), s.qr_stand.global_position)
	await bot.press(KEY_E)
	check(not s.is_sale_active() and s.revenue_sen == 0,"customer side cannot scan QR stand")

	# 3. Till prompt & HUD report queue size on staff side.
	await bot.stand(Layout.TILL_STAND, s.till.to_global(Vector3(0, 0.79, 0)))
	check(shop.prompt.text.contains("排队 3") and shop.status.text.contains("排队 3") and shop.goal.text.contains("BAYAR 3"),
		"till prompt and HUD report 3 guests waiting")

	# 4. Two staff pressing at once: only one acquires the till, the other sees "收银中", and guest is charged once.
	var till_aim: Vector3 = s.till.to_global(Vector3(0, 0.79, 0))
	var friend_w = shop.network.stations[0]
	friend_w.peer = 201
	var friend_eye := Vector3(Layout.TILL_STAND.x, 1.58, Layout.TILL_STAND.z)
	var friend_view := Transform3D(Basis.looking_at(till_aim - friend_eye), friend_eye)
	# Host presses E and Station 2 invokes _apply_action on till in the same tick.
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	shop._input(ev)
	await bot.frames(1)
	shop.network._apply_action({"station": friend_w.station, "action": "use", "view": friend_view, "tag": "till", "id": 0, "grill_slot": -1, "hand": "", "free": false, "yaw": 0.0})
	await bot.frames(1)
	check(s.is_sale_active() and s.sale_owner_station() == 1 and shop.pos_ui.is_open() and not shop.hud_root.visible,
		"host acquires till when two staff press at once and hides outer HUD")
	check(s.till_prompt(Layout.TILL_STAND, 2).contains("收银中"),
		"other staff see 收银中 while till is occupied")
	var steal_res: Dictionary = s.complete_sale(2)
	check(not steal_res.ok and str(steal_res.message).contains("收银中") and s.paid_today == 0,
		"non-owning staff cannot complete someone else's sale")
	check(shop.tips.has_section_key("shown", "cashier_key") and shop.pos_ui.tip_label.visible,
		"key-mode cashier tutorial shown once on first sale")

	# 5. Cash sale with exact change (Guest #001: RM 5.00 tendered -> RM 3.00 change).
	await bot.frames(15)
	check(s.drawer_node.position.z < s.DRAWER_CLOSED_Z - 0.08,"cash drawer slides open for cash sale")
	for _i in range(3):
		await bot.press(KEY_4) # RM 1.00 x 3 = RM 3.00
	check(int(s.active_sale.change_given_sen) == 300,"key mode 1-6 enters exact change RM 3.00")
	await bot.press(KEY_E)
	# Immediately attempt a second press by Station 2 right after completion.
	var after_res: Dictionary = s.complete_sale(2)
	check(not after_res.ok and s.revenue_sen == 200 and s.paid_today == 1 and s.wallet_sen == start_wallet + 200,
		"cash sale with exact change charges guest #001 exactly once")
	check(g1.stage == Stage.LEAVING and g1.thanks_label.visible,"guest #001 says Terima kasih and leaves")
	await bot.frames(12)
	check(s.slip_anim_left > 0.0 and s.receipt_slip_node.position.y > s.SLIP_REST_Y + 0.02,
		"printed receipt slip pops from printer")
	friend_w.peer = 0

	# Wait for Guest #002 to step up to front of queue.
	var g2_ready := false
	for _f in range(400):
		if s._paying_guest() == g2:
			g2_ready = true
			break
		await bot.frames(1)
	check(g2_ready and s.waiting_at_till_count() == 2,"guest #002 steps forward to front of queue (2 left)")

	# 6. E-wallet sale (Guest #002: instant QR scan).
	shop.notice_time = 0.0
	await bot.stand(Layout.TILL_STAND, s.qr_stand.global_position)
	check(shop._tag() == "qr_stand" and shop.prompt.text.contains("QR"),"QR stand is aimable on till counter")
	await bot.stand(Layout.TILL_STAND, till_aim)
	await bot.press(KEY_E)
	check(s.is_sale_active() and str(s.active_sale.method) == "ewallet" and shop.pos_ui.ewallet_box.visible and not shop.pos_ui.cash_box.visible,
		"e-wallet sale opens QR scan panel")
	check(not shop.pos_ui.tip_label.visible,"cashier tutorial tip stays dismissed on second sale")
	await bot.press(KEY_E)
	check(not s.is_sale_active() and s.revenue_sen == 400 and s.paid_today == 2 and s.qr_flash_left > 0.0 and g2.stage == Stage.LEAVING and g2.thanks_label.visible,
		"e-wallet sale completes instantly on scan and charges once")

	# Wait for Guest #003 to step up to front of queue.
	var g3_ready := false
	for _f in range(400):
		if s._paying_guest() == g3:
			g3_ready = true
			break
		await bot.frames(1)
	check(g3_ready and s.waiting_at_till_count() == 1,"guest #003 steps forward to front of queue (1 left)")

	# 7. Wrong change corrected (under-change + over-change + undo + clear + exact confirm) on Guest #003 (RM 10.00 -> RM 8.00).
	await bot.stand(Layout.TILL_STAND, till_aim)
	await bot.press(KEY_E)
	check(s.is_sale_active() and str(s.active_sale.method) == "cash" and int(s.active_sale.change_due_sen) == 800,
		"guest #003 cash sale expects RM 8.00 change")
	await bot.press(KEY_5) # RM 5.00 (under by RM 3.00)
	await bot.press(KEY_E)
	check(s.is_sale_active() and s.paid_today == 2 and str(s.active_sale.feedback).contains("少了"),
		"under-change rejected with clear message")
	await bot.press(KEY_5) # RM 10.00 (over by RM 2.00)
	await bot.press(KEY_E)
	check(s.is_sale_active() and s.paid_today == 2 and str(s.active_sale.feedback).contains("多了"),
		"over-change rejected with clear message")
	await bot.press(KEY_BACKSPACE)
	check(int(s.active_sale.change_given_sen) == 500,"Backspace undoes last note")
	await bot.press(KEY_C)
	check(int(s.active_sale.change_given_sen) == 0,"C clears change tray")
	await bot.press(KEY_5) # RM 5.00
	for _i in range(3):
		await bot.press(KEY_4) # + RM 3.00 = RM 8.00
	await bot.press(KEY_E)
	check(not s.is_sale_active() and s.revenue_sen == 600 and s.paid_today == 3 and g3.stage == Stage.LEAVING and s.waiting_at_till_count() == 0,
		"corrected exact change closes guest #003 and completes queue of 3 in order")
	await bot.frames(55)
	check(absf(s.drawer_node.position.z - s.DRAWER_CLOSED_Z) < 0.02,"cash drawer closes smoothly after sale")

	# 8. Cash change timer timeout rolls back cleanly without charging.
	var g4 = _place_at_till_queue(s, 5, 4) # odd -> cash
	await bot.frames(2)
	await bot.stand(Layout.TILL_STAND, till_aim)
	await bot.press(KEY_E)
	check(s.is_sale_active(),"guest #005 cash sale started")
	s.active_sale.elapsed = s.SALE_TIME_LIMIT - 0.04
	await bot.frames(6)
	check(not s.is_sale_active() and s.paid_today == 3 and g4.stage == Stage.PAYMENT,
		"cash change timeout rolls back cleanly with no charge")

	# 9. Co-op disconnect mid-sale releases till lock cleanly without charging.
	friend_w.peer = 202
	var start_f2: Dictionary = s.start_sale(friend_w.station, Layout.TILL_STAND)
	check(start_f2.ok and s.sale_owner_station() == friend_w.station,"station 2 starts sale")
	shop.network._peer_left(202)
	check(not s.is_sale_active() and s.paid_today == 3 and g4.stage == Stage.PAYMENT,
		"friend disconnecting mid-sale releases till lock cleanly")

	# 10. NPC cashier API (start_sale -> give_change -> complete_sale) works headlessly with no UI.
	var npc_start: Dictionary = s.start_sale(100)
	check(npc_start.ok and s.sale_owner_station() == 100,"NPC cashier starts sale via service.start_sale")
	for d in s.make_change_denoms(int(s.active_sale.change_due_sen)):
		var gc: Dictionary = s.give_change(d, 100)
		check(gc.ok,"NPC cashier gives change %d sen" % d)
	var npc_done: Dictionary = s.complete_sale(100)
	check(npc_done.ok and s.paid_today == 4 and s.revenue_sen == 800 and g4.stage == Stage.LEAVING,
		"NPC cashier completes sale via service.complete_sale")

	# 11. Direct 1-press scan on counter QR stand for e-wallet guest.
	var g6 = _place_at_till_queue(s, 6, 5) # even -> e-wallet
	await bot.frames(2)
	await bot.stand(Layout.TILL_STAND, s.qr_stand.global_position)
	await bot.press(KEY_E)
	check(not s.is_sale_active() and s.paid_today == 5 and s.revenue_sen == 1000 and g6.stage == Stage.LEAVING,
		"pressing E directly on counter QR stand scans e-wallet guest instantly")

	# 12. Hired NPC cashier respects player till lock, runs both cash & e-wallet via POS, and releases lock on dismissal.
	s.staff.set_hired("cashier", true)
	var g7 = _place_at_till_queue(s, 7, 1) # odd -> cash
	# Player claims till immediately before NPC ticks -> NPC must wait without interrupting.
	var p_claim: Dictionary = s.start_sale(1, Layout.TILL_STAND)
	check(p_claim.ok and s.sale_owner_station() == 1,"player holds till lock even when NPC cashier is hired")
	await bot.frames(45)
	check(s.is_sale_active() and s.sale_owner_station() == 1 and s.paid_today == 5,
		"hired NPC cashier waits without interrupting or charging while player owns the till")
	# Player cancels -> NPC takes over cash sale, prints receipt, charges once.
	s.cancel_sale(1)
	await bot.frames(3)
	check(s.is_sale_active() and s.sale_owner_station() == s.NPC_CASHIER_STATION and s.receipt.text.contains("#007"),
		"hired NPC cashier picks up cash sale and shows #007 on POS screen")
	# Dismiss NPC mid-sale -> lock releases cleanly with no charge, then re-hire to complete.
	s.staff.set_hired("cashier", false)
	check(not s.is_sale_active() and s.paid_today == 5 and g7.stage == Stage.PAYMENT,
		"dismissing NPC cashier mid-sale releases till lock cleanly without charging")
	s.staff.set_hired("cashier", true)
	for _f in range(90):
		if s.paid_today >= 6:
			break
		await bot.frames(1)
	check(s.paid_today == 6 and s.revenue_sen == 1200 and s.slip_anim_left > 0.0 and g7.stage == Stage.LEAVING,
		"hired NPC cashier completes cash sale via POS with receipt and single charge")
	# Hired NPC cashier completes e-wallet guest via scan_qr.
	var g8 = _place_at_till_queue(s, 8, 2) # even -> e-wallet
	for _f in range(60):
		if s.paid_today >= 7:
			break
		await bot.frames(1)
	check(s.paid_today == 7 and s.revenue_sen == 1400 and s.qr_flash_left > 0.0 and s.slip_anim_left > 0.0 and g8.stage == Stage.LEAVING,
		"hired NPC cashier completes e-wallet sale via scan_qr with QR flash, receipt and single charge")
	check(shop.audio.event_counts.get("pos_beep", 0) >= 1 and shop.audio.event_counts.get("cash_drawer", 0) >= 1 and shop.audio.event_counts.get("coin_change", 0) >= 1 and shop.audio.event_counts.get("receipt_printer", 0) >= 1 and shop.audio.event_counts.get("pos_qr_beep", 0) >= 1 and shop.audio.event_counts.get("terima_kasih", 0) >= 1,
		"cashier flow triggers POS beep, cash drawer, coin change, receipt printer, QR chime and Terima kasih audio")
	s.staff.set_hired("cashier", false)
