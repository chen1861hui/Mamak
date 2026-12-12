extends Node

# Host-authoritative co-op for one host and up to three friends over ENet.
# Friends send what they aimed at; the host re-casts the ray from their pose,
# runs the action as that station, and streams the shop back to everyone.
const DEFAULT_PORT := 27418
var PORT := DEFAULT_PORT
const SNAP_INTERVAL := 0.075
const MAX_FRIENDS := 3
const TOKEN_FILE := "user://player.cfg"
const APRONS := ["294d3c","8a3b2a","2f4f7a","8a6d22"]
const Worker = preload("res://shift_worker.gd")
const Person = preload("res://people/person_mh.gd")
const Layout = preload("res://layout_v3.gd")
var shop
var active := false
var connecting := false
var guest_client := false
var my_station := 0
var token := ""
# Stations 2, 3 and 4 on the host. On a friend's machine they stay empty.
var stations: Array = []
var queued_actions: Array[Dictionary] = []
var cadence := 0.0
# What the last snapshot said every station holds (friends only; used by HUD/QA).
var hands_seen: Array = []
var host_crossings := 0
var avatars := {}
var lobby := VBoxContainer.new()
var address := LineEdit.new()
var network_status := Label.new()
var connection_wait := 0.0
var host_button := Button.new()

func _init() -> void:
	var env_port := OS.get_environment("MAMAK_PORT")
	if env_port.is_valid_int() and int(env_port) > 0:
		PORT = int(env_port)

func setup(scene) -> void:
	shop = scene
	for i in range(MAX_FRIENDS):
		var w := Worker.new()
		w.station = i + 2
		w.view = Node3D.new()
		add_child(w.view)
		stations.append(w)
	token = _player_token()
	multiplayer.connected_to_server.connect(_joined)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_host_left)
	multiplayer.peer_disconnected.connect(_peer_left)

func _player_token() -> String:
	if OS.get_environment("MAMAK_PLAYER_TOKEN") != "":
		return OS.get_environment("MAMAK_PLAYER_TOKEN")
	var config := ConfigFile.new()
	config.load(TOKEN_FILE)
	var value := str(config.get_value("player","token",""))
	if value == "":
		var bytes := Crypto.new().generate_random_bytes(12)
		value = bytes.hex_encode()
		config.set_value("player","token",value)
		config.save(TOKEN_FILE)
	return value

func build_menu(list: VBoxContainer) -> void:
	list.add_child(lobby)
	var row := HBoxContainer.new()
	lobby.add_child(row)
	host_button.text = "多人开店 · 直连"
	row.add_child(host_button)
	host_button.pressed.connect(open_room)
	address.placeholder_text = "房主 IPv4 地址"
	address.custom_minimum_size.x = 185
	row.add_child(address)
	var join_button := Button.new()
	join_button.text = "加入朋友的店"
	row.add_child(join_button)
	join_button.pressed.connect(func(): join_room(address.text.strip_edges()))
	list.add_child(network_status)
	network_status.text = "多人：房主加最多 3 位朋友，同一局域网内用房主 IPv4 地址加入。"

func set_resume_hint(saved: bool) -> void:
	host_button.text = "多人开店 · 继续存档" if saved else "多人开店 · 直连"

func show_lobby(on: bool) -> void:
	lobby.visible = on
	network_status.visible = on or active

func online_count() -> int:
	var count := 0
	for w in stations:
		if w.peer != 0:
			count += 1
	return count

func open_room() -> void:
	if shop.started or connecting:
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT,MAX_FRIENDS+1)!=OK:
		network_status.text = "开店失败，UDP %d 可能已被占用。" % PORT
		return
	multiplayer.multiplayer_peer = peer
	active = true
	var ips := []
	for ip in IP.get_local_addresses():
		if "." in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
	network_status.text = "房主地址 %s　·　UDP %d　·　最多 4 人" % [" / ".join(ips),PORT]
	shop._start_shift(true)
	shop._tell("已开店，朋友可加入。Esc 菜单可查看房主地址。")

func join_room(ip: String) -> void:
	if shop.started or connecting:
		return
	if not ip.is_valid_ip_address():
		network_status.text = "请输入有效的房主 IP 地址。"
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip,PORT)!=OK:
		network_status.text = "无法发起连接，请检查房主地址。"
		return
	connecting = true
	connection_wait = 0.0
	multiplayer.multiplayer_peer = peer
	shop.start.disabled = true
	shop.practice.disabled = true
	network_status.text = "正在连接 %s …" % ip

func _process(dt: float) -> void:
	if connecting:
		connection_wait += dt
		if connection_wait>9.0:
			_failed()

func _joined() -> void:
	connecting = false
	active = true
	guest_client = true
	network_status.text = "已连接到房主"
	shop.start.disabled = false
	shop._start_shift(true)
	shop.player.position.x += 0.8
	ready_for_shift.rpc_id(1,token)

func _failed() -> void:
	close()
	network_status.text = "连接失败。确认房主已开店，并使用可达的地址。"
	shop.start.disabled = false
	shop.practice.disabled = false

func _host_left() -> void:
	close()
	shop.set_physics_process(false)
	shop._pause(true)
	shop.start.disabled = true
	network_status.show()
	network_status.text = "房主已离开。请回到开档选择后重新加入。"

func station_of_peer(id: int):
	for w in stations:
		if w.peer == id:
			return w
	return null

func _peer_left(id: int) -> void:
	if guest_client:
		return
	var w = station_of_peer(id)
	if w == null:
		return
	if shop.service:
		shop.service.release_computer(w.station)
	shop.release_claims(w.station)
	w.peer = 0
	queued_actions = queued_actions.filter(func(r): return r.station != w.station)
	if shop.service and shop.service.sale_owner_station() == w.station:
		shop.service.cancel_sale(-1)
		sync_now()
	if avatars.has(w.station):
		avatars[w.station].hide()
	shop.announce("%d 号工位离开了，手上的东西保留到重进。" % w.station)

func close() -> void:
	active = false
	connecting = false
	guest_client = false
	my_station = 0
	for w in stations:
		w.peer = 0
	queued_actions.clear()
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func is_guest() -> bool:
	return active and guest_client

# A returning friend reclaims the station saved under their token; a newcomer
# takes a station nobody has claimed, then one whose owner is away.
func _claim(player_token: String):
	for w in stations:
		if w.peer == 0 and w.token != "" and w.token == player_token:
			return w
	for w in stations:
		if w.peer == 0 and w.token == "":
			return w
	for w in stations:
		if w.peer == 0:
			return w
	return null

@rpc("any_peer","reliable")
func ready_for_shift(player_token: String) -> void:
	if not active or not multiplayer.is_server() or player_token.length() > 64:
		return
	var id := multiplayer.get_remote_sender_id()
	if station_of_peer(id):
		return
	var w = _claim(player_token)
	if w == null:
		# One spare ENet slot lets a fifth player hear why, then we let go.
		shop_full.rpc_id(id)
		get_tree().create_timer(1.0).timeout.connect(func():
			if multiplayer.multiplayer_peer is ENetMultiplayerPeer and not station_of_peer(id):
				multiplayer.multiplayer_peer.disconnect_peer(id))
		return
	var returning: bool = w.token == player_token
	w.peer = id
	w.token = player_token
	shop.announce("%s%d 号工位。" % ["朋友回到了 " if returning else "朋友加入了 ",w.station])
	shop.save_now = true
	_send_world()

@rpc("authority","reliable")
func shop_full() -> void:
	close()
	shop.start.disabled = true
	shop._pause(true)
	network_status.show()
	network_status.text = "这家店已经有 4 个人了。"

func _valid_pose(view: Transform3D) -> bool:
	# The camera reaches roughly 2 m at the top of a jump.
	return view.is_finite() and Layout.valid_street_position(view.origin) and view.origin.y>0.4 and view.origin.y<2.5 and absf(view.basis.determinant()-1.0)<0.02

@rpc("any_peer","call_remote","unreliable_ordered",1)
func worker_pose(view: Transform3D) -> void:
	if not active or not multiplayer.is_server() or not _valid_pose(view):
		return
	var w = station_of_peer(multiplayer.get_remote_sender_id())
	if w:
		w.view.global_transform = view.orthonormalized()

func _avatar(station: int, view: Transform3D, item: String, folds: int, dt: float) -> void:
	var person: Person = avatars.get(station)
	var feet := Vector3(view.origin.x,maxf(0.0,view.origin.y-shop.EYE_HEIGHT),view.origin.z)
	var speed := 0.0
	if person and person.visible:
		var displacement := feet-person.position
		speed = Vector2(displacement.x,displacement.z).length()/dt
	if not person:
		person = Person.new()
		add_child(person)
		person.body = ((station - 1) % Person.Body.size()) as Person.Body
		person.build(shop.art, Person.SHIRTS[station - 1])
		shop.art.box(person,Vector3(0,1.04,Person.APRON_DEPTHS[person.body]-0.02),Vector3(0.29,0.48,0.055),shop.art.material(APRONS[station-1]))
		var badge: Label3D = shop.art.sign_text(person,Vector3(0,Person.BADGE_HEIGHTS[person.body],0),"%d" % station,0.004,Color("fff1d6"))
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.outline_size = 10
		badge.outline_modulate = Color(APRONS[station-1])
		person.set_meta("item","")
		person.set_meta("folds",0)
		avatars[station] = person
	person.show()
	person.position = feet
	person.rotation.y = atan2(-view.basis.z.x,-view.basis.z.z)
	var walking: bool = speed > 0.2 and speed <= shop.SPRINT_SPEED*1.45
	person.pose(false,dt if walking else 0.0)
	person.player.speed_scale = clampf(speed/shop.WALK_SPEED,0.7,1.6) if walking else 1.0
	if person.get_meta("item")!=item or person.get_meta("folds")!=folds:
		person.set_meta("item",item)
		person.set_meta("folds",folds)
		var old := person.get_node_or_null("Held")
		if old:
			old.queue_free()
			old.name = "Dropped"
		if item!="":
			var held: Node3D = shop.item_model(person,item,folds)
			held.name = "Held"
			held.position = Vector3(0,0.78,0.30) if item in shop.SUPPLY_ITEMS else Vector3(-0.19,0.95,0.22)

func _hide_avatars_except(shown: Array) -> void:
	for station in avatars:
		if station not in shown:
			avatars[station].hide()

func tick(dt: float) -> void:
	if not active:
		return
	if not guest_client:
		for request in queued_actions:
			_apply_action(request)
		queued_actions.clear()
	cadence += dt
	if cadence < SNAP_INTERVAL:
		return
	if guest_client:
		worker_pose.rpc_id(1,shop.avatar_view())
	else:
		var shown := []
		for w in stations:
			if w.peer != 0:
				_avatar(w.station,w.view.global_transform,w.hand,w.dough_folds,cadence)
				shown.append(w.station)
		_hide_avatars_except(shown)
		if not shown.is_empty():
			_send_world()
	cadence = 0.0

func sync_now() -> void:
	if active and not guest_client:
		cadence = SNAP_INTERVAL

func send_action(action: String) -> void:
	if shop.hit.is_empty():
		return
	var body: Node = shop.hit.collider
	interact.rpc_id(1,action,shop.cam.global_transform,shop._tag(),int(body.get_meta("id",0)),shop.grill_index(shop.hit),shop.hand,shop.placing,shop.angle)

func send_pos_action(op: String, amount_sen := 0) -> void:
	if is_guest():
		pos_action.rpc_id(1, op, amount_sen)

@rpc("any_peer","reliable")
func pos_action(op: String, amount_sen: int) -> void:
	if not multiplayer.is_server() or not active:
		return
	var w = station_of_peer(multiplayer.get_remote_sender_id())
	if w == null or op not in ["give_change","undo_change","clear_change","scan_qr","complete_sale","cancel_sale"]:
		return
	if queued_actions.filter(func(r): return r.station == w.station).size() >= 8:
		return
	queued_actions.append({"station":w.station,"action":"pos","op":op,"amount":amount_sen})

@rpc("any_peer","reliable")
func interact(action: String,view: Transform3D,tag: String,dish_id: int,grill_slot: int,hand: String,free: bool,yaw: float) -> void:
	if not multiplayer.is_server() or not active:
		return
	var w = station_of_peer(multiplayer.get_remote_sender_id())
	if w == null or action not in ["use","knead","flip","stretch","lift_dough","wash","wash_all"] or not _valid_pose(view) or not is_finite(yaw):
		return
	if queued_actions.filter(func(r): return r.station == w.station).size() >= 8:
		return
	queued_actions.append({"station":w.station,"action":action,"view":view.orthonormalized(),"tag":tag,"id":dish_id,"grill_slot":grill_slot,"hand":hand,"free":free,"yaw":yaw})

func _apply_action(request: Dictionary) -> void:
	var worker = stations[request.station-2]
	if worker.peer == 0 or not shop.service or shop.service.closed or shop.service.bankrupt:
		return
	if request.action == "pos":
		shop.apply_pos_action(worker, str(request.op), int(request.amount))
		return
	if worker.hand!=request.hand:
		return
	if shop.service.computer_owner == worker.station:
		return
	var view: Transform3D = request.view
	var query := PhysicsRayQueryParameters3D.create(view.origin,view.origin-view.basis.z*shop.REACH,1,[shop.player.get_rid()])
	var picked: Dictionary = shop.get_world_3d().direct_space_state.intersect_ray(query)
	if picked.is_empty() or picked.collider.is_queued_for_deletion() or picked.collider.get_meta("tag","")!=request.tag or int(picked.collider.get_meta("id",0))!=request.id:
		return
	if request.tag=="grill" and shop.grill_index(picked)!=request.grill_slot:
		return
	var pose: Transform3D = worker.view.global_transform
	worker.view.global_transform = view
	worker.hit = picked
	worker.placing = request.free and worker.hand!=""
	worker.angle = request.yaw
	shop.actor = worker
	shop._act(request.action)
	shop.actor = shop.local_worker
	worker.view.global_transform = pose

@rpc("any_peer","call_remote","reliable")
func computer_click(session: int, action: String, key: String, value: int) -> void:
	if not active or not multiplayer.is_server() or not shop.service:
		return
	var worker = station_of_peer(multiplayer.get_remote_sender_id())
	if worker == null or shop.service.computer_owner != worker.station or shop.service.computer_session != session:
		return
	var message: String = shop.run_computer_action(worker.station, session, action, key, value)
	if action != "close":
		computer_notice.rpc_id(worker.peer,session,message)

@rpc("authority","call_remote","reliable")
func computer_opened(session: int) -> void:
	if is_guest():
		shop._show_computer(session)

@rpc("authority","call_remote","reliable")
func computer_notice(session: int, message: String) -> void:
	if is_guest() and shop.computer_session == session and shop.computer_os.visible:
		shop.computer_os.report(message)

func tell_worker(worker, message: String) -> void:
	if active and worker.peer != 0:
		guest_notice.rpc_id(worker.peer,message)

func tell_everyone(message: String) -> void:
	for w in stations:
		tell_worker(w,message)

@rpc("authority","reliable")
func guest_notice(message: String) -> void:
	shop._tell(message)

func _snapshot() -> Dictionary:
	var data: Dictionary = shop.capture_state(true)
	var views := [shop.avatar_view()]
	var online := [true]
	for w in stations:
		views.append(w.view.global_transform)
		online.append(w.peer != 0)
		data.workers[w.station-1].erase("token")
	data["views"] = views
	data["online"] = online
	data["crossings"] = shop.art.street.props.crossing_mask
	data["traffic"] = shop.art.street.props.traffic_state()
	data.erase("player")
	return data

# The shop state outgrows one UDP datagram once diners, crates and the lorry
# are in it; compressed it normally stays under the MTU, and falls back to a
# reliable transfer if a busy snapshot still exceeds a single datagram.
func _send_world() -> void:
	var raw := var_to_bytes(_snapshot())
	var packed := raw.compress(FileAccess.COMPRESSION_ZSTD)
	var use_reliable := packed.size() > 1300
	for w in stations:
		if w.peer != 0:
			if use_reliable:
				receive_world_reliable.rpc_id(w.peer,w.station,raw.size(),packed)
			else:
				receive_world.rpc_id(w.peer,w.station,raw.size(),packed)

@rpc("authority","call_remote","unreliable_ordered",2)
func receive_world(station: int, size: int, packed: PackedByteArray) -> void:
	_unpack_world(station, size, packed)

@rpc("authority","call_remote","reliable",2)
func receive_world_reliable(station: int, size: int, packed: PackedByteArray) -> void:
	_unpack_world(station, size, packed)

func _unpack_world(station: int, size: int, packed: PackedByteArray) -> void:
	if not is_guest() or not shop.service or size <= 0 or size > 262144 or station < 2 or station > MAX_FRIENDS+1:
		return
	var data = bytes_to_var(packed.decompress(size,FileAccess.COMPRESSION_ZSTD))
	if data is Dictionary:
		my_station = station
		_apply_world(data)

func _apply_world(data: Dictionary) -> void:
	shop.apply_shared(data,SNAP_INTERVAL)
	host_crossings = data.get("crossings", 0)
	shop.art.street.props.apply_traffic(data.get("traffic", []))
	var mine: Dictionary = data.workers[my_station-1]
	hands_seen = data.workers.map(func(w): return w.hand)
	var shown := []
	for i in range(data.workers.size()):
		var station := i + 1
		if station == my_station or not data.online[i]:
			continue
		_avatar(station,data.views[i],data.workers[i].hand,data.workers[i].folds,SNAP_INTERVAL)
		shown.append(station)
	_hide_avatars_except(shown)
	if shop.hand!=mine.hand or shop.local_worker.dough_folds!=mine.folds or shop.local_worker.stock!=mine.stock:
		shop._set_hand(mine.hand,mine.folds,mine.stock)
