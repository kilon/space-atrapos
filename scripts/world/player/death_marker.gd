extends Control
## Where you fell (on foot, downed - Cosmos.walker_downed): marked till you come back to it or fall elsewhere. A beam of
## red light up from the spot and a ring on the ground there (children of its planet: they turn with it), and on the HUD
## a marker over it - "Where you fell" and how far - held to the screen's edge when it's off it. Kept in your save
## (CosmosGame.extra["death_at"]: the planet's name, the spot planet-local). Gone within REACHED m of it.
## A child of the HUD named "DeathMarker" (made when missing - Cosmos._life); no class_name: loaded by path, hot-reloads.

const REACHED := 4.0        # m: there - the mark gone
const BEAM_H := 70.0        # m: the beam's height
const COL := Color(1.0, 0.32, 0.25)
const SCRIPT := "res://scripts/world/player/death_marker.gd"

var cosmos: Node
var _beam: Node3D


## You fell at `w`'s feet: marked there (the old mark gone).
static func fell(cosmos: Node, w: Node3D) -> void:
	var pl = w.get("planet")
	if pl == null or w.get("deck") != null:
		return
	var at: Vector3 = pl.to_local(w.global_position)
	CosmosGame.extra["death_at"] = {"planet": str(pl.rec.get("name", "")), "at": [at.x, at.y, at.z]}
	var m := ensure(cosmos)
	if m:
		m._drop_beam()


## The HUD's mark, made if a fall is on record and it's missing (each life tick: after a load, after a reload).
static func ensure(cosmos: Node) -> Control:
	if cosmos == null or cosmos.get("hud") == null or not CosmosGame.extra.has("death_at"):
		return null
	var hud: Control = cosmos.hud
	var m := hud.get_node_or_null("DeathMarker") as Control
	if m == null:
		m = (load(SCRIPT) as GDScript).new()
		m.name = "DeathMarker"
		m.cosmos = cosmos
		hud.add_child(m)
	return m


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Its planet (the one you're on, if it's the one you fell on) and the spot, planet-local - or null.
func _where() -> Array:
	var rec: Variant = CosmosGame.extra.get("death_at")
	if not (rec is Dictionary) or cosmos == null:
		return []
	var w = cosmos.get("walker")
	var pl = w.get("planet") if w != null and is_instance_valid(w) else null
	if pl == null and cosmos.has_method("life_planet"):
		pl = cosmos.life_planet()
	if pl == null or str(pl.rec.get("name", "")) != str(rec.get("planet", "")):
		return []
	var a: Array = rec.get("at", [0, 0, 0])
	return [pl, Vector3(float(a[0]), float(a[1]), float(a[2]))]


func _drop_beam() -> void:
	if _beam != null and is_instance_valid(_beam):
		_beam.queue_free()
	_beam = null


func _make_beam(pl: Node3D, at: Vector3) -> void:
	_beam = Node3D.new()
	_beam.name = "DeathBeam"
	pl.add_child(_beam)
	var up := at.normalized()
	var f := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	_beam.basis = Basis(f, up, f.cross(up)).orthonormalized()
	_beam.position = at
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(COL, 0.55)
	var beam := MeshInstance3D.new()   # (a thin column of light, fading out up it - its vertices' colours)
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.12
	cyl.bottom_radius = 0.22
	cyl.height = BEAM_H
	cyl.radial_segments = 10
	cyl.rings = 1
	var arr := cyl.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cs := PackedColorArray()
	for v in vs:
		cs.append(Color(1, 1, 1, clampf(0.5 - v.y / BEAM_H, 0.0, 1.0)))
	arr[Mesh.ARRAY_COLOR] = cs
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	beam.mesh = am
	beam.material_override = mat
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = Vector3(0, BEAM_H * 0.5, 0)
	_beam.add_child(beam)
	var ring := MeshInstance3D.new()   # (and a ring on the ground round the spot)
	var tor := TorusMesh.new()
	tor.inner_radius = 0.9
	tor.outer_radius = 1.05
	tor.rings = 32
	tor.ring_segments = 6
	ring.mesh = tor
	var rm := mat.duplicate() as StandardMaterial3D
	rm.vertex_color_use_as_albedo = false
	rm.albedo_color = Color(COL, 0.8)
	ring.material_override = rm
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.position = Vector3(0, 0.08, 0)
	_beam.add_child(ring)


func _process(_delta: float) -> void:
	var wh := _where()
	if wh.is_empty():
		_drop_beam()
		visible = false
		if not CosmosGame.extra.has("death_at"):
			queue_free()
		return
	var pl: Node3D = wh[0]
	var at: Vector3 = wh[1]
	if _beam == null or not is_instance_valid(_beam) or _beam.get_parent() != pl:
		_drop_beam()
		_make_beam(pl, at)
	var w = cosmos.get("walker")
	if w != null and is_instance_valid(w) and not w.get("downed") and w.get("planet") == pl \
			and pl.to_local(w.global_position).distance_to(at) < REACHED:
		CosmosGame.extra.erase("death_at")   # (back where you fell: done)
		_drop_beam()
		queue_free()
		return
	visible = true
	queue_redraw()


func _draw() -> void:
	var wh := _where()
	var cam := get_viewport().get_camera_3d()
	if wh.is_empty() or cam == null:
		return
	var pl: Node3D = wh[0]
	var at: Vector3 = wh[1]
	var p: Vector3 = pl.to_global(at.normalized() * (at.length() + 1.5))   # (a little over the ground)
	var vs := get_viewport_rect().size
	var c := vs * 0.5
	var s: Vector2
	var on := false
	if cam.is_position_behind(p):
		s = c - (cam.unproject_position(p) - c)
	else:
		s = cam.unproject_position(p)
		on = Rect2(Vector2.ZERO, vs).grow(-40).has_point(s)
	if not on:   # (off the screen: held to its edge, toward it)
		var dir := (s - c)
		if dir.length() < 1.0:
			dir = Vector2.DOWN
		var k := minf((vs.x * 0.5 - 50.0) / maxf(absf(dir.x), 1e-3), (vs.y * 0.5 - 50.0) / maxf(absf(dir.y), 1e-3))
		s = c + dir * k
	var r := 9.0   # (a red marker pointing down at the spot)
	var tri := PackedVector2Array([s + Vector2(-r, -r * 1.6), s + Vector2(r, -r * 1.6), s])
	draw_colored_polygon(tri, COL)
	draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.7), 1.5)
	var dist: float = (cam.global_position).distance_to(p)
	var txt := "Where you fell  %s" % (("%d m" % roundi(dist)) if dist < 1000.0 else ("%.1f km" % (dist / 1000.0)))
	var font := get_theme_default_font()
	var fs := maxi(16, int(Settings.MIN_FONT))
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tp := Vector2(clampf(s.x - tw * 0.5, 8.0, vs.x - tw - 8.0), s.y - r * 1.6 - 8.0)
	draw_string_outline(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.75))
	draw_string(font, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, COL)
