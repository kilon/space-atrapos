class_name StarLook
extends RefCounted
## The system's star's look (CosmosStar places it): a boiling sphere (star.gdshader:
## its StarGen colours - dark, mid, hot) and two glows round it seen from anywhere in
## the system (glow.gdshader: the corona's colour).
## Edited live in Morpheas (Talos): this file is the "Stars" entry's source.

const SHADER := preload("res://shaders/world/star.gdshader")
const GLOW := preload("res://shaders/world/glow.gdshader")
const FX := preload("res://scripts/world/fx/fx_ec.gd")   # (ECurve cages - switched off: fx_ec.on())
const SEGMENTS := 96            # round the sphere
const HALO := [5.0, 0.9, 0.2]   # the near glow: [size (x the radius), intensity, core]
const GLARE := [16.0, 0.12, 0.0]   # the far one

## The whole star's properties (AssetProps - Morpheas's Properties tab), each at a default that is the star as the
## game makes it (the game passes none): its size and tint, all of it at once.
const PROPS := [
	["Whole star", [
		["star_scale", 1.0, 0.25, 3.0, "The whole star's size, its body and its glows together (x its own)."],
		["star_hue", 0.0, -0.5, 0.5, "Every colour of it turned round the colour wheel (a whole turn is 1)."],
		["star_warmth", 0.0, -1.0, 1.0, "Every colour of it warmer, towards red (over 0), or cooler, towards blue (under 0)."],
	]],
	["Light", [
		["glow_scale", 1.0, 0.3, 3.0, "Both glows' size together (x their own): how far its light reaches round it."],
		["glow_brightness", 1.0, 0.0, 3.0, "Both glows' brightness together (x their own)."],
		["glow_cores", 0.0, 0.0, 0.5, "Both glows' bright middles widened (added to their share of the radius)."],
	]],
]

## Its parts (AssetParts): the body (the sphere) and the corona round it (the two glows).
const PARTS := [
	["body", "Body", "Star bodies", [
		["Shape", [
			["body_radius", 1.0, 0.3, 2.0, "The sphere's radius (x the star's own): the glows keep theirs."],
			["body_segments", 96, 12, 192, "The sphere's segments round its equator: fewer for a faceted ball."],
			["body_rings", 48, 6, 96, "The sphere's rings from pole to pole."],
			["body_oblate", 1.0, 0.5, 1.5, "Its height between the poles (x its width): flattened by its spin, or drawn out."],
			["body_half", 0, ["whole", "a hemisphere"], "The whole sphere, or only its northern half."],
			["body_tilt", 0.0, -90.0, 90.0, "Its axis tilted from upright (degrees)."],
			["body_spin", 0.0, -180.0, 180.0, "The sphere turned on its axis (degrees): where its seams fall."],
			["body_offset", 0.0, -0.5, 0.5, "The body moved off the middle of its glows (x its radius)."],
		]],
		["Surface", [
			["body_brightness", 1.6, 0.2, 4.0, "How bright its surface burns."],
			["dark_depth", 0.6, 0.0, 1.0, "How dark its cooler patches are, from its own colour (1 black)."],
			["hot_lift", 0.6, 0.0, 1.0, "How white its hottest patches are, from its own colour (1 white)."],
			["body_hue", 0.0, -0.5, 0.5, "Its surface's colours turned round the colour wheel (a whole turn is 1)."],
			["body_saturation", 1.0, 0.0, 2.0, "How strong its surface's colours are (x their own; 0 grey)."],
			["body_value", 1.0, 0.3, 2.0, "How light its surface's colours are (x their own)."],
			["spots", 0.0, 0.0, 1.0, "Its middle colour darkened towards its cool patches: a spotted, dimmer star."],
		]],
	]],
	["corona", "Corona", "Star coronas", [
		["Near glow", [
			["halo_size", 5.0, 1.0, 12.0, "The near glow's size (x the body's radius)."],
			["halo_intensity", 0.9, 0.0, 3.0, "How bright the near glow is."],
			["halo_core", 0.2, 0.0, 0.8, "The near glow's bright middle (its share of the glow's radius)."],
			["halo_stretch", 1.0, 0.5, 2.0, "The near glow's width against its height (1 round)."],
			["halo_turn", 0.0, -90.0, 90.0, "The near glow turned (degrees): where a stretched glow points."],
			["halo_offset", 0.0, -1.0, 1.0, "The near glow moved off the body's middle (x the body's radius)."],
		]],
		["Far glow", [
			["glare_size", 16.0, 4.0, 40.0, "The far glow's size (x the body's radius): seen from across the system."],
			["glare_intensity", 0.12, 0.0, 1.0, "How bright the far glow is."],
			["glare_core", 0.0, 0.0, 0.8, "The far glow's bright middle (its share of the glow's radius)."],
			["glare_stretch", 1.0, 0.3, 3.0, "The far glow's width against its height: a flare drawn out sideways (over 1)."],
			["glare_turn", 0.0, -90.0, 90.0, "The far glow turned (degrees): where a drawn-out flare points."],
		]],
		["Colour", [
			["corona_hue", 0.0, -0.5, 0.5, "The glows' colour turned round the colour wheel (a whole turn is 1)."],
			["corona_saturation", 1.0, 0.0, 2.0, "How strong the glows' colour is (x its own; 0 white light)."],
			["corona_value", 1.0, 0.3, 2.0, "How light the glows' colour is (x its own)."],
			["corona_mix", 0.0, 0.0, 1.0, "The glows' colour taken towards the body's hottest colour (1 the same)."],
		]],
	]],
]


## A star (a node of its own, off the tree): params {radius, color, spec (Galaxy.star_spec), noise, props (its
## properties' values - AssetProps.values; none: the star as the game makes it)}.
static func build(_seed: int, params: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Star"
	dress(root, params)
	if FX.on():
		root.set_meta("ec_model", FX.model_of(root, "Star"))
	return root


## Its body and glows into `root`.
static func dress(root: Node3D, params: Dictionary) -> void:
	var P: Dictionary = params.get("props", {})
	var radius := float(params.get("radius", 8000.0)) * float(P.get("star_scale", 1.0))
	var color: Color = params.get("color", Color(1.0, 0.9, 0.6))
	var spec: Dictionary = params.get("spec", {})
	var noise: Texture3D = params.get("noise")
	var dark: Color = spec.get("c_dark", color.darkened(float(P.get("dark_depth", 0.6))))
	var mid: Color = spec.get("c_mid", color)
	var hot: Color = spec.get("c_hot", color.lightened(float(P.get("hot_lift", 0.6))))
	if float(P.get("spots", 0.0)) != 0.0:
		mid = mid.lerp(dark, float(P.get("spots", 0.0)))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("c_dark", _tint(_tone(dark, P, "body"), P))
	m.set_shader_parameter("c_mid", _tint(_tone(mid, P, "body"), P))
	m.set_shader_parameter("c_hot", _tint(_tone(hot, P, "body"), P))
	if P.has("body_brightness") and float(P["body_brightness"]) != 1.6:
		m.set_shader_parameter("brightness", float(P["body_brightness"]))
	var br := radius * float(P.get("body_radius", 1.0))
	var body := MeshInstance3D.new()
	body.name = "Body"
	if FX.on():   # (ECurve: a unit cube-sphere's cage, shared, sized by the node - the shader reads only directions)
		var half := int(P.get("body_half", 0)) == 1
		body.mesh = sphere_mesh(int(P.get("body_segments", SEGMENTS)), half)
		body.scale = Vector3(br, br * float(P.get("body_oblate", 1.0)) * (2.0 if half else 1.0), br)
	else:
		var s := SphereMesh.new()
		s.radius = br
		s.height = br * 2.0 * float(P.get("body_oblate", 1.0))
		s.radial_segments = int(P.get("body_segments", SEGMENTS))
		s.rings = int(P.get("body_rings", SEGMENTS >> 1))
		s.is_hemisphere = int(P.get("body_half", 0)) == 1
		body.mesh = s
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.set_meta("asset_part", "body")
	if float(P.get("body_tilt", 0.0)) != 0.0 or float(P.get("body_spin", 0.0)) != 0.0:
		body.rotation = Vector3(0, deg_to_rad(float(P.get("body_spin", 0.0))), deg_to_rad(float(P.get("body_tilt", 0.0))))
	body.position.x = br * float(P.get("body_offset", 0.0))
	root.add_child(body)
	var glows := [[radius * float(P.get("halo_size", HALO[0])), float(P.get("halo_intensity", HALO[1])), float(P.get("halo_core", HALO[2])),
			float(P.get("halo_stretch", 1.0)), float(P.get("halo_turn", 0.0)), radius * float(P.get("halo_offset", 0.0)), "Halo"],
		[radius * float(P.get("glare_size", GLARE[0])), float(P.get("glare_intensity", GLARE[1])), float(P.get("glare_core", GLARE[2])),
			float(P.get("glare_stretch", 1.0)), float(P.get("glare_turn", 0.0)), 0.0, "Glare"]]
	var corona: Color = spec.get("c_corona", color)
	if float(P.get("corona_mix", 0.0)) != 0.0:
		corona = corona.lerp(hot, float(P.get("corona_mix", 0.0)))
	corona = _tint(_tone(corona, P, "corona"), P)
	for g in glows:
		g[0] = float(g[0]) * float(P.get("glow_scale", 1.0))
		g[1] = float(g[1]) * float(P.get("glow_brightness", 1.0))
		g[2] = float(g[2]) + float(P.get("glow_cores", 0.0))
		var gm := ShaderMaterial.new()
		gm.shader = GLOW
		gm.set_shader_parameter("tint", corona)
		gm.set_shader_parameter("intensity", g[1])
		gm.set_shader_parameter("core", g[2])
		var size := Vector2(g[0] * float(g[3]), g[0]) if float(g[3]) != 1.0 else Vector2(g[0], g[0])
		var glow := MeshInstance3D.new()
		glow.name = str(g[6])
		if FX.on():   # (ECurve: one unit card, shared, sized by the node - glow.gdshader keeps the node's scale)
			glow.mesh = FX.card(Vector2.ONE, "fx.glow")
			glow.scale = Vector3(size.x, size.y, 1.0)
		else:
			var q := QuadMesh.new()
			q.size = size
			glow.mesh = q
		glow.material_override = gm
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow.extra_cull_margin = g[0]
		glow.set_meta("asset_part", "corona#" + str(g[6]).to_lower())
		if float(g[4]) != 0.0:
			glow.rotation.z = deg_to_rad(float(g[4]))
		glow.position.y = g[5]
		root.add_child(glow)


## The body's ECurve sphere (fx_ec): a unit cube-sphere about `segments` round (4 x res x 2^level), `half` its northern
## half (y 0..1, as SphereMesh's hemisphere of height 1); shared, its mesh kept in the ECurve cache.
static func sphere_mesh(segments: int, half := false) -> ArrayMesh:
	var level := 3 if segments >= 48 else (2 if segments >= 16 else 1)
	var res := maxi(1, roundi(segments / (4.0 * (1 << level))))
	if half and res % 2 == 1:
		res += 1
	return FX.cached_mesh("star_body|%d|%d|%s" % [res, level, half], func() -> ArrayMesh:
		return FX.sphere_rec(res, level, "fx.glow", half).mesh(["normal", "face_uv2"]))


## Where the parts meet (the asset's space): each glow round the body's middle (its frame aslant: a glow is flat - its
## shaping has its breadth to work on).
static func joints() -> Array:
	return [["body", "corona#halo", Vector3.ZERO, Vector3(1, 0.37, 0.61).normalized(), Vector3.UP],
		["body", "corona#glare", Vector3.ZERO, Vector3(0.61, 0.37, 1).normalized(), Vector3.UP]]


## A colour as part `p`'s hue, saturation and value turn it (none moved: as it was).
static func _tone(c: Color, P: Dictionary, p: String) -> Color:
	var h := float(P.get(p + "_hue", 0.0))
	var s := float(P.get(p + "_saturation", 1.0))
	var v := float(P.get(p + "_value", 1.0))
	if h == 0.0 and s == 1.0 and v == 1.0:
		return c
	return Color.from_hsv(fposmod(c.h + h, 1.0), clampf(c.s * s, 0.0, 1.0), c.v * v, c.a)


## A colour as the whole star's tint turns it.
static func _tint(c: Color, P: Dictionary) -> Color:
	var h := float(P.get("star_hue", 0.0))
	var w := float(P.get("star_warmth", 0.0))
	if h != 0.0:
		c = Color.from_hsv(fposmod(c.h + h, 1.0), c.s, c.v, c.a)
	if w != 0.0:
		c = c.lerp(Color(1.0, 0.35, 0.1, c.a) if w > 0.0 else Color(0.35, 0.55, 1.0, c.a), absf(w) * 0.6)
	return c
