extends Node3D

# One walk-in customer of a business day: waits for a clean table, orders a
# roti kosong, eats, settles at BAYAR and leaves through the front bay.
enum Stage { QUEUE, ARRIVING, GREETING, HEARD, CARRY_NOTE, COOKING, EATING, WALK_TO_TILL, PAYMENT, LEAVING }
const WALK_SPEED := 1.15
var uid := 0
var number := 0
var table := 0
var stage := Stage.QUEUE
var eating_time := 0.0
var served_id := 0
var till_turn := 0
var path: Array = []
var person
var target: StaticBody3D

func build(art) -> void:
	person = preload("res://customer.gd").new()
	add_child(person)
	person.build(art)
	target = art.surface(self,Vector3(0,0.96,0),Vector3(0.47,1.54,0.39),"guest")
	target.set_meta("guest",uid)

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
	person.pose(seated(),0.0)
	target.position.y = 0.70 if seated() else 0.96

func capture() -> Dictionary:
	return {"uid":uid,"number":number,"table":table,"stage":stage,"eat":eating_time,"served":served_id,
		"turn":till_turn,"path":path.duplicate(),"pos":position,"yaw":rotation.y}

func apply(state: Dictionary, animate_dt := 0.0) -> void:
	number = state.number
	table = state.table
	stage = state.stage
	eating_time = state.eat
	served_id = state.served
	till_turn = state.turn
	path = state.path.duplicate()
	var moved: bool = position.distance_to(state.pos) > 0.01
	position = state.pos
	rotation.y = state.yaw
	if seated():
		settle(rotation.y)
	else:
		person.pose(false,animate_dt if moved else 0.0)
		target.position.y = 0.96
