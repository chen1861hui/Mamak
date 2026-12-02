extends RefCounted

# One pair of hands in the shop. The host's own station is never networked;
# stations 2–4 belong to whichever friend holds the matching player token.
var hand := ""
var dough_folds := 0
var stock := 0
var carried_served := false
var placing := false
var angle := 0.0
var hit := {}
var view: Node3D
var station := 1
var peer := 0
var token := ""
