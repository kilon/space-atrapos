// A planet's ground in the 3D game (CosmosPlanet's terrain patches): coloured
// by height, slope, latitude and a 3D noise (the planet's PlanetGen palette -
// the same colours as its 2D look); lit by its star from `sun_dir` (each
// planet has its own: the sun is a point, the scene's one light follows the
// ship), shadows from that light near the ship. Where the ground's been
// carved (digging), not drawn inside the carves: the voxels' mesh is there.
// The ore veins under the ground (CosmosVeins, `vein_*`): the scanner's ghost
// of them glows through the ground over where they lie (only the ground: it's
// the ground drawing it, so whatever stands on it hides it), and where the
// digger's cut into one (the voxels' ground, `voxel`) its walls are solid ore.
shader_type spatial;
render_mode cull_back, specular_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

// Where a vertex is on its planet (v_local) and whether carves are near it (v_cut: not drawn inside
// them - CosmosVoxels draws the ground there). The carved ground's own chunks say so in UV.y (1).
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// (The web's renderer: no instance uniforms - each instance takes 16 of its 4096 slots, 256 in all,
// and there are ~700 patches. The planet's inverse transform instead, set every frame - CosmosPlanet.)
uniform mat4 planet_inv;
#else
instance uniform vec4 patch_info;        // xyz the patch's centre, planet-local; w 1: carves near it
instance uniform float patch_born = -1e6; // (lod_clock) when it was first shown in its parent's place - late: relaxing from its parent's shape
#endif
// The geomorph between levels (ground_morph.gdshaderinc): each patch vertex's CUSTOM0 xyz the
// offset to its parent level's ground at the same point, w its height's; CUSTOM1 xyz the parent's
// normal there, w the patch's level (0: a root, or no patch - the carved ground's chunks).
#include "res://shaders/world/ground_morph.gdshaderinc"
#include "res://shaders/world/relief.gdshaderinc"
uniform vec4 cuts[128];                  // the carves nearest you: planet-local middle, radius (out to their roughest)
uniform int cut_n = 0;
// A city's fields (farm_site.gd - the nearest farm): their ground is the farm's own mesh, so this ground isn't drawn
// under them (two meshes of one ground cross each other - they flickered). farm_inv: planet-local to the farm's frame
// (its fields round its y axis); farm_c xyz the planet's middle in that frame, w 1 while its fields are drawn (you near);
// fields: a0, a1 (rad, a1 - a0 under a turn), r0, r1 (m), each a little inside its field (the farm's mesh overlaps).
uniform mat4 farm_inv;
uniform vec4 farm_c = vec4(0.0);
uniform vec2 farm_r = vec2(0.0);         // the fields' nearest and furthest radius
uniform int field_n = 0;
uniform vec4 fields[128];
// A great cavern's mouth in a cliff (the Labyrinth's - PlanetShape.lab_cave): its dome's shape, a little inside its
// walls - the ground's face in it not drawn (w 1), or drawn dark from afar, past where its walls are drawn (w 2).
uniform int camp_yard_n = 0;               // the pirate camps' yards (PirateDirector._yards): each middle, planet-local, and its palisade's ring (m)
uniform vec4 camp_yard[8];
uniform vec4 portal_c = vec4(0.0);       // xyz its dome's middle (planet-local), w the mode (0 none)
uniform vec4 portal_u = vec4(0.0, 1.0, 0.0, 0.0);   // xyz its up, w its floor (m over its middle: below 0)
uniform vec2 portal_r = vec2(1.0);       // its half-width, its half-height (m)
uniform vec4 portal_w = vec4(0.0);       // its dome's clip (PlanetShape.lab_clip): cut only where dot(v_local, xyz) > w - its ramp in, not the meadow before it; xyz 0: everywhere
varying float v_cut;
varying float v_vox;
varying float v_wet;                     // (a lake's, a river's: its bed and banks - the patches' UV.y < 0, CosmosPlanet)
const int VEINS = 16;
uniform int vein_n = 0;                  // the veins known round you (the nearest; 0 on other worlds)
uniform int ghost_n = 0;                 // the first of them the scanner's shown (their ghosts)
uniform vec4 vein_bound[VEINS];          // planet-local middle, reach (as far as its ghost glows across the ground)
uniform vec4 vein_col[VEINS];            // the mineral's colour (sRGB), what's left of it (0 .. 1)
uniform vec4 vein_look[VEINS];           // metallic, glow, crystal, -
uniform vec4 vein_span[VEINS];           // its points in vein_pts: x the first, y past its last (floats: int arrays aren't packed as the GPU reads them)
uniform vec4 vein_pts[384];              // its chains: planet-local points, radius (a radius < 0: a break between two chains)
uniform float ghost_k = 0.0;             // the ghost's strength (fading out at its end; 0: none - nothing done)
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float radius = 3000.0;
uniform float amp = 80.0;
uniform int sea = 0;                     // 0 none, 1 water, 2 ice, 3 lava
uniform sampler3D noise_tex : filter_linear, repeat_enable;
// The ground's materials (tools/make_ground_textures.py; PlanetLook.ground_layers): 0 soil, 1 turf, 2 cliff, 3 slabs,
// 4 gravel, 5 sand, 6 snow, 7 dust - RG the normal's x and y, B the height, A the tone (0.5: the ground's own colour).
// Laid at three sizes at once - underfoot, a field's, a hillside's - so there's detail at every distance, none of it a
// pattern repeating; each fades out by itself (its mipmaps) as its grains get smaller than a pixel.
uniform sampler2DArray ground_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec4 land_low : source_color = vec4(0.35, 0.3, 0.22, 1.0);
uniform vec4 land_mid : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec4 land_high : source_color = vec4(0.3, 0.28, 0.27, 1.0);
uniform vec4 land_peak : source_color = vec4(0.75, 0.73, 0.7, 1.0);
uniform float biome = 0.0;
uniform float greek = 0.5;               // how much its ground is Greek ground close up: terra rossa, limestone, stones, dry grass (the green worlds 1)
uniform vec4 biome_color : source_color = vec4(0.7, 0.35, 0.15, 1.0);
uniform float ice_cover = 0.0;
uniform vec4 cell_a[8];                  // the weather (PlanetWeather): each cell's middle xyz, reach (rad)
uniform vec4 cell_b[8];                  // strength, how wet it's left the ground, how much snow lies, storm
uniform vec4 ice_color : source_color = vec4(0.9, 0.95, 1.0, 1.0);
uniform float lava = 0.0;
uniform vec4 lava_color : source_color = vec4(1.0, 0.3, 0.05, 1.0);
uniform vec4 lava_hot : source_color = vec4(1.0, 0.85, 0.35, 1.0);
uniform vec4 water_shallow : source_color = vec4(0.1, 0.5, 0.6, 1.0);
uniform vec4 water_deep : source_color = vec4(0.02, 0.1, 0.25, 1.0);

varying vec3 v_local;
varying float v_h;
varying vec4 v_ore;                      // (to light(): the ore's sheen - its tint, how much)
uniform vec4 cl_a = vec4(0.0);           // (its clouds' shadows: their radius - 0 none -, cover, scale, seed - CosmosPlanet._cloud_shadow)
uniform vec4 cl_b = vec4(0.0);           // (their stretch xyz, drift)
global uniform float amb_cloud_t;
varying float v_shade;                   // (to light(): the sun through the clouds here)
varying float v_gloss;                   // (to light(): how wet and glossy - a puddle a mirror)
const float TILE_NEAR = 3.2;             // m across
const float TILE_MID = 23.0;
const float TILE_FAR = 190.0;
varying vec2 v_nz;                       // (the planet-wide noise: its grain hundreds of metres - a vertex's will do)
varying vec2 v_wx;                       // (the weather on the ground here: how wet, how much snow lies - a vertex's: the cells span kilometres)

void vertex() {
	v_vox = max(UV.y, 0.0);
	v_wet = max(-UV.y, 0.0);
	float lv = CUSTOM1.w;
	float mf;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	v_local = (planet_inv * (MODEL_MATRIX * vec4(VERTEX, 1.0))).xyz;
	mf = ground_morph(v_local + CUSTOM0.xyz, lv);
#else
	v_local = VERTEX + patch_info.xyz;
	mf = ground_morph(v_local + CUSTOM0.xyz, lv);
	mf = lv > 0.5 ? max(mf, ground_born(patch_born)) : 0.0;
#endif
	if (mf > 0.0) {   // (toward its parent level's ground: CosmosPlanet - nothing pops as it refines)
		VERTEX += CUSTOM0.xyz * mf;
		v_local += CUSTOM0.xyz * mf;
		NORMAL = normalize(mix(NORMAL, CUSTOM1.xyz, mf));
	}
	v_h = UV.x + CUSTOM0.w * mf;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	v_cut = 0.0;
	if (v_vox < 0.5) {
		for (int i = 0; i < cut_n; i++) {   // (a carve near this vertex: its triangles look at the carves)
			if (length(v_local - cuts[i].xyz) < cuts[i].w + 8.0) {
				v_cut = 1.0;
			}
		}
	}
#else
	v_cut = patch_info.w;
#endif
	vec3 wup = normalize(v_local);
	v_nz = vec2(textureLod(noise_tex, wup * 2.3, 0.0).r, biome > 0.0 ? textureLod(noise_tex, wup * 1.4 + 3.7, 0.0).r : 0.0);
	v_wx = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec4 ca = cell_a[i];
		vec4 cb = cell_b[i];
		float cd = ca.w > 0.0 ? dot(wup, ca.xyz) : -1.0;
		v_wx.x = max(v_wx.x, smoothstep(cos(ca.w * 1.25), cos(ca.w * 0.5), cd) * cb.y);
		v_wx.y = max(v_wx.y, smoothstep(cos(ca.w * 1.2), cos(ca.w * 0.5), cd) * cb.z);
	}
}

float nz(vec3 p) {
	return texture(noise_tex, p).r;
}

// The vein ghost at a bit of ground (planet-local p, its up): the nearest
// revealed vein across the ground (perpendicular to up) - its body filled,
// its outline sharp, a faint halo, fainter the deeper it lies, a slow pulse
// running along it; the parts the digger's already been into (the carves
// near) grey. rgb the glow's colour (saturated), a how much.
vec4 vein_ghost(vec3 p, vec3 up) {
	float bh = 9.0;
	float bdep = 0.0;
	vec3 bq = vec3(0.0);
	int bi = 0;
	float br = 1.0;
	for (int i = 0; i < ghost_n; i++) {
		vec3 dc = p - vein_bound[i].xyz;
		dc -= up * dot(dc, up);   // (across the ground: how far its glow reaches, whatever the depth)
		if (dot(dc, dc) > vein_bound[i].w * vein_bound[i].w) continue;
		for (int j = int(vein_span[i].x); j < int(vein_span[i].y) - 1; j++) {
			if (vein_pts[j].w < 0.0 || vein_pts[j + 1].w < 0.0) continue;   // (a break between its chains)
			vec3 a = vein_pts[j].xyz;
			vec3 ab = vein_pts[j + 1].xyz - a;
			float r = max(vein_pts[j].w, vein_pts[j + 1].w);
			vec3 abt = ab - up * dot(ab, up);
			vec3 ap = p - a;
			vec3 apt = ap - up * dot(ap, up);
			float t = clamp(dot(apt, abt) / max(dot(abt, abt), 1e-4), 0.0, 1.0);
			vec3 q = a + ab * t;
			vec3 dq = p - q;
			float dep = dot(dq, up);
			float h = length(dq - up * dep);
			if (h / r < bh) {   // (the nearest: their union's outline)
				bh = h / r;
				bdep = dep;
				bq = q;
				bi = i;
				br = r;
			}
		}
	}
	if (bh >= 2.6) return vec4(0.0);
	float body = 1.0 - smoothstep(0.85, 1.0, bh);
	float rim = smoothstep(0.7, 0.92, bh) * (1.0 - smoothstep(0.98, 1.12, bh));
	float halo = (1.0 - smoothstep(1.0, 2.6, bh)) * 0.18;
	float streak = 0.75 + 0.5 * nz(bq / 2.2 + p / 5.0);
	float run = 0.5 + 0.5 * sin(game_time * 1.6 - dot(bq, vec3(0.37, 0.29, 0.41)));   // (a slow pulse along it)
	float a = body * (0.42 + 0.18 * run) * streak + rim * 0.75 + halo;
	a *= mix(1.0, 0.35, clamp((bdep - 2.5) / 8.5, 0.0, 1.0));   // (the deeper, the fainter)
	float mined = 0.0;
	for (int i = 0; i < cut_n; i++) {
		float reach = cuts[i].w + br * 0.6;
		mined = max(mined, 1.0 - smoothstep(reach * 0.8, reach, length(bq - cuts[i].xyz)));
	}
	vec3 c = pow(vein_col[bi].rgb, vec3(2.2));   // (LOOK's colours are sRGB)
	c = c / max(max(c.r, max(c.g, c.b)), 0.02);   // (its hue at full strength)
	float left = vein_col[bi].a;
	vec3 spent = vec3(0.55, 0.56, 0.6);
	return vec4(mix(c, spent, mined), a * mix(0.55 + 0.45 * left, 0.45, mined) * ghost_k);
}

// The ore where a dug wall's inside a vein (p planet-local): x the vein (-1
// none), y how much (its edge soft, its boundary ragged by the noise).
vec2 vein_ore(vec3 p) {
	float best = 0.0;
	int bi = -1;
	float wob = nz(p / 3.1) - 0.5;
	for (int i = 0; i < vein_n; i++) {
		vec3 dc = p - vein_bound[i].xyz;
		if (dot(dc, dc) > vein_bound[i].w * vein_bound[i].w) continue;
		for (int j = int(vein_span[i].x); j < int(vein_span[i].y) - 1; j++) {
			if (vein_pts[j].w < 0.0 || vein_pts[j + 1].w < 0.0) continue;   // (a break between its chains)
			vec3 a = vein_pts[j].xyz;
			vec3 ab = vein_pts[j + 1].xyz - a;
			float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-4), 0.0, 1.0);
			float r = mix(vein_pts[j].w, vein_pts[j + 1].w, t) * (1.0 + wob * 0.5);   // (swelling, thinning to its tendrils' tips)
			float d = length(p - a - ab * t);
			float o = 1.0 - smoothstep(r - 0.12, r + 0.05, d);
			if (o > best) {
				best = o;
				bi = i;
			}
		}
	}
	return vec2(float(bi), best);
}

// A layer of the ground's materials at p (planet-local, m; n its normal there, planet-local): from the sides it faces
// (two at most, nearly always one: their weights sharp). xyz the height's slope (planet space: rl_bend takes it),
// `ht` the height, `tone` the tone.
void ground_layer(float layer, vec3 p, vec3 dx, vec3 dy, vec3 n, float tile, out vec3 g, out float ht, out float tone) {
	vec3 w = abs(n);
	w = max(w - 0.42, 0.0);
	w *= w;
	w /= w.x + w.y + w.z;
	w = max(w - 0.08, 0.0);   // (a side with a trace of a say: none, the rest taking it up - three reads saved over much of the ground)
	w /= w.x + w.y + w.z;
	p /= tile;
	dx /= tile;
	dy /= tile;
	g = vec3(0.0);
	ht = 0.0;
	tone = 0.0;
	if (w.x > 0.0) {
		vec4 t = textureGrad(ground_tex, vec3(p.yz, layer), dx.yz, dy.yz);
		g += vec3(0.0, 1.0 - t.xy * 2.0) * w.x;
		ht += t.z * w.x;
		tone += t.w * w.x;
	}
	if (w.y > 0.0) {
		vec4 t = textureGrad(ground_tex, vec3(p.zx + 0.37, layer), dx.zx, dy.zx);
		vec2 q = 1.0 - t.xy * 2.0;
		g += vec3(q.y, 0.0, q.x) * w.y;
		ht += t.z * w.y;
		tone += t.w * w.y;
	}
	if (w.z > 0.0) {
		vec4 t = textureGrad(ground_tex, vec3(p.xy + 0.71, layer), dx.xy, dy.xy);
		g += vec3(1.0 - t.xy * 2.0, 0.0) * w.z;
		ht += t.z * w.z;
		tone += t.w * w.z;
	}
}

vec3 grad4(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	if (t < 0.33) return mix(a, b, t / 0.33);
	if (t < 0.7) return mix(b, c, (t - 0.33) / 0.37);
	return mix(c, d, (t - 0.7) / 0.3);
}

void fragment() {
	float portal_dark = 0.0;
	if (portal_c.w > 0.0) {   // (a cavern's mouth: its dome's air)
		vec3 pl = v_local - portal_c.xyz;
		float pv = dot(pl, portal_u.xyz);
		float ph2 = max(dot(pl, pl) - pv * pv, 0.0);
		if (pv > portal_u.w && ph2 / (portal_r.x * portal_r.x) + pv * pv / (portal_r.y * portal_r.y) < 1.0
				&& (dot(portal_w.xyz, portal_w.xyz) < 0.5 || dot(v_local, portal_w.xyz) > portal_w.w)) {
			if (portal_c.w < 1.5) {
				discard;
			}
			portal_dark = 1.0;
		}
	}
	if (v_cut > 0.0) {   // (carves near)
		for (int i = 0; i < cut_n; i++) {
			vec3 dl = v_local - cuts[i].xyz;
			if (dot(dl, dl) < cuts[i].w * cuts[i].w) {
				discard;
			}
		}
	}
	if (field_n > 0 && farm_c.w > 0.5) {   // (under a farm's field: its own ground drawn there - every pass, the shadows' too)
		vec3 fp = (farm_inv * vec4(v_local, 1.0)).xyz;
		float den = fp.y - farm_c.y;
		if (den > 1.0) {
			vec3 fq = farm_c.xyz + (fp - farm_c.xyz) * (-farm_c.y / den);   // (its direction met with the farm's plane)
			float fr = length(fq.xz);
			if (fr > farm_r.x && fr < farm_r.y) {
				float fa = atan(fq.z, fq.x);
				for (int i = 0; i < field_n; i++) {
					vec4 f = fields[i];
					if (fr > f.z && fr < f.w && f.x + mod(fa - f.x, 6.2831853) < f.y) {
						discard;
					}
				}
			}
		}
	}
	vec3 up = normalize(v_local);
	vec3 wn = normalize(transpose(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);   // (planet-local, as `up`: the world turns - its patches unscaled)
	float slope = 1.0 - clamp(dot(wn, up), 0.0, 1.0);
	float dist = length(VERTEX);
	// Noise at three scales: the planet's (biomes), a field's, underfoot
	// (faded out with distance: no shimmer).
	float n0 = v_nz.x;
	float n1 = nz(v_local / 420.0);
	float n2 = nz(v_local / 23.0);
	float near = 1.0 - smoothstep(150.0, 900.0, dist);
	float hl;
	vec3 col;
	float gw[8] = float[8](0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0);   // (how much of each of the ground's materials is here)
	if (sea > 0) {
		// Sand on the shores, then the land's own colours up to the peaks.
		hl = clamp(v_h / (amp * 1.8) + (n0 - 0.5) * 0.22 + (n1 - 0.5) * 0.1, 0.0, 1.0);
		col = hl < 0.5 ? mix(land_mid.rgb, land_high.rgb, hl / 0.5) : mix(land_high.rgb, land_peak.rgb, smoothstep(0.5, 0.95, hl));
		float sand = 1.0 - smoothstep(amp * 0.015, amp * 0.05, v_h + (n2 - 0.5) * amp * 0.03 * near + (n1 - 0.5) * amp * 0.03);
		col = mix(col, land_low.rgb, sand);
		gw[5] = sand * 1.4;
	} else {
		hl = clamp((v_h + amp) / (amp * 3.0) + (n0 - 0.5) * 0.25 + (n1 - 0.5) * 0.12, 0.0, 1.0);
		col = grad4(land_low.rgb, land_mid.rgb, land_high.rgb, land_peak.rgb, hl);
	}
	if (biome > 0.0) {
		float bp = smoothstep(0.48, 0.6, v_nz.y);
		col = mix(col, biome_color.rgb * (0.8 + 0.4 * n1), bp * biome * (1.0 - hl * 0.6));
	}
	// Bare rock on the steep slopes, the ground's grain close up.
	// (its stone: the land's lightness and warmth, but stone's hue - greys, browns, ochres; a green world's
	// cliffs not green - stone_tone, relief.gdshaderinc)
	vec3 rock = stone_tone(mix(land_high.rgb, land_low.rgb, 0.4), n0) * (0.7 + 0.4 * n1);
	// (its strata: layers by height, wavering a little - canyon walls, cliffs)
	float strata = sin(v_h * 0.55 + n1 * 5.0) * 0.5 + 0.5;
	rock *= mix(vec3(0.82, 0.8, 0.78), vec3(1.12, 1.04, 0.94), strata * strata);
	float steep = smoothstep(0.13, 0.30, slope + (n2 - 0.5) * 0.15 * near);
	col = mix(col, rock, steep);
	gw[2] = steep * 2.2;
	// The ground close up, as Greece's: red terra rossa showing through, pale limestone
	// breaking out (more on the slopes), stones scattered, dry golden grass on the gentle
	// sunny ground - at 3 m and half a metre, fading in as you come near.
	float near2 = 1.0 - smoothstep(40.0, 320.0, dist);
	vec3 limec = stone_tone(mix(land_high.rgb, land_mid.rgb, 0.4), 0.3);   // (its loose stones' colour)
	if (sea != 3 && (sea != 1 || v_h > 0.3)) {
		float nf = nz(v_local / 3.1);
		vec3 rossa = mix(vec3(0.5, 0.24, 0.13), vec3(0.64, 0.38, 0.22), n1);
		float soil = smoothstep(0.5, 0.68, nf * 0.45 + n2 * 0.55) * (1.0 - smoothstep(0.2, 0.55, slope));
		col = mix(col, rossa * 0.95, soil * 0.55 * greek);
		float straw = smoothstep(0.52, 0.7, n1 * 0.65 + nf * 0.35) * (1.0 - smoothstep(0.18, 0.45, slope)) * (1.0 - hl * 0.8);
		col = mix(col, vec3(0.74, 0.62, 0.36) * 0.95, straw * 0.5 * greek);
		limec = mix(stone_tone(mix(land_high.rgb, vec3(0.8), 0.4), 0.3), vec3(0.60, 0.575, 0.52), greek) * 0.9;
		float lime = smoothstep(0.66, 0.8, nf * 0.45 + n2 * 0.55 + slope * 0.9);   // (outcrops: mostly where it's steep)
		col = mix(col, limec, lime * mix(0.45, 0.8, greek));
		// (what it's made of: turf where it's green or straw, soil where it's bare, slabs where the stone breaks out,
		// gravel in drifts and at the foot of the slopes; a dead world's dust, a dune's sand)
		float green = smoothstep(0.0, 0.07, col.g - max(col.r * 0.86, col.b));
		float scree = smoothstep(0.55, 0.72, nz(v_local / 41.0 + 5.3) * 0.7 + nf * 0.3 + slope * 0.5);
		float dry = sea == 1 ? 0.0 : 1.0;
		gw[0] = 0.5 + soil * 0.7;
		gw[1] = sea == 1 ? max(green, straw * greek * (1.0 - hl)) * 1.05 * (1.0 - smoothstep(0.25, 0.6, lime)) * (1.0 - smoothstep(0.45, 0.6, min(col.r, col.b))) : 0.0;   // (not on bare pale stone)
		gw[3] = lime * 1.6;
		gw[4] = scree * 1.15;
		gw[7] = dry * 0.85 * (1.0 - greek * 0.5);
	} else if (sea == 3) {
		float nf = nz(v_local / 3.1);
		gw[3] = 0.62 + (n1 - 0.5) * 1.4;     // (cooled crust, clinker between, ash drifted over it)
		gw[4] = 0.42 + (nf - 0.5) * 0.7 + (n2 - 0.5) * 1.2;
		gw[7] = 0.50 - (n1 - 0.5) * 1.2 - (n2 - 0.5) * 0.8;
	} else {
		gw[5] = max(gw[5], 0.7);
		gw[4] = smoothstep(0.55, 0.7, n2);
	}
	float yard = 0.0;
	for (int i = 0; i < camp_yard_n; i++) {   // (a pirate camp's yard: earth trodden bare, dust where it's walked most, oil and scorch in patches; ragged past the wall)
		float yd = distance(v_local, camp_yard[i].xyz) - camp_yard[i].w;
		if (yd < 7.0) {
			float y1 = nz(v_local / 9.0);
			float y2 = nz(v_local / 2.3 + vec3(1.7));
			float yk = 1.0 - smoothstep(-3.0, 4.0, yd + (n2 - 0.5) * 9.0 + (y2 - 0.5) * 3.0);
			float worn = smoothstep(0.38, 0.62, y1 * 0.6 + n2 * 0.4);
			vec3 earth = mix(land_low.rgb, vec3(0.40, 0.29, 0.20), 0.72);
			earth = mix(earth * 0.72, mix(earth, vec3(0.56, 0.45, 0.33), 0.55), worn);
			float oil = smoothstep(0.66, 0.74, nz(v_local / 4.7 + vec3(5.1)) * 0.75 + y2 * 0.25);
			earth *= mix(1.0, 0.42, oil * 0.8);
			float tuft = smoothstep(0.62, 0.7, y2 * 0.5 + n2 * 0.5) * smoothstep(-26.0, -4.0, yd);   // (a little green left along the wall)
			yk *= 1.0 - tuft * 0.7;
			yk *= 1.0 - smoothstep(0.1, 0.3, slope);
			col = mix(col, earth, yk);
			yard = max(yard, yk);
			for (int g = 0; g < 8; g++) {
				gw[g] *= 1.0 - yk;
			}
			gw[0] += yk * 0.9;
			gw[4] += yk * smoothstep(0.6, 0.78, y1 * 0.5 + y2 * 0.5) * 1.15;   // (gravel in drifts)
		}
		// (one yard at most reaches here: they stand kilometres apart)
	}
	col *= 0.82 + 0.36 * mix(n1, n2, near);
	// Under the sea: its floor, darker with depth.
	if (sea == 1 && v_h < 0.0) {
		col = mix(col, water_deep.rgb * 0.6, clamp(-v_h / (amp * 0.5), 0.0, 0.8));
	}
	// Snow on the heights and the poles.
	if (ice_cover > 0.0 || sea == 2) {
		float cover = max(ice_cover, sea == 2 ? 0.35 : 0.0);
		float snow = smoothstep(0.0, 0.1, hl - (1.0 - cover) + (n1 - 0.5) * 0.3);
		float polar = smoothstep(0.0, 0.06, abs(up.y) - (1.0 - cover * 0.7) + (n0 - 0.5) * 0.25);
		float ice = max(snow * (1.0 - smoothstep(0.35, 0.6, slope)), polar);
		col = mix(col, ice_color.rgb * (0.74 + 0.18 * n2), ice);
		gw[6] = max(gw[6], ice * 2.4);
	}
	vec3 emit = vec3(0.0);
	float rough = 0.95;
	v_ore = vec4(0.0);
	v_gloss = 0.0;
	// The weather on the ground: where it's rained, dark and glossy, mud on the bare flats,
	// puddles in the hollows; where it's snowed, snow lying on all but the steep - lingering
	// a while after the weather's gone on.
	float wet = v_wx.x;
	float snowl = v_wx.y;
	if (sea > 0 && v_h < 0.0) {
		wet = 0.0;
		snowl = 0.0;
	}
	if (wet > 0.01) {
		float flat_ = 1.0 - smoothstep(0.15, 0.45, slope);
		float mud = wet * flat_ * smoothstep(0.38, 0.6, n1 + (n2 - 0.5) * 0.2 * near);
		col = mix(col, col * vec3(0.5, 0.4, 0.3) + vec3(0.05, 0.035, 0.02), mud * 0.85);
		col *= mix(1.0, 0.6, wet);
		rough = mix(rough, 0.6, wet);   // (damp, not a mirror)
		float pud = wet * (1.0 - smoothstep(0.02, 0.06, slope)) * smoothstep(0.7, 0.74, n1 * 0.5 + n2 * 0.5) * near;   // (puddles: small, in the flat hollows near you)
		col = mix(col, col * 0.35 + vec3(0.02, 0.03, 0.04), pud);
		rough = mix(rough, 0.03, pud);
		v_gloss = max(wet * 0.15, pud);
	}
	float bank = v_wet * (1.0 - yard);   // (a river's old bed under a camp's yard: trodden over)
	if (bank > 0.01) {
		// A lake's or a river's ground: under its water a bed of pebbles and silt, dark and
		// glossy; up its banks damp earth, drying off a few metres from the water.
		float bed = smoothstep(0.8, 1.0, bank);
		float pb = nz(v_local / 0.42);
		vec3 stones = mix(vec3(0.36, 0.34, 0.3), vec3(0.6, 0.56, 0.5), pb) * (0.75 + 0.4 * nz(v_local / 0.13 + 2.1));
		vec3 silt = mix(col, vec3(0.3, 0.27, 0.22), 0.6);
		vec3 bedc = mix(silt, stones, smoothstep(0.45, 0.6, pb + (n2 - 0.5) * 0.3) * near2);
		col = mix(col, col * vec3(0.55, 0.5, 0.45), bank * (1.0 - bed));
		col = mix(col, bedc * 0.7, bed);
		rough = mix(rough, 0.45, bank);
		v_gloss = max(v_gloss, bank * (1.0 - bed) * 0.3);
		snowl *= 1.0 - bed;
	}
	if (snowl > 0.01) {
		float sl = snowl * (1.0 - smoothstep(0.35, 0.62, slope + (n2 - 0.5) * 0.18 * near));
		sl = clamp(sl * 1.5 - (0.5 - n1) * 0.35, 0.0, 1.0);
		col = mix(col, vec3(0.80, 0.84, 0.90) * (0.9 + 0.12 * n2), sl);
		gw[6] = max(gw[6], sl * 2.6);
		rough = mix(rough, 0.8, sl);
		v_gloss *= 1.0 - sl;
	}
	// The materials themselves: the two there's most of here, the higher of them showing where they meet; near, their
	// grain underfoot; over it the same stuff a field's and a hillside's size.
	{
		int ia = 0;
		int ib = 0;
		float wa = -1.0;
		float wb = -1.0;
		for (int i = 0; i < 8; i++) {
			if (gw[i] > wa) {
				ib = ia;
				wb = wa;
				ia = i;
				wa = gw[i];
			} else if (gw[i] > wb) {
				ib = i;
				wb = gw[i];
			}
		}
		vec3 dx = dFdx(v_local);
		vec3 dy = dFdy(v_local);
		vec3 g = vec3(0.0);
		float tone = 0.5;
		float stony = 0.0;
		float kn = 1.0 - smoothstep(60.0, 110.0, dist);
		if (kn > 0.0) {
			vec3 ga;
			float ha;
			float ta;
			ground_layer(float(ia), v_local, dx, dy, wn, TILE_NEAR, ga, ha, ta);
			float sa = ia == 0 || ia == 4 || ia == 5 || ia == 7 ? smoothstep(0.56, 0.62, ha) : 0.0   /* (a stone lying on it) */;
			float edge = clamp(0.5 - (wa - wb) * 1.2, 0.0, 0.5);
			if (edge > 0.1) {   /* (under it the other could show only where it stands 0.57 higher: nowhere) */
				vec3 gb;
				float hb;
				float tb;
				ground_layer(float(ib), v_local, dx, dy, wn, TILE_NEAR, gb, hb, tb);
				float sb = ib == 0 || ib == 4 || ib == 5 || ib == 7 ? smoothstep(0.56, 0.62, hb) : 0.0;
				float m = smoothstep(-0.14, 0.14, (hb - ha) * 0.8 + (edge - 0.5) * 1.6);
				ga = mix(ga, gb, m);
				ta = mix(ta, tb, m);
				sa = mix(sa, sb, m);
			}
			g = ga * kn;
			tone = mix(0.5, ta, kn);
			stony = sa * kn;
		}
		vec3 gm;
		float hm;
		float tm;
		float im = ia == 1 || ia == 4 ? 0.0 : float(ia);   // (no blades of grass a metre long, no stones like houses)
		ground_layer(im, v_local, dx, dy, wn, TILE_MID, gm, hm, tm);
		float km = (1.0 - smoothstep(500.0, 1100.0, dist)) * (ia == 6 || ia == 5 ? 0.6 : 0.8);
		g += gm * km * mix(1.0, 0.55, kn);
		tone *= mix(1.0, tm * 2.0, km * 0.45);
		float ig = ia == 2 || ia == 3 ? 2.0 : ia == 6 ? 6.0 : 0.0;
		ground_layer(ig, v_local, dx, dy, wn, TILE_FAR, gm, hm, tm);
		float kf = 1.0 - smoothstep(4000.0, 9000.0, dist);
		g += gm * kf * 0.45;
		tone *= mix(1.0, tm * 2.0, kf * 0.4);
		if (portal_dark < 0.5) {
			NORMAL = normalize((VIEW_MATRIX * vec4(mat3(MODEL_MATRIX) * rl_bend(wn, g), 0.0)).xyz);
		}
		col = mix(col, limec * 0.58, stony * 0.55 * (1.0 - 0.5 * wet));
		col *= mix(vec3(0.42, 0.40, 0.38), vec3(1.5, 1.52, 1.55), clamp(tone, 0.0, 1.0)) * 1.04;
		col = min(col, vec3(0.86));   // (nothing burnt out in the sun)
	}
	// Dug into a vein: its ore in the walls - the mineral's colour, banded
	// and veined, metal glinting or crystals catching the light.
	if (v_vox > 0.5 && vein_n > 0) {   // (the carved ground)
		vec2 ore = vein_ore(v_local);
		if (ore.x >= 0.0) {
			int i = int(ore.x);
			vec3 oc = pow(vein_col[i].rgb, vec3(2.2));   // (sRGB: to linear)
			vec4 lk = vein_look[i];
			float b1 = nz(v_local / 1.3 + vec3(0.0, 4.1, 0.0));
			float b2 = nz(v_local / 0.8 + vec3(2.3, 0.0, 1.1));
			float band = smoothstep(0.42, 0.6, b1);
			float seam = smoothstep(0.93, 0.98, 1.0 - abs(b2 * 2.0 - 1.0));   // (thin seams of the purest)
			vec3 host = mix(col, oc * 0.28, 0.55);
			vec3 o = mix(oc * 0.7, oc * 1.25, band) * (0.85 + 0.3 * b2);
			o = mix(o, host, (1.0 - band) * 0.35);
			o = mix(o, oc * 1.6 + 0.04, seam * 0.5);
			float glint = 0.0;
			if (lk.z > 0.5) {
				glint = smoothstep(0.78, 0.86, nz(v_local / 0.21 + vec3(7.0)));   // (facets)
			}
			col = mix(col, o, ore.y);
			rough = mix(rough, mix(0.42, 0.18, lk.z) - lk.x * 0.1, ore.y);
			vec3 tint = lk.z > 0.5 ? vec3(0.1) : mix(vec3(0.04), oc * 1.4, lk.x);   // (metal's highlight its own colour; a crystal's white, in glints)
			v_ore = vec4(tint, ore.y * (1.0 + glint * 8.0));
			emit += (oc * lk.y * 1.5 + o * 0.22 + oc * glint * 0.15) * ore.y;   // (its own glow if it has one; the sky's light off it down in the pit's shade)
		}
	}
	if (ghost_k > 0.0 && ghost_n > 0 && v_vox < 0.5) {   // (the scanner's shown the veins here: glowing through the ground - not in a pit's walls: the ore itself there)
		vec4 g = vein_ghost(v_local, up);
		col = mix(col, g.rgb * 0.3, min(g.a, 1.0) * 0.8);
		emit += g.rgb * g.a * 0.5;
	}
	if (lava > 0.0) {
		float lr = 1.0 - abs(nz(up * 3.1 + 1.3) * 2.0 - 1.0);
		float crack = smoothstep(0.9, 0.98, lr) * (1.0 - smoothstep(0.0, 0.4, hl));
		float m = clamp(crack * lava, 0.0, 1.0);
		col = mix(col, lava_color.rgb * 0.3, m);
		emit = mix(lava_color.rgb, lava_hot.rgb, m * m) * m * 2.0;
	}
	ALBEDO = col * (1.0 - portal_dark * 0.97);
	v_shade = 1.0;
	if (cl_a.x > 0.0) {                  // (the clouds overhead, along the way to the sun: their shade drifting over the ground)
		vec3 sl = normalize(transpose(mat3(MODEL_MATRIX)) * sun_dir);
		float b = dot(v_local, sl);
		if (b > 0.0) {
			vec3 q = (v_local + sl * (sqrt(max(b * b - dot(v_local, v_local) + cl_a.x * cl_a.x, 0.0)) - b)) / cl_a.x;
			float a = (game_time + amb_cloud_t) * 0.004 * cl_b.w;
			q = vec3(cos(a) * q.x - sin(a) * q.z, q.y, sin(a) * q.x + cos(a) * q.z) * cl_a.z * cl_b.xyz + vec3(cl_a.w * 0.013);
			float n = textureLod(noise_tex, q, 0.0).r * 0.66 + textureLod(noise_tex, q * 3.1 + 0.4, 0.0).r * 0.34;
			float th = mix(0.70, 0.33, clamp(cl_a.y, 0.0, 1.0));
			v_shade = 1.0 - 0.62 * smoothstep(th + 0.02, th + 0.13, n) * smoothstep(0.0, 0.25, b / length(v_local));
		}
	}
	ROUGHNESS = rough;
	EMISSION = emit * (1.0 - portal_dark);
}

void light() {
	// (the sun: this world's own way to it - the one light aimed for the world you're at; the
	// rest - your lamp, a torch, a chest's glow - from where they are)
	vec3 L = LIGHT_IS_DIRECTIONAL ? normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz) : LIGHT;
	float d = clamp(dot(NORMAL, L), 0.0, 1.0) * (LIGHT_IS_DIRECTIONAL ? v_shade : 1.0);
	DIFFUSE_LIGHT += d * ATTENUATION * LIGHT_COLOR / PI;
	if (v_gloss > 0.0) {   // (wet ground, a puddle: the light's glint on it)
		vec3 H = normalize(L + VIEW);
		float sh = 2.0 / max(ROUGHNESS * ROUGHNESS, 0.002);
		SPECULAR_LIGHT += pow(clamp(dot(NORMAL, H), 0.0, 1.0), sh) * (sh + 2.0) / 8.0 * v_gloss * d * ATTENUATION * LIGHT_COLOR / PI;
	}
	if (v_ore.a > 0.0) {   // (the ore's sheen: a highlight of the sun, tinted)
		vec3 H = normalize(L + VIEW);
		float sh = 2.0 / max(ROUGHNESS * ROUGHNESS, 0.01);
		float s = pow(clamp(dot(NORMAL, H), 0.0, 1.0), sh) * (sh + 2.0) / 8.0;
		SPECULAR_LIGHT += v_ore.rgb * v_ore.a * s * d * ATTENUATION * LIGHT_COLOR / PI;
	}
}
