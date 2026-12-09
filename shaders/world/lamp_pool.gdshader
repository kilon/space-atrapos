shader_type spatial;
// The light of a town's lamps on the ground (TownLamps): a soft warm disc under
// each lamp, added onto what's there - lit only by night (the town's lamp_lit),
// fading down near the camera where real lights take over (to near_keep: a lamp
// past the real lights' pool never dark). Its vertex colour (none: white): r its
// strength (x), g how much of that fading it takes (a lit window's spill on the
// street: none - no real light of its own).
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 glow : source_color = vec3(1.0, 0.66, 0.36);
uniform float strength = 0.16;
uniform vec2 near_far = vec2(18.0, 32.0);   // m from the camera: near_keep of it nearer than x, all of it past y
uniform float near_keep = 0.0;
instance uniform float lamp_lit = 0.0;

void fragment() {
	float r = length(UV);
	float a = 1.0 - smoothstep(0.0, 1.0, r);
	a *= a;
	float d = length(VERTEX);
	float fade = mix(near_keep, 1.0, smoothstep(near_far.x, near_far.y, d));
	a *= mix(1.0, fade, COLOR.g) * COLOR.r * lamp_lit * strength;
	ALBEDO = glow * a;
}
