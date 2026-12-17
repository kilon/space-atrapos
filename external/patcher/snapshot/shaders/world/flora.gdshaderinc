#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
// The plants' shader (flora.gdshader, leaf_flora.gdshader - with LEAF_CARDS: its leaf cards cut into leaves).
// A planet's plants (CosmosFlora, scattered by CosmosPlanet): vertex colours,
// a glow where a species glows (UV.x: crystals, some fungi), swaying in the
// wind - more the higher up the plant (UV.y: how far the vertex sways), each
// plant in its own rhythm (its place). Leaves (UV2.x 1) flutter, let the light
// through (backlit) and are a touch glossier than bark; grass and flowers
// (UV2.y: a distance) shrink away into the ground before it - each plant at its
// own distance, so a meadow thins out rather than ends. Each plant its own
// shade (from its turn - steady under the floating origin). Leaf cards
// (UV2.x 3 + u, 5 + u: pale beneath; UV2.y -(1 + 2 type + v)) are cut into
// leaves here: sprays of narrow (olive) or oval (oak) leaves along a stalk,
// one broad lobed leaf (plane, fig), a fan of pine needles, a cypress's
// scale-leaf frond - each leaf its own shade (CosmosFlora.M.card).
// The trees' and shrubs' levels of detail (FloraLods; leaf_flora.gdshader):
// each plant's distance over its size (INSTANCE_CUSTOM.x) picks its level -
// a mesh draws the levels its COLOR.a names and folds the rest away; its parts
// shrink into where they grow from before they go (no dither, nothing cut); a
// plant shrinks away by its reach (INSTANCE_CUSTOM.y). The impostor's cards
// (UV2.x 7 + u) show the plant's views from the atlas, lit by its baked normals.

#include "res://shaders/world/relief.gdshaderinc"

// The plants' own wind clips (PlantClips, from the Animation editor's "wind" clip of a species that has a saved one): UV.y
// carries the species' row over ROW_K (+ the sway height), clip_hl[row] its profile's height (m) and loop (s; 0: no clip -
// the procedural sway below), clip_tex the displacement of the plant at (height, time) as the clip bends it at a breeze.
const float ROW_K = 256.0;
const float CLIP_W = 32.0;
const float CLIP_F = 90.0;
const float WK0 = 1.1521;   // (the weather's wk at the breeze the clip is baked at: smoothstep(0.06, 0.7, 0.5) x 1.5)
uniform sampler2D clip_tex : filter_linear, repeat_disable;
uniform vec2 clip_hl[40];

uniform float wind = 0.35;   // (0 calm .. 1 a gale: set from the weather - CosmosWeatherFx; a preview's a breeze)
// The levels of detail (FloraLods): the planet's impostor atlases (each stand as
// it is when its impostor takes over, from VIEWS directions around and from above:
// sRGB colour and coverage; its normals, model space) and their grid.
uniform sampler2D impostors : filter_linear_mipmap, repeat_disable;
uniform sampler2D imp_normals : filter_linear_mipmap, repeat_disable;
uniform vec2 imp_grid = vec2(9.0, 4.0);
const float VIEWS = 8.0;
const float IMP_LIGHT = 1.07;   // (a card lacks the crown's light through its gaps and edges: as bright as the tree at the swap, measured)

varying float v_leaf;
varying vec3 v_tint;
varying vec3 v_local;
// (a stand's level: x the continuous level here, y..z the levels this mesh draws -
// y < 0: not a stand's chain - w how much of its reach is left)
varying flat vec2 v_imp;    // (the impostor's atlas index, its glow)
varying flat vec4 v_view;   // (the impostor: its two views nearest the view's direction, the blend; how much the card shows)
#ifdef LEAF_CARDS
varying mat3 v_tov;         // (a gradient in the plant's own space to the view's: the bark's normal map)
varying flat float v_m;     // (m a unit of its mesh)
#endif

// A stand's detail value x (distance / size, times the Detail setting) and its
// levels (FloraLods - the same numbers): the meshes start at LK, the impostor at
// LK[IMP]; the parts go and come (FloraLods.X_* / W_*).
const float LK[9] = float[](0.0, 2.5, 4.0, 6.0, 8.5, 12.0, 16.0, 22.0, 28.0);
const float IMP = 8.0;
const float X_C0 = 1.5;
const float X_C1 = 12.0;
const float W_C = 1.0;
const float P_C = 2.0;
const float CARD_GROW = 1.9;
const float W_G = 2.5;
const float X_M0 = 13.0;
const float X_M1 = 22.0;
const float W_M = 2.0;
const float X_B0 = 4.0;
const float X_B1 = 12.0;
const float W_B = 2.0;
// The Detail setting (Settings.detail: the error allowed on screen, px): the
// distances divided by it - CosmosPlanet sets it, as FloraLods.detail.
uniform float lod_detail = 1.0;
// The near field's eye (CosmosPlanet._nf_eye_state, in the world): a stand's level is picked
// from there, not from the camera - where its plants were last handed to their meshes, so the
// mesh it picks always has it (from the camera, a plant whose level changed before the camera's
// new gathering was in was drawn by none: it blinked). Its parts still come and go by the camera.
uniform vec3 nf_eye = vec3(0.0);
uniform bool nf_eye_on = false;
float level_of(float x) {
	for (int k = 8; k > 0; k--) {
		if (x >= LK[k]) {
			return float(k);
		}
	}
	return 0.0;
}

float hash3(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.11, 0.17, 0.13));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// (linear to sRGB - the web's renderer's ALBEDO and EMISSION: see the fragment's end)
vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, step(c, vec3(0.0031308)));
}
#endif

// (value noise: the leaves' grain - clusters of leaves and the gaps between)
float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// The normal `nv` (the view's) bent by a height `h` across the surface at `pv` (the view's), `k` deep (m): its
// slope from the screen's derivatives - a card has no tangents of its own.
vec3 flora_relief(vec3 nv, vec3 pv, float h, float k) {
	vec3 dpx = dFdx(pv), dpy = dFdy(pv);
	vec3 r1 = cross(dpy, nv), r2 = cross(nv, dpx);
	float det = dot(dpx, r1);
	vec3 g = (dFdx(h) * r1 + dFdy(h) * r2) * sign(det);
	return normalize(abs(det) * nv - k * g);
}

#ifdef LEAF_CARDS
// One leaf on a card (p: x across -0.5..0.5, y along 0..1): from `base` at `ang`
// (from the stalk), `len` long, `wid` wide at its widest.
// lc: where on it (x along 0..1, y across -1..1 its half-widths, z 1: a leaf with a midrib and side veins).
bool leaf(vec2 p, vec2 base, float ang, float len, float wid, inout vec3 lc) {
	vec2 ax = vec2(sin(ang), cos(ang));
	vec2 d = p - base;
	float t = dot(d, ax) / len;
	if (t < 0.0 || t > 1.0) {
		return false;
	}
	float w = wid * pow(sin(3.14159 * t), 0.75) * (1.0 - 0.25 * t);
	float across = d.x * ax.y - d.y * ax.x;
	if (abs(across) < w) {
		lc = vec3(t, across / max(w, 1e-4), 1.0);
		return true;
	}
	return false;
}

// The card's leaves: -1 none here (cut away), else which leaf (its shade); lc where on it (leaf()'s; z 2: a lobed
// leaf - x out from its stalk 0..1, y the angle; 0: no veins).
float leaves(vec2 uv, float type, inout vec3 lc) {
	vec2 p = vec2(uv.x - 0.5, uv.y);
	if (type < 1.5) {
		// A stalk and its leaves: olive's opposite pairs of narrow ones, oak's alternate ovals.
		bool lance = type < 0.5;
		if (abs(p.x) < 0.012 && p.y < 0.82) {
			return 0.0;
		}
		float n = lance ? 4.0 : 5.0;
		for (float i = 0.0; i < 5.0; i += 1.0) {
			if (i >= n) {
				break;
			}
			float y = 0.08 + i * 0.7 / n;
			float a = 0.95 - 0.35 * i / n;
			float len = (lance ? 0.4 : 0.36) * (1.0 - 0.15 * i / n);
			float wid = lance ? 0.055 : 0.12;
			if (lance || mod(i, 2.0) < 0.5) {
				if (leaf(p, vec2(0.0, y), a, len, wid, lc)) return 1.0 + i;
			}
			if (lance || mod(i, 2.0) > 0.5) {
				if (leaf(p, vec2(0.0, y + (lance ? 0.0 : 0.05)), -a, len, wid, lc)) return 11.0 + i;
			}
		}
		if (leaf(p, vec2(0.0, 0.74), 0.0, 0.26, lance ? 0.05 : 0.1, lc)) return 21.0;
		return -1.0;
	} else if (type < 2.5) {
		// One broad leaf, five-lobed (plane, fig), on its stalk.
		if (abs(p.x) < 0.015 && p.y < 0.4) {
			return 0.0;
		}
		vec2 d = p - vec2(0.0, 0.52);
		float th = atan(d.x, d.y);
		float r = length(d);
		float lobe = 0.62 + 0.38 * pow(abs(cos(th * 2.5)), 0.7);
		if (abs(th) > 2.7 || r > 0.47 * lobe) {
			return -1.0;
		}
		lc = vec3(r / (0.47 * lobe), th, 2.0);
		return 1.0 + floor((th + 3.2) * 0.8);
	} else if (type < 3.5) {
		// Pine needles: a fan of fine lines from the twig's end.
		vec2 d = p - vec2(0.0, 0.04);
		float r = length(d);
		float th = atan(d.x, d.y);
		if (abs(th) > 1.05 || r > 0.94 - 0.2 * abs(th) || r < 0.03) {
			return -1.0;
		}
		float k = th * 7.0;
		float off = abs(fract(k + 0.5) - 0.5) / 7.0 * r;
		return off < 0.006 + 0.008 * (1.0 - r) ? 1.0 + floor(k + 0.5) + 8.0 : -1.0;
	}
	// A cypress's (fir's) frond: scale-leaf branchlets either side of a stem.
	float w = 0.44 * pow(sin(3.14159 * p.y), 0.6);
	if (abs(p.x) > w) {
		return -1.0;
	}
	if (abs(p.x) < 0.02) {
		return 0.0;
	}
	float y = p.y - abs(p.x) * 0.85;
	return fract(y * 11.0) < 0.62 ? 1.0 + floor(y * 11.0) : -1.0;
}

#endif

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	// (each plant's own hue and sway phase from what's its own - its size, reach, scale and impostor cell
	// (INSTANCE_CUSTOM), the same in every batch it's drawn in - never from where it's turned in the world: the
	// world turns with its planet and moves with the origin, and the hash of it changed every frame - the plants'
	// colours flickered; the scale rounded for the same reason)
	vec4 icd = INSTANCE_CUSTOM;
	float scl = floor(length(MODEL_MATRIX[0].xyz) * 64.0 + 0.5) / 64.0;   // (rounded: the hash is chaotic - the turning matrix's float noise in it, a 1e-7, gave another hue each frame)
	float own = hash3(vec3(icd.x * 7.31 + scl * 3.7, icd.y * 0.0731 + icd.z * 1.3, scl * 11.3 + icd.x * 0.37));
	float o2 = hash3(vec3(icd.x * 5.13 + scl * 1.9, icd.y * 0.0517 + icd.z * 0.7, scl * 7.7 + icd.x * 0.61));
	float ph = own * 37.0 + o2 * 11.0;
	// A stand's level of detail (FloraLods): its distance over its size (x) picks the
	// level - this mesh draws it if it's one of its own (COLOR.a: (lo x 16 + hi) / 255),
	// else it's folded away (no triangles). Its parts (CUSTOM0: where each grows from,
	// w when it comes and goes - FloraLods.part_code; 0 the body) shrink to nothing
	// into where they grow from over a window before they go - leaves into their twig,
	// twigs and small limbs into their branch - and the crown's clumps grow out of
	// their centres; the leaves left grow, and the clumps swell, as others go. All at
	// the main camera's distance: the same in the shadows' passes. Its reach: shrunk
	// away by then.
	v_imp = vec2(0.0, UV.x);
	bool gone = false;
	float shrink = 1.0;
	vec3 anchor = vec3(0.0);
	float q = floor(COLOR.a * 255.0 + 0.5);
	if (q < 254.5) {
		vec4 ic = INSTANCE_CUSTOM;
		float dist = distance(at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		float lo = floor(q / 16.0 + 0.01);
		float hi = q - lo * 16.0;
		float x = dist * lod_detail / max(ic.x, 0.05);
		float lv = level_of(nf_eye_on ? distance(at, nf_eye) * lod_detail / max(ic.x, 0.05) : x);
		float fade = 1.0 - smoothstep(ic.y * 0.8, ic.y, dist);
		gone = lv < lo || lv > hi || fade <= 0.0;
		shrink = fade;
		vec4 cu = CUSTOM0;
		if (cu.w > 0.5) {
			float w = cu.w - 1.0;
			float bq = floor(w / 1024.0);
			float born = bq / 8.0;
			float out_x = w - bq * 1024.0;
			bool card = UV2.x > 2.5 && UV2.x < 6.5;
			bool limb = abs(out_x - X_B0) < 0.01 || abs(out_x - X_B1) < 0.01;
			float w_out = born > 0.0 ? W_M : (!card && limb ? W_B : W_C);
			float s = 1.0 - smoothstep(out_x - w_out, out_x, x);
			if (born > 0.0) {
				s *= smoothstep(born, born + W_G, x);
			}
			float share = 1.0 - pow(clamp((x - X_C0) / (X_C1 - X_C0), 0.0, 1.0), 1.0 / P_C);
			s *= card ? min(inversesqrt(max(share, 0.0001)), CARD_GROW) : (born > 0.0 ? 1.0 + 0.45 * smoothstep(X_M0, X_M1, x) : 1.0);
			anchor = cu.xyz;
			shrink *= s;
		}
		if (UV2.x > 6.5) {
			// The impostor: its atlas cell, its glow. Its upright card turned to the main
			// camera (in a shadow's pass to the light: the shadow its silhouette from there),
			// showing the two baked views nearest that direction, blended; the top card at
			// the crown's height. Each card fades by how high the view is: the side views
			// from the side, the top from above.
			v_imp = vec2(floor(ic.z), ic.w);
			vec3 eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz;
			bool shadow = distance(INV_VIEW_MATRIX[3].xyz, eye) > 0.01;
			vec3 look = shadow ? INV_VIEW_MATRIX[2].xyz : eye - at;
			vec3 lm = inverse(mat3(MODEL_MATRIX)) * look;
			vec2 hd = length(lm.xz) > 1e-6 ? normalize(lm.xz) : vec2(0.0, 1.0);
			float el = dot(normalize(look), normalize(MODEL_MATRIX[1].xyz));
			float vf = fract(atan(hd.x, hd.y) / 6.2831853) * VIEWS;
			float v0 = floor(vf);
			if (UV2.y < -21.5) {
				VERTEX.y = fract(ic.z) / 0.98;
				v_view = vec4(VIEWS, VIEWS, 0.0, smoothstep(0.25, 0.55, el));
			} else {
				float u = fract(UV2.x) - 0.5;
				VERTEX = vec3(hd.y * u, VERTEX.y, -hd.x * u);
				v_view = vec4(v0, mod(v0 + 1.0, VIEWS), vf - v0, 1.0 - smoothstep(0.75, 0.95, abs(el)));
			}
		}
	}
	v_local = UV2.x > 6.5 ? VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) : VERTEX;   // (the impostor: in m, as a mesh's)
	vec3 rest = VERTEX;   // (the wind's phases from where the vertex rests: no swimming as it shrinks)
	VERTEX = anchor + (VERTEX - anchor) * shrink;
	if (UV2.y > 0.0) {
		float dist = distance(at, INV_VIEW_MATRIX[3].xyz);
		float far = UV2.y * (0.55 + 0.45 * own);
		VERTEX *= 1.0 - smoothstep(far * 0.72, far, dist);
	}
	// The wind (0 calm .. 1 a gale - the weather's, CosmosWeatherFx): calm or a breath of it, nothing moves; the crowns
	// sway with it, gusting; a big tree's trunk (UV.y 0 up it - CosmosFlora's `stiff`) bends only in a gale.
	float crow = floor(UV.y / ROW_K + 0.0001);
	float hs = UV.y - crow * ROW_K;   // (the sway height: UV.y under the species' row)
	vec2 chl = crow > 0.5 && crow < 39.5 ? clip_hl[int(crow)] : vec2(0.0);
	bool clipped = chl.y > 0.0 && UV.x <= 0.9;
	float wk = smoothstep(0.06, 0.7, wind) * 1.5 * (0.75 + 0.25 * sin(game_time * 0.37 + ph * 0.5));
	float k = UV.x > 0.9 || clipped ? 0.0 : wk * 0.04 * pow(max(hs, 0.0), 1.3) * min(shrink, 1.0);
	k += UV.x > 0.9 ? 0.0 : smoothstep(0.8, 1.0, wind) * 0.004 * pow(max(rest.y, 0.0), 1.3) * min(shrink, 1.0);
	VERTEX.x += sin(game_time * 1.7 + ph) * k;
	VERTEX.z += cos(game_time * 1.3 + ph * 1.7) * k * 0.7;
	if (clipped && wk > 0.0) {
		// the clip's own sway: its profile at this height and time (the plant in its own phase), the weather's wind scaling it
		float th = float(textureSize(clip_tex, 0).y);
		float fr = fract((game_time + ph * 0.47) / chl.y) * CLIP_F;
		vec2 cuv = vec2((clamp(rest.y / chl.x, 0.0, 1.0) * (CLIP_W - 1.0) + 0.5) / CLIP_W, ((crow - 1.0) * (CLIP_F + 1.0) + fr + 0.5) / th);
		VERTEX += textureLod(clip_tex, cuv, 0.0).xyz * (wk / WK0) * min(shrink, 1.0);
	}
	if (UV2.x > 0.5 && UV.x < 0.9 && wk > 0.0) {
		float f = wk * 0.012 * min(hs, 3.0) * min(shrink, 1.0);
		VERTEX += vec3(sin(game_time * 5.3 + rest.y * 3.1 + ph), sin(game_time * 4.1 + rest.x * 2.7), cos(game_time * 6.1 + rest.z * 3.3 + ph)) * f;
	}
	v_leaf = min(UV2.x, 1.0);
	v_tint = vec3(0.88 + 0.24 * own, 0.9 + 0.2 * mix(own, o2, 0.5), 0.88 + 0.18 * o2);
#ifdef LEAF_CARDS
	v_m = length(mat3(MODELVIEW_MATRIX)[0]);
	v_tov = transpose(inverse(mat3(MODELVIEW_MATRIX))) * v_m;   // (the trees' bark: its gradient in metres a metre)
#endif
	if (gone) {
		VERTEX = vec3(0.0);   // (not this level: no triangles)
	}
}

// Bark (in the plant's own space, m - the trunks upright): its plates between deep furrows running up it, broken
// across here and there, its grain. x the height (m), yzw its gradient; `fine` (0..1) how much grain to keep.
vec4 bark(vec3 p, float fine) {
	// (the furrows: a noise's mid-line, stretched up the trunk - fine across, long up it - wavering; a second, finer
	// set between; the plates between them flat-topped)
	vec4 w = rl_noise3(p * vec3(3.0, 0.8, 3.0) + 21.0);
	vec3 sc = vec3(17.0, 1.2, 17.0);
	vec4 n = rl_noise3(p * sc + vec3(w.x * 1.6, 0.0, w.x * 1.6));
	float r = abs(n.x - 0.5) * 2.0;                             // (0 along a furrow's floor)
	float t = clamp((r - 0.02) / 0.26, 0.0, 1.0);
	float plate = t * t * (3.0 - 2.0 * t);
	vec3 gp = (r > 0.02 && r < 0.28 ? 6.0 * t * (1.0 - t) / 0.26 : 0.0) * sign(n.x - 0.5) * 2.0 * n.yzw * sc;
	vec3 sf = vec3(41.0, 3.0, 41.0);
	vec4 nf = rl_noise3(p * sf + 3.3);
	float rf = abs(nf.x - 0.5) * 2.0;
	float tf = clamp((rf - 0.02) / 0.2, 0.0, 1.0);
	float plf = tf * tf * (3.0 - 2.0 * tf);
	vec3 gf = (rf > 0.02 && rf < 0.22 ? 6.0 * tf * (1.0 - tf) / 0.2 : 0.0) * sign(nf.x - 0.5) * 2.0 * nf.yzw * sf;
	// (the plates cracked across: short level splits - a noise's mid-line, long round the trunk)
	vec3 sc2 = vec3(5.0, 16.0, 5.0);
	vec4 b = rl_noise3(p * sc2 + 4.0);
	float rb = abs(b.x - 0.5) * 2.0;
	float tb = clamp(rb / 0.04, 0.0, 1.0);
	float on = smoothstep(0.6, 0.75, w.x);                      // (only here and there)
	float brk = (1.0 - tb * tb * (3.0 - 2.0 * tb)) * on;
	vec3 gb = (rb < 0.04 ? -6.0 * tb * (1.0 - tb) / 0.04 : 0.0) * sign(b.x - 0.5) * 2.0 * b.yzw * sc2 * on;
	vec4 gr = rl_noise3(p * vec3(45.0, 12.0, 45.0) + 9.0);
	float h = 0.012 * plate * (0.75 + 0.25 * plf) * (1.0 - 0.6 * brk) + 0.0025 * gr.x * fine * plate;
	vec3 g = 0.012 * ((gp * (0.75 + 0.25 * plf) + plate * 0.25 * gf * fine) * (1.0 - 0.6 * brk) - plate * 0.6 * gb)
		+ 0.0025 * fine * plate * gr.yzw * vec3(45.0, 12.0, 45.0);
	return vec4(h, g);
}

void fragment() {
	// (vertex colours are sRGB - as the terrain's colours are: to linear)
	vec3 sc = COLOR.rgb * v_tint;
#ifdef LEAF_CARDS
	bool imp = UV2.x > 6.5;
	float leaf_id = -2.0;
	vec3 lc = vec3(0.0);
	if (!imp && UV2.x > 2.5) {   // (a leaf card: which leaf this is - none: cut away)
		float q = -UV2.y - 1.0;
		float type = floor(q * 0.5 + 0.001);
		leaf_id = leaves(vec2(fract(UV2.x), clamp(q - type * 2.0, 0.0, 1.0)), type, lc);
		if (leaf_id < 0.0) {
			discard;
		}
	}
	vec3 imp_n = vec3(0.0, 1.0, 0.0);
	float imp_leafy = 0.0;
	if (imp) {
		// The impostor: its two views (or the top) from the atlas, blended, cut to their
		// coverage (by how much the card shows); its normals from the other atlas.
		float q2 = -UV2.y - 20.0;
		float view = floor(q2 * 0.5 + 0.001);
		float tv = clamp(q2 - view * 2.0, 0.0, 1.0);
		vec2 in_cell = clamp(vec2(fract(UV2.x), view < 0.5 ? 1.0 - tv : tv), 2.0 / 64.0, 62.0 / 64.0);   // (inside its cell of FloraLods.CELL px)
		float c0 = v_imp.x * (VIEWS + 1.0) + v_view.x;
		float c1 = v_imp.x * (VIEWS + 1.0) + v_view.y;
		vec2 uv0 = (vec2(mod(c0, imp_grid.x), floor(c0 / imp_grid.x + 0.001)) + in_cell) / imp_grid;
		vec2 uv1 = (vec2(mod(c1, imp_grid.x), floor(c1 / imp_grid.x + 0.001)) + in_cell) / imp_grid;
		vec4 tx = mix(texture(impostors, uv0, -1.0), texture(impostors, uv1, -1.0), v_view.z);   // (a level sharper: thin limbs and crown edges kept as the tree has them)
		if (tx.a * v_view.w < 0.5) {
			discard;
		}
		vec4 nx = mix(texture(imp_normals, uv0, -1.0), texture(imp_normals, uv1, -1.0), v_view.z);
		imp_n = nx.xyz * 2.0 - 1.0;
		imp_leafy = smoothstep(0.6, 0.9, nx.a);
		sc = tx.rgb * v_tint;
	}
#endif
	vec3 c = mix(pow((sc + 0.055) / 1.055, vec3(2.4)), sc / 12.92, step(sc, vec3(0.04045)));
#ifdef LEAF_CARDS
	if (imp) {
		// (lit as the tree is; the crown's grain as its clumps have it - their mean shade baked in)
		float n1 = vnoise(v_local * 3.1);
		float n2 = vnoise(v_local * 7.3 + 11.0);
		c *= mix(1.0, (0.55 + 0.75 * (n1 * 0.6 + n2 * 0.4)) / 0.925, imp_leafy) * IMP_LIGHT;
		imp_n += vec3(n2 - 0.5, n1 - 0.5, 0.5 - n2) * 1.2 * imp_leafy;
		NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * imp_n, 0.0)).xyz);
	} else if (UV2.x > 2.5) {
		// A leaf card: cut into its leaves (above), each its own shade; pale beneath (olive).
		float id = leaf_id;
		c *= id < 0.5 ? 0.6 : 0.8 + 0.4 * hash3(vec3(id, v_tint.x * 13.0, v_tint.z * 7.0));
		if (!FRONT_FACING && UV2.x > 4.5) {
			c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * 1.9, 0.65);
		}
		// Its veins and its blade's relief (a normal map from their height - the card's own slope on the screen):
		// a midrib and side veins sweeping out towards its tip; a lobed leaf's veins fanning out from its stalk; the
		// blade cupped a little, its margin darker, its surface mottled.
		if (lc.z > 0.5) {
			float vein;
			float cup;
			if (lc.z < 1.5) {
				float ax = abs(lc.y);
				float mid = 1.0 - smoothstep(0.05, 0.11, ax);
				float side = 1.0 - smoothstep(0.03, 0.09, abs(fract(lc.x * 6.0 - ax * 1.1) - 0.5) * 2.0);
				vein = max(mid, side * 0.6 * (1.0 - smoothstep(0.75, 1.0, ax)));
				cup = ax * ax;
				c *= 1.0 - 0.18 * smoothstep(0.75, 1.0, ax);
			} else {
				float fan = abs(fract(lc.y * 2.5 / 3.14159 + 0.5) - 0.5);
				float sub = abs(fract(lc.y * 7.5 / 3.14159 - lc.x * 0.6) - 0.5);
				vein = max(1.0 - smoothstep(0.03, 0.08, fan / max(lc.x, 0.15)), (1.0 - smoothstep(0.03, 0.08, sub)) * 0.45 * smoothstep(0.2, 0.5, lc.x));
				cup = lc.x * lc.x;
				c *= 1.0 - 0.16 * smoothstep(0.8, 1.0, lc.x);
			}
			float mott = vnoise(v_local * 23.0);
			c *= 0.9 + 0.2 * mott;
			c = mix(c, c * vec3(1.25, 1.22, 0.9) + 0.01, vein * 0.55);
			float hv = vein * 0.6 - cup + mott * 0.15;
			NORMAL = flora_relief(NORMAL, VERTEX, hv, 0.012);
		}
	} else
#endif
	if (v_leaf > 0.5 && UV2.y <= 0.0 && UV2.x < 6.5) {
		// Leaves: clusters and gaps (darker), their facing broken up - not one smooth skin.
		float n1 = vnoise(v_local * 3.1);
		float n2 = vnoise(v_local * 7.3 + 11.0);
		float g = n1 * 0.6 + n2 * 0.4;
		c *= 0.55 + 0.75 * g;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(n2 - 0.5, n1 - 0.5, 0.5 - n2) * 1.2, 0.0)).xyz);
	}
	float bark_rough = 0.0;
#ifdef LEAF_CARDS
	if (!imp && UV2.x < 2.5 && v_leaf < 0.5 && UV2.y <= 0.0 && v_imp.y < 0.05) {   // (the trees': the grass, flowers, fungi and cacti have none)
		// Bark (the trunks and branches - brown and grey ones, not green stems): plates and deep furrows up it,
		// broken across, its grain - a normal map from its height; the furrows dark, the plates' faces paler and
		// greyer, weathered in patches.
		float bk = smoothstep(-0.06, 0.02, sc.r - sc.g);
		vec3 pm = v_local * v_m;                                    // (in metres)
		float pxb = length(fwidth(pm));
		float fine = 1.0 - smoothstep(0.002, 0.012, pxb);
		vec4 bh = bark(pm, fine);
		float plate = clamp(bh.x / 0.012, 0.0, 1.0);
		float weather = smoothstep(0.45, 0.7, vnoise(pm * vec3(2.0, 0.7, 2.0) + 5.0));
		vec3 bc = c * mix(0.42, 1.1, plate);
		bc = mix(bc, mix(bc, vec3(dot(bc, vec3(0.33))) * 1.25, 0.5), weather * plate * 0.6);
		c = mix(c, bc, bk);
		bark_rough = bk;
		vec3 gv = v_tov * bh.yzw * (0.35 + 0.65 * (1.0 - smoothstep(0.012, 0.05, pxb))) * bk;
		NORMAL = rl_bend(NORMAL, gv);
	}
#endif
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.9, 0.68, v_leaf), 0.95, bark_rough);
	SPECULAR = 0.35;
	BACKLIGHT = c * 0.45 * v_leaf;
	EMISSION = c * v_imp.y * 2.2;
#ifdef LEAF_CARDS
	if (!FRONT_FACING && !imp) {
#else
	if (!FRONT_FACING) {
#endif
		NORMAL = -NORMAL;     // (blades and leaves: both sides)
	}
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (The web's renderer takes ALBEDO and EMISSION as sRGB and turns them to linear itself: worked out in linear
	// here, they'd be darkened twice - the trees near black. So back to sRGB for it; BACKLIGHT it takes as it is.)
	ALBEDO = to_srgb(ALBEDO);
	EMISSION = to_srgb(EMISSION);
#endif
}
