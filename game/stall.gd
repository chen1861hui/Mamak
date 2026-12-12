extends Node3D

const Art = preload("res://stall_art.gd")
const Service = preload("res://service.gd")
const Diner = preload("res://diner.gd")
const Dishwash = preload("res://dishwash.gd")
const Layout = preload("res://layout_v3.gd")
const GrillSlot = preload("res://grill_slot.gd")
const PosOverlay = preload("res://ui/pos.gd")
const ComputerOS = preload("res://ui/computer_os.gd")
const AudioManager = preload("res://audio/audio_manager.gd")
const READY := 4.0
const BURN := 11.0
const CLAIM_SECONDS := 5.0
const REACH := 3.2
const GRILL_SPOTS := [Vector3(0,0.505,0.06),Vector3(0.64,0.505,0.06),Vector3(-0.64,0.505,0.06)]
const SAVE_VERSION := 2
const AUTOSAVE_INTERVAL := 1.0
const WALK_SPEED := 3.1
const CRATE_WALK_SPEED := 2.3
const SPRINT_SPEED := WALK_SPEED * 1.6
const JUMP_SPEED := 3.15
const GRAVITY := 12.0
const BODY_HEIGHT := 1.72
const EYE_OFFSET := 0.71
const EYE_HEIGHT := BODY_HEIGHT * 0.5 + EYE_OFFSET
# Height of an item's collision centre above the surface it rests on.
const ITEM_LIFT := {"crate":0.163}
const SUPPLY_ITEMS := ["crate","premade","plates"]
# Free worktop spots used when a saved shift resumes without the second station.
const STASH_SPOTS := [Vector3(-1.62,1.003,-0.18),Vector3(-2.15,1.003,-0.22),Vector3(-1.62,1.003,0.30),
	Vector3(1.62,1.003,-0.22),Vector3(2.15,1.003,-0.22),Vector3(2.62,1.003,-0.28)]
var art := Art.new()
var dishwash := Dishwash.new()
var stations: Dictionary
var tables := {}
var player := CharacterBody3D.new()
var cam := Camera3D.new()
const PrepDough = preload("res://prep_dough.gd")
var prep_ball: PrepDough:
	get:
		if _tag()=="dough":
			return hit.collider.get_node("Item/Dough")
		return null
const ITEM_NAMES := {"":"","mix":"面团","raw":"生饼","plate":"空盘","dirty":"脏盘","meal":"roti盘","cooked":"熟饼","crate":"面料箱","premade":"成品箱","plates":"盘子箱"}
var tips := ConfigFile.new()
var tips_file := "user://kitchen-tips.cfg"
var tip_key := ""
var tip_left := 0.0
var grill_slots: Array[GrillSlot] = []
# Positive keys are dough dish IDs. Negative keys are -(griddle index + 1).
var claims := {}
var claim_badges := {}
var spatula: Node3D
var carry_model: Node3D
var ghost: Node3D
const Worker = preload("res://shift_worker.gd")
var local_worker := Worker.new()
var actor := local_worker
var network := preload("res://shift_network.gd").new()
var computer_os := ComputerOS.new()
var audio := AudioManager.new()
var audio_sliders := {}
var computer_session := 0
var next_dish_id := 1
var hand: String:
	get: return actor.hand
	set(value): actor.hand = value
var portions := 0
var delivered := 0
var lost := 0
var placing: bool:
	get: return actor.placing
	set(value): actor.placing = value
var angle: float:
	get: return actor.angle
	set(value): actor.angle = value
const CONTROLS_FILE := "user://controls.cfg"
var controls_file := CONTROLS_FILE
var gestures := false
var view_bob := true
var bob_toggle := CheckButton.new()
var bob_phase := 0.0
var bob_offset := Vector2.ZERO
var jump_requested := false
var drag_action := ""
var dragged_slot := -1
var drag := Vector2.ZERO
var furthest_push := 0.0
var dragged_dough: PrepDough
var scrub_sign := 0
var scrub_span := 0.0
var scrub_last_dir := 0
var scrub_turns := 0
var pending := ""
var paused := false
var hit: Dictionary:
	get: return actor.hit
	set(value): actor.hit = value
var notice := ""
var notice_time := 0.0
var canvas := CanvasLayer.new()
var hud_root := Control.new()
var status := Label.new()
var objective_label := Label.new()
var objective_collapsed := false
var prompt := Label.new()
var notice_label := Label.new()
var meter := ProgressBar.new()
var meter_fill := StyleBoxFlat.new()
var goal := Label.new()
var overlay := ColorRect.new()
var menu_text := Label.new()
var service: Service
var business := false
var mirrored := false
var save_file := "user://business-save.txt"
var stale_save_notice := ""
var autosave_left := AUTOSAVE_INTERVAL
var save_now := false
var started := false
var start := Button.new()
var fresh := Button.new()
var practice := Button.new()
var summary_panel := PanelContainer.new()
var summary_title := Label.new()
var summary_text := Label.new()
var next_day := Button.new()
var summary_quit := Button.new()
var pos_ui: PosOverlay
var pos_was_open := false
var pos_tip_text := ""

func _ready() -> void:
	if OS.get_environment("MAMAK_SAVE") != "":
		save_file = OS.get_environment("MAMAK_SAVE")
	if tips_file!="" and FileAccess.file_exists(tips_file):
		tips.load(tips_file)
	stations = art.build(self)
	add_child(dishwash)
	dishwash.build(art,stations.plate,stations.stack,Service.MAX_PLATE_COUNT)
	for child in get_children():
		if child is StaticBody3D and child.get_meta("tag","")=="table":
			tables[int(child.get_meta("table_number"))] = child
	add_child(player)
	var capsule := CapsuleShape3D.new()
	capsule.radius = Layout.PLAYER_RADIUS
	capsule.height = BODY_HEIGHT
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	player.add_child(shape)
	player.position = Vector3(0,0.9,1.28)
	player.add_child(cam)
	local_worker.view = cam
	network.name = "Coop"
	add_child(network)
	network.setup(self)
	cam.position.y = EYE_OFFSET
	cam.rotation.x = -0.21
	cam.fov = 72
	cam.near = 0.035
	spatula = art.spatula(self)
	spatula.visible = false
	for spot in GRILL_SPOTS:
		grill_slots.append(GrillSlot.new(spot,art.spatula(self)))
	add_child(audio)
	audio.setup(self)
	_build_hud()
	canvas.add_child(computer_os)
	computer_os.command.connect(_computer_command)
	computer_os.close_requested.connect(_close_computer)
	_pause(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_business()

func _label(parent: Control, item: Label, size: int) -> void:
	parent.add_child(item)
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",Color("f7f3df"))
	item.add_theme_color_override("font_shadow_color",Color("182426"))
	item.add_theme_constant_override("shadow_offset_x",1)
	item.add_theme_constant_override("shadow_offset_y",2)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _save_controls() -> void:
	if controls_file == "":
		return
	var settings := ConfigFile.new()
	settings.set_value("kitchen", "gestures", gestures)
	settings.set_value("view", "bob", view_bob)
	audio.save_settings(settings)
	settings.save(controls_file)

func _build_hud() -> void:
	add_child(canvas)
	var ui := Control.new()
	canvas.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(hud_root)
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label(hud_root,goal,20)
	goal.position = Vector2(20,14)
	_label(hud_root,status,16)
	status.position = Vector2(20,42)
	status.add_theme_color_override("font_color",Color("e4e0c8"))
	_label(hud_root,objective_label,15)
	objective_label.position = Vector2(20,66)
	objective_label.add_theme_color_override("font_color",Color("f5cf79"))
	var dot := Label.new()
	_label(hud_root,dot,20)
	dot.text = "·"
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.position -= Vector2(3,13)
	_label(hud_root,prompt,20)
	prompt.anchor_left = 0.5
	prompt.anchor_right = 0.5
	prompt.anchor_top = 0.5
	prompt.anchor_bottom = 0.5
	prompt.offset_left = -240
	prompt.offset_right = 240
	prompt.offset_top = 24
	prompt.offset_bottom = 54
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_root.add_child(meter)
	meter.anchor_left = 0.5
	meter.anchor_right = 0.5
	meter.anchor_top = 0.5
	meter.anchor_bottom = 0.5
	meter.offset_left = -80
	meter.offset_right = 80
	meter.offset_top = 56
	meter.offset_bottom = 65
	meter.show_percentage = false
	meter_fill.bg_color = Color("e5b552")
	meter_fill.set_corner_radius_all(2)
	meter.add_theme_stylebox_override("fill",meter_fill)
	_label(ui,notice_label,18)
	notice_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	notice_label.offset_top = -62
	notice_label.offset_bottom = -28
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.add_theme_color_override("font_color",Color("fae19c"))
	pos_ui = PosOverlay.new()
	ui.add_child(pos_ui)
	pos_ui.action_requested.connect(_on_pos_action)
	_build_summary(ui)
	ui.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(0.02,0.075,0.067,0.87)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := VBoxContainer.new()
	center.add_child(list)
	list.add_theme_constant_override("separation",12)
	var title := Label.new()
	_label(list,title,34)
	title.text = "Kedai Mamak"
	_label(list,menu_text,17)
	menu_text.text = "WASD 移动 · Shift 跑 · Space 跳 · E 操作 · F 摆放 · R 旋转 · Q 拿面团 · Tab 目标 · Esc 暂停"
	var controls := HBoxContainer.new()
	list.add_child(controls)
	controls.add_theme_constant_override("separation",18)
	var mode := OptionButton.new()
	controls.add_child(mode)
	mode.add_item("厨房 · 按键")
	mode.add_item("厨房 · 手势")
	var settings := ConfigFile.new()
	if controls_file!="" and settings.load(controls_file)==OK:
		gestures = settings.get_value("kitchen","gestures",false) == true
		view_bob = settings.get_value("view","bob",true) == true
		audio.load_settings(settings)
	mode.select(int(gestures))
	mode.item_selected.connect(func(index: int):
		gestures = index == 1
		_save_controls())
	controls.add_child(bob_toggle)
	bob_toggle.text = "视角晃动"
	bob_toggle.button_pressed = view_bob
	bob_toggle.toggled.connect(func(on: bool):
		view_bob = on
		_save_controls())
	var audio_row := HBoxContainer.new()
	list.add_child(audio_row)
	audio_row.add_theme_constant_override("separation",16)
	for spec in [["主音量", AudioManager.BUS_MASTER], ["音效", AudioManager.BUS_SFX], ["环境", AudioManager.BUS_AMBIENCE]]:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation",6)
		audio_row.add_child(box)
		var lbl := Label.new()
		_label(box,lbl,15)
		lbl.text = spec[0]
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.custom_minimum_size.x = 96
		slider.value = audio.get_bus_volume(spec[1])
		box.add_child(slider)
		var pct := Label.new()
		_label(box,pct,14)
		pct.custom_minimum_size.x = 38
		pct.text = "%d%%" % roundi(slider.value * 100.0)
		var bus_name: String = spec[1]
		slider.value_changed.connect(func(val: float):
			audio.set_bus_volume(bus_name, val)
			pct.text = "%d%%" % roundi(val * 100.0)
			_save_controls())
		audio_sliders[bus_name] = slider
	list.add_child(start)
	start.custom_minimum_size.y = 44
	start.pressed.connect(_start_shift.bind(true))
	list.add_child(fresh)
	fresh.text = "放弃存档 · 重开"
	fresh.pressed.connect(func():
		discard_save()
		network.close()
		get_tree().reload_current_scene())
	list.add_child(practice)
	practice.text = "铁板练习"
	practice.pressed.connect(_start_shift.bind(false))
	network.build_menu(list)
	var again := Button.new()
	list.add_child(again)
	again.text = "返回主菜单"
	again.pressed.connect(func():
		save_business()
		network.close()
		get_tree().reload_current_scene())
	var quit := Button.new()
	list.add_child(quit)
	quit.text = "存档退出"
	quit.pressed.connect(quit_game)
	_refresh_menu()

func _build_summary(ui: Control) -> void:
	ui.add_child(summary_panel)
	summary_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	summary_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	summary_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.05,0.11,0.10,0.93)
	frame.set_corner_radius_all(6)
	frame.set_content_margin_all(26)
	summary_panel.add_theme_stylebox_override("panel",frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",12)
	summary_panel.add_child(column)
	_label(column,summary_title,30)
	_label(column,summary_text,19)
	column.add_child(next_day)
	next_day.custom_minimum_size.y = 42
	next_day.pressed.connect(_summary_continue)
	column.add_child(summary_quit)
	summary_quit.text = "存档并退出"
	summary_quit.pressed.connect(quit_game)
	summary_panel.hide()

func _refresh_menu() -> void:
	var saved := read_save()
	if started:
		return
	if saved.is_empty():
		start.text = "新店 · 第1天"
		fresh.hide()
		if stale_save_notice != "":
			network.network_status.text = stale_save_notice
	else:
		var day_state: Dictionary = saved.service
		start.text = "继续营业 · 第%d天 %s · RM %.2f" % [day_state.day,_clock_label(saved.clock),day_state.wallet/100.0]
		fresh.show()
	network.set_resume_hint(not saved.is_empty())

func _clock_label(minutes: float) -> String:
	return "%02d:%02d" % [floori(minutes/60.0),floori(minutes)%60]

func _start_shift(with_order: bool) -> void:
	if start.disabled:
		return
	if not started and with_order:
		business = true
		mirrored = network.is_guest()
		service = Service.new()
		add_child(service)
		service.build(self,art,stations.grill)
		art.daylight.rate = art.daylight.BUSINESS_MINUTES_PER_SECOND
		var saved := {} if mirrored else read_save()
		if saved.is_empty():
			art.daylight.set_minutes(Service.OPEN_MINUTE)
			player.position = Vector3(-2.7,0.9,-1.75)
			player.rotation.y = 0.90
			cam.rotation.x = -0.22
			service.refresh()
		else:
			restore_state(saved)
			if not network.active:
				_stash_friend_stations()
			announce("读档 · 第%d天 %s · RM %.2f" % [service.day,art.daylight.clock_text(),service.wallet_sen/100.0])
		save_now = true
	elif not started:
		player.position = Vector3(0,0.90,-1.45)
		player.rotation.y = PI
		show_bowl(6)
		show_stack(Service.PLATE_COUNT)
	started = true
	network.show_lobby(false)
	start.text = "继续"
	fresh.hide()
	practice.hide()
	audio.reset_baselines()
	_pause(false)

func _summary_active() -> bool:
	return service != null and (service.closed or service.bankrupt)

func local_station() -> int:
	return network.my_station if network.is_guest() else local_worker.station

func _pos_active() -> bool:
	return pos_ui != null and pos_ui.is_open()

func _sync_pos_ui() -> void:
	if not pos_ui:
		return
	var should_show: bool = service != null and not paused and not _summary_active() and not computer_os.visible and service.is_sale_active() and service.sale_owner_station() == local_station()
	if should_show and not pos_was_open:
		var mode_key := "cashier_mouse" if gestures else "cashier_key"
		if not tips.has_section_key("shown", mode_key):
			tips.set_value("shown", mode_key, true)
			if tips_file != "":
				tips.save(tips_file)
			pos_tip_text = "点钱凑找零后点确认；QR 点扫码。" if gestures else "1-6 选找零 · BS 撤 · C 清 · E 确认/扫码"
		else:
			pos_tip_text = ""
	elif not should_show:
		pos_tip_text = ""
	var open_now: bool = pos_ui.sync(service, local_station(), gestures, pos_tip_text) if should_show else pos_ui.sync(null, local_station(), gestures, "")
	if open_now != pos_was_open:
		pos_was_open = open_now
		if open_now:
			_end_drag()
			_set_bob(Vector2.ZERO, 0.0)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not paused and not _summary_active() and not computer_os.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_pos_action(op: String, amount_sen: int) -> void:
	if paused or _summary_active() or not service:
		return
	if network.is_guest():
		network.send_pos_action(op, amount_sen)
	else:
		apply_pos_action(local_worker, op, amount_sen)

func apply_pos_action(worker, op: String, amount_sen := 0) -> void:
	if not service or service.closed or service.bankrupt:
		return
	var res := {}
	match op:
		"give_change":
			res = service.give_change(amount_sen, worker.station)
		"undo_change":
			res = service.undo_change(worker.station)
		"clear_change":
			res = service.clear_change(worker.station)
		"scan_qr":
			res = service.scan_qr(worker.station)
		"complete_sale":
			res = service.complete_sale(worker.station)
		"cancel_sale":
			res = service.cancel_sale(worker.station, "已取消收银")
		_:
			return
	var msg := str(res.get("message", ""))
	if msg != "" and (op in ["complete_sale", "scan_qr", "cancel_sale"] or not res.get("ok", false)):
		tell_station(worker.station, msg)
	network.sync_now()
	_sync_pos_ui()

func tell_station(station: int, message: String) -> void:
	if message == "":
		return
	if station == local_worker.station:
		notice = message
		notice_time = 2.6
		return
	for w in network.stations:
		if w.station == station:
			network.tell_worker(w, message)
			return

func _pause(on: bool) -> void:
	if on and computer_os.visible:
		_close_computer()
	paused = on
	overlay.visible = on
	pending = ""
	jump_requested = false
	_end_drag()
	if on:
		_set_bob(Vector2.ZERO,0.0)
		save_business()
		audio.pause_loops(not network.active)
		if started and network.active:
			menu_text.text = "联机营业继续中 · WASD 移动 · E 操作 · F 摆放 · R 旋转 · Q 拿面团 · Tab 目标 · Esc 返回"
		else:
			menu_text.text = "WASD 移动 · Shift 跑 · Space 跳 · E 操作 · F 摆放 · R 旋转 · Q 拿面团 · Tab 目标 · Esc 暂停"
	_sync_pos_ui()
	hud_root.visible = not (on or _summary_active() or _pos_active() or computer_os.visible)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on or _summary_active() or _pos_active() else Input.MOUSE_MODE_CAPTURED

func quit_game() -> void:
	save_business()
	network.close()
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if not is_node_ready():
		return
	if computer_os.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_close_computer()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if not paused and not _summary_active() and _pos_active():
			if pos_ui.handle_key(event):
				return
		if event.keycode == KEY_ESCAPE:
			if placing:
				_set_place(false)
			elif started and not start.disabled:
				_pause(not paused)
			return
		if paused:
			if event.keycode == KEY_ENTER and not network.connecting and get_viewport().gui_get_focus_owner()==null:
				_start_shift(true)
			return
		if _summary_active():
			return
		match event.keycode:
			KEY_SPACE: jump_requested = true
			KEY_E:
				var cooking := _cooking_action()
				if cooking=="":
					pending = "use"
				elif not gestures:
					pending = cooking
			KEY_F: pending = "place"
			KEY_Q: pending = "lift_dough"
			KEY_R: angle += PI/12
			KEY_TAB: objective_collapsed = not objective_collapsed
			KEY_T:
				if not business and OS.has_feature("editor") and not network.is_guest():
					art.daylight.set_minutes(art.daylight.minutes + 60.0)
	if paused or _summary_active() or _pos_active():
		return
	if event is InputEventMouseMotion:
		if drag_action != "":
			drag += event.relative
			furthest_push = maxf(furthest_push,-drag.y)
			if drag_action in ["knead","stretch"] and is_instance_valid(dragged_dough) and dragged_dough.remaining<=0.0:
				var parent := dragged_dough.get_parent() as Node3D
				var right := parent.global_basis.inverse() * cam.global_basis.x
				var yaw := atan2(-right.z,right.x)
				if drag_action=="knead":
					var push := clampf(-drag.y/55.0,0.0,1.0)
					var fold := clampf((drag.y+furthest_push)/45.0,0.0,1.0) * clampf(furthest_push/34.0,0.0,1.0)
					dragged_dough.preview_knead(push,fold,yaw)
				else:
					dragged_dough.preview_stretch(clampf(drag.x/72.0,-1.0,1.0),yaw)
			elif drag_action=="wash":
				if absf(event.relative.x) > 0.0:
					var s := 1 if event.relative.x > 0.0 else -1
					if s == scrub_sign:
						scrub_span += absf(event.relative.x)
					else:
						scrub_sign = s
						scrub_span = absf(event.relative.x)
					if scrub_span >= 40.0 and scrub_sign != scrub_last_dir:
						if scrub_last_dir != 0:
							scrub_turns += 1
						scrub_last_dir = scrub_sign
				dishwash.preview_scrub(clampf(drag.x/60.0,-1.0,1.0))
		else:
			player.rotate_y(-event.relative.x*0.0024)
			cam.rotation.x = clampf(cam.rotation.x-event.relative.y*0.0024,-1.4,1.3)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if placing:
				pending = "use"
			elif gestures:
				drag_action = _cooking_action()
				dragged_dough = prep_ball
				dragged_slot = grill_index(hit) if drag_action=="flip" else -1
				drag = Vector2.ZERO
				furthest_push = 0.0
				scrub_sign = 0
				scrub_span = 0.0
				scrub_last_dir = 0
				scrub_turns = 0
		elif drag_action != "":
			if drag_action!=_cooking_action() or (drag_action in ["knead","stretch"] and dragged_dough!=prep_ball) or (drag_action=="flip" and dragged_slot!=grill_index(hit)):
				_end_drag()
				return
			if drag_action=="wash":
				if scrub_turns >= maxi(1, Dishwash.SCRUBS - dishwash.scrubs):
					pending = "wash_all"
				else:
					_tell("动作幅度不足")
			elif (drag_action=="knead" and furthest_push>=34 and drag.y+furthest_push>=24) or (drag_action=="stretch" and absf(drag.x)>48) or (drag_action=="flip" and drag.y < -40):
				pending = drag_action
			else:
				_tell("动作幅度不足")
			_end_drag()

func _end_drag() -> void:
	if drag_action in ["knead","stretch"] and is_instance_valid(dragged_dough):
		dragged_dough.pose()
	elif drag_action=="wash":
		dishwash._pose()
	drag_action = ""
	dragged_dough = null
	dragged_slot = -1
	scrub_sign = 0
	scrub_span = 0.0
	scrub_last_dir = 0
	scrub_turns = 0

func _cooking_action() -> String:
	if hand!="":
		return ""
	if prep_ball:
		return "knead" if prep_ball.folds < PrepDough.FOLDS else "stretch"
	var slot := _aimed_grill_slot()
	if slot and slot.bread and not slot.flipping and not slot.ruined and not slot.cooked(READY):
		return "flip"
	if _tag()=="sink" and dishwash.needs_scrub():
		return "wash"
	return ""

func _physics_process(dt: float) -> void:
	if paused and not network.active:
		return
	network.tick(dt)
	_tick_claims(dt)
	for dough in get_tree().get_nodes_in_group("working_dough"):
		dough.advance(dt)
	if not network.is_guest():
		dishwash.advance(dt)
	tip_left = maxf(0,tip_left-dt)
	if service and not network.is_guest():
		var was_over := _summary_active()
		service.tick(dt)
		if _summary_active() != was_over:
			save_now = true
	elif service and network.is_guest():
		service.advance_till_visuals(dt)
	_autosave(dt)
	if _summary_active():
		if computer_os.visible:
			_close_computer()
		jump_requested = false
		_end_drag()
		_sync_pos_ui()
		_move_player(dt,Vector2.ZERO,false)
		_set_bob(Vector2.ZERO,0.0)
		_show_summary()
		_update_hud()
		audio.tick(dt)
		notice_time = maxf(0,notice_time-dt)
		return
	elif summary_panel.visible:
		summary_panel.hide()
		if not paused and not _pos_active() and not computer_os.visible:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_pos_ui()
	if not network.is_guest() and (not service or (service.opened_today and not service.past_closing())):
		art.daylight.advance(dt)
	var axis := Vector2.ZERO
	if not paused and not computer_os.visible and not _pos_active():
		axis = Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))).normalized()
	if _pos_active() or computer_os.visible:
		jump_requested = false
	var sprinting := not paused and not computer_os.visible and not _pos_active() and hand not in SUPPLY_ITEMS and Input.is_physical_key_pressed(KEY_SHIFT)
	_move_player(dt,axis,sprinting)
	_update_bob(dt,sprinting)
	var query := PhysicsRayQueryParameters3D.create(cam.global_position,cam.global_position-cam.global_basis.z*REACH,1,[player.get_rid()])
	hit = get_world_3d().direct_space_state.intersect_ray(query)
	if network.is_guest() and pending!="" and pending!="place":
		network.send_action(pending)
		pending = ""
	if not network.is_guest():
		for slot in grill_slots:
			slot.advance(dt,READY,BURN)
	if pending != "":
		var action := pending
		pending = ""
		_act(action)
	_sync_pos_ui()
	if ghost:
		ghost.visible = _can_place(true)
		if ghost.visible:
			ghost.global_position = _drop_point(true)
			ghost.rotation.y = angle
	var slot := _aimed_grill_slot()
	spatula.visible = hand=="" and slot!=null and not slot.flipping
	if spatula.visible:
		spatula.global_transform = GrillSlot.spatula_rest(cam.global_transform)
	notice_time = maxf(0,notice_time-dt)
	audio.tick(dt)
	_update_hud()
	if computer_os.visible:
		computer_os.update_display(service,art.daylight.clock_text())

func _move_player(dt: float, axis: Vector2, wants_sprint: bool) -> void:
	var direction := player.basis * Vector3(axis.x,0.0,axis.y)
	var speed := CRATE_WALK_SPEED if hand in SUPPLY_ITEMS else (SPRINT_SPEED if wants_sprint else WALK_SPEED)
	var vertical := player.velocity.y - GRAVITY * dt
	if jump_requested and player.is_on_floor():
		vertical = JUMP_SPEED
	jump_requested = false
	player.velocity = Vector3(direction.x*speed,vertical,direction.z*speed)
	var before := player.position
	player.move_and_slide()
	var traffic = art.street.props
	if before.z <= Layout.MAIN_KERB_Z + 0.001 and player.position.z > Layout.MAIN_KERB_Z and traffic.crossing_busy(traffic.MAIN):
		player.position.z = Layout.MAIN_KERB_Z
	elif before.z >= Layout.MAIN_FAR - 0.001 and player.position.z < Layout.MAIN_FAR and traffic.crossing_busy(traffic.MAIN):
		player.position.z = Layout.MAIN_FAR
	if before.x <= Layout.SIDE_KERB_X + 0.001 and player.position.x > Layout.SIDE_KERB_X and traffic.crossing_busy(traffic.SIDE):
		player.position.x = Layout.SIDE_KERB_X
	elif before.x >= Layout.SIDE_FAR - 0.001 and player.position.x < Layout.SIDE_FAR and traffic.crossing_busy(traffic.SIDE):
		player.position.x = Layout.SIDE_FAR
	player.position.x = clampf(player.position.x,Layout.PLAYER_X_MIN,Layout.PLAYER_X_MAX)
	player.position.z = clampf(player.position.z,Layout.PLAYER_Z_MIN,Layout.PLAYER_Z_MAX)

func _update_bob(dt: float, sprinting: bool) -> void:
	if not view_bob or placing or drag_action!="" or paused or computer_os.visible or _pos_active():
		_set_bob(Vector2.ZERO,0.0)
		return
	var velocity := player.get_real_velocity()
	var speed := Vector2(velocity.x,velocity.z).length() if player.is_on_floor() else 0.0
	bob_phase = fposmod(bob_phase + speed * 2.4 * dt,TAU)
	var amount := clampf(speed/WALK_SPEED,0.0,1.0) * (1.35 if sprinting else 1.0)
	if hand in SUPPLY_ITEMS:
		amount *= 0.55
	var sway := sin(bob_phase) * amount
	var offset := Vector2(0.014*sway,0.015*cos(bob_phase*2.0)*amount)
	var blend := 1.0-exp(-15.0*dt)
	_set_bob(bob_offset.lerp(offset,blend),lerpf(cam.rotation.z,0.009*sway,blend))

func _set_bob(offset: Vector2, roll: float) -> void:
	bob_offset = offset
	cam.position = Vector3(offset.x,EYE_OFFSET+offset.y,0.0)
	cam.rotation.z = roll

func avatar_view() -> Transform3D:
	return Transform3D(player.global_basis * Basis(Vector3.RIGHT,cam.rotation.x),
		player.to_global(Vector3(0.0,EYE_OFFSET,0.0)))

func _autosave(dt: float) -> void:
	if not business or mirrored:
		return
	autosave_left -= dt
	if save_now or autosave_left <= 0.0:
		save_business()

func _mark_work(key: int) -> void:
	if service and actor.station > 0:
		claims[key] = {"station":actor.station, "left":CLAIM_SECONDS}
		_show_claims()

func _clear_claim(key: int) -> void:
	if claims.erase(key):
		_show_claims()

func _tick_claims(dt: float) -> void:
	if claims.is_empty():
		return
	for key in claims.keys():
		claims[key].left -= dt
		if claims[key].left <= 0.0:
			claims.erase(key)
	if claims.size() != claim_badges.size():
		_show_claims()

func release_claims(station: int) -> void:
	for key in claims.keys():
		if claims[key].station == station:
			claims.erase(key)
	_show_claims()

func _show_claims() -> void:
	for key in claim_badges.keys():
		if not claims.has(key) or not is_instance_valid(claim_badges[key]):
			if is_instance_valid(claim_badges[key]):
				claim_badges[key].queue_free()
			claim_badges.erase(key)
	for key in claims:
		var badge: Label3D = claim_badges.get(key)
		if not badge:
			var parent: Node3D = stations.grill if key < 0 else find_dish(key)
			if not parent:
				continue
			var at := Vector3(0,0.23,0)
			if key < 0:
				at = GRILL_SPOTS[-key-1] + Vector3(0,0.08,-0.26)
			badge = art.sign_text(parent,at,"",0.0025,Color("fff1d6"))
			badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			badge.shaded = false
			badge.outline_size = 18
			claim_badges[key] = badge
		var station: int = claims[key].station
		badge.text = str(station)
		badge.outline_modulate = Color(network.APRONS[station-1])

func _act(action: String) -> void:
	save_now = true
	if action=="place":
		if hand!="":
			_set_place(not placing)
		else:
			_tell("手上没有物品")
	elif action=="use":
		_use()
	elif prep_ball and hand=="":
		if action=="lift_dough" and prep_ball.remaining<=0.0:
			var folds := prep_ball.folds
			_clear_claim(hit.collider.get_meta("id"))
			hit.collider.remove_from_group("dishes")
			hit.collider.queue_free()
			_set_hand("mix",folds)
		elif action=="knead" and prep_ball.remaining<=0.0 and prep_ball.folds < PrepDough.FOLDS:
			prep_ball.knead()
			_mark_work(hit.collider.get_meta("id"))
		elif action=="stretch" and prep_ball.folds==PrepDough.FOLDS and prep_ball.remaining<=0.0:
			_clear_claim(hit.collider.get_meta("id"))
			_stretch()
	elif action=="flip" and _cooking_action()=="flip":
		_aimed_grill_slot().flip(actor.view.global_transform)
		_mark_work(-grill_index(hit)-1)
	elif action=="wash" and _tag()=="sink" and hand=="" and dishwash.needs_scrub() and dishwash.remaining<=0.0:
		dishwash.scrub()
	elif action=="wash_all" and _tag()=="sink" and hand=="" and dishwash.needs_scrub():
		dishwash.scrub_complete()

func staff_interact(worker, target: StaticBody3D, action: String) -> void:
	var previous = actor
	actor = worker
	actor.hit = {"collider":target}
	_act(action)
	actor.hit = {}
	actor = previous

# ---- kitchen computer (local input and host session) ----

func _request_computer() -> void:
	if not service.open_computer(actor.station):
		_tell(service.computer_prompt())
		return
	if actor == local_worker:
		_show_computer(service.computer_session)
	else:
		network.computer_opened.rpc_id(actor.peer, service.computer_session)

func _show_computer(session: int) -> void:
	computer_session = session
	if paused or _summary_active():
		_close_computer()
		return
	pending = ""
	jump_requested = false
	_end_drag()
	_set_bob(Vector2.ZERO,0.0)
	computer_os.open_desktop()
	computer_os.update_display(service,art.daylight.clock_text())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_computer() -> void:
	_computer_command("close","",0)
	computer_os.hide()
	computer_session = 0
	if not paused and not _summary_active() and not _pos_active():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _computer_command(action: String, key: String, value: int) -> void:
	if computer_session == 0:
		return
	if network.is_guest():
		network.computer_click.rpc_id(1,computer_session,action,key,value)
	else:
		var message := run_computer_action(local_worker.station,computer_session,action,key,value)
		computer_os.report(message)
		computer_os.update_display(service,art.daylight.clock_text())

func run_computer_action(station: int, session: int, action: String, key: String, value: int) -> String:
	if not service or network.is_guest():
		return ""
	var message := service.computer_action(station,session,action,key,value)
	save_now = true
	network.sync_now()
	return message

func _tag() -> String:
	return "" if hit.is_empty() or not is_instance_valid(hit.collider) or hit.collider.is_queued_for_deletion() else str(hit.collider.get_meta("tag",""))

func grill_index(picked: Dictionary) -> int:
	if picked.is_empty() or not is_instance_valid(picked.collider) or picked.collider!=stations.grill or picked.normal.y<0.8:
		return -1
	var grill: Node3D = stations.grill
	var local := grill.to_local(picked.position)
	var nearest := 0
	var distance := INF
	for i in range(GRILL_SPOTS.size()):
		var offset: Vector3 = GRILL_SPOTS[i] - local
		var gap := offset.length_squared()
		if gap < distance:
			nearest = i
			distance = gap
	return nearest

func _aimed_grill_slot() -> GrillSlot:
	var index := grill_index(hit)
	return grill_slots[index] if index >= 0 else null

func grill_point(index: int) -> Vector3:
	return stations.grill.to_global(GRILL_SPOTS[index])

func _tell(message: String) -> void:
	if actor != local_worker:
		network.tell_worker(actor,message)
		return
	notice = message
	notice_time = 2.4

func announce(message: String) -> void:
	notice = message
	notice_time = 3.2
	network.tell_everyone(message)

func _dish(parent: Node3D, meal: bool, plated := true) -> Node3D:
	var dish := Node3D.new()
	dish.name = "Dish"
	parent.add_child(dish)
	if plated:
		art.plate(dish)
	if meal:
		var food := art.roti(dish,true)
		food.name = "Food"
		food.position.y = 0.019 if plated else 0.0
		food.get_child(0).material_override.set_shader_parameter("toast",1.0)
	return dish

func item_model(parent: Node3D, item: String, folds := 0) -> Node3D:
	if item=="mix":
		var holder := Node3D.new()
		parent.add_child(holder)
		var dough := PrepDough.new()
		dough.folds = folds
		dough.name = "Dough"
		holder.add_child(dough)
		return holder
	if item=="raw":
		return art.roti(parent)
	if item in SUPPLY_ITEMS:
		var crate: Node3D = art.crate(parent)
		if item != "crate":
			var label_color := Color("f3cb80") if item == "premade" else Color("b9e8db")
			art.sign_text(crate,Vector3(0,0.21,0.203),"DOH SIAP" if item == "premade" else "PINGGAN",0.0012,label_color)
		return crate
	if item=="dirty":
		return dishwash.dirty_plate(parent)
	return _dish(parent,item!="plate",item!="cooked")

func _set_hand(item: String, folds := 0, stock := 0) -> void:
	_set_place(false)
	hand = item
	actor.dough_folds = folds
	actor.stock = stock if item in SUPPLY_ITEMS else 0
	if actor != local_worker:
		return
	notice_time = 0.0
	if carry_model:
		carry_model.queue_free()
		carry_model = null
	if hand=="":
		return
	carry_model = item_model(cam,hand,folds)
	carry_model.position = Vector3(0.24,-0.24,-0.55)
	carry_model.rotation.x = 0.15
	if hand in SUPPLY_ITEMS:
		carry_model.position = Vector3(0.0,-0.47,-0.62)
		carry_model.rotation.x = 0.05
	if hand=="raw":
		carry_model.scale = Vector3(0.56,1.28,0.66)
		var stretch := carry_model.create_tween().set_parallel(true)
		stretch.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		stretch.tween_property(carry_model,"scale",Vector3.ONE,0.32)
		stretch.tween_property(carry_model,"rotation:y",PI*0.50,0.32)

func _set_place(on: bool) -> void:
	placing = on
	if actor != local_worker:
		return
	if ghost:
		ghost.queue_free()
		ghost = null
	if carry_model:
		carry_model.visible = not on
	if on:
		ghost = item_model(self,hand,actor.dough_folds)
		ghost.visible = false

func _drop_point(free: bool) -> Vector3:
	var target: Node3D = hit.collider
	var size: Vector3 = target.get_meta("size")
	var p: Vector3 = target.to_local(hit.position)
	p.y = size.y*0.5+0.003
	if free or _tag() in ["counter","ground"]:
		p.x = clampf(p.x,-size.x*0.5+0.25,size.x*0.5-0.25)
		p.z = clampf(p.z,-size.z*0.5+0.25,size.z*0.5-0.25)
	else:
		p.x = -0.38 if p.x<0.0 else 0.38
		p.z = 0.10
	return target.to_global(p)

func _can_place(free: bool) -> bool:
	var tag := _tag()
	if tag not in ["table","counter","ground"]:
		return false
	if tag=="ground" and hand not in SUPPLY_ITEMS:
		return false
	if (free or tag in ["counter","ground"]) and hit.normal.y < 0.8:
		return false
	if tag=="table" and (hand in SUPPLY_ITEMS or hand in ["mix","raw","dirty"]):
		return false
	if tag=="table" and hit.collider.get_meta("locked",false) and hand not in ["meal","cooked"]:
		return false
	var p := _drop_point(free)
	for prop in get_tree().get_nodes_in_group("counter_props"):
		var rel: Vector3 = prop.to_local(p)
		var half: Vector3 = prop.get_meta("size") * 0.5
		if Vector2(maxf(absf(rel.x)-half.x,0),maxf(absf(rel.z)-half.z,0)).length()<0.24:
			return false
	for dish in get_tree().get_nodes_in_group("dishes"):
		var gap: float = 0.62 if hand in SUPPLY_ITEMS or dish.get_meta("item") in SUPPLY_ITEMS else 0.48
		if Vector2(dish.global_position.x-p.x,dish.global_position.z-p.z).length()<gap and absf(dish.global_position.y-p.y)<0.6:
			return false
	return true

func _place() -> void:
	if not _can_place(placing):
		_tell("这里放不下")
		return
	var meal := hand in ["meal","cooked"]
	var table_number := int(hit.collider.get_meta("table_number",0)) if _tag()=="table" else 0
	if service and table_number and service.table_locked(table_number):
		_tell(service.refuse_meal_reason(table_number))
		return
	if service and meal and table_number and not carried_served:
		if _waiting_table(table_number)==null:
			_tell(service.refuse_meal_reason(table_number))
			return
		# Even bare pickups leave a real plate for the first washing lesson.
		if service.day == 1 and hand == "cooked":
			if not service.take_plate():
				_tell("教学送餐需要净盘 · 请先洗盘或取盘")
				return
			hand = "meal"
	var at := _drop_point(placing)
	var body := spawn_dish(at+Vector3.UP*_item_lift(hand),hand,next_dish_id,actor.dough_folds,actor.stock)
	if hand == "mix":
		_mark_work(next_dish_id)
	next_dish_id += 1
	body.rotation.y = angle if placing else 0.0
	if meal and table_number and not carried_served:
		delivered += 1
		carried_served = true
		if service:
			service.accept_meal(table_number,body)
			_tell("%02d 桌已上餐" % table_number)
		else:
			_tell("已出餐")
	body.set_meta("served",carried_served)
	carried_served = false
	_set_hand("")

func _waiting_table(table_number: int):
	for g in service.guests:
		if g.table == table_number and g.stage == Diner.Stage.COOKING:
			return g
	return null

func spawn_dish(pos: Vector3,item: String,id: int,folds := 0,stock := 0) -> StaticBody3D:
	var size := Vector3(0.46,0.085,0.46)
	if item=="mix":
		size = Vector3(0.34,0.15,0.34)
	elif item in SUPPLY_ITEMS:
		size = Vector3(0.50,0.32,0.38)
	var body := art.surface(self,pos,size,"dough" if item=="mix" else "dish")
	body.set_meta("id",id)
	body.set_meta("item",item)
	body.set_meta("stock",stock)
	body.set_meta("served",false)
	body.add_to_group("dishes")
	var model := item_model(body,item,folds)
	model.name = "Item"
	model.position.y = -_item_lift(item)
	if item=="mix":
		model.get_node("Dough").add_to_group("working_dough")
	return body

func _item_lift(item: String) -> float:
	return ITEM_LIFT.crate if item in SUPPLY_ITEMS else 0.045

func drop_supply(spot: Vector3, item: String, stock: int) -> void:
	var body := spawn_dish(spot+Vector3.UP*_item_lift(item),item,next_dish_id,0,stock)
	body.rotation.y = 0.12*sin(spot.x*3.0+spot.z)
	next_dish_id += 1
	save_now = true

func find_dish(id: int) -> StaticBody3D:
	for d in get_tree().get_nodes_in_group("dishes"):
		if int(d.get_meta("id"))==id:
			return d
	return null

func finish_meal(id: int) -> void:
	var dish := find_dish(id)
	if not dish:
		return
	dish.set_meta("eating",false)
	if dish.get_meta("item")=="meal":
		dish.set_meta("item","dirty")
		dish.set_meta("served",false)
		var old := dish.get_node_or_null("Item")
		if old:
			old.name = "OldItem"
			old.queue_free()
		var model := item_model(dish,"dirty")
		model.name = "Item"
		model.position.y = -ITEM_LIFT.get("dirty",0.045)
	else:
		dish.remove_from_group("dishes")
		dish.queue_free()

func table_dishes(number: int) -> Array:
	var found := []
	var table: Node3D = tables.get(number)
	if not table:
		return found
	for d in get_tree().get_nodes_in_group("dishes"):
		var rel: Vector3 = table.to_local(d.global_position)
		if absf(rel.x)<=0.72 and absf(rel.z)<=0.50 and rel.y>0.0 and rel.y<0.7:
			found.append(d)
	return found

func _workers() -> Array:
	return [local_worker] + network.stations

func has_food_or_stock() -> bool:
	for slot in grill_slots:
		if slot.bread and not slot.ruined:
			return true
	for w in _workers():
		if w.hand in ["mix","raw","cooked","meal","crate","premade"]:
			return true
	for d in get_tree().get_nodes_in_group("dishes"):
		if d.get_meta("item") in ["mix","raw","cooked","meal","crate","premade"] and not d.get_meta("eating",false):
			return true
	return false

func crate_portions() -> int:
	var total := 0
	for w in _workers():
		if w.hand in ["crate","premade"]:
			total += w.stock
	for d in get_tree().get_nodes_in_group("dishes"):
		if d.get_meta("item") in ["crate","premade"]:
			total += int(d.get_meta("stock"))
	return total

func leftover_food() -> int:
	var count := 0
	for slot in grill_slots:
		if slot.bread and not slot.ruined:
			count += 1
	for w in _workers():
		if w.hand in ["mix","raw","cooked","meal"]:
			count += 1
	for d in get_tree().get_nodes_in_group("dishes"):
		if d.get_meta("item") in ["mix","raw","cooked","meal"] and not d.get_meta("eating",false):
			count += 1
	return count

func show_bowl(stock: int) -> void:
	for i in range(stations.bowl_balls.size()):
		stations.bowl_balls[i].visible = i < stock

func show_stack(count: int) -> void:
	dishwash.show_stack(count)

func dirty_plate_count() -> int:
	var count := dishwash.queued
	if service and service.staff.worker.hand == "dirty":
		count += 1
	if dishwash.has_plate and dishwash.scrubs < Dishwash.SCRUBS:
		count += 1
	for w in _workers():
		if w.hand == "dirty":
			count += 1
	for d in get_tree().get_nodes_in_group("dishes"):
		if d.get_meta("item") == "dirty":
			count += 1
	return count

var carried_served: bool:
	get: return actor.carried_served
	set(value): actor.carried_served = value

func _stretch() -> void:
	var body: Node = hit.collider
	body.remove_from_group("dishes")
	body.queue_free()
	_set_hand("raw")

func _tutorial(action: String) -> String:
	if action=="" or paused:
		tip_key = ""
		return ""
	var key := action if action=="placement" else action + ("_mouse" if gestures else "_key")
	if key!=tip_key:
		tip_key = key
		tip_left = 0.0
		if not tips.has_section_key("shown",key):
			tips.set_value("shown",key,true)
			if tips_file!="":
				tips.save(tips_file)
			tip_left = 4.0
	if tip_left<=0.0:
		return ""
	match action:
		"knead": return "左键上推拉回松手 ×3" if gestures else "按 E 揉面 ×3"
		"stretch": return "左键横划甩饼 →" if gestures else "按 E 甩饼"
		"flip": return "左键上划翻面 ↑" if gestures else "按 E 翻面"
		"wash": return "左键左右擦洗 ×3" if gestures else "按 E 擦洗 ×3"
		"placement": return "R 旋转 · 左键放 · F 取消"
	return ""

func _use() -> void:
	if placing:
		_place()
		return
	match _tag():
		"guest":
			if service:
				_tell(service.take_order(service.guest_by_uid(int(hit.collider.get_meta("guest")))))
		"ticket":
			if service:
				_tell(service.read_ticket())
		"till":
			if service:
				var res: Dictionary = service.start_sale(actor.station, actor.view.global_position)
				var msg := str(res.get("message", ""))
				if msg != "":
					_tell(msg)
				if res.get("ok", false):
					network.sync_now()
		"qr_stand":
			if service:
				var res: Dictionary = service.start_sale(actor.station, actor.view.global_position)
				if res.get("ok", false) and str(service.active_sale.get("method", "")) == "ewallet":
					res = service.scan_qr(actor.station)
				var msg := str(res.get("message", ""))
				if msg != "":
					_tell(msg)
				network.sync_now()
		"computer":
			if service and hand=="":
				_request_computer()
		"sign":
			if service:
				var was_open := service.open
				var message := service.toggle_sign()
				if service.open != was_open:
					announce(message)
				elif message!="":
					_tell(message)
		"bowl":
			if hand in ["crate","premade"] and service:
				var message := service.pour_crate(actor.stock,hand=="premade")
				_set_hand("")
				_tell(message)
			elif hand=="":
				if service and not service.take_portion():
					_tell("碗空 · 电脑订货或搬箱倒入")
					return
				portions += 1
				var folds := 0
				if service and service.premade_stock > 0:
					service.premade_stock -= 1
					folds = PrepDough.FOLDS
				_set_hand("mix",folds)
		"counter", "ground":
			if hand!="":
				_place()
		"grill":
			var slot := _aimed_grill_slot()
			if not slot or slot.flipping:
				return
			if not slot.bread and hand=="raw":
				slot.put(art.roti(stations.grill))
				_mark_work(-grill_index(hit)-1)
				_set_hand("")
			elif slot.ruined:
				lost += 1
				slot.clear()
				_clear_claim(-grill_index(hit)-1)
				_tell("焦饼已丢")
			elif slot.bread and hand in ["","plate"]:
				if slot.cooked(READY):
					slot.clear()
					_clear_claim(-grill_index(hit)-1)
					carried_served = false
					_set_hand("meal" if hand=="plate" else "cooked")
					_tell("")
				elif hand=="plate":
					_tell("未熟")
			elif slot.bread and hand=="dirty":
				_tell("脏盘需先去水槽洗")
			elif slot.bread and hand=="raw":
				_tell("该位有饼")
		"stack":
			if hand=="plates" and service:
				var message := service.add_plate_delivery(actor.stock)
				_set_hand("")
				_tell(message)
			elif hand=="":
				if service and not service.take_plate():
					_tell("盘叠空 · 去水槽洗盘")
					return
				carried_served = false
				_set_hand("plate")
			elif hand=="plate":
				if service:
					service.return_plate()
				_set_hand("")
			elif hand=="cooked":
				if service and not service.take_plate():
					_tell("盘叠空 · 去水槽洗盘")
					return
				_set_hand("meal")
			elif hand=="dirty":
				_tell("脏盘需先去水槽洗")
		"sink", "tub", "rack":
			if hand=="dirty" and _tag()!="rack":
				if dishwash.put_plate():
					_set_hand("")
				else:
					_tell("脏盘筐满")
			elif hand=="" and (_tag()=="rack" or (_tag()=="sink" and not dishwash.has_plate)):
				if dishwash.take_plate():
					carried_served = false
					_set_hand("plate")
			elif hand=="plate":
				_tell("去盘叠按 E 还盘")
		"table":
			if hand in ["plate","meal","cooked"]:
				_place()
			elif hand=="" and service:
				var g = service.guest_at_table(int(hit.collider.get_meta("table_number")))
				if g:
					_tell(service.take_order(g))
		"dish":
			if hand in ["","cooked","plate","dirty"]:
				var body: StaticBody3D = hit.collider
				if body.is_queued_for_deletion():
					return
				if body.get_meta("eating",false):
					_tell("用餐中")
					return
				var item: String = body.get_meta("item")
				if (hand=="cooked" and item=="dirty") or (hand=="dirty" and item=="cooked"):
					_tell("脏盘需先去水槽洗")
					return
				if hand=="cooked" and item=="plate":
					_set_hand("meal")
				elif hand=="plate" and item=="cooked":
					carried_served = body.get_meta("served")
					_set_hand("meal")
				elif hand=="":
					carried_served = body.get_meta("served")
					_set_hand(item,0,int(body.get_meta("stock")))
				else:
					return
				body.remove_from_group("dishes")
				body.queue_free()

func _short_objective() -> String:
	if not service or service.closed or service.bankrupt:
		return ""
	if service.day == 1 and service.opened_today:
		if not service.open and service.spawned < Service.TUTORIAL_GUESTS and service.guests.is_empty():
			return "翻 BUKA 继续 (%d/%d)" % [service.paid_today, Service.TUTORIAL_GUESTS]
		if service.clipped_orders.size() >= 2:
			return "2张夹单 · 空位双煎"
		if dishwash.washed == 0 and service._paying_guest() == null:
			if dishwash.has_plate:
				return "水槽擦洗脏盘"
			if dirty_plate_count() > 0:
				return "收脏盘 → 水槽洗"
	var urgent = null
	var rank := {Diner.Stage.PAYMENT:0, Diner.Stage.GREETING:1, Diner.Stage.HEARD:1, Diner.Stage.CARRY_NOTE:2, Diner.Stage.COOKING:3, Diner.Stage.QUEUE:4}
	for g in service.guests:
		if rank.has(g.stage) and (urgent == null or rank[g.stage] < rank[urgent.stage] or (rank[g.stage] == rank[urgent.stage] and g.number < urgent.number)):
			urgent = g
	if urgent:
		match urgent.stage:
			Diner.Stage.PAYMENT:
				return "BAYAR 收银 (%d)" % maxi(1, service.waiting_at_till_count())
			Diner.Stage.GREETING:
				return "%02d桌 · E 听单" % urgent.table
			Diner.Stage.HEARD:
				return "%02d桌 · E 记单" % urgent.table
			Diner.Stage.CARRY_NOTE:
				return "PESANAN 单夹 · E 夹单"
			Diner.Stage.COOKING:
				return "做 roti → %02d桌" % urgent.table
			Diner.Stage.QUEUE:
				return "收脏盘空桌" if service.free_table() == 0 else "客进门"
	var crates: int = crate_portions()
	if service.bowl_stock <= 0 and crates <= 0:
		if service.delivery.in_transit() > 0:
			var eta: int = service.delivery.eta()
			return "等货车 · %ds" % eta if eta > 0 else "后门卸货"
		return "电脑订面料箱 (RM %.2f)" % (Service.CRATE_PRICE_SEN / 100.0)
	if crates > 0 and service.bowl_stock <= 0:
		return "后门搬箱 → 倒面料碗"
	if not service.opened_today:
		return "门口翻 BUKA 开门"
	return "BUKA · 等客" if service.open else "TUTUP"

func _till_crosshair_prompt() -> String:
	if not service:
		return ""
	var waiting: int = service.waiting_at_till_count()
	var st := local_station()
	if not service.at_register(cam.global_position):
		return "BAYAR · 绕内侧 (%d)" % waiting if waiting > 0 else "BAYAR · 绕内侧"
	if service.is_till_busy_for(st):
		return "收银中 · %s" % service.sale_owner_label(service.sale_owner_station())
	if service.is_sale_active() and service.sale_owner_station() == st:
		return "BAYAR · #%03d" % int(service.active_sale.ticket_no)
	var g = service._paying_guest()
	if g:
		var plan: Dictionary = service.payment_plan_for(g)
		var tag := "QR " if plan.method == "ewallet" else ""
		return "E BAYAR · %sRM %.2f · 排队 %d" % [tag, plan.total_sen / 100.0, waiting]
	var coming: int = service.till_queue().size()
	return "BAYAR · 走来 %d" % coming if coming > 0 else "BAYAR"

func _qr_crosshair_prompt() -> String:
	if not service:
		return ""
	if not service.at_register(cam.global_position):
		return "QR · 绕内侧"
	if service.is_till_busy_for(local_station()):
		return "收银中"
	var g = service._paying_guest()
	if g == null:
		return "DuitNow QR"
	var plan: Dictionary = service.payment_plan_for(g)
	if plan.method == "ewallet":
		return "E 扫码 QR · RM %.2f" % (plan.total_sen / 100.0)
	return "现金 · E 开 BAYAR"

func _update_hud() -> void:
	var hud_hidden: bool = paused or _summary_active() or _pos_active() or computer_os.visible
	hud_root.visible = not hud_hidden
	var slot := _aimed_grill_slot()
	var using_spatula := spatula.visible or (hand=="" and slot!=null and slot.flipping)
	var held_text: String = "锅铲" if using_spatula else str(ITEM_NAMES[hand])
	if hand in SUPPLY_ITEMS:
		held_text = "%s×%d" % [ITEM_NAMES[hand], actor.stock]

	var status_parts := PackedStringArray()
	if held_text != "":
		status_parts.append(held_text)
	if service:
		var sign_word := "BUKA" if service.open else "TUTUP"
		var waiting_till: int = service.waiting_at_till_count()
		goal.text = "%s · 第%d天 · %s · RM %.2f" % [art.daylight.clock_text(), service.day, sign_word, service.wallet_sen / 100.0]
		if waiting_till > 0:
			goal.text += " · BAYAR %d" % waiting_till
		status_parts.append("碗 %d" % service.bowl_stock)
		status_parts.append("盘 %d" % service.plate_stock)
		if waiting_till > 0:
			status_parts.append("排队 %d" % waiting_till)
		if service.day == 1:
			var obj := _short_objective()
			if obj != "":
				objective_label.visible = true
				objective_label.text = "▸ 目标 [Tab]" if objective_collapsed else "▾ %s  [Tab]" % obj
			else:
				objective_label.visible = false
		else:
			objective_label.visible = false
	else:
		goal.text = "%s · 练习 · 出餐 %d" % [art.daylight.clock_text(), delivered]
		objective_label.visible = false

	var action := ""
	match _tag():
		"guest":
			if service:
				var g = service.guest_by_uid(int(hit.collider.get_meta("guest")))
				if g:
					match g.stage:
						Diner.Stage.GREETING: action = "E 听单 · %02d桌" % g.table
						Diner.Stage.HEARD: action = "E 记单 · %02d桌" % g.table
						Diner.Stage.QUEUE: action = "等位 · 清空桌"
		"ticket":
			action = "E 夹单 · PESANAN" if service and service.notes_to_clip() else "E 看单 · PESANAN"
		"till":
			action = _till_crosshair_prompt()
		"qr_stand":
			action = _qr_crosshair_prompt()
		"computer":
			if service and hand=="":
				action = "电脑使用中" if service.computer_owner != 0 else "E 电脑"
		"sign":
			if service:
				action = "E 翻 TUTUP" if service.open else "E 翻 BUKA"
		"bowl":
			if hand in ["crate","premade"]:
				action = "E 倒入 +%d" % actor.stock
			elif hand=="":
				if not service:
					action = "E 取面"
				elif service.bowl_stock>0:
					action = "E 取成品 · %d" % service.premade_stock if service.premade_stock else "E 取面 · %d" % service.bowl_stock
				else:
					action = "碗空 · 电脑订货"
		"counter": action = "E 放下" if hand!="" else ""
		"ground": action = "E 放下" if hand in SUPPLY_ITEMS else ""
		"dough":
			if prep_ball:
				if prep_ball.folds < PrepDough.FOLDS:
					action = "%s %d/%d" % ["↑↓ 揉" if gestures else "E 揉", prep_ball.folds, PrepDough.FOLDS]
				else:
					action = "→ 甩饼" if gestures else "E 甩饼"
				if hand=="":
					action += " · Q拿"
		"stack":
			if hand=="plates":
				action = "E 补盘 +%d" % actor.stock
			elif hand=="dirty":
				action = "脏盘 → 水槽"
			elif hand=="plate":
				action = "E 还盘"
			elif hand in ["","cooked"]:
				var verb := "E 拿盘" if hand=="" else "E 装盘"
				if not service:
					action = verb
				elif service.plate_stock>0:
					action = "%s (%d)" % [verb, service.plate_stock]
				else:
					action = "无盘 · 去水槽洗"
		"sink", "tub", "rack":
			if hand=="plate":
				action = "去盘叠还盘"
			elif hand=="dirty" and _tag()!="rack":
				action = "E 放脏盘 %d/6" % dishwash.queued if dishwash.can_drop() else "脏盘筐满"
			elif _tag()=="rack":
				action = "E 取净盘 %d/6" % dishwash.racked if hand=="" and dishwash.racked else "沥水架 %d/6" % dishwash.racked
			elif _tag()=="tub":
				action = "脏盘筐 %d/6" % dishwash.queued
			elif dishwash.needs_scrub():
				var shown := mini(Dishwash.SCRUBS, dishwash.scrubs + scrub_turns) if drag_action=="wash" else dishwash.scrubs
				action = "%s %d/3" % ["↔ 擦" if gestures else "E 擦", shown]
				if dishwash.queued > 0:
					action += " · 筐%d" % dishwash.queued
			elif dishwash.remaining > 0.0:
				action = "冲洗…"
			elif dishwash.has_plate:
				action = "架满 · 先取盘"
			elif dishwash.racked and hand=="":
				action = "E 取净盘 %d/6" % dishwash.racked
			else:
				action = "水槽"
		"dish":
			var target: Node = hit.collider
			var item: String = target.get_meta("item")
			if target.get_meta("eating",false):
				action = "用餐中"
			elif hand=="" and item in SUPPLY_ITEMS:
				action = "E 搬%s ×%d" % [ITEM_NAMES[item],int(target.get_meta("stock"))]
			elif hand=="":
				action = "E 拿" + ITEM_NAMES[item]
			elif (hand=="cooked" and item=="plate") or (hand=="plate" and item=="cooked"):
				action = "E 装盘"
			elif (hand=="cooked" and item=="dirty") or (hand=="dirty" and item=="cooked"):
				action = "脏盘 → 水槽"
		"table":
			if hit.collider.get_meta("locked",false):
				action = "雨棚未开放"
			elif hand in ["meal","cooked"]:
				action = "E 上餐 · %02d桌" % int(hit.collider.get_meta("table_number",0))
			elif hand=="plate":
				action = "E 放下"
			elif hand=="" and service:
				var tg = service.guest_at_table(int(hit.collider.get_meta("table_number",0)))
				if tg and tg.stage == Diner.Stage.GREETING:
					action = "E 听单 · %02d桌" % tg.table
				elif tg and tg.stage == Diner.Stage.HEARD:
					action = "E 记单 · %02d桌" % tg.table
		"grill":
			action = _grill_prompt(slot)

	meter.visible = slot!=null and slot.bread!=null
	if meter.visible:
		var percent := int(clampf(slot.heat[slot.face]/READY,0,1)*100)
		var other := int(clampf(slot.heat[1-slot.face]/READY,0,1)*100)
		status_parts.append("焦!" if slot.ruined else "火 %d%%/%d%%" % [percent, other])
		meter.value = percent
		if slot.ruined or slot.heat[slot.face] >= BURN - 2.5:
			meter_fill.bg_color = Color("e04c3e")
		elif slot.cooked(READY):
			meter_fill.bg_color = Color("57d176")
		else:
			meter_fill.bg_color = Color("e5b552")
	if placing:
		action = "R 旋转 · 左键放 · F 取消"
	if network.active:
		if network.is_guest():
			status_parts.append("#%d" % network.my_station if network.my_station else "连接中")
		else:
			status_parts.append("%d/%d人" % [network.online_count() + 1, network.MAX_FRIENDS + 1])
	status.text = " · ".join(status_parts)

	var tutorial := _tutorial("placement" if placing else _cooking_action())
	prompt.text = tutorial if tutorial!="" else action
	var show_notice: bool = notice_time > 0.0 and notice != "" and not paused and not _pos_active() and not computer_os.visible
	notice_label.visible = show_notice
	notice_label.text = notice if show_notice else ""

func _grill_prompt(slot: GrillSlot) -> String:
	if not slot:
		return ""
	if not slot.bread:
		return "E 下锅" if hand=="raw" else ""
	if slot.flipping:
		return "翻面…"
	if slot.ruined:
		return "E 丢焦饼"
	match hand:
		"":
			if slot.cooked(READY):
				return "✓ E 拿熟饼"
			return "↑ 翻面" if gestures else "E 翻面"
		"plate": return "✓ E 装盘" if slot.cooked(READY) else "未熟"
		"dirty": return "脏盘 → 水槽"
		"raw": return "换空位"
	return ""

# ---- closing count ----

func _show_summary() -> void:
	if paused:
		summary_panel.hide()
		return
	var s: Dictionary = service.summary
	if s.is_empty():
		return
	if service.bankrupt:
		summary_title.text = "经营结束"
		summary_text.text = "无货无待收 · 钱箱 RM %.2f（面料箱 RM %.2f）\n\n第%d天 · 服务 %d · 流失 %d\n营业额 RM %.2f · 采购 RM %.2f · 报废 %d" % [
			s.wallet/100.0,Service.CRATE_PRICE_SEN/100.0,s.day,s.served,s.get("walked_out",0),s.revenue/100.0,s.spend/100.0,s.lost]
		next_day.text = "重新开第一天" if not mirrored else "等待房主重开"
	else:
		summary_title.text = "第 %d 天收档" % s.day
		var lines := PackedStringArray()
		var wages: int = s.get("wages",0)
		lines.append("服务 %d · 流失 %d · 营业额 RM %.2f" % [s.served,s.get("walked_out",0),s.revenue/100.0])
		lines.append("采购 RM %.2f · 工资 RM %.2f · 净额 RM %.2f" % [s.spend/100.0,wages/100.0,(s.revenue-s.spend-wages)/100.0])
		lines.append("钱箱 RM %.2f" % (s.wallet/100.0))
		lines.append("")
		lines.append("面料：碗 %d · 箱 %d · 在途 %d" % [s.bowl,s.crate_portions,s.transit])
		lines.append("餐盘：盘叠 %d · 沥水架 %d · 脏盘 %d" % [s.get("clean_plates",service.plate_stock),s.get("racked",0),s.get("dirty_plates",0)])
		lines.append("报废 %d · 台面 %d · 待收 %d" % [s.lost,s.leftovers,s.dirty])
		summary_text.text = "\n".join(lines)
		next_day.text = "开第 %d 天 · 16:30" % (s.day+1) if not mirrored else "等待房主开第 %d 天" % (s.day+1)
	next_day.disabled = mirrored
	if not summary_panel.visible:
		summary_panel.show()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _summary_continue() -> void:
	if mirrored or not service:
		return
	if service.bankrupt:
		discard_save()
		network.close()
		get_tree().reload_current_scene()
		return
	var staff_count := service.staff.hired.size()
	service.start_next_day()
	summary_panel.hide()
	save_business()
	if not paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if service.staff.hired.size() < staff_count:
		announce("余额不足预留 · 未续聘全部员工")
	else:
		announce("第%d天 · 备料后翻 BUKA" % service.day)

# ---- the host's business save ----

func _worker_state(w) -> Dictionary:
	return {"hand":w.hand,"folds":w.dough_folds,"stock":w.stock,"served":w.carried_served,"token":w.token}

func dish_state(d: Node3D) -> Dictionary:
	var dough = d.get_node_or_null("Item/Dough")
	return {"id":int(d.get_meta("id")),"pos":d.position,"yaw":d.rotation.y,"item":d.get_meta("item"),
		"served":d.get_meta("served",false),"eating":d.get_meta("eating",false),"stock":int(d.get_meta("stock",0)),
		"folds":dough.folds if dough else 0,"remaining":dough.remaining if dough else 0.0}

func capture_state(live := false) -> Dictionary:
	var dishes := []
	for d in get_tree().get_nodes_in_group("dishes"):
		dishes.append(dish_state(d))
	var grill := []
	for slot in grill_slots:
		grill.append(slot.capture(live))
	var state := {"version":SAVE_VERSION,"clock":art.daylight.minutes,
		"player":{"pos":player.position,"yaw":player.rotation.y,"pitch":cam.rotation.x,"vertical":player.velocity.y},
		"workers":_workers().map(_worker_state),
		"next_id":next_dish_id,"portions":portions,"lost":lost,"delivered":delivered,"dishes":dishes,
		"grill":grill,
		"sink":dishwash.capture(),
		"service":service.capture(live) if service else {}}
	if live and not claims.is_empty():
		state["claims"] = claims.duplicate(true)
	return state

func apply_shared(state: Dictionary, animate_dt := 0.0) -> void:
	art.daylight.set_minutes(state.clock)
	next_dish_id = state.next_id
	portions = state.portions
	lost = state.lost
	delivered = state.delivered
	sync_dishes(state.dishes)
	claims = state.get("claims", {}).duplicate(true)
	_show_claims()
	# Version 2 saves with a round pan restore their roti in the centre slot.
	var pans: Array = state.grill if state.grill is Array else [state.grill]
	for i in range(grill_slots.size()):
		var slot := grill_slots[i]
		var pan: Dictionary = pans[i] if i < pans.size() else {}
		if pan.get("bread",false) and not slot.bread:
			slot.put(art.roti(stations.grill))
		slot.apply(pan,READY)
	dishwash.apply(state.get("sink", {}))
	if service and not state.service.is_empty():
		service.apply(state.service,animate_dt)

func restore_state(state: Dictionary) -> void:
	apply_shared(state)
	player.position = state.player.pos
	player.rotation.y = state.player.yaw
	player.velocity = Vector3(0.0,state.player.get("vertical",0.0),0.0)
	cam.rotation.x = state.player.pitch
	var mine: Dictionary = state.workers[0]
	actor = local_worker
	_set_hand(mine.hand,mine.folds,mine.stock)
	local_worker.carried_served = mine.served
	# Saves from the two-player build carry one friend station; newer ones three.
	for i in range(network.stations.size()):
		var other = network.stations[i]
		var theirs: Dictionary = state.workers[i+1] if i+1 < state.workers.size() else {}
		other.hand = theirs.get("hand","")
		other.dough_folds = theirs.get("folds",0)
		other.stock = theirs.get("stock",0)
		other.carried_served = theirs.get("served",false)
		other.token = theirs.get("token","")
	if service:
		service.recover_shift()
	if service and service.is_sale_active():
		var owner: int = service.sale_owner_station()
		if owner > 1 or (owner == service.NPC_CASHIER_STATION and not service.staff.hired.has("cashier")):
			service.cancel_sale(-1)
	audio.reset_baselines()

func sync_dishes(states: Array) -> void:
	var wanted := {}
	for s in states:
		wanted[int(s.id)] = s
	var existing := {}
	for d in get_tree().get_nodes_in_group("dishes"):
		var id := int(d.get_meta("id"))
		if wanted.has(id) and d.get_meta("item")==wanted[id].item:
			existing[id] = d
		else:
			d.remove_from_group("dishes")
			d.queue_free()
	for id in wanted:
		var s: Dictionary = wanted[id]
		var d: StaticBody3D = existing.get(id)
		if not d:
			d = spawn_dish(s.pos,s.item,id,s.folds,s.stock)
		d.position = s.pos
		d.rotation.y = s.yaw
		d.set_meta("served",s.served)
		d.set_meta("eating",s.eating)
		d.set_meta("stock",s.stock)
		if s.item=="mix":
			var dough = d.get_node("Item/Dough")
			dough.folds = s.folds
			dough.remaining = s.remaining
			if dragged_dough!=dough or dough.remaining>0.0:
				dough.pose()

func _stash_friend_stations() -> void:
	for w in network.stations:
		_stash_station(w)

func _stash_station(w) -> void:
	if w.hand=="":
		return
	for spot in STASH_SPOTS:
		var clear := true
		for d in get_tree().get_nodes_in_group("dishes"):
			if Vector2(d.global_position.x-spot.x,d.global_position.z-spot.z).length()<0.5:
				clear = false
		if clear:
			var body := spawn_dish(spot+Vector3.UP*_item_lift(w.hand),w.hand,next_dish_id,w.dough_folds,w.stock)
			body.set_meta("served",w.carried_served)
			next_dish_id += 1
			announce("%d号%s已放工作台" % [w.station,ITEM_NAMES[w.hand]])
			w.hand = ""
			w.dough_folds = 0
			w.stock = 0
			w.carried_served = false
			return

func save_business() -> void:
	if not business or mirrored or not service or save_file=="":
		return
	save_now = false
	autosave_left = AUTOSAVE_INTERVAL
	var path := ProjectSettings.globalize_path(save_file)
	var temp := path + ".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		push_warning("Could not write business save %s" % temp)
		return
	file.store_string(var_to_str(capture_state()))
	file.close()
	if DirAccess.rename_absolute(temp,path) != OK:
		push_warning("Could not replace business save %s" % path)

func read_save() -> Dictionary:
	stale_save_notice = ""
	if save_file=="" or not FileAccess.file_exists(save_file):
		return {}
	var data = str_to_var(FileAccess.get_file_as_string(save_file))
	if data is Dictionary and data.get("version",0)==SAVE_VERSION and data.has("service") and not data.service.is_empty():
		return data
	if data is Dictionary and data.get("version",0)!=SAVE_VERSION:
		stale_save_notice = "旧版店面布局的存档已不兼容（版本 %s ≠ %d），请重新从第一天开档。" % [str(data.get("version",0)),SAVE_VERSION]
		_tell(stale_save_notice)
	return {}

func discard_save() -> void:
	if save_file!="" and FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_file))
