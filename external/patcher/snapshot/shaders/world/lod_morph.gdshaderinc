// Morphing levels of detail (LodMorph builds them, LodDriver feeds this): the
// big things - stations, ships, towns, bridges, space monsters. The engine
// still picks each mesh's level (by its errors, the main camera and the Detail
// setting); this works out the same number - lod_select(): the distance from
// the main camera to the nearest point of the mesh's box (as the engine measures
// it - checked against its picks: tools in LodDriver), times
// lod_g (the camera's projection and the Detail setting over the screen's
// width - LodDriver.frame), over the mesh's scale - and slides each vertex of
// the level being left onto the vertex it joins in the next (CUSTOM2.xyz) as
// that number crosses its band (CUSTOM2.w .. CUSTOM3.x), its normal turning to
// the one it takes there (CUSTOM3.yz) - so when the engine switches, the next
// level is already what's on screen. The main camera's in every pass (the
// shadows morph as the model does). A mesh without the data (CUSTOM3.x 0) or
// a node LodDriver hasn't bound (lod_box_h.w 0) stays as it is.

global uniform float lod_g;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// (The web's renderer: no instance uniforms - each instance takes 16 of its 4096 slots, 256 in all, and a station
// alone is hundreds of solids. No morphing there: the engine's levels switch as they are.)
const vec4 lod_box_c = vec4(0.0);
const vec4 lod_box_h = vec4(0.0);
#else
instance uniform vec4 lod_box_c;   // (LodDriver.bind: the mesh's box in its own space - its centre, w its lod_bias)
instance uniform vec4 lod_box_h;   // (its half sizes, w 1 when bound)
#endif

// The engine's level-of-detail number for this instance (the errors at or under
// it are drawn) - -1 when not bound.
float lod_select(mat4 model, mat4 cam) {
	if (lod_box_h.w < 0.5 || lod_g <= 0.0) {
		return -1.0;
	}
	mat3 m = mat3(model);
	vec3 c = (model * vec4(lod_box_c.xyz, 1.0)).xyz;
	vec3 h = abs(m[0]) * lod_box_h.x + abs(m[1]) * lod_box_h.y + abs(m[2]) * lod_box_h.z;
	vec3 eye = cam[3].xyz;
	float dist = distance(eye, clamp(eye, c - h, c + h));   // (to the nearest point of its box: 0 inside it)
	float scale = max(length(m[0]), max(length(m[1]), length(m[2]))) * max(lod_box_c.w, 1e-4);
	return dist * lod_g / scale;
}

vec3 lod_oct(vec2 e) {
	vec3 n = vec3(e.x, e.y, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) {
		n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	}
	return normalize(n);
}

// This vertex slid towards the one it joins at selection number `s`.
void lod_morph(inout vec3 v, inout vec3 n, vec4 c2, vec4 c3, float s) {
	if (s < 0.0 || c3.x <= c2.w) {
		return;
	}
	float t = clamp((s - c2.w) / (c3.x - c2.w), 0.0, 1.0);
	if (t <= 0.0) {
		return;
	}
	v += c2.xyz * t;
	n = normalize(mix(n, lod_oct(c3.yz), t));
}
