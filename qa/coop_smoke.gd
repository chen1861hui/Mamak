extends SceneTree

# Two real game processes over ENet, real time (no --fixed-fps). Both windows
# share MAMAK_COOP_QA (an empty folder for timing markers); the host also gets
# MAMAK_SAVE. The host plays front of house, the friend runs the kitchen.
#   host  --host --phase=1   buy → open → serve; quits mid-day after the first payment
#   guest --guest            kitchen all day; rides out the host restart, rejoins
#   host  --host --phase=2   relaunch from the save, reopen, finish the day, open day 2
const Stage = preload("res://diner.gd").Stage
var shop
var bot
var marker_dir := OS.get_environment("MAMAK_COOP_QA")
var failed := false

func _initialize():
	call_deferred("run")

func arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=",1)
	return ""

func load_shop(role: String):
	shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	bot = load(get_script().resource_path.get_base_dir().path_join("autopilot.gd")).new(self,shop,role,role=="kitchen")

func mark(label: String, body := "ok"):
	var file := FileAccess.open(marker_dir.path_join(label), FileAccess.WRITE)
	file.store_string(body)
	file.close()

func marked(label: String) -> bool:
	return FileAccess.file_exists(marker_dir.path_join(label))

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS: ",label)
	else:
		printerr("FAIL: ",label)
		failed = true

func expect(condition: Callable, label: String, seconds := 30.0) -> bool:
	var expiry := Time.get_ticks_msec() + int(1000 * seconds)
	while not condition.call():
		if Time.get_ticks_msec() > expiry:
			check(false,label)
			return false
		await physics_frame
	check(true,label)
	return true

# Let the autopilot work until the condition holds (or time runs out).
func work_until(condition: Callable, label: String, seconds := 240.0) -> bool:
	var expiry := Time.get_ticks_msec() + int(1000 * seconds)
	while not condition.call():
		if Time.get_ticks_msec() > expiry:
			check(false,label)
			print("--- trace ---\n" + "\n".join(bot.trace.slice(-30)))
			return false
		var did: String = await bot.step()
		if did == "":
			await physics_frame
	check(true,label)
	return true

func run():
	if "--host" in OS.get_cmdline_user_args():
		await load_shop("front")
		if arg("phase") == "2":
			await host_reopen()
		else:
			await host_first_half()
	else:
		await load_shop("kitchen")
		await kitchen_run()
	if shop and is_instance_valid(shop):
		shop.network.close()
	quit(int(failed))

func host_first_half():
	check(not shop.start.text.begins_with("继续"),"fresh save folder starts a new first day")
	shop.network.open_room()
	await expect(func(): return shop.network.active,"opened room")
	mark("open")
	await expect(func(): return shop.network.remote_id != 0,"friend joined")
	var s = shop.service
	await work_until(func(): return s.delivery.in_transit() > 0,"host ordered a crate on the computer",30)
	check(s.wallet_sen == s.START_WALLET_SEN - s.CRATE_PRICE_SEN,"crate paid from the cash box")
	await work_until(func(): return s.opened_today,"crate carried in, poured and shop opened",90)
	await work_until(func(): return s.paid_today >= 1 and not bot.guests_in([Stage.COOKING,Stage.CARRY_NOTE,Stage.HEARD,Stage.GREETING]).is_empty(),"first diner paid while the next order is in the kitchen",240)
	# Prefer to walk out while the friend has dough or a raw roti in hand.
	var expiry := Time.get_ticks_msec() + 40000
	while shop.network.remote_worker.hand == "" and Time.get_ticks_msec() < expiry:
		var did: String = await bot.step()
		if did == "":
			await physics_frame
	var state: Dictionary = shop.capture_state()
	mark("host-expect",var_to_str(state))
	print("host quits at %s · box RM %.2f · paid %d · station 2 holds '%s' · griddle %s" % [shop.art.daylight.clock_text(),s.wallet_sen/100.0,s.paid_today,state.workers[1].hand,state.grill])
	shop.quit_game()
	mark("host-quit")
	await process_frame

func host_reopen():
	var expected = str_to_var(FileAccess.get_file_as_string(marker_dir.path_join("host-expect")))
	check(shop.start.text.begins_with("继续营业"),"relaunched host sees the saved shift")
	check(shop.network.host_button.text.contains("继续存档"),"room button continues the save")
	shop.network.open_room()
	await expect(func(): return shop.network.active,"reopened room")
	var s = shop.service
	check(s.wallet_sen == expected.service.wallet and s.paid_today == expected.service.paid and s.revenue_sen == expected.service.revenue,"cash box and takings restored (RM %.2f)" % (s.wallet_sen/100.0))
	check(shop.network.remote_worker.hand == expected.workers[1].hand,"station 2's held item kept for the friend ('%s')" % expected.workers[1].hand)
	check(s.guests.size() == expected.service.guests.size(),"diners restored (%d)" % s.guests.size())
	mark("host-reopened")
	await expect(func(): return shop.network.remote_id != 0,"friend rejoined the restored shop",40)
	await work_until(func(): return s.closed,"two players finish the first day",300)
	check(s.paid_today == s.TUTORIAL_GUESTS and s.revenue_sen == s.TUTORIAL_GUESTS*s.PRICE_SEN,"three diners paid exactly once across the restart (RM %.2f)" % (s.revenue_sen/100.0))
	check(s.wallet_sen == s.START_WALLET_SEN - s.spend_sen + s.revenue_sen,"cash box = start − purchases + takings (RM %.2f)" % (s.wallet_sen/100.0))
	check(shop.summary_panel.visible and shop.summary_title.text == "第 1 天收档","host sees the closing count")
	await expect(func(): return marked("guest-closed"),"friend saw the same closing count",20)
	print("host: day 1 served %d · takings RM %.2f · spend RM %.2f · box RM %.2f · lost %d" % [s.summary.served,s.summary.revenue/100.0,s.summary.spend/100.0,s.summary.wallet/100.0,s.summary.lost])
	var box: int = s.wallet_sen
	shop._summary_continue()
	await expect(func(): return marked("guest-day2"),"friend followed the host into day 2",20)
	check(s.day == 2 and s.wallet_sen == box,"day 2 opens with the day-1 cash box")

func kitchen_run():
	await expect(func(): return marked("open"),"host room is open",30)
	shop.network.join_room("127.0.0.1")
	await expect(func(): return shop.network.is_guest() and shop.service != null,"connected to host")
	check(shop.mirrored,"friend's copy never writes a business save")
	await work_until(func(): return marked("host-quit") and not shop.network.active,"cooked until the host left",300)
	await expect(func(): return marked("host-reopened"),"host came back",60)
	# What the host saved as station 2's hand is what this player must get back.
	var held: String = str_to_var(FileAccess.get_file_as_string(marker_dir.path_join("host-expect"))).workers[1].hand
	shop.queue_free()
	await process_frame
	await process_frame
	await load_shop("kitchen")
	shop.network.join_room("127.0.0.1")
	await expect(func(): return shop.network.is_guest() and shop.service != null and shop.service.day == 1,"rejoined the restored shop")
	await expect(func(): return shop.hand == held and (held == "" or shop.carry_model != null),"station 2 got its '%s' back in hand" % held,10)
	await work_until(func(): return shop.service.closed,"kitchen worked through to closing",300)
	await expect(func(): return shop.summary_panel.visible and shop.summary_text.text.contains("服务客人 3 位") and shop.next_day.disabled,"friend sees the count; only the host can open day 2")
	mark("guest-closed")
	await expect(func(): return shop.service.day == 2 and not shop.service.closed and not shop.summary_panel.visible,"day 2 reached the friend")
	mark("guest-day2")
	await create_timer(0.5).timeout
