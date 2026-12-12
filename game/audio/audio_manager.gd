extends Node3D

# Spatial & ambient audio manager for Kedai Mamak.
# Observes replicated world state (griddle slots, dough, dishes, sink, service,
# delivery lorry, diners, daylight, traffic) so solo, host, remote co-op players
# and NPC staff all produce positional audio with zero extra network traffic.
const Layout = preload("res://layout_v3.gd")

const BUS_MASTER := "Master"
const BUS_SFX := "SFX"
const BUS_AMBIENCE := "Ambience"
const DEFAULT_MASTER := 0.85
const DEFAULT_SFX := 0.90
const DEFAULT_AMBIENCE := 0.70

const FAN_POSITIONS := [
	Vector3(-1.06, 2.88, 2.65),
	Vector3(3.43, 2.88, 2.65),
	Vector3(0.98, 2.88, 5.25),
]
const TV_POS := Vector3(-5.69, 1.97, 2.25)
const DINING_CENTER := Vector3(1.4, 1.35, 3.4)
const TRAFFIC_DEFAULT_POS := Vector3(5.5, 1.1, 11.2)
const ONESHOT_POOL_SIZE := 16

const SFX_FILES := {
	"sizzle_loop": ["res://audio/sfx/sizzle_loop.wav", true],
	"sizzle_drop": ["res://audio/sfx/sizzle_drop.wav", false],
	"dough_knead": ["res://audio/sfx/dough_knead.wav", false],
	"dough_slap": ["res://audio/sfx/dough_slap.wav", false],
	"spatula_flip": ["res://audio/sfx/spatula_flip.wav", false],
	"plate_clink": ["res://audio/sfx/plate_clink.wav", false],
	"sink_water_loop": ["res://audio/sfx/sink_water_loop.wav", true],
	"sink_scrub": ["res://audio/sfx/sink_scrub.wav", false],
	"pos_beep": ["res://audio/sfx/pos_beep.wav", false],
	"pos_qr_beep": ["res://audio/sfx/pos_qr_beep.wav", false],
	"cash_drawer": ["res://audio/sfx/cash_drawer.wav", false],
	"receipt_printer": ["res://audio/sfx/receipt_printer.wav", false],
	"coin_change": ["res://audio/sfx/coin_change.wav", false],
	"sign_flip": ["res://audio/sfx/sign_flip.wav", false],
	"ticket_clip": ["res://audio/sfx/ticket_clip.wav", false],
	"lorry_engine_loop": ["res://audio/sfx/lorry_engine_loop.wav", true],
	"lorry_reverse_beep": ["res://audio/sfx/lorry_reverse_beep.wav", true],
	"crate_thud": ["res://audio/sfx/crate_thud.wav", false],
	"terima_kasih": ["res://audio/sfx/terima_kasih.wav", false],
	"customer_chatter_loop": ["res://audio/ambience/customer_chatter_loop.wav", true],
	"ceiling_fan_loop": ["res://audio/ambience/ceiling_fan_loop.wav", true],
	"street_traffic_loop": ["res://audio/ambience/street_traffic_loop.wav", true],
	"tv_football_loop": ["res://audio/ambience/tv_football_loop.wav", true],
	"night_insects_loop": ["res://audio/ambience/night_insects_loop.wav", true],
}

var shop
var streams := {}
var volumes := {
	BUS_MASTER: DEFAULT_MASTER,
	BUS_SFX: DEFAULT_SFX,
	BUS_AMBIENCE: DEFAULT_AMBIENCE,
}

var sizzle_players: Array[AudioStreamPlayer3D] = []
var sink_water_player: AudioStreamPlayer3D
var lorry_engine_player: AudioStreamPlayer3D
var lorry_beep_player: AudioStreamPlayer3D
var fan_players: Array[AudioStreamPlayer3D] = []
var tv_player: AudioStreamPlayer3D
var chatter_player: AudioStreamPlayer3D
var traffic_player: AudioStreamPlayer3D
var insects_player: AudioStreamPlayer
var _oneshot_pool: Array[AudioStreamPlayer3D] = []
var _pool_cursor := 0
var _listener: AudioListener3D

# State-diff baselines (replicated state -> audio cues on host & all guests).
var _arm_frames := 2
var _prev_slot_bread: Array[bool] = []
var _prev_slot_flipping: Array[bool] = []
var _prev_slot_face: Array[int] = []
var _prev_dishes := {}
var _prev_dw_queued := 0
var _prev_dw_racked := 0
var _prev_dw_has_plate := false
var _prev_dw_scrubs := 0
var _prev_service_id := 0
var _prev_bowl_stock := 0
var _prev_plate_stock := 0
var _prev_sign_open := false
var _prev_clipped_count := 0
var _prev_delivery_order := 1
var _prev_sale_active := false
var _prev_drawer_open := false
var _prev_change_given := 0
var _prev_qr_flash := 0.0
var _prev_sale_seq := 0
var _said_thanks_uids := {}
var _prev_claims := {}

# Telemetry for QA verification in headless mode.
var event_counts := {}


func setup(owner_shop) -> void:
	shop = owner_shop
	name = "AudioManager"
	_setup_buses()
	_load_streams()
	_build_players()
	if shop.cam and is_instance_valid(shop.cam):
		_listener = AudioListener3D.new()
		shop.cam.add_child(_listener)
		_listener.make_current()
	reset_baselines()


func _setup_buses() -> void:
	for bus_name in [BUS_SFX, BUS_AMBIENCE]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, BUS_MASTER)
	for bus_name in volumes:
		set_bus_volume(bus_name, volumes[bus_name])


func set_bus_volume(bus_name: String, linear: float) -> void:
	var clamped := clampf(linear, 0.0, 1.0)
	volumes[bus_name] = clamped
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, clamped <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(clamped, 0.0001)))


func get_bus_volume(bus_name: String) -> float:
	return float(volumes.get(bus_name, DEFAULT_MASTER))


func load_settings(cfg: ConfigFile) -> void:
	set_bus_volume(BUS_MASTER, float(cfg.get_value("audio", "master", DEFAULT_MASTER)))
	set_bus_volume(BUS_SFX, float(cfg.get_value("audio", "sfx", DEFAULT_SFX)))
	set_bus_volume(BUS_AMBIENCE, float(cfg.get_value("audio", "ambience", DEFAULT_AMBIENCE)))


func save_settings(cfg: ConfigFile) -> void:
	cfg.set_value("audio", "master", volumes[BUS_MASTER])
	cfg.set_value("audio", "sfx", volumes[BUS_SFX])
	cfg.set_value("audio", "ambience", volumes[BUS_AMBIENCE])


func _load_streams() -> void:
	for key in SFX_FILES:
		var spec: Array = SFX_FILES[key]
		var path: String = spec[0]
		var should_loop: bool = spec[1]
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = load(path)
		if stream == null and FileAccess.file_exists(path):
			stream = AudioStreamWAV.load_from_file(path)
		if stream is AudioStreamWAV and should_loop:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if wav.loop_end <= 0 and wav.data.size() > 0:
				var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
				if wav.stereo:
					bytes_per_sample *= 2
				wav.loop_end = int(wav.data.size() / maxi(1, bytes_per_sample))
		if stream != null:
			streams[key] = stream


func _make_3d(bus_name: String, pos: Vector3, unit_size: float, max_dist: float, stream_key := "") -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus_name
	p.unit_size = unit_size
	p.max_distance = max_dist
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.position = pos
	if stream_key != "" and streams.has(stream_key):
		p.stream = streams[stream_key]
	add_child(p)
	return p


func _build_players() -> void:
	sizzle_players.clear()
	for i in range(shop.grill_slots.size()):
		var p := _make_3d(BUS_SFX, shop.grill_point(i), 2.2, 11.5, "sizzle_loop")
		p.volume_db = -10.0
		sizzle_players.append(p)
	sink_water_player = _make_3d(BUS_SFX, shop.dishwash.aim_point(), 1.8, 9.5, "sink_water_loop")
	sink_water_player.volume_db = -16.0
	lorry_engine_player = _make_3d(BUS_SFX, Vector3(Layout.DELIVERY_STOP_X, 1.0, Layout.DELIVERY_LANE_Z), 5.5, 34.0, "lorry_engine_loop")
	lorry_beep_player = _make_3d(BUS_SFX, Vector3(Layout.DELIVERY_STOP_X, 1.0, Layout.DELIVERY_LANE_Z), 5.0, 30.0, "lorry_reverse_beep")

	fan_players.clear()
	var fan_pitches := [0.97, 1.00, 1.03]
	for i in range(FAN_POSITIONS.size()):
		var fp := _make_3d(BUS_AMBIENCE, FAN_POSITIONS[i], 2.5, 11.0, "ceiling_fan_loop")
		fp.volume_db = -24.0
		fp.pitch_scale = fan_pitches[i % fan_pitches.size()]
		fan_players.append(fp)

	tv_player = _make_3d(BUS_AMBIENCE, TV_POS, 2.2, 13.0, "tv_football_loop")
	tv_player.volume_db = -20.0

	chatter_player = _make_3d(BUS_AMBIENCE, DINING_CENTER, 4.8, 19.0, "customer_chatter_loop")
	chatter_player.volume_db = -30.0

	traffic_player = _make_3d(BUS_AMBIENCE, TRAFFIC_DEFAULT_POS, 7.0, 38.0, "street_traffic_loop")
	traffic_player.volume_db = -20.0

	insects_player = AudioStreamPlayer.new()
	insects_player.bus = BUS_AMBIENCE
	if streams.has("night_insects_loop"):
		insects_player.stream = streams["night_insects_loop"]
	insects_player.volume_db = -36.0
	add_child(insects_player)

	_oneshot_pool.clear()
	for _i in range(ONESHOT_POOL_SIZE):
		var op := _make_3d(BUS_SFX, Vector3.ZERO, 3.0, 16.0)
		_oneshot_pool.append(op)


func reset_baselines() -> void:
	_arm_frames = 2
	_prev_slot_bread.clear()
	_prev_slot_flipping.clear()
	_prev_slot_face.clear()
	for slot in shop.grill_slots:
		_prev_slot_bread.append(slot.bread != null)
		_prev_slot_flipping.append(slot.flipping)
		_prev_slot_face.append(slot.face)
	_prev_dishes = _snapshot_dishes()
	_prev_dw_queued = shop.dishwash.queued
	_prev_dw_racked = shop.dishwash.racked
	_prev_dw_has_plate = shop.dishwash.has_plate
	_prev_dw_scrubs = shop.dishwash.scrubs
	_prev_claims = _snapshot_claims()
	_sync_service_baselines()


func _sync_service_baselines() -> void:
	var s = shop.service
	if s == null:
		_prev_service_id = 0
		return
	_prev_service_id = s.get_instance_id()
	_prev_bowl_stock = s.bowl_stock
	_prev_plate_stock = s.plate_stock
	_prev_sign_open = s.open
	_prev_clipped_count = s.clipped_orders.size()
	_prev_delivery_order = s.next_delivery_order
	_prev_sale_active = s.is_sale_active()
	_prev_drawer_open = (_prev_sale_active and str(s.active_sale.get("method", "")) == "cash") or s.drawer_pulse_left > 0.0
	_prev_change_given = int(s.active_sale.get("change_given_sen", 0)) if _prev_sale_active else 0
	_prev_qr_flash = s.qr_flash_left
	_prev_sale_seq = s.sale_seq
	_said_thanks_uids.clear()
	for g in s.guests:
		if g.thanks_timer > 0.0:
			_said_thanks_uids[g.uid] = true


func _snapshot_dishes() -> Dictionary:
	var snap := {}
	if not is_inside_tree():
		return snap
	for d in get_tree().get_nodes_in_group("dishes"):
		if not is_instance_valid(d) or d.is_queued_for_deletion():
			continue
		var id := int(d.get_meta("id", 0))
		var item := str(d.get_meta("item", ""))
		var folds := 0
		if item == "mix":
			var dough = d.get_node_or_null("Item/Dough")
			if dough:
				folds = int(dough.folds)
		snap[id] = {"item": item, "pos": d.global_position, "folds": folds}
	return snap


func play_3d(key: String, pos: Vector3, vol_db := 0.0, pitch := 1.0, unit_size := 3.0, max_dist := 16.0) -> void:
	event_counts[key] = int(event_counts.get(key, 0)) + 1
	if not streams.has(key) or _oneshot_pool.is_empty():
		return
	var chosen: AudioStreamPlayer3D = null
	for i in range(_oneshot_pool.size()):
		var idx := (_pool_cursor + i) % _oneshot_pool.size()
		if not _oneshot_pool[idx].playing:
			chosen = _oneshot_pool[idx]
			_pool_cursor = (idx + 1) % _oneshot_pool.size()
			break
	if chosen == null:
		chosen = _oneshot_pool[_pool_cursor]
		_pool_cursor = (_pool_cursor + 1) % _oneshot_pool.size()
	chosen.stream = streams[key]
	chosen.global_position = pos
	chosen.volume_db = vol_db
	chosen.pitch_scale = pitch
	chosen.unit_size = unit_size
	chosen.max_distance = max_dist
	chosen.play()


func _ensure_loop(player, active: bool, target_db: float, dt: float, pitch := 1.0) -> void:
	if player == null or player.stream == null:
		return
	if active:
		if not player.playing:
			player.volume_db = target_db
			player.pitch_scale = pitch
			player.play()
		else:
			var blend := clampf(dt * 8.0, 0.0, 1.0)
			player.volume_db = lerpf(player.volume_db, target_db, blend)
			player.pitch_scale = lerpf(player.pitch_scale, pitch, blend)
	elif player.playing:
		player.stop()


func pause_loops(paused: bool) -> void:
	if not paused:
		return
	for p in sizzle_players:
		if p.playing:
			p.stop()
	for p in [sink_water_player, lorry_engine_player, lorry_beep_player]:
		if p and p.playing:
			p.stop()


func tick(dt: float) -> void:
	if shop == null or not is_inside_tree():
		return
	if shop.paused and not shop.network.active:
		pause_loops(true)
		return
	var armed := _arm_frames <= 0
	if _arm_frames > 0:
		_arm_frames -= 1

	_tick_griddle(dt, armed)
	_tick_dishes(armed)
	_tick_claims(armed)
	_tick_sink(dt, armed)
	_tick_service(dt, armed)
	_tick_ambience(dt)


func _tick_griddle(dt: float, armed: bool) -> void:
	for i in range(shop.grill_slots.size()):
		var slot = shop.grill_slots[i]
		var pos: Vector3 = shop.grill_point(i)
		var has_bread: bool = slot.bread != null
		if armed:
			if has_bread and not _prev_slot_bread[i]:
				play_3d("sizzle_drop", pos, -2.5, randf_range(0.95, 1.06), 2.5, 12.0)
			var flip_started: bool = slot.flipping and not _prev_slot_flipping[i]
			var face_flipped_missed: bool = has_bread and _prev_slot_bread[i] and slot.face != _prev_slot_face[i] and not _prev_slot_flipping[i]
			if flip_started or face_flipped_missed:
				play_3d("spatula_flip", pos, -2.5, randf_range(0.94, 1.06), 2.6, 13.0)
		var sizzling: bool = has_bread and not slot.flipping
		var target_db := -10.0
		var pitch := 1.0
		if sizzling:
			var heat: float = slot.heat[slot.face]
			if slot.ruined:
				target_db = -18.0
				pitch = 0.78
			elif heat >= shop.BURN - 2.5:
				target_db = -3.0
				pitch = 1.28
			elif heat >= shop.READY:
				target_db = -6.0
				pitch = 1.10
			elif heat < 0.8:
				target_db = -4.0
				pitch = 1.14
			else:
				target_db = -9.5
				pitch = 1.0
		sizzle_players[i].global_position = pos
		_ensure_loop(sizzle_players[i], sizzling, target_db, dt, pitch)
		_prev_slot_bread[i] = has_bread
		_prev_slot_flipping[i] = slot.flipping
		_prev_slot_face[i] = slot.face


func _tick_dishes(armed: bool) -> void:
	var cur := _snapshot_dishes()
	if armed:
		for id in cur:
			var c: Dictionary = cur[id]
			if not _prev_dishes.has(id):
				match c.item:
					"mix":
						play_3d("dough_slap", c.pos, -5.0, randf_range(0.93, 1.06), 2.2, 11.0)
					"crate", "premade", "plates":
						play_3d("crate_thud", c.pos, -1.5, randf_range(0.93, 1.05), 4.0, 22.0)
					"plate", "meal", "dirty":
						play_3d("plate_clink", c.pos, -4.5, randf_range(0.94, 1.08), 2.6, 13.0)
			else:
				var p: Dictionary = _prev_dishes[id]
				if c.item == "mix" and c.folds > p.folds:
					play_3d("dough_knead", c.pos, -3.0, randf_range(0.92, 1.08), 2.4, 11.0)
		for id in _prev_dishes:
			if not cur.has(id):
				var p: Dictionary = _prev_dishes[id]
				if p.item == "mix" and p.folds >= shop.PrepDough.FOLDS:
					play_3d("dough_slap", p.pos, -2.0, randf_range(0.95, 1.07), 2.5, 12.0)
				elif p.item in ["plate", "meal", "dirty"]:
					play_3d("plate_clink", p.pos, -6.5, randf_range(0.96, 1.10), 2.4, 12.0)
	_prev_dishes = cur


func _snapshot_claims() -> Dictionary:
	var out := {}
	if shop == null:
		return out
	for key in shop.claims:
		out[key] = int(shop.claims[key].station)
	return out


func _tick_claims(armed: bool) -> void:
	var cur := _snapshot_claims()
	if armed:
		for key in cur:
			if not _prev_claims.has(key) or _prev_claims[key] != cur[key]:
				var pos: Vector3 = shop.grill_point(-key - 1) if key < 0 else Vector3.ZERO
				if key >= 0:
					var d: Node3D = shop.find_dish(key)
					if not is_instance_valid(d):
						continue
					pos = d.global_position
				play_3d("ticket_clip", pos, -11.5, 1.28, 2.2, 10.0)
	_prev_claims = cur


func _tick_sink(dt: float, armed: bool) -> void:
	var dw = shop.dishwash
	if dw == null:
		return
	var sink_pos: Vector3 = dw.aim_point()
	if armed:
		if dw.queued > _prev_dw_queued and is_instance_valid(dw.tub_body):
			play_3d("plate_clink", dw.tub_body.global_position, -3.5, randf_range(0.90, 1.03), 2.6, 12.0)
		if dw.racked != _prev_dw_racked and is_instance_valid(dw.rack_body):
			play_3d("plate_clink", dw.rack_body.global_position, -4.0, randf_range(1.00, 1.12), 2.6, 12.0)
		var scrubbed: bool = dw.scrubs > _prev_dw_scrubs or (_prev_dw_has_plate and dw.racked > _prev_dw_racked and dw.scrubs == 0)
		if scrubbed:
			play_3d("sink_scrub", sink_pos, -2.5, randf_range(0.94, 1.08), 2.5, 11.5)
	var active_scrub: bool = dw.remaining > 0.0 or shop.drag_action == "wash"
	var water_db := -11.0 if active_scrub else -21.0
	sink_water_player.global_position = sink_pos
	_ensure_loop(sink_water_player, dw.has_plate, water_db, dt, 1.06 if active_scrub else 0.94)
	_prev_dw_queued = dw.queued
	_prev_dw_racked = dw.racked
	_prev_dw_has_plate = dw.has_plate
	_prev_dw_scrubs = dw.scrubs


func _tick_service(dt: float, armed: bool) -> void:
	var s = shop.service
	if s == null:
		_ensure_loop(lorry_engine_player, false, -20.0, dt)
		_ensure_loop(lorry_beep_player, false, -20.0, dt)
		_ensure_loop(chatter_player, false, -30.0, dt)
		return
	if s.get_instance_id() != _prev_service_id:
		_sync_service_baselines()
		return

	if armed:
		if s.bowl_stock > _prev_bowl_stock:
			var bowl_pos: Vector3 = shop.stations.prep.to_global(Vector3(-0.55, 0.65, -0.26))
			play_3d("crate_thud", bowl_pos, -4.5, 1.12, 2.5, 12.0)
		if s.plate_stock != _prev_plate_stock:
			play_3d("plate_clink", shop.stations.stack.global_position, -4.5, randf_range(0.96, 1.08), 2.6, 12.0)
		if s.open != _prev_sign_open and is_instance_valid(s.sign_board):
			play_3d("sign_flip", s.sign_board.global_position, -1.5, 1.04 if s.open else 0.90, 4.5, 22.0)
		if s.clipped_orders.size() > _prev_clipped_count and is_instance_valid(s.ticket):
			play_3d("ticket_clip", s.ticket.global_position, -3.0, randf_range(0.96, 1.06), 2.8, 13.0)
		if s.next_delivery_order > _prev_delivery_order and is_instance_valid(s.computer):
			play_3d("pos_beep", s.computer.global_position, -4.5, 1.12, 2.5, 11.0)

	var sale_active: bool = s.is_sale_active()
	var cur_change: int = int(s.active_sale.get("change_given_sen", 0)) if sale_active else 0
	var drawer_open: bool = (sale_active and str(s.active_sale.get("method", "")) == "cash") or s.drawer_pulse_left > 0.0
	if armed and is_instance_valid(s.till):
		var till_pos: Vector3 = s.till.global_position + Vector3(0, 0.6, 0)
		if sale_active and not _prev_sale_active:
			play_3d("pos_beep", till_pos, -3.5, 1.0, 3.2, 15.0)
		if drawer_open and not _prev_drawer_open:
			play_3d("cash_drawer", till_pos, -2.0, 1.0, 3.8, 18.0)
		if sale_active and _prev_sale_active and cur_change != _prev_change_given:
			play_3d("coin_change", till_pos, -3.0, randf_range(0.93, 1.08), 3.0, 14.0)
		if s.qr_flash_left > _prev_qr_flash + 0.1 and is_instance_valid(s.qr_stand):
			play_3d("pos_qr_beep", s.qr_stand.global_position, -2.0, 1.0, 3.8, 18.0)
		if s.sale_seq > _prev_sale_seq:
			play_3d("receipt_printer", till_pos, -3.0, 1.0, 3.5, 16.0)

	# Lorry engine + reversing beep in the rear service lane.
	var del = s.delivery
	if del and is_instance_valid(del.truck):
		var truck_pos: Vector3 = del.truck.global_position + Vector3(0, 1.0, 0)
		var truck_active: bool = del.state in [del.State.DRIVE_IN, del.State.UNLOAD, del.State.DRIVE_OUT]
		var reversing: bool = del.state == del.State.DRIVE_OUT or (del.state == del.State.DRIVE_IN and del.t > del.DRIVE_TIME * 0.68)
		var eng_db := -11.5 if del.state == del.State.UNLOAD else -6.5
		var eng_pitch := 0.86 if del.state == del.State.UNLOAD else 1.10
		lorry_engine_player.global_position = truck_pos
		lorry_beep_player.global_position = truck_pos
		_ensure_loop(lorry_engine_player, truck_active, eng_db, dt, eng_pitch)
		_ensure_loop(lorry_beep_player, reversing, -8.0, dt, 1.0)

	# Dining-hall customer chatter scaled by crowd size + occasional "Terima kasih".
	var crowd: int = s.guests.size()
	if crowd > 0:
		var frac := clampf(float(crowd) / 6.0, 0.0, 1.0)
		_ensure_loop(chatter_player, true, lerpf(-28.0, -14.0, frac), dt, 1.0)
	else:
		_ensure_loop(chatter_player, false, -30.0, dt)

	var active_uids := {}
	for g in s.guests:
		active_uids[g.uid] = true
		if g.thanks_timer > 0.0 and not _said_thanks_uids.has(g.uid):
			_said_thanks_uids[g.uid] = true
			if armed and (g.number == 1 or g.number % 2 == 1):
				play_3d("terima_kasih", g.global_position + Vector3(0, 1.5, 0), -3.0, randf_range(0.92, 1.09), 3.5, 14.0)
	for uid in _said_thanks_uids.keys():
		if not active_uids.has(uid):
			_said_thanks_uids.erase(uid)

	_prev_bowl_stock = s.bowl_stock
	_prev_plate_stock = s.plate_stock
	_prev_sign_open = s.open
	_prev_clipped_count = s.clipped_orders.size()
	_prev_delivery_order = s.next_delivery_order
	_prev_sale_active = sale_active
	_prev_drawer_open = drawer_open
	_prev_change_given = cur_change
	_prev_qr_flash = s.qr_flash_left
	_prev_sale_seq = s.sale_seq


func _tick_ambience(dt: float) -> void:
	for i in range(fan_players.size()):
		_ensure_loop(fan_players[i], true, -24.0, dt, fan_players[i].pitch_scale)
	_ensure_loop(tv_player, true, -20.0, dt, 1.0)

	var ppos: Vector3 = shop.player.global_position
	# Street traffic ambience scaled by distance to main/side streets & nearest moving vehicle.
	var dist_main := maxf(0.0, Layout.MAIN_KERB_Z - ppos.z)
	var dist_side := maxf(0.0, Layout.SIDE_KERB_X - ppos.x)
	var road_dist := minf(dist_main, dist_side)
	var near_car_pos := TRAFFIC_DEFAULT_POS
	var near_car_dist := 999.0
	if shop.art and shop.art.street and shop.art.street.props:
		for car in shop.art.street.props._moving_cars:
			var cnode: Node3D = car.get("node")
			if is_instance_valid(cnode):
				var d := ppos.distance_to(cnode.global_position)
				if d < near_car_dist:
					near_car_dist = d
					near_car_pos = cnode.global_position + Vector3(0, 1.0, 0)
	traffic_player.global_position = near_car_pos if near_car_dist < 42.0 else TRAFFIC_DEFAULT_POS
	var traffic_closeness := 1.0 - clampf(road_dist / 14.0, 0.0, 1.0)
	var car_boost := (1.0 - clampf(near_car_dist / 22.0, 0.0, 1.0)) * 4.5
	var traffic_db := lerpf(-25.0, -13.5, traffic_closeness) + car_boost
	_ensure_loop(traffic_player, true, traffic_db, dt, 1.0)

	# Night insects fade in from dusk (18:00) to night (19:30..05:30).
	var minutes: float = shop.art.daylight.minutes
	var hour := minutes / 60.0
	var night := 0.0
	if hour >= 19.5 or hour < 5.5:
		night = 1.0
	elif hour >= 18.0:
		night = smoothstep(18.0, 19.5, hour)
	elif hour < 6.5:
		night = 1.0 - smoothstep(5.5, 6.5, hour)
	var outdoors := ppos.z > Layout.SHOP_Z_MAX or ppos.x > Layout.SHOP_X_MAX or ppos.z < Layout.SHOP_Z_MIN
	var insect_db := lerpf(-34.0, -19.0, night) + (3.0 if outdoors else 0.0)
	_ensure_loop(insects_player, night > 0.02, insect_db, dt, 1.0)
