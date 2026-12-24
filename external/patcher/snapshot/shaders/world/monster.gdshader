shader_type spatial;
// A space monster (CosmosMonster): one mesh, moving here - every vertex says
// how it sways (CUSTOM0: its phase along its limb, how far, its glow, which
// way: 0 still, 1 side to side (swimming), 2 up and down (fins), 3 writhing
// (tentacles, necks), 4 turning round its axis (a vortex), 5 fore and aft
// (striding legs)) - and, with its way (w = way + 8 x), what it's made of:
// 0 hide (leathery, wrinkled), 1 scales (rows lapping down the body, broad
// plates under it), 2 an eye (a lit iris, a slit pupil, a wet glint), 3 bone
// (teeth, horns, claws), 4 a fin's membrane (rays, the light through it),
// 5 a glowing organ (veins, a vortex: light pulsing along it), 6 hair (a mane),
// 7 soft skin, 8 armour plate (hammered; gold and bronze: COLOR a = 1 - metallic),
// 9 wet flesh (tentacles: slick, suckers under them). UV: along the limb (in
// rounds of its girth) and round it. COLOR: the albedo. Physically based: each
// its colour, roughness and relief (fading with distance), paler under the
// body, darker along its back; lights of its own along its flanks; the glow
// gathers before an attack (charge); a flash when hit.
render_mode cull_back;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
#include "res://shaders/world/lod_morph.gdshaderinc"

uniform float speed = 1.0;
uniform float clock = -1.0;   // (its own time when >= 0 - Morpheas's preview pauses and slows it; the game: game_time)
uniform float wave = 1.0;
uniform float charge = 0.0;
uniform float flash = 0.0;
uniform vec4 glow_color : source_color = vec4(0.45, 1.0, 0.55, 1.0);
uniform float scale = 1.0;    // (400 m over its length: the skin's detail sized to the beast)

varying vec4 v_c;
varying vec3 v_obj;
varying vec3 v_n;
varying flat int v_mat;

// (whole numbers hashed as integers: the same at a cell's corner whichever cell asks - a sine's hash isn't, this
// far from the origin, and its cells show)
float hash(vec3 p) {
	uvec3 q = uvec3(ivec3(floor(p + 0.5)) + ivec3(32768)) * uvec3(1597334673u, 3812015801u, 2798796415u);
	uint n = (q.x ^ q.y ^ q.z) * 1597334673u;
	n ^= n >> 15u;
	n *= 2246822519u;
	n ^= n >> 13u;
	return float(n >> 8u) * (1.0 / 16777216.0);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	v_c = CUSTOM0;
	v_obj = VERTEX;
	v_n = NORMAL;
	lod_morph(VERTEX, NORMAL, CUSTOM2, CUSTOM3, lod_select(MODEL_MATRIX, MAIN_CAM_INV_VIEW_MATRIX));   // (its level of detail sliding into the next: LodMorph)
	float ph = CUSTOM0.x;
	float amp = CUSTOM0.y * wave;
	int gm = int(CUSTOM0.w + 0.5);
	int g = gm % 8;
	v_mat = gm / 8;
	float t = (clock < 0.0 ? game_time : clock) * speed;
	float s = sin(t * 1.3 - ph);
	if (g == 1) {
		VERTEX.x += s * amp;
	} else if (g == 2) {
		VERTEX.y += s * amp;
	} else if (g == 3) {
		VERTEX.x += s * amp;
		VERTEX.y += cos(t * 1.1 - ph * 1.3) * amp * 0.7;
	} else if (g == 4) {
		float a = t * 0.8;
		VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	} else if (g == 5) {
		VERTEX.z += s * amp;
		VERTEX.y += max(cos(t * 1.3 - ph), 0.0) * amp * 0.3;
	}
}

// Rows of round-ended scales lapping down the flow (+y): 1 at each one's middle, 0 at its edge.
float scales(vec2 p) {
	vec2 a = vec2(fract(p.x) - 0.5, fract(p.y) - 0.5);
	vec2 b = vec2(fract(p.x + 0.5) - 0.5, fract(p.y + 0.5) - 0.5);
	float ha = (1.0 - length(a) / 0.66) * (0.7 + 0.6 * (a.y + 0.5));
	float hb = (1.0 - length(b) / 0.66) * (0.7 + 0.6 * (b.y + 0.5));
	return clamp(max(ha, hb), 0.0, 1.0);
}

// The normal `nrm` tilted by the relief `h` (`amt` metres high) - from how h changes across the screen.
vec3 relief(vec3 nrm, vec3 pos, float h, float amt) {
	vec3 dpx = dFdx(pos);
	vec3 dpy = dFdy(pos);
	vec3 r1 = cross(dpy, nrm);
	vec3 r2 = cross(nrm, dpx);
	float det = dot(dpx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * amt;
	return normalize(abs(det) * nrm - g);
}

void fragment() {
	vec3 vert_c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (at a thin face's edge the anti-aliasing reads it past its ends - far over 1 or under 0: a flash in the glow)
	vec3 p = v_obj * scale;              // (a 400 m beast's metres)
	vec3 n = normalize(v_n);
	float px = length(fwidth(p));        // (metres a pixel)
	float t = clock < 0.0 ? game_time : clock;
	float under = smoothstep(0.15, 0.9, -n.y);
	float top = smoothstep(0.45, 0.95, n.y);
	float big = vnoise(p * 0.035);
	float mid = vnoise(p * 0.22 + 7.0);
	float fine = vnoise(p * 1.3 + 3.0);
	float f_mid = 1.0 - smoothstep(0.5, 2.2, px);    // (detail a few metres across: gone when a pixel's that)
	float f_fine = 1.0 - smoothstep(0.1, 0.45, px);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 4.0);
	vec3 base = vert_c;
	float metal = 1.0 - COLOR.a;
	float rough = 0.6;
	float spec = 0.5;
	float h = 0.0;
	float amt = 0.0;
	float sheen = 0.1;                   // (its own light along its edge: its outline in the dark)
	float lights = 0.0;                  // (lights of its own along its flanks)
	vec3 emit = vec3(0.0);
	vec3 back = vec3(0.0);
	vec2 uv = UV;
	float seam = smoothstep(0.1, 0.9, UV2.x);   // (where a limb grows out of the body: what's laid round each part gives way to what's laid over the whole - no seam)

	if (v_mat == 0) {
		// Hide: leathery - soft mottling, creases running along it, pores.
		float crease = vnoise(p * vec3(0.3, 0.3, 0.09) + 11.0);
		crease = smoothstep(0.2, 0.8, crease);
		base *= 0.86 + 0.28 * big;
		base = mix(base, base * 1.4 + 0.03, under * 0.5);
		base *= mix(1.0, 0.8, top);
		base *= mix(1.0, 0.92 + 0.14 * crease, f_mid);
		h = crease * f_mid + (mid * 0.25 + fine * 0.08) * f_fine;
		amt = 0.55;
		rough = 0.64 - 0.12 * crease * f_mid;
		spec = 0.45;
		lights = v_c.z;
	} else if (v_mat == 1) {
		// Scales: rows lapping down the body, each its own shade; broad plates across its underside.
		// (laid through the whole beast, not round each part: the same size everywhere, running on over its joins)
		vec3 aw = pow(abs(n), vec3(6.0));
		aw /= aw.x + aw.y + aw.z;
		vec3 ps = p * 0.3;
		float sc = scales(ps.yz) * aw.x + scales(ps.xz) * aw.y + scales(ps.xy) * aw.z;
		float id = smoothstep(0.2, 0.8, vnoise(p * 0.24 + 5.0));   // (patches of scales, each its own shade)
		float belly = smoothstep(0.1, 0.03, abs(uv.y - 0.5)) * (1.0 - seam);
		float plate = fract(uv.x * 9.0);
		float ph = smoothstep(0.0, 0.12, plate) * smoothstep(1.0, 0.8, plate);
		float f_sc = 1.0 - smoothstep(0.25, 1.4, px);
		base *= 0.88 + 0.24 * big;
		base *= mix(1.0, (0.8 + 0.3 * sc) * (0.9 + 0.2 * id), f_sc * (1.0 - belly));
		base *= mix(1.0, 0.82, top * (1.0 - belly));
		base = mix(base, (base * 1.5 + vec3(0.12, 0.11, 0.07)) * (0.82 + 0.18 * ph), belly);
		h = mix(sc, ph, belly) * f_sc;
		amt = 0.45;
		rough = mix(0.5, 0.3, sc * f_sc);
		spec = 0.65;
		lights = v_c.z;
	} else if (v_mat == 2) {
		// An eye: the ball's front (UV.x 1) its iris, lit, fibres out from a slit pupil, a dark ring round it; the
		// rest its lids. Wet: a hard glint.
		float phi = PI - PI * (0.5 + 6.0 * uv.x) / 7.0;        // (from its front pole)
		float sp = sin(clamp(phi, 0.0, PI * 0.5));
		vec2 e = sp * vec2(sin(TAU * uv.y), cos(TAU * uv.y));
		float iris = 1.0 - smoothstep(0.6, 0.7, phi / (PI * 0.5));
		float pupil = 1.0 - smoothstep(0.8, 1.15, length(e / vec2(0.13, 0.52)));
		float fibre = vnoise(vec3(uv.y * 46.0, sp * 5.0, 1.7));
		float ring = smoothstep(0.5, 0.86, sp);
		vec3 ic = vert_c * (0.55 + 0.6 * fibre) * mix(1.25, 0.45, ring);
		base = mix(vec3(0.02, 0.018, 0.02), ic * 0.35, iris) * (1.0 - pupil);
		emit = ic * iris * (1.0 - pupil) * v_c.z * 0.42 * (1.0 + charge * 4.0);
		rough = mix(0.5, 0.04, iris);
		spec = mix(0.4, 1.0, iris);
		sheen = 0.0;
	} else if (v_mat == 3) {
		// Bone - teeth, horns, claws: grained along its length, stained at the root, polished to the tip.
		float grain = vnoise(vec3(uv.y * 34.0, uv.x * 2.5, 5.0));
		float tip = smoothstep(0.0, 0.5, uv.x * 4.0);
		base *= 0.9 + 0.16 * grain * f_fine;
		base = mix(base * vec3(0.78, 0.68, 0.52), base, tip);
		h = grain * f_fine;
		amt = 0.08;
		rough = mix(0.5, 0.26, tip);
		spec = 0.6;
		sheen = 0.04;
	} else if (v_mat == 4) {
		// A fin: a membrane between rays (UV.y across them, UV.x out to the tip) - the light comes through it.
		float r = abs(fract(uv.y * 6.0 + 0.5) - 0.5) * 2.0;
		float ray = 1.0 - smoothstep(0.1, 0.34, r);
		ray = max(ray, 1.0 - smoothstep(0.02, 0.1, uv.y));       // (its leading edge: a spar)
		float thin = (1.0 - ray) * smoothstep(0.05, 0.4, uv.x);
		base = mix(base * 1.3, base * 0.75, ray) * (0.9 + 0.2 * mid);
		back = base * 1.4 * thin + glow_color.rgb * 0.05 * thin;
		emit = glow_color.rgb * 0.05 * thin * (1.0 + charge * 2.0);
		h = ray * f_mid;
		amt = 0.35;
		rough = mix(0.4, 0.55, ray);
		spec = 0.5;
		sheen = 0.16;
	} else if (v_mat == 5) {
		// A glowing organ: its light pulsing along it, brightest at its heart.
		float pulse = 0.72 + 0.28 * sin(uv.x * 2.2 - t * 2.4 + v_c.x);
		base = glow_color.rgb * vert_c * 0.2;
		emit = vert_c * v_c.z * (0.35 + 1.1 * ndv * ndv) * pulse * (1.0 + charge * 4.0);
		rough = 0.3;
		sheen = 0.0;
	} else if (v_mat == 6) {
		// Hair: strands along it, paler to their ends, a soft edge.
		float strand = vnoise(vec3(uv.y * 190.0, uv.x * 7.0, 2.0)) * 0.65 + vnoise(vec3(uv.y * 60.0, uv.x * 2.5, 9.0)) * 0.35;
		base *= mix(1.0, 0.9 + 0.2 * strand, f_mid) * (0.9 + 0.2 * big);
		base = mix(base, base * 1.3 + 0.02, under * 0.4);
		h = strand * f_mid;
		amt = 0.07;
		rough = 0.58;
		spec = 0.4;
		sheen = 0.2;
	} else if (v_mat == 7) {
		// Soft skin: smooth, even, the light a little way into it.
		base *= 0.95 + 0.1 * big;
		back = base * 0.25;
		h = fine * f_fine;
		amt = 0.05;
		rough = 0.46;
		spec = 0.45;
		sheen = 0.14;
	} else if (v_mat == 8) {
		// Armour: plate - hammered where it's metal (gold, bronze), pitted where it's grown.
		float hammer = vnoise(p * 0.55 + 21.0);
		base *= 0.9 + 0.2 * mix(mid, hammer, metal);
		h = (hammer * 0.85 + fine * 0.15) * f_mid;
		amt = mix(0.3, 0.16, metal);
		rough = mix(0.58, 0.42, metal) - 0.1 * hammer * f_mid;
		spec = 0.6;
		sheen = 0.05;
	} else {
		// Wet flesh (tentacles): slick, paler under it, two rows of suckers there.
		float row = min(abs(uv.y - 0.43), abs(uv.y - 0.57));
		float along = fract(uv.x * 7.0) - 0.5;
		float d = length(vec2(row / 0.045, along / 0.3));
		float suck = (1.0 - smoothstep(0.7, 1.0, d)) * f_mid * (1.0 - seam);
		float cup = suck * smoothstep(0.15, 0.5, d);
		base *= 0.88 + 0.24 * big;
		base = mix(base, base * 1.35 + 0.03, smoothstep(0.2, 0.05, abs(uv.y - 0.5)) * 0.6 * (1.0 - seam));
		base = mix(base, base * 1.5 + vec3(0.1, 0.07, 0.07), cup * 0.8);
		h = suck * (0.4 + 0.6 * cup) + mid * 0.25 * f_mid;
		amt = 0.3;
		rough = 0.24 + 0.12 * mid;
		spec = 0.7;
		sheen = 0.14;
		lights = v_c.z;
	}
	if (lights > 0.0) {
		// Lights of its own: a row of spots down each flank, each breathing in its own time.
		float row = min(abs(uv.y - 0.27), abs(uv.y - 0.73));
		float cell = floor(uv.x * 5.0);
		float along = fract(uv.x * 5.0) - 0.5;
		float d = length(vec2(row / 0.016, along / 0.08));
		float spot = (1.0 - smoothstep(0.45, 1.0, d)) * (1.0 - smoothstep(1.2, 4.0, px));
		emit += glow_color.rgb * lights * spot * 2.6 * (0.65 + 0.35 * sin(t * 1.4 + cell * 1.9)) * (1.0 + charge * 3.0);
		base = mix(base, base * 0.6, spot * 0.5);
	}
	if (amt > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, h, amt / scale);
	}
	ALBEDO = base;
	METALLIC = metal * 0.75;   // (out in the dark there's little for a mirror to show: its colour kept)
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = spec;
	BACKLIGHT = back;
	EMISSION = emit + glow_color.rgb * (fres * sheen + charge * 0.18 * (0.25 + fres)) + vec3(1.0, 0.3, 0.2) * flash;
}
