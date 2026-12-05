// A stroke of lightning in a gas giant's air (GasLightningLook; CosmosGas strikes them). Each segment of the
// bolt is a ribbon turned to face the camera: NORMAL carries the segment's direction, UV.x the side (-1 .. 1),
// UV.y how bright that channel is (the main one 1, its branches less), UV2.x how far along the bolt it is
// (0 where it starts .. 1 at its end: the leader reaches it then). A hot white core in a blue glow, at
// least a pixel or two wide however far; it grows along its path, flickers and fades (age), and the mist
// swallows it with the distance (fog_m).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords, fog_disabled;

uniform float width = 0.7;          // m: the core's half-width near (wide near, each segment showed as a card)
uniform float min_px = 0.0022;      // ... never thinner than this x the distance (two or three pixels at 1080p)
uniform float fog_m = 3000.0;       // m: the mist halves it about this far
uniform float energy = 7.0;         // how bright (over the daylit haze: a bolt must outshine it)
uniform vec3 core : source_color = vec3(1.0, 0.98, 1.0);
uniform vec3 glow : source_color = vec3(0.45, 0.6, 1.0);
instance uniform float age = 0.05;  // s since it struck
instance uniform float reach = 1.0; // how far along the leader has got (0 .. 1)
instance uniform float power = 1.0; // its own brightness

varying float v_dist;
varying float v_bright;
varying float v_along;

void vertex() {
	vec3 t = normalize(NORMAL);
	vec3 to_cam = CAMERA_POSITION_WORLD - VERTEX;
	float d = length(to_cam);
	vec3 side = cross(t, to_cam / max(d, 0.001));
	float sl = length(side);
	side = sl > 0.001 ? side / sl : normalize(cross(t, vec3(0.0, 1.0, 0.0) + t.zxy * 0.01));
	float w = max(width, d * min_px) * mix(0.5, 1.0, UV.y) * 4.0;   // (the ribbon's half-width: the glow round the core)
	VERTEX += side * UV.x * w;
	v_dist = d;
	v_bright = UV.y;
	v_along = UV2.x;
}

void fragment() {
	float s = abs(UV.x);
	float c = exp(-s * s * 60.0);              // the core: the middle quarter of the ribbon
	float g = exp(-s * 2.6) * 0.5;             // the glow round it
	// It grows along its path (the leader), then the return stroke lights it all, flickering, and fades.
	float lit = smoothstep(reach + 0.02, reach - 0.02, v_along);
	float f = exp(-age * 3.2) * (0.65 + 0.35 * sin(age * 95.0)) + exp(-age * 25.0) * 1.5;
	float k = lit * f * power * v_bright * exp(-v_dist / fog_m * 0.693);
	ALBEDO = (core * c * 2.0 + glow * g) * k * energy;
	ALPHA = clamp(k, 0.0, 1.0);
}
