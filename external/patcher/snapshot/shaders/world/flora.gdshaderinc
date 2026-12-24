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
// (UV2.x 3 + u, 5 + u: pale beneath; UV2.y -(1 + 2 type + v)) show a spray of
// leaves (leaf_tex, layer `type`), cut to them; a crown's clumps (UV2.x 1, 1.4,
// 1.8) seamless foliage; the wood its bark, run up each limb (CUSTOM1).
// The trees' and shrubs' levels of detail (FloraLods; leaf_flora.gdshader):
// each plant's distance over its size (INSTANCE_CUSTOM.x) picks its level -
// a mesh draws the levels its COLOR.a names and folds the rest away; its parts
// shrink into where they grow from before they go (no dither, nothing cut); a
// plant shrinks away by its reach (INSTANCE_CUSTOM.y). The impostor's cards
// (UV2.x 7 + u) show the plant's views from the atlas, lit by its baked normals.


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
#ifdef LEAF_CARDS
// The trees' pictures (tools/make_tree_textures.py; SurfaceTex sets them): RG the normal, then the leaves' - B the tone,
// A the coverage - and the bark's - B the height, A the tone.
uniform sampler2DArray leaf_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2DArray bark_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
const float LEAF_MEAN[10] = float[](0.395, 0.456, 0.45, 0.333, 0.212, 0.403, 0.373, 0.286, 0.363, 0.165);   // (each layer's mean tone: the tool prints it)
varying vec3 v_on;          // (its mesh's own normal: which side a clump's foliage is laid on from)
varying vec4 v_limb;        // (the wood: the cosine and sine round its limb, up it, the pictures round it)
#endif
varying vec3 v_local;
// (a stand's level: x the continuous level here, y..z the levels this mesh draws -
// y < 0: not a stand's chain - w how much of its reach is left)
varying flat vec2 v_imp;    // (the impostor's atlas index, its glow)
varying flat vec4 v_view;   // (the impostor: its two views nearest the view's direction, the blend; how much the card shows)
#ifdef LEAF_CARDS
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

#ifdef LEAF_CARDS
// The normal `nv` bent by a picture's (`t` its RG): its u and v run over the surface at `pv` as the screen's
// derivatives say (`dx`, `dy` the uv's) - no tangents kept in the meshes.
vec3 pic_bend(vec3 nv, vec3 pv, vec2 dx, vec2 dy, vec2 t, float k) {
	vec3 px = dFdx(pv), py = dFdy(pv);
	vec3 g = cross(px, py);
	vec3 r1 = cross(py, g), r2 = cross(g, px);
	vec3 tu = r1 * dx.x + r2 * dy.x;
	vec3 tv = r1 * dx.y + r2 * dy.y;
	vec2 q = (t * 2.0 - 1.0) * k;
	return normalize(nv + tu * inversesqrt(max(dot(tu, tu), 1e-30)) * q.x + tv * inversesqrt(max(dot(tv, tv), 1e-30)) * q.y);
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
		if (ic.w < -0.5) {   // (a shadow's caster: this mesh whatever the level seen - CosmosPlanet._nf_setup)
			x = clamp(x, LK[int(lo)], (hi < 7.5 ? LK[int(hi) + 1] : 1000.0) - 0.01);
			lv = lo;
		}
		float fade = 1.0 - smoothstep(ic.y * 0.8, ic.y, dist);
		gone = lv < lo || lv > hi || fade <= 0.0;
		shrink = fade;
		vec4 cu = CUSTOM0;
		vec3 cu_at = cu.xyz;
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
#ifdef CAST_ONLY
		// (a crown's shadow: three of its leaf cards in five are plenty - they lie many deep, each drawn into every cascade; the
		// further trees' by their clumps alone, CAST_SOLID: nothing cut out, so the shadow map's own depth test drops what's behind)
		if (UV2.x > 2.5 && UV2.x < 6.5) {
#ifdef CAST_SOLID
			shrink = 0.0;
#else
			if (fract(dot(floor(cu_at * 256.0 + 0.5), vec3(0.6180, 0.7549, 0.5698))) > CAST_CARDS) shrink = 0.0;
#endif
		}
#endif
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
	if (!gone) {   // (folded away: nothing more worked out)
	// The wind (0 calm .. 1 a gale - the weather's, CosmosWeatherFx): calm or a breath of it, nothing moves; the crowns
	// sway with it, gusting; a large tree stands: its trunk still, its crown stirring (UV.y - CosmosFlora._stand), its leaves rustling.
	float crow = floor(UV.y / ROW_K + 0.0001);
	float hs = UV.y - crow * ROW_K;   // (the sway height: UV.y under the species' row)
	vec2 chl = crow > 0.5 && crow < 39.5 ? clip_hl[int(crow)] : vec2(0.0);
	bool clipped = chl.y > 0.0 && UV.x <= 0.9;
	float wk = smoothstep(0.06, 0.7, wind) * 1.5 * (0.75 + 0.25 * sin(game_time * 0.37 + ph * 0.5));
	hs = min(hs, 2.0) + max(hs - 2.0, 0.0) * 0.2;   // (a large crown stirs, it doesn't bend)
	float k = UV.x > 0.9 || clipped ? 0.0 : wk * 0.04 * pow(max(hs, 0.0), 1.3) * min(shrink, 1.0);
	k += UV.x > 0.9 ? 0.0 : smoothstep(0.8, 1.0, wind) * 0.0015 * pow(clamp(rest.y, 0.0, 3.0), 1.3) * min(shrink, 1.0);
	VERTEX.x += sin(game_time * 1.7 + ph) * k;
	VERTEX.z += cos(game_time * 1.3 + ph * 1.7) * k * 0.7;
	if (clipped && wk > 0.0) {
		// the clip's own sway: its profile at this height and time (the plant in its own phase), the weather's wind scaling it
		float th = float(textureSize(clip_tex, 0).y);
		float fr = fract((game_time + ph * 0.47) / chl.y) * CLIP_F;
		vec2 cuv = vec2((clamp(rest.y / chl.x, 0.0, 1.0) * (CLIP_W - 1.0) + 0.5) / CLIP_W, ((crow - 1.0) * (CLIP_F + 1.0) + fr + 0.5) / th);
		VERTEX += textureLod(clip_tex, cuv, 0.0).xyz * (wk / WK0) * min(shrink, 1.0) * min(1.0, pow(5.0 / max(chl.x, 0.1), 1.7));   // (2026-12-22: a big tree stands - over 5 m the taller, the less it bends)
	}
	if (UV2.x > 0.5 && UV.x < 0.9 && wk > 0.0) {
		float f = wk * 0.012 * min(hs + (UV2.x > 2.5 ? 0.8 : 0.0), 3.0) * min(shrink, 1.0);
		VERTEX += vec3(sin(game_time * 5.3 + rest.y * 3.1 + ph), sin(game_time * 4.1 + rest.x * 2.7), cos(game_time * 6.1 + rest.z * 3.3 + ph)) * f;
	}
	}
	v_leaf = UV2.x < 0.5 ? 0.0 : min(UV2.x, 1.0);   // (0.25: wood with plated bark)
	v_tint = vec3(0.88 + 0.24 * own, 0.9 + 0.2 * mix(own, o2, 0.5), 0.88 + 0.18 * o2);
#ifdef LEAF_CARDS
	v_m = length(mat3(MODELVIEW_MATRIX)[0]);
#ifdef LEAF_CARDS
	v_on = NORMAL;
#endif
	// (a mesh without its limbs' places - Morpheas's, an old one: round the way it faces, up its height)
	v_limb = dot(CUSTOM1.xy, CUSTOM1.xy) > 0.5 ? CUSTOM1 : vec4(normalize(NORMAL.xz + vec2(1e-4, 0.0)), VERTEX.y * v_m / 1.4, 1.0);
#endif
	if (gone) {
		VERTEX = vec3(0.0);   // (not this level: no triangles)
	}
}

#ifdef CAST_ONLY
#ifndef CAST_SOLID
void fragment() {
	if (UV2.x > 2.5 && UV2.x < 6.5) {
		float q = -UV2.y - 1.0;
		float type = floor(q * 0.5 + 0.001);
		vec2 luv = clamp(vec2(UV2.x - (UV2.x > 4.5 ? 5.0 : 3.0), q - type * 2.0), vec2(0.004), vec2(0.996));
		if (textureLod(leaf_tex, vec3(luv, type), 3.0).a < 0.42) {
			discard;
		}
	}
}
#endif
#else
void fragment() {
	// (vertex colours are sRGB - as the terrain's colours are: to linear)
	vec3 sc = clamp(COLOR.rgb, vec3(0.0), vec3(1.0)) * max(v_tint, vec3(0.0));   // (0 .. 1: at a thin face's edge the anti-aliasing reads it past its ends - pow() of less than 0 is no number, a flash in the glow)
#ifdef LEAF_CARDS
	bool imp = UV2.x > 6.5;
	bool on_card = !imp && UV2.x > 2.5;
	bool mass = !imp && UV2.x > 0.95 && UV2.x < 2.5 && UV2.y <= 0.0 && v_imp.y < 0.05;   // (a crown's clump)
	vec4 lt = vec4(0.5);
	vec2 luv = vec2(0.0), ldx = vec2(0.0), ldy = vec2(0.0);
	if (on_card) {   // (a leaf card: its spray's picture, cut to its leaves - the further off, the readier, so it keeps its fullness)
		float q = -UV2.y - 1.0;
		float type = floor(q * 0.5 + 0.001);
		luv = vec2(UV2.x - (UV2.x > 4.5 ? 5.0 : 3.0), q - type * 2.0);
		ldx = dFdx(luv);
		ldy = dFdy(luv);
		luv = clamp(luv, vec2(0.004), vec2(0.996));   // (never past the picture's edge: at a card's own edge the pixel's middle can lie outside it)
		lt = textureGrad(leaf_tex, vec3(luv, type), ldx * 0.5, ldy * 0.5);
		float lod = max(0.5 * log2(max(dot(ldx, ldx), dot(ldy, ldy)) * 1048576.0), 0.0);
		if (lt.a * (1.0 + (type > 2.5 && type < 3.5 ? 0.0 : 0.07) * lod) < 0.5) {
			discard;
		}
		lt.b *= 0.5 / LEAF_MEAN[int(type)] * (lt.b < 0.08 ? 0.4 : 1.0);
	} else if (mass) {
		// (a clump: foliage laid on it from the sides it faces, its outline ragged)
		int layer = UV2.x < 1.2 ? 6 : (UV2.x < 1.6 ? 7 : 9);
		vec3 mp = v_local * v_m / 1.25;
		vec3 mx = dFdx(mp), my = dFdy(mp);
		vec3 an = abs(v_on);
		bool up = an.y > max(an.x, an.z) * 1.1;
		bool xs = an.x > an.z;
		luv = up ? mp.xz : (xs ? mp.zy : mp.xy);
		ldx = up ? mx.xz : (xs ? mx.zy : mx.xy);
		ldy = up ? my.xz : (xs ? my.zy : my.xy);
		lt = textureGrad(leaf_tex, vec3(luv, float(layer)), ldx, ldy);
		float near = 1.0 - smoothstep(0.012, 0.06, max(length(ldx), length(ldy)));
		float rim = 1.0 - abs(dot(NORMAL, VIEW));
		if (lt.a < (0.36 + 0.55 * rim * rim) * near) {
			discard;
		}
		lt.b *= 0.5 / LEAF_MEAN[layer];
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
	} else if (on_card || mass) {
		// Leaves: each its own tone in the picture - the paler the yellower - its midrib, its fold; a twig brown; a
		// leaf's other side paler (olive: silver).
		if (lt.b < 0.06 && on_card) {
			c = vec3(0.085, 0.055, 0.035);
		} else {
			float tone = clamp(lt.b, 0.0, 1.0);
			if (on_card && UV2.y < -20.5) {   // (blossom: its hearts deep pink, its petals clean)
				c *= tone * 2.0 * mix(vec3(1.5, 0.35, 0.65), vec3(1.0), smoothstep(0.12, 0.42, tone));
			} else {
				c *= tone * 2.0 * mix(vec3(0.90, 0.98, 1.08), vec3(1.16, 1.05, 0.78), smoothstep(0.25, 0.8, tone));
			}
			if (on_card && !FRONT_FACING) {
				c = UV2.y < -20.5 ? c * 0.92 : UV2.x > 4.5 ? mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * 1.35, 0.6) : mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.1, 1.2, 0.8), 0.3) * 1.1;
			}
		}
		NORMAL = pic_bend(NORMAL, VERTEX, ldx, ldy, lt.xy, on_card ? 0.9 : 1.1);
	} else
#endif
	if (v_leaf > 0.5 && UV2.y <= 0.0 && UV2.x < 6.5) {
		// (petals, a glowing crown: clusters and gaps, their facing broken up - not one smooth skin)
		float n1 = vnoise(v_local * 3.1);
		float n2 = vnoise(v_local * 7.3 + 11.0);
		float g = n1 * 0.6 + n2 * 0.4;
		c *= 0.55 + 0.75 * g;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(vec3(n2 - 0.5, n1 - 0.5, 0.5 - n2) * 1.2, 0.0)).xyz);
	}
	float bark_rough = 0.0;
#ifdef LEAF_CARDS
	if (!imp && UV2.x < 2.5 && v_leaf < 0.5 && UV2.y <= 0.0 && v_imp.y < 0.05) {   // (the trees': the grass, flowers, fungi and cacti have none)
		// Bark (the trunks and branches - brown and grey ones, not green stems): its kind's picture run up the limb and
		// whole times round it, finer on a slender one; its furrows dark, its faces paler and greyer; lichen in
		// patches, moss about a trunk's foot.
		float bk = smoothstep(-0.06, 0.02, sc.r - sc.g);
		int kind = int(UV2.x / 0.07 + 0.5);
		vec2 dir = v_limb.xy;
		vec2 dcx = dFdx(dir), dcy = dFdy(dir);
		float rr = max(dot(dir, dir), 1e-3) * 6.2831853;
		float about = floor(v_limb.w + 0.02);
		float knit = smoothstep(0.03, 0.4, v_limb.w - about);   // (near where a limb grows out of another: CosmosFlora._knit)
		vec2 buv = vec2(atan(dir.y, dir.x) / 6.2831853 * about, v_limb.z);
		vec2 bdx = vec2((dir.x * dcx.y - dir.y * dcx.x) / rr * about, dFdx(v_limb.z));   // (from the direction, not the angle: no seam where it wraps)
		vec2 bdy = vec2((dir.x * dcy.y - dir.y * dcy.x) / rr * about, dFdy(v_limb.z));
		vec4 t = textureGrad(bark_tex, vec3(buv, float(kind)), bdx, bdy);
		if (knit > 0.0) {   // (the bark laid through the whole tree, from its two sides: the same on both limbs)
			vec3 bp = v_local * v_m / 1.4;
			vec3 bn = cross(dFdx(v_local), dFdy(v_local));
			float side = smoothstep(0.35, 0.65, abs(bn.x) / max(abs(bn.x) + abs(bn.z), 1e-3));
			vec4 t2 = mix(textureGrad(bark_tex, vec3(bp.xy, float(kind)), dFdx(bp.xy), dFdy(bp.xy)), textureGrad(bark_tex, vec3(bp.zy, float(kind)), dFdx(bp.zy), dFdy(bp.zy)), side);
			t = mix(t, vec4(mix(vec2(0.5), t2.xy, 0.6), t2.zw), knit);
		}
		float g = dot(c, vec3(0.33));
		vec3 pale = mix(c, vec3(g) * 1.35, 0.45);
		vec3 deep = mix(c, vec3(g) * vec3(0.95, 0.78, 0.64), 0.4) * 0.72;
		if (kind == 2) {          // (a pine's: rust in the cracks, its scales greyer)
			deep = g * vec3(1.05, 0.52, 0.30) * 0.6;
			pale = mix(c, g * vec3(1.55, 1.12, 0.86), 0.6);
		} else if (kind == 3) {   // (a plane's: cream where it last fell, olive and grey round it)
			deep = g * vec3(0.62, 0.60, 0.42);
			pale = g * vec3(1.55, 1.42, 1.08);
		}
		vec3 bc = mix(deep, pale, smoothstep(0.22, 0.68, t.w)) * (0.55 + 1.15 * t.w);
		vec3 pm = v_local * v_m;
		float n1 = vnoise(pm * vec3(2.1, 0.9, 2.1) + v_tint * 40.0);
		float n2 = vnoise(pm * 9.0 + 3.0);
		float lichen = smoothstep(0.62, 0.74, n1 * 0.7 + n2 * 0.3) * smoothstep(0.35, 0.6, t.z) * (kind == 2 || kind == 5 ? 0.25 : 0.6);
		bc = mix(bc, vec3(0.30, 0.33, 0.25) * (0.5 + t.w), lichen);
		float moss = smoothstep(1.6, 0.1, pm.y + n2 * 0.8) * smoothstep(0.42, 0.62, 1.0 - n1) * (kind == 5 ? 0.0 : 0.75);
		bc = mix(bc, vec3(0.075, 0.105, 0.028) * (0.6 + t.w), moss);
		c = mix(c, bc, bk);
		NORMAL = pic_bend(NORMAL, VERTEX, bdx, bdy, t.xy, 1.1 * bk);
		bark_rough = bk;
	}
#endif
	ALBEDO = c;
	ROUGHNESS = mix(mix(0.9, 0.68, v_leaf), 0.95, bark_rough);
	SPECULAR = 0.35;
	BACKLIGHT = c * vec3(1.05, 1.1, 0.55) * 0.75 * v_leaf;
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
#endif
