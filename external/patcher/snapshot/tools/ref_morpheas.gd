extends RefCounted
## Morpheas's annotations <-> an asset's reference workspace (tools/ref_compare.py notes / mark / unmark run it; a
## LiveLink snippet, `const A` filled in: {op, marks}). Morpheas: found in the tree; its modelling (MorpheasModel.ed -
## the MeshEditor) holds the strokes (editor/mesh/annotate.gd: [{pts, n, w, c}], world space of its view).
##   pull    the strokes (in the model's space) and the entry open (its look's source)
##   mark    `marks` [{tag, c, box: [x0,y0,z0, x1,y1,z1]}] drawn as boxes of strokes (each tagged "ref:<tag>" - an undo
##           step); the user's own strokes kept
##   unmark  the marked strokes taken away (theirs kept)

const A := {}
const ANN := "res://scripts/editor/mesh/annotate.gd"

var tree: SceneTree   # (set by LiveLink)


func run():
	var mo: Node = null
	for n in tree.root.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc and sc.resource_path == "res://scripts/editor/morpheas/morpheas.gd":
			mo = n
			break
	if mo == null:
		return {"error": "Morpheas isn't open (Talos > Morpheas)"}
	var ed: Node = mo.model.ed if mo.get("model") != null else null
	if ed == null:
		return {"error": "Morpheas's modelling isn't open"}
	var ann = load(ANN)
	var to_model := Transform3D.IDENTITY
	var mdl: Variant = ed.get("model")
	if mdl is Node3D and (mdl as Node3D).is_inside_tree():
		to_model = (mdl as Node3D).global_transform.affine_inverse()
	var list: Array = ann.strokes(ed)
	match str(A.get("op", "pull")):
		"pull":
			var out := []
			var i := 0
			for st in list:
				if str(st.get("tag", "")).begins_with("ref:"):
					continue   # (ours, not the user's)
				i += 1
				var pts := []
				for q in (st["pts"] as PackedVector3Array):
					var m3: Vector3 = to_model * q
					pts.append([snappedf(m3.x, 0.0001), snappedf(m3.y, 0.0001), snappedf(m3.z, 0.0001)])
				out.append({"id": "S%d" % i, "c": str(st.get("c", "#40e6ff")), "pts": pts})
			var src := str((mo.adapter as Dictionary).get("source", "")) if mo.get("adapter") is Dictionary else ""
			return {"strokes": out, "entry": str((mo.adapter as Dictionary).get("id", "")), "source": src}
		"mark", "unmark":
			var keep := []
			for st in list:
				if not str(st.get("tag", "")).begins_with("ref:"):
					keep.append(st)
			var n_new := 0
			if str(A["op"]) == "mark":
				var to_world := to_model.affine_inverse()
				for mk in A.get("marks", []):
					var b: Array = mk["box"]
					var lo := Vector3(b[0], b[1], b[2])
					var hi := Vector3(b[3], b[4], b[5])
					var g := (hi - lo).length() * 0.04   # (w: the ribbon's width in metres, like a drawn stroke's)
					lo -= Vector3.ONE * g
					hi += Vector3.ONE * g
					# the box's 12 edges, a stroke each (strokes are polylines)
					var cs := []
					for k in 8:
						cs.append(Vector3(hi.x if k & 1 else lo.x, hi.y if k & 2 else lo.y, hi.z if k & 4 else lo.z))
					for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]:
						var pts := PackedVector3Array()
						for t in 9:
							pts.append(to_world * (cs[e[0]] as Vector3).lerp(cs[e[1]], t / 8.0))
						keep.append({"pts": pts, "n": Vector3.FORWARD, "w": maxf((hi - lo).length() * 0.006, 0.002), "c": str(mk.get("c", "ff8a20")),
							"tag": "ref:" + str(mk.get("tag", ""))})
					n_new += 1
			ann.change(ed, "Reference marks" if str(A["op"]) == "mark" else "Reference marks cleared", keep)
			return {"marked": n_new, "strokes": keep.size()}
	return {"error": "op?"}
