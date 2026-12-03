extends SceneTree
## Use a fresh MAMAK_SAVE, existing MAMAK_SHOTS directory, and a rendered viewport.
## The autopilot clips a real order, flips its roti, and waits for the till queue.
var shop
var bot
var out := OS.get_environment("MAMAK_SHOTS")
var bad := false
func _initialize():
	call_deferred("run")
func shot(id: String, pos: Vector3, target: Vector3, fov: float):
	var camera := Camera3D.new()
	camera.fov = fov
	shop.add_child(camera)
	camera.global_position = pos
	camera.look_at(target)
	camera.current = true
	for i in range(6):
		await RenderingServer.frame_post_draw
	var path := out.path_join(id+".jpg")
	var ok := root.get_texture().get_image().save_jpg(path,0.95) == OK
	print("PASS: " if ok else "FAIL: ",path)
	bad = bad or not ok
	camera.free()
	shop.cam.current = true
func run():
	shop=load("res://stall.tscn").instantiate()
	shop.tips_file=""
	root.add_child(shop)
	await process_frame
	bot=load(ProjectSettings.globalize_path("res://../qa/autopilot.gd")).new(self,shop)
	shop.gestures=false
	shop.start.pressed.emit()
	await bot.frames(10)
	var slot = shop.grill_slots[0]
	if not await bot.run_until(func(): return slot.bread and not slot.flipping and slot.face==1,30000):
		quit(1)
		return
	await bot.stand(Vector3(.0,.87,-.86),slot.bread.global_position)
	shop.set_physics_process(false)
	shop.canvas.hide()
	var original: float = shop.art.daylight.minutes
	shop.art.daylight.set_minutes(18*60+35)
	await shot("interior-cook",Vector3(.25,1.51,-.82),Vector3(-.09,1.08,.08),48)
	shop.spatula.hide()
	await shot("interior-pass",Vector3(1.63,1.64,-.91),Vector3(-2.15,1.47,3.0),64)
	shop.art.daylight.set_minutes(20*60+45)
	await shot("interior-night-ticket",Vector3(-.68,1.49,-.46),Vector3(-.74,1.25,.39),43)
	shop.art.daylight.set_minutes(original)
	shop.set_physics_process(true)
	if not await bot.run_until(func(): return not bot.guests_in([shop.service.Diner.Stage.PAYMENT]).is_empty(),30000):
		quit(1)
		return
	shop.set_physics_process(false)
	shop.art.daylight.set_minutes(19*60+25)
	await shot("interior-cashier",Vector3(-5.40,1.59,5.25),Vector3(-4.13,1.14,4.53),55)
	quit(int(bad))
