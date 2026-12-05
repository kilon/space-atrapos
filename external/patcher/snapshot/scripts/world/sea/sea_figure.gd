class_name SeaFigure
extends Node3D
## One of the sea's people near you (CosmosSea): a ship's crew, a harbourmaster, a passenger,
## a docker carrying a jar - an empire's android (CosmosNpc.people_id / dress), unarmed, put
## where CosmosSea says each frame (its place a function of the ship's clock: a path between
## points on the quay and on the deck, walked at a pace), playing the clip it says - nothing of
## its own to decide, nothing saved. `key`: whose it is (CosmosSea keeps them by it).

var key := ""
var empire := ""
var model_id := ""
var _anim: AnimationPlayer
var _clip := ""
var _face := Vector3.FORWARD


func setup(k: String, emp: String, seed: int) -> void:
	key = k
	empire = emp
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	model_id = CosmosNpc.people_id(emp, rng)
	name = "SeaFigure"


func _ready() -> void:
	if not Stage3D.has_model(model_id):
		return
	var model: Node3D = Stage3D._scene(model_id).instantiate()
	model.rotation.y = PI
	add_child(model)
	CosmosNpc.dress(model, model_id, empire, "")
	_anim = model.find_child("AnimationPlayer", true, false)
	if _anim:
		Stage3D.loop_clips(_anim, model_id, ["walk", "idle", "sit", "carry", "carry_idle"])


## Stood at `at` (global), `up` its up, facing `face` (along the ground), doing `clip`.
func put(at: Vector3, up: Vector3, face: Vector3, clip: String) -> void:
	var f := face - up * face.dot(up)
	if f.length() > 0.05:
		_face = _face.slerp(f.normalized(), 0.25) if _face.dot(f.normalized()) > -0.9 else f.normalized()
	var fl := _face - up * _face.dot(up)
	if fl.length() < 0.01:
		fl = up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD)
	global_transform = Transform3D(Basis.looking_at(fl.normalized(), up), at)
	play(clip)


func play(clip: String) -> void:
	if _anim == null:
		return
	if not _anim.has_animation(clip):
		clip = "idle" if _anim.has_animation("idle") else "walk"
	if clip != _clip:
		_anim.play(clip, 0.3)
		_clip = clip


## Along a path of global points `pts` at `speed` m/s, `t` s since it set out: [where, facing, arrived].
static func along(pts: Array, t: float, speed := 1.3) -> Array:
	var s := maxf(t, 0.0) * speed
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var L := a.distance_to(b)
		if s <= L:
			return [a.lerp(b, s / maxf(L, 0.001)), (b - a), false]
		s -= L
	var n := pts.size()
	return [pts[n - 1], (pts[n - 1] - pts[maxi(n - 2, 0)]) if n > 1 else Vector3.FORWARD, true]


## A path's length (m).
static func length_of(pts: Array) -> float:
	var L := 0.0
	for i in pts.size() - 1:
		L += (pts[i] as Vector3).distance_to(pts[i + 1])
	return L
