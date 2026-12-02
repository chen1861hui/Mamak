extends "res://art/person_rig.gd"
## Shared visual for diners, delivery staff and multiplayer station avatars.
const SHIRTS := ["526b68", "9b6256", "576b86", "8c805f", "754b54", "516950"]

func build(art, shirt_tint := "456365") -> void:
	var actor := get_parent()
	if actor and "uid" in actor:
		var index := maxi(0,int(actor.get("uid"))-1)
		body = Body.WOMAN if index % 3 == 1 else Body.MAN
		shirt_tint = SHIRTS[index % SHIRTS.size()]
	super.build(art, shirt_tint)
