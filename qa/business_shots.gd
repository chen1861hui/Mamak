extends SceneTree

# Rendered (not headless) captures of the business-day additions.
# MAMAK_SHOTS = output folder, MAMAK_SAVE = scratch save file.
const Stage = preload("res://diner.gd").Stage
var shop
var bot
var out := OS.get_environment("MAMAK_SHOTS")
var failed := false

func _initialize():
	call_deferred("run")

func shot(name: String) -> void:
	for i in range(6):
		await RenderingServer.frame_post_draw
	var ok := root.get_texture().get_image().save_jpg(out.path_join(name + ".jpg"),0.92) == OK
	print(("PASS: captured " if ok else "FAIL: capture ") + name)
	failed = failed or not ok

func look(pos: Vector3, at: Vector3) -> void:
	await bot.stand(pos,at)
	await bot.frames(2)

func run():
	shop = load("res://stall.tscn").instantiate()
	shop.tips_file = ""
	root.add_child(shop)
	await process_frame
	shop.gestures = false
	bot = load(get_script().resource_path.get_base_dir().path_join("autopilot.gd")).new(self,shop)
	shop.start.pressed.emit()
	await bot.frames(30)
	var s = shop.service
	await look(Vector3(-3.6,0.87,-1.55),s.computer.global_position+Vector3(0,-0.05,0))
	await shot("purchase-computer")
	await bot.step()
	await bot.run_until(func(): return s.delivery.state == s.delivery.State.UNLOAD and s.delivery.t > 0.6,4000)
	await look(Vector3(-0.6,0.87,-4.6),Vector3(5.2,0.9,-5.8))
	await shot("abang-delivery")
	while bot.dishes("crate").is_empty():
		await bot.frames(1)
	var crate: Node3D = bot.dishes("crate")[0]
	await look(crate.global_position+Vector3(0,0.87,-0.95),crate.global_position)
	await bot.press()
	await look(Vector3(2.65,0.87,1.35),bot.BOWL+Vector3(0,-0.1,0))
	await shot("carry-crate-to-bowl")
	await bot.press()
	await look(Vector3(2.4,0.87,1.25),bot.BOWL)
	await shot("bowl-stocked")
	await look(bot.SIGN_STAND,s.sign_board.global_position)
	await bot.press()
	await shot("sign-buka")
	await bot.run_until(func(): return s.closed,90000)
	await look(Vector3(-0.2,0.87,-1.4),Vector3(-0.5,1.0,3.0))
	await shot("closing-count")
	quit(int(failed))
