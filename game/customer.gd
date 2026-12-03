extends "res://people/person_mh.gd"
## Select the same guest outfit on the host, peers and after a reload.

func build(art, shirt_tint := "") -> void:
	var actor := get_parent()
	if actor and "uid" in actor:
		var index := maxi(0,int(actor.get("uid"))-1)
		body = (index % Body.size()) as Body
		shirt_tint = SHIRTS[index % SHIRTS.size()]
	super.build(art, shirt_tint)
