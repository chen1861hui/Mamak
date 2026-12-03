extends Node3D

# One walk-in customer of a business day: waits for a clean table, orders a
# roti kosong, eats, settles at BAYAR and leaves through the front bay.
enum Stage { QUEUE, ARRIVING, GREETING, HEARD, CARRY_NOTE, COOKING, EATING, WALK_TO_TILL, PAYMENT, LEAVING }
const Mood = preload("res://guest_mood.gd")
const WALK_SPEED := 1.15
const THANKS_DURATION := 2.6
var uid := 0
var number := 0
var table := 0
var entry := "main"
var stage := Stage.QUEUE
var eating_time := 0.0
var patience := 0.0
var patience_limit := 0.0
var served_id := 0
var till_turn := 0
var paid := false
var thanks_timer := 0.0
var path: Array = []
var person
var mood: Mood
var thanks_label: Label3D
var target: StaticBody3D

func build(art) -> void:
	person = preload("res://customer.gd").new()
	add_child(person)
	person.build(art)
	mood = Mood.new()
	add_child(mood)
	mood.build(art)
	thanks_label = art.sign_text(self, Vector3(0, 1.96, 0), "Terima kasih!", 0.0022, Color("fff3d4"))
	thanks_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	thanks_label.shaded = false
	thanks_label.outline_size = 10
	thanks_label.outline_modulate = Color("1b3d34")
	thanks_label.visible = false
	target = art.surface(self,Vector3(0,0.96,0),Vector3(0.47,1.54,0.39),"guest")
	target.set_meta("guest",uid)
	update_mood()

func say_thanks() -> void:
	thanks_timer = THANKS_DURATION
	if thanks_label:
		thanks_label.visible = true

func tick_thanks(dt: float) -> void:
	if thanks_timer > 0.0:
		thanks_timer = maxf(0.0, thanks_timer - dt)
	if thanks_label:
		thanks_label.visible = thanks_timer > 0.0

func update_mood() -> void:
	if mood:
		mood.refresh(patience,patience_limit,seated())

func seated() -> bool:
	return stage >= Stage.GREETING and stage <= Stage.EATING

func waiting_on_staff() -> bool:
	return stage in [Stage.GREETING, Stage.HEARD, Stage.CARRY_NOTE, Stage.COOKING, Stage.PAYMENT]

func owes_money() -> bool:
	return stage in [Stage.EATING, Stage.WALK_TO_TILL, Stage.PAYMENT]

func walk(dt: float) -> bool:
	if path.is_empty():
		return true
	var point: Vector3 = path[0]
	var heading := point - position
	if heading.length() > 0.001:
		rotation.y = atan2(heading.x,heading.z)
	position = position.move_toward(point,dt*WALK_SPEED)
	person.pose(false,dt)
	if position.is_equal_approx(point):
		path.pop_front()
	return path.is_empty()

func settle(yaw: float) -> void:
	rotation.y = yaw
	_pose(0.0)
	target.position.y = 0.70 if seated() else 0.96
	update_mood()

func _pose(walk_dt: float) -> void:
	var arriving_at_till: bool = stage == Stage.PAYMENT and walk_dt == 0.0 and person.current == &"Walk"
	person.pose(seated(), walk_dt)
	if arriving_at_till:
		person.reach()

func capture() -> Dictionary:
	var data := {"uid":uid,"number":number,"table":table,"entry":entry,"stage":stage,"eat":eating_time,"served":served_id,
		"turn":till_turn,"path":path.duplicate(),"pos":position,"yaw":rotation.y,
		"patience":patience,"patience_limit":patience_limit}
	if paid:
		data["paid"] = true
	if thanks_timer > 0.0:
		data["thanks"] = thanks_timer
	return data

func apply(state: Dictionary, animate_dt := 0.0) -> void:
	number = state.number
	table = state.table
	entry = str(state.get("entry","main"))
	stage = state.stage
	eating_time = state.eat
	patience = float(state.get("patience",0.0))
	patience_limit = float(state.get("patience_limit",0.0))
	served_id = state.served
	till_turn = state.turn
	paid = bool(state.get("paid", false))
	thanks_timer = float(state.get("thanks", 0.0))
	if thanks_label:
		thanks_label.visible = thanks_timer > 0.0
	path = state.path.duplicate()
	var moved: bool = position.distance_to(state.pos) > 0.01
	position = state.pos
	rotation.y = state.yaw
	if seated():
		settle(rotation.y)
	else:
		_pose(animate_dt if moved else 0.0)
		target.position.y = 0.96
		update_mood()
