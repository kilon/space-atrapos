// The ground's geomorph (CosmosPlanet's terrain patches - and anything that stands on
// them and wants to follow the ground as it refines). Every vertex of a level-L patch
// knows where its parent level has the ground at the same point (on the parent's own
// triangles) and slides there by its distance from the camera: not at all near, all
// the way where its level gives way to its parent's - between lod_ab.x and lod_ab.y of
// its level's size (lod_size0 / 2^L). So a patch appears exactly as its parent was and
// relaxes into its own shape as you come nearer, done long before it splits in turn;
// and where a finer patch meets a coarser one its rim is wholly the coarser one's.
// Every uniform here is set by CosmosPlanet (lod_eye and lod_clock every frame, the rest
// when the Detail setting changes) on the terrain's material.
uniform vec3 lod_eye;                    // the camera, planet-local
uniform float lod_size0 = 0.0;           // a level-0 patch's size (m): level L's is this / 2^L
uniform vec2 lod_ab = vec2(4.0, 4.5);    // the morph from .x to .y of its level's size (CosmosPlanet.morph_range)
uniform float lod_clock = 0.0;           // s (CosmosPlanet.lod_clock)
uniform float lod_fade = 0.5;            // s: a patch shown late (its children built after the camera came near) relaxes from its parent's shape over this

// How far (0 .. 1) a level-`level` vertex whose parent-level point is `parent_local`
// (planet-local) has slid to its parent's ground. Level 0 (no parent): 0.
float ground_morph(vec3 parent_local, float level) {
	if (level < 0.5 || lod_size0 <= 0.0) {
		return 0.0;
	}
	float s = lod_size0 * exp2(-level);
	return clamp((distance(parent_local, lod_eye) - lod_ab.x * s) / max((lod_ab.y - lod_ab.x) * s, 1e-3), 0.0, 1.0);
}

// A patch shown at `born` (lod_clock's time): 1 then, down to 0 over lod_fade.
float ground_born(float born) {
	return 1.0 - clamp((lod_clock - born) / lod_fade, 0.0, 1.0);
}
