extends SceneTree

# Four real game processes over ENet, real time (no --fixed-fps). All windows
# share MAMAK_COOP_QA (an empty folder for timing markers); the host also gets
# MAMAK_SAVE. The host runs the front, friends 1 and 3 cook, friend 2 runs plates.
#   host   --host --phase=1         buy → open → serve; quits mid-day after the first payment
#   friend --guest --slot=1|2|3     plays all day; rides out the host restart, rejoins
#   host   --host --phase=2         relaunch from the save, reopen, finish the day, open day 2
#   extra  --guest --slot=4         a fifth player who must be turned away
const Stage = preload("res://diner.gd").Stage
const ROLES := {1:"kitchen", 2:"front", 3:"kitchen"}
var shop
var bot
var marker_dir := OS.get_environment("MAMAK_COOP_QA")
var friends := int(OS.get_environment("MAMAK_COOP_FRIENDS")) if OS.get_environment("MAMAK_COOP_FRIENDS") != "" else 3
var failed := false

func _initialize():
	call_deferred("run")

func arg(name: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=",1)
	return ""

func slot() -> int:
	return int(arg("slot")) if arg("slot") != "" else 1

func load_shop(role: String):
	shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	shop.network.token = "qa-friend-%d" % slot()
	bot = load(get_script().resource_path.get_base_dir().path_join("autopilot.gd")).new(self,shop,role,role!="front" or not ("--host" in OS.get_cmdline_user_args()))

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

func all_marked(prefix: String) -> bool:
	for n in range(1,friends+1):
		if not marked("%s-%d" % [prefix,n]):
			return false
	return true

func run():
	if "--host" in OS.get_cmdline_user_args():
		await load_shop("front")
		if arg("phase") == "2":
			await host_reopen()
		else:
			await host_first_half()
	elif slot() > friends:
		await load_shop("front")
		await extra_player()
	else:
		await load_shop(ROLES[slot()])
		await friend_run()
	if shop and is_instance_valid(shop):
		shop.network.close()
	quit(int(failed))

func host_first_half():
	check(not shop.start.text.begins_with("继续"),"fresh save folder starts a new first day")
	shop.network.open_room()
	await expect(func(): return shop.network.active,"opened room")
	check(await bot.open_computer(),"host opened the kitchen desktop")
	mark("open")
	await expect(func(): return shop.network.online_count() == friends,"%d friends joined" % friends,40)
	var stations: Array = shop.network.stations.filter(func(w): return w.peer != 0).map(func(w): return w.station)
	check(stations.size() == friends and Array(stations) == range(2,friends+2),"friends hold stations %s" % [stations])
	var s = shop.service
	mark("computer-test-ready")
	await expect(func(): return marked("computer-refused"),"friend could not open the host's terminal",30)
	await bot.press(KEY_ESCAPE)
	mark("computer-released")
	await expect(func(): return marked("computer-purchased"),"friend checked out through the host's terminal",30)
	check(s.wallet_sen == s.START_WALLET_SEN-s.CRATE_PRICE_SEN and s.cart.is_empty(),"only the authorized guest's checkout charged the host")
	await work_until(func(): return s.delivery.in_transit() > 0,"a crate was ordered on the computer",30)
	await work_until(func(): return s.opened_today,"crate carried in, poured and shop opened",90)
	await work_until(func(): return s.paid_today >= 1 and not bot.guests_in([Stage.COOKING,Stage.CARRY_NOTE,Stage.HEARD,Stage.GREETING]).is_empty(),"first diner paid while the next order is in the kitchen",240)
	# Prefer to walk out while a friend has something in hand.
	var expiry := Time.get_ticks_msec() + 40000
	while shop.network.stations.all(func(w): return w.hand == "") and Time.get_ticks_msec() < expiry:
		var did: String = await bot.step()
		if did == "":
			await physics_frame
	var state: Dictionary = shop.capture_state()
	mark("host-expect",var_to_str(state))
	var held: Array = state.workers.slice(1).map(func(w): return "%s:%s" % [w.token,w.hand])
	print("host quits at %s · box RM %.2f · paid %d · stations %s" % [shop.art.daylight.clock_text(),s.wallet_sen/100.0,s.paid_today,held])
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
	for i in range(friends):
		var w = shop.network.stations[i]
		var e: Dictionary = expected.workers[i+1]
		check(w.hand == e.hand and w.token == e.token,"station %d keeps '%s' for %s" % [w.station,e.hand,e.token])
	mark("host-reopened")
	await expect(func(): return shop.network.online_count() == friends,"all friends rejoined",60)
	for w in shop.network.stations.slice(0,friends):
		check(w.token == "qa-friend-%d" % (w.station-1),"station %d went back to its own friend despite reverse rejoin order" % w.station)
	mark("all-back")
	await expect(func(): return marked("extra-refused"),"a fifth player was turned away",30)
	await work_until(func(): return s.closed,"four players finish the first day",300)
	check(s.paid_today == s.TUTORIAL_GUESTS and s.revenue_sen == s.TUTORIAL_GUESTS*s.PRICE_SEN,"three diners paid exactly once across the restart (RM %.2f)" % (s.revenue_sen/100.0))
	check(s.wallet_sen == s.START_WALLET_SEN - s.spend_sen + s.revenue_sen,"cash box = start − purchases + takings (RM %.2f)" % (s.wallet_sen/100.0))
	check(shop.summary_panel.visible and shop.summary_title.text == "第 1 天收档","host sees the closing count")
	await expect(func(): return all_marked("closed"),"every friend saw the closing count",30)
	print("host: day 1 served %d · takings RM %.2f · spend RM %.2f · box RM %.2f · lost %d · used %d" % [s.summary.served,s.summary.revenue/100.0,s.summary.spend/100.0,s.summary.wallet/100.0,s.summary.lost,shop.portions])
	var box: int = s.wallet_sen
	shop._summary_continue()
	await expect(func(): return all_marked("day2"),"every friend followed the host into day 2",30)
	check(s.day == 2 and s.wallet_sen == box,"day 2 opens with the day-1 cash box")

func friend_run():
	var n := slot()
	await expect(func(): return marked("open"),"host room is open",30)
	await create_timer(0.3*n).timeout
	shop.network.join_room("127.0.0.1")
	await expect(func(): return shop.network.is_guest() and shop.network.my_station != 0,"connected to host")
	var station: int = shop.network.my_station
	check(station == n+1,"friend %d works station %d" % [n,station])
	check(shop.mirrored,"a friend's copy never writes a business save")
	if n == 1:
		await expect(func(): return marked("computer-test-ready"),"all friends joined before checking the terminal")
		await expect(func(): return shop.service.computer_owner == 1,"host's computer lock replicates")
		await bot.stand(Vector3(-3.9,0.87,-1.75),shop.service.computer.global_position)
		await bot.press()
		await expect(func(): return shop.notice.contains("使用中"),"host tells the friend the computer is in use",5)
		check(not shop.computer_os.visible,"E cannot open the computer while the host uses it")
		mark("computer-refused")
		await expect(func(): return marked("computer-released"),"host released the computer")
		check(await bot.order_crate(),"friend's UI places an order by RPC after the host releases it")
		mark("computer-purchased")
	else:
		await expect(func(): return marked("computer-purchased"),"computer checkout replicated before shift")
	await work_until(func(): return marked("host-quit") and not shop.network.active,"worked until the host left",300)
	await expect(func(): return marked("host-reopened"),"host came back",60)
	var held: String = str_to_var(FileAccess.get_file_as_string(marker_dir.path_join("host-expect"))).workers[station-1].hand
	shop.queue_free()
	await process_frame
	await process_frame
	# Rejoin in reverse order so arrival order would hand out the wrong stations.
	await create_timer(1.2*(friends-n)).timeout
	await load_shop(ROLES[n])
	shop.network.join_room("127.0.0.1")
	await expect(func(): return shop.network.is_guest() and shop.network.my_station != 0 and shop.service.day == 1,"rejoined the restored shop")
	check(shop.network.my_station == station,"friend %d is back on station %d" % [n,station])
	await expect(func(): return shop.hand == held and (held == "" or shop.carry_model != null),"station %d got its '%s' back in hand" % [station,held],10)
	await expect(func(): return marked("all-back"),"everyone is back",60)
	await expect(func(): return shop.network.avatars.values().filter(func(p): return p.visible).size() == friends,"sees the host and the other %d friends" % (friends-1),10)
	await work_until(func(): return shop.service.closed,"worked through to closing",300)
	await expect(func(): return shop.summary_panel.visible and shop.summary_text.text.contains("服务 3") and shop.next_day.disabled,"sees the count; only the host can open day 2")
	check(shop.audio.event_counts.size() >= 3,"remote friend heard replicated shop audio cues (%d kinds)" % shop.audio.event_counts.size())
	mark("closed-%d" % n)
	await expect(func(): return shop.service.day == 2 and not shop.service.closed and not shop.summary_panel.visible,"day 2 reached this friend")
	mark("day2-%d" % n)
	await create_timer(0.5).timeout

func extra_player():
	await expect(func(): return marked("all-back"),"room is full again",120)
	shop.network.join_room("127.0.0.1")
	await expect(func(): return shop.network.network_status.text.contains("4 个人"),"fifth player is told the shop is full",15)
	check(not shop.network.active and shop.network.my_station == 0,"fifth player never got a station")
	mark("extra-refused")
