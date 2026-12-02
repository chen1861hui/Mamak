extends Node

const PORT := 27418
const SNAP_INTERVAL := 0.075
const Worker = preload("res://shift_worker.gd")
const Person = preload("res://customer.gd")
var shop
var active := false
var connecting := false
var guest_client := false
var remote_id := 0
var remote_worker := Worker.new()
var remote_person: Node3D
var held_model: Node3D
var displayed_item := ""
var displayed_folds := 0
var queued_actions: Array[Dictionary] = []
var cadence := 0.0
var lobby := VBoxContainer.new()
var address := LineEdit.new()
var network_status := Label.new()
var connection_wait := 0.0
var host_button := Button.new()

func setup(scene) -> void:
	shop = scene
	remote_worker.view = Node3D.new()
	add_child(remote_worker.view)
	multiplayer.connected_to_server.connect(_joined)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_host_left)
	multiplayer.peer_disconnected.connect(_peer_left)

func build_menu(list: VBoxContainer) -> void:
	list.add_child(lobby)
	var row := HBoxContainer.new()
	lobby.add_child(row)
	host_button.text = "双人开店 · 直连"
	row.add_child(host_button)
	host_button.pressed.connect(open_room)
	address.placeholder_text = "房主 IPv4 地址"
	address.custom_minimum_size.x = 185
	row.add_child(address)
	var join_button := Button.new()
	join_button.text = "加入双人店"
	row.add_child(join_button)
	join_button.pressed.connect(func(): join_room(address.text.strip_edges()))
	list.add_child(network_status)
	network_status.text = "双人测试：同一局域网内用房主 IPv4 地址加入。"

func set_resume_hint(saved: bool) -> void:
	host_button.text = "双人开店 · 继续存档" if saved else "双人开店 · 直连"

func show_lobby(on: bool) -> void:
	lobby.visible = on
	network_status.visible = on or active

func open_room() -> void:
	if shop.started or connecting:
		return
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT,1)!=OK:
		network_status.text = "开店失败，UDP %d 可能已被占用。" % PORT
		return
	multiplayer.multiplayer_peer = peer
	active = true
	var ips := []
	for ip in IP.get_local_addresses():
		if "." in ip and not ip.begins_with("127.") and not ip.begins_with("169.254."):
			ips.append(ip)
	network_status.text = "房主地址 %s　·　UDP %d" % [" / ".join(ips),PORT]
	shop._start_shift(true)
	shop._tell("已开双人店。Esc 菜单可查看房主地址。")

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
	remote_id = 1
	network_status.text = "已连接到房主　·　双人教学"
	shop.start.disabled = false
	shop._start_shift(true)
	shop.player.position.x += 0.8
	ready_for_shift.rpc_id(1)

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

func _peer_left(id: int) -> void:
	if not guest_client and id==remote_id:
		remote_id = 0
		queued_actions.clear()
		if remote_person:
			remote_person.hide()
		shop._tell("店员已离开。二号工位手上的餐具和食物保留到重进。")

func close() -> void:
	active = false
	connecting = false
	guest_client = false
	remote_id = 0
	queued_actions.clear()
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()

func is_guest() -> bool:
	return active and guest_client

@rpc("any_peer","reliable")
func ready_for_shift() -> void:
	if active and multiplayer.is_server():
		remote_id = multiplayer.get_remote_sender_id()
		shop._tell("店员加入了这家店。")
		_send_world()

func _valid_pose(view: Transform3D) -> bool:
	return view.is_finite() and absf(view.origin.x)<=8.1 and view.origin.z>=-3.0 and view.origin.z<=9.1 and view.origin.y>0.4 and view.origin.y<2.5 and absf(view.basis.determinant()-1.0)<0.02

@rpc("any_peer","call_remote","unreliable_ordered",1)
func worker_pose(view: Transform3D) -> void:
	if active and multiplayer.is_server() and multiplayer.get_remote_sender_id()==remote_id and _valid_pose(view):
		remote_worker.view.global_transform = view.orthonormalized()

func _avatar(view: Transform3D,item: String,folds: int,dt: float) -> void:
	if not remote_person:
		remote_person = Person.new()
		add_child(remote_person)
		remote_person.build(shop.art)
		shop.art.box(remote_person,Vector3(0,1.04,0.125),Vector3(0.31,0.54,0.018),shop.art.material("294d3c"))
	remote_person.show()
	var feet := Vector3(view.origin.x,0,view.origin.z)
	var walking := remote_person.position.distance_to(feet)>0.015
	remote_person.position = feet
	remote_person.rotation.y = atan2(-view.basis.z.x,-view.basis.z.z)
	remote_person.pose(false,dt if walking else 0.0)
	if displayed_item!=item or displayed_folds!=folds:
		displayed_item=item
		displayed_folds=folds
		if held_model:
			held_model.queue_free()
			held_model=null
		if item!="":
			held_model=shop.item_model(remote_person,item,folds)
			held_model.position=Vector3(-0.19,0.95,0.22)

func tick(dt: float) -> void:
	if not active or not remote_id:
		return
	if not guest_client:
		for request in queued_actions:
			_apply_action(request)
		queued_actions.clear()
	cadence += dt
	if cadence < SNAP_INTERVAL:
		return
	if guest_client:
		worker_pose.rpc_id(1,shop.cam.global_transform)
	else:
		_avatar(remote_worker.view.global_transform,remote_worker.hand,remote_worker.dough_folds,cadence)
		_send_world()
	cadence = 0.0

func send_action(action: String) -> void:
	if shop.hit.is_empty():
		return
	var body: Node = shop.hit.collider
	interact.rpc_id(1,action,shop.cam.global_transform,shop._tag(),int(body.get_meta("id",0)),shop.hand,shop.placing,shop.angle)

@rpc("any_peer","reliable")
func interact(action: String,view: Transform3D,tag: String,dish_id: int,hand: String,free: bool,yaw: float) -> void:
	if not multiplayer.is_server() or multiplayer.get_remote_sender_id()!=remote_id or not active:
		return
	if action not in ["use","knead","flip","stretch","lift_dough"] or not _valid_pose(view) or not is_finite(yaw) or queued_actions.size()>=8:
		return
	queued_actions.append({"action":action,"view":view.orthonormalized(),"tag":tag,"id":dish_id,"hand":hand,"free":free,"yaw":yaw})

func _apply_action(request: Dictionary) -> void:
	if remote_worker.hand!=request.hand or not shop.service or shop.service.closed or shop.service.bankrupt:
		return
	var view: Transform3D = request.view
	var query := PhysicsRayQueryParameters3D.create(view.origin,view.origin-view.basis.z*shop.REACH,1,[shop.player.get_rid()])
	var picked: Dictionary = shop.get_world_3d().direct_space_state.intersect_ray(query)
	if picked.is_empty() or picked.collider.is_queued_for_deletion() or picked.collider.get_meta("tag","")!=request.tag or int(picked.collider.get_meta("id",0))!=request.id:
		return
	if shop.flipping and request.tag=="grill":
		return
	remote_worker.view.global_transform = view
	remote_worker.hit = picked
	remote_worker.placing = request.free and remote_worker.hand!=""
	remote_worker.angle = request.yaw
	shop.actor = remote_worker
	shop._act(request.action)
	shop.actor = shop.local_worker

func tell_guest(message: String) -> void:
	if remote_id:
		guest_notice.rpc_id(remote_id,message)

@rpc("authority","reliable")
func guest_notice(message: String) -> void:
	shop._tell(message)

func _snapshot() -> Dictionary:
	var data: Dictionary = shop.capture_state()
	data["face"] = shop.face
	data["host"] = shop.cam.global_transform
	data["bread_pose"] = shop.bread.transform if shop.bread else Transform3D.IDENTITY
	data["flip"] = shop.flipping
	data["tool"] = shop.spatula.global_transform
	data.erase("player")
	return data

# The shop state outgrows one UDP datagram once diners, crates and the lorry
# are in it; compressed it stays under the MTU so a lost fragment cannot drop it.
func _send_world() -> void:
	var raw := var_to_bytes(_snapshot())
	receive_world.rpc_id(remote_id,raw.size(),raw.compress(FileAccess.COMPRESSION_ZSTD))

@rpc("authority","call_remote","unreliable_ordered",2)
func receive_world(size: int, packed: PackedByteArray) -> void:
	if not is_guest() or not shop.service or size <= 0 or size > 262144:
		return
	var data = bytes_to_var(packed.decompress(size,FileAccess.COMPRESSION_ZSTD))
	if data is Dictionary:
		_apply_world(data)

func _apply_world(data: Dictionary) -> void:
	shop.apply_shared(data,SNAP_INTERVAL)
	var host_worker: Dictionary = data.workers[0]
	var mine: Dictionary = data.workers[1]
	_avatar(data.host,host_worker.hand,host_worker.folds,SNAP_INTERVAL)
	if shop.hand!=mine.hand or shop.local_worker.dough_folds!=mine.folds or shop.local_worker.stock!=mine.stock:
		shop._set_hand(mine.hand,mine.folds,mine.stock)
	shop.face=data.face
	if shop.bread:
		shop.bread.transform=data.bread_pose
		shop._color_bread()
	shop.flipping=data.flip
	if shop.flipping:
		shop.spatula.visible=true
		shop.spatula.global_transform=data.tool
