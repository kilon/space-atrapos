extends RefCounted
## Extrude faces (E; a double-click on already selected faces, then drag - design §4.7): the selected faces pushed out
## `depth` metres, region by region (faces joined by edges move together; mode "individual": each face on its own) -
## each region's rim edge gets a side quad (corner 0 at the old rim, so its v runs up the side), rim edges' shapes
## copied onto the new rim, sharp flags kept, the sides in the material of the face they rose from. All quads.
## Refused: nothing selected; a positive / negative object left open by it (a neutral one may be open).
##   run(o, sel, {depth: float, mode: "region" | "individual"}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var faces := U.faces_of(o, sel)
	if faces.is_empty():
		return U.fail(o, sel, "Extrude: select faces first")
	var d := float(args.get("depth", 0.1))
	var w := ECO.copy(o)
	if str(args.get("mode", "region")) == "individual":
		for fi in faces:
			K._extrude_region(w, [fi], d)
		K._compact(w)
	else:
		K.extrude_faces(w, faces, d)
	var out := U.checked(w, U.faces_sel(w, faces), o, sel, "Extrude")
	if out["error"] == "" and int(o.get("state", 0)) != ECO.NEUTRAL and not ECO.is_closed(w):
		return U.fail(o, sel, "Extrude: refused - a %s object must stay closed" % ("positive" if int(o["state"]) == ECO.POSITIVE else "negative"))
	return out
