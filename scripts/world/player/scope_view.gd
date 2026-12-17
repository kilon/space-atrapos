extends RefCounted
## Through the scope (no class_name: loaded by path - `load("res://scripts/world/player/scope_view.gd")`): aiming down the
## sights (the walker's "ads_k") in first person with a scoped weapon - one whose Gear entry has "scope" (its zoom: the
## Marksman Rifle), or any gun with the Long Scope mod fitted (MOD_ZOOM) - the view goes through its lens: the weapon's
## copy (fp_gun.gd) put away from the view, the field drawn in by the zoom, and the scope's picture over it - the dark
## tube round a round lens, a fine crosshair with heavy posts at its ends, a red dot in the middle, the glass's tint.
## A CanvasLayer of the camera's ("ScopeView", made when missing) - drawn by one canvas shader (Godot's own).

const BUILT_IN_ZOOM := 2.0   # (the automaton's rifle's own scope - the laser, pulse, plasma, rail, cryo rifles' model)
const MOD_ZOOM := 2.5        # (a gun with the Long Scope mod)
const IN_FROM := 0.7         # ads_k from which the scope's picture fades in...
const LAYER := -1            # (over the world, under every layer of the HUD)

const SHADER := """
shader_type canvas_item;
uniform float k = 0.0;
void fragment() {
	vec2 sz = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (FRAGCOORD.xy - sz * 0.5) / (sz.y * 0.5);   // (-1..1 up the screen; wider across)
	float r = length(p);
	float R = 0.9;
	float px = 2.0 / sz.y;
	float outside = smoothstep(R - px, R + px, r);
	float rim = smoothstep(R - 0.08, R, r);              // (the tube's shadow round the lens's edge)
	float thin = 0.0016 + px * 0.5;
	float hair = max(step(abs(p.y), thin) * step(0.035, abs(p.x)), step(abs(p.x), thin) * step(0.035, abs(p.y)));
	float post = max(step(abs(p.y), 0.011) * step(0.48, abs(p.x)), step(abs(p.x), 0.011) * step(0.48, abs(p.y)));
	float ticks = 0.0;
	for (int i = 1; i <= 4; i++) {                       // (marks along the lines below and across: holds for range)
		float t = float(i) * 0.09;
		ticks = max(ticks, step(abs(abs(p.x) - t), thin * 1.6) * step(abs(p.y), 0.012));
		ticks = max(ticks, step(abs(p.y - t), thin * 1.6) * step(abs(p.x), 0.012));   // (FRAGCOORD: y down - below the dot)
	}
	float ink = max(max(hair, post), ticks) * (1.0 - outside);
	float dot_ = 1.0 - smoothstep(0.006, 0.006 + px * 1.5, r);
	vec4 c = vec4(0.0, 0.0, 0.0, max(outside, rim * 0.75));
	c = mix(c, vec4(0.02, 0.02, 0.02, 0.92), ink);
	c = mix(c, vec4(0.95, 0.12, 0.08, 1.0), dot_);
	c.rgb = mix(vec3(0.03, 0.07, 0.05), c.rgb, step(0.01, c.a));   // (the glass: a faint green cast)
	c.a = max(c.a, 0.06 * (1.0 - outside));
	COLOR = vec4(c.rgb, c.a * k);
}
"""


## The zoom of `w`'s weapon's scope (0: none).
static func zoom_of(w: Node3D) -> float:
	if not w.has_method("loadout"):
		return 0.0
	var lo: Dictionary = w.loadout()
	var kind := Gear.kind_of(str(lo.get("weapon", "")))
	var z := float((Gear.FOOT.get(kind, {}) as Dictionary).get("scope", 0.0))
	if z <= 0.0 and kind != "" and Gear.FOOT.has(kind) and not bool(Gear.FOOT[kind].get("melee", false)) \
			and not load("res://scripts/world/models/equip_rig.gd").LOOK.has_look(kind):
		z = BUILT_IN_ZOOM   # (worn as the automaton's own rifle - its model has a scope on its rail: looked through)
	if kind != "" and not bool((Gear.FOOT.get(kind, {}) as Dictionary).get("melee", false)):
		for slot in ["mod1", "mod2"]:
			if Gear.kind_of(str(lo.get(slot, ""))) == "scope":
				z = maxf(z, MOD_ZOOM)
	return z


## (Each frame, through your eyes - CosmosCam) How far into the scope (0..1); the picture shown, the weapon's copy hidden.
## `base_fov` the view's own: returns the field wanted ( -1: no scope - the camera's own ADS).
static func step(cam: Camera3D, w: Node3D, ads: float, base_fov: float) -> float:
	var z := zoom_of(w) if ads > 0.0 else 0.0
	var k := smoothstep(IN_FROM, 1.0, ads) if z > 1.0 else 0.0
	var layer := cam.get_node_or_null("ScopeView") as CanvasLayer
	if layer == null:
		if k <= 0.0:
			return -1.0
		layer = CanvasLayer.new()
		layer.name = "ScopeView"
		layer.layer = LAYER
		var rect := ColorRect.new()
		rect.name = "Lens"
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = SHADER
		var mat := ShaderMaterial.new()
		mat.shader = sh
		rect.material = mat
		layer.add_child(rect)
		cam.add_child(layer)
	layer.visible = k > 0.0
	if layer.layer != LAYER:
		layer.layer = LAYER
	var lens := layer.get_node("Lens") as ColorRect
	var sm := lens.material as ShaderMaterial
	if sm.shader.code != SHADER:
		sm.shader.code = SHADER   # (the file's picture edited live: drawn again)
	sm.set_shader_parameter("k", k)
	var gun := cam.get_node_or_null("FPGun") as Node3D
	if gun and k > 0.5:
		gun.visible = false   # (the eye at the scope: the rifle out of the picture)
	if z <= 1.0:
		return -1.0
	return lerpf(base_fov, base_fov / z, k)
