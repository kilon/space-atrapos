// A planet's animal (CosmosCreature - CreatureLook's kit): physically based, lit as the world is. Its coat in the
// species' two colours and markings (pattern: 0 plain, 1 stripes, 2 spots - laid over the whole animal where it
// rests, CUSTOM0, so they stay put as it moves - the spots round, each its own size), paler under it, moss on its
// back (a clean coat: dust on its legs only where a species asks, `dusty`); what the coat is (coat: 0 fur, 1 wool,
// 2 scales, 3 chitin, 4 hide, 5 feathers, 6 jelly, 7 rock with lit cracks) drawn in its colour, its roughness and
// its relief - fine detail fading with distance; a soft rim of light on fur, light through ears and wings; `wet`: a
// toad's, a slug's skin; `molten`: a fire world's - its markings fissures lit from within, not paint.
// COLOR g: what each piece is (0 the coat, 1 horn, 2 claw or beak, 3 bare skin, 4 an eye - iris, pupil, a wet
// glint, 5 a wing's membrane, 6 shell plates (a: 0 scutes, 0.5 a leaf's veins, 1 bands across), 7 a mushroom's cap,
// 8 glowing, 9 a plume in the accent colour, 10 flight feathers, 11 a pack, 12 an ear, 13 a crystal - ice, obsidian,
// 14 a vent lit at its mouth); r: a pale or inner side; a: a hard end (hoof, nose); b: under 0.5 - its lower jaw
// (a drakaina's: opened about its hinge). A flash when it's hit.
// A drakaina (`dragon`): its straight body wound in the vertex stage (`snake` - a wave travelling down it from the
// neck, swaying more toward the tail; reared in an S, striking, its jaw opened - CosmosCreature drives them), its
// coat scales of its own: rows round its body lapping back - big on its back, small down its flanks, broad plates
// under its belly, small ones on its head - their relief a normal worked out from their height, in the shader.
shader_type spatial;
render_mode diffuse_lambert_wrap;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform vec4 c1 : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec4 c2 : source_color = vec4(0.8, 0.7, 0.5, 1.0);
uniform vec4 c3 : source_color = vec4(0.8, 0.7, 0.5, 1.0);     // (its accent: plumes, quills, glowing caps, its ornaments)
uniform vec4 c4 : source_color = vec4(0.2, 0.35, 0.6, 1.0);     // (a sculpted species' fourth colour - creature_forms.gd)
uniform float saddle = 0.0;      // (its back and neck in its fourth colour, down its flanks to a broken edge)
uniform vec4 bare : source_color = vec4(0.12, 0.1, 0.09, 1.0);  // (bare skin: a bird's shanks and beak)
uniform int pattern = 0;
uniform int coat = 0;
uniform float flash = 0.0;
uniform float glow = 0.0;        // (glowing species: their second colour lit)
uniform vec4 eye : source_color = vec4(0.45, 0.3, 0.1, 1.0);
uniform float eye_glow = 0.0;
uniform int pupil = 0;           // (0 round, 1 a bar across - a goat's, 2 a slit, 3 none - an insect's)
uniform float moss = 0.0;
uniform float ornament = 0.0;    // (ringed marks on its shoulders and haunches)
uniform float eyespot = 0.0;     // (eye-spots at its flight feathers' ends)
uniform vec4 orn = vec4(-0.4, 0.4, 1.0, 0.25);   // (... their z, front and back, their height, their radius - units)
uniform float unit = 1.0;        // (metres a unit: its size)
uniform float tall = 1.5;        // (its height, units)
uniform float dusty = 0.0;        // (dust low on its legs: off - a clean coat - unless a species asks)
uniform float wet = 0.0;          // (a wet skin: a toad's, a slug's)
uniform float molten = 0.0;       // (a fire world's: its markings fissures lit from within)
uniform float spot_size = 1.0;    // (its spots' size, x the usual)
uniform float scale_size = 1.0;   // (its scales' size, x the usual)
uniform vec4 horn_c : source_color = vec4(0.78, 0.68, 0.5, 1.0);   // (its horns, at their tips)
uniform float slither = 0.0;     // (a serpent's body waving)
uniform vec4 cobra = vec4(0.0);                          // (a hooded snake: drawn back -, striking, its hood spread, its jaw open - 0-1)
uniform vec4 cobra_c = vec4(0.0);                        // (... its neck's foot and height, how far it throws itself - units)
uniform vec4 cobra_jaw = vec4(0.0);                      // (... its jaw's hinge, its head's size)
uniform float cobra_weave = 0.0;                         // (... its neck leant to a side: weaving, shaking what it bit - radians)
uniform float dragon = 0.0;      // (a drakaina: wound by `snake`, scaled as its own)
uniform vec4 snake = vec4(0.0, 0.0, 4.0, 0.0);          // (... the wave: its phase, its heading's swing at the tail (radians), its number (radians a unit), its lean)
uniform vec4 snake_pose = vec4(0.0);                     // (... rearing 0-1, striking 0-1, its jaw open 0-1)
uniform vec4 snake_body = vec4(-1.2, 4.0, 0.5, 0.4);     // (... its neck's z, its length behind it, how high it rears, how far it strikes - units)
uniform vec4 snake_c = vec4(0.5, 0.2, 0.3, -1.3);        // (... its middle's height at the neck and along it, the neck's rise; where its head ends)
uniform vec4 snake_scale = vec4(3.0, 0.5, 0.0, 0.0);     // (... the round of its body, of its head - units: its scales sized by them)
uniform vec3 jaw_hinge = vec3(0.0);                      // (... where its jaw turns - units)
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 ru;   // (where it rests in the animal, units)
varying vec3 rn;
varying float v_maw;

// A hooded snake's front (`cobra_c.y` over 0): its neck from the coils up, `h` along it (1 the head: rigid), walked out
// from its foot leaning by the pose - drawn back tall when it menaces, thrown out straight along the ground when it
// strikes, a little longer, its coils pulled after it; its hood spread; its jaw dropped, the fangs left above.
void cobra_front(inout vec3 vert, inout vec3 nrm, out float maw, float fixed_up) {
	float fr = smoothstep(-0.92, -1.08, ru.z);
	float h = clamp((ru.y - cobra_c.x) / cobra_c.y, 0.0, 1.0) * fr;
	h = max(h, smoothstep(-1.56, -1.66, ru.z));
	vec3 p = ru;
	vec3 nn = nrm;
	// the hood
	float w = smoothstep(0.12, 0.4, h) * smoothstep(-1.56, -1.44, p.z) * fr;
	float ax = max(abs(p.x) - 0.1, 0.0);
	p.x += sign(p.x) * ax * (mix(0.45, 1.3, cobra.z) - 1.0) * w;
	// the jaw
	vec3 q = p - cobra_jaw.xyz;
	float low = smoothstep(0.0, -0.07 * cobra_jaw.w, q.y) * step(q.z, 0.0) * smoothstep(0.0, -0.12 * cobra_jaw.w, q.z) * fixed_up * step(1.0, h + 0.35);
	maw = low * smoothstep(0.1, 0.4, cobra.w);
	float ja = cobra.w * 0.75 * low;
	float cj = cos(ja), sj = sin(ja);
	p = cobra_jaw.xyz + vec3(q.x, q.y * cj + q.z * sj, -q.y * sj + q.z * cj);
	nn = vec3(nn.x, nn.y * cj + nn.z * sj, -nn.y * sj + nn.z * cj);
	// the neck, from its foot
	float y = cobra_c.x, z = 0.0;
	float dh = h * cobra_c.y * (1.0 + 0.14 * cobra.y + 0.18 * max(cobra.x, 0.0)) / 8.0;
	float a = 0.0;
	for (int i = 0; i <= 8; i++) {
		float t = h * (float(i) + 0.5) / 8.0;
		a = cobra.y * 1.22 * smoothstep(0.0, 0.45, t) - cobra.x * 0.38 * smoothstep(0.1, 0.45, t) * smoothstep(1.05, 0.6, t) * (1.0 - cobra.y);
		if (i < 8) {
			y += cos(a) * dh;
			z -= sin(a) * dh;
		}
	}
	float head_a = cobra.y * 0.12 + max(cobra.x, 0.0) * 0.22 * (1.0 - cobra.y);
	a = mix(a, head_a, smoothstep(0.72, 1.0, h));
	float ca = cos(a), sa = sin(a);
	vec3 o = vec3(p.x, p.y - cobra_c.x - h * cobra_c.y, p.z + 1.26);   // (across the neck, from its middle's rest line)
	o = vec3(o.x, o.y * ca + o.z * sa, -o.y * sa + o.z * ca);
	nn = vec3(nn.x, nn.y * ca + nn.z * sa, -nn.y * sa + nn.z * ca);
	float pull = smoothstep(0.6, -1.2, ru.z);   // (the coils behind it, drawn after)
	vec3 to = vec3(o.x, y + o.y, -1.26 + z + o.z);
	float side = cobra_weave * h * h * cobra_c.y;   // (its head keeps looking ahead)
	to.x += side * 1.6;
	to = mix(p, to, smoothstep(0.0, 0.12, h));
	to.z -= (cobra.y * cobra_c.z - cobra.x * 0.12) * pull * pull;
	vert += to - ru;
	nrm = normalize(nn);
}

void vertex() {
	ru = CUSTOM0.xyz;
	rn = dot(CUSTOM1.xyz, CUSTOM1.xyz) > 0.1 ? CUSTOM1.xyz : NORMAL;   // (a body's skin: the way it faces smoothed over all its pieces - no seam in what it paints)
	float maw = 0.0;
	if (cobra_c.y > 0.0) {
		cobra_front(VERTEX, NORMAL, maw, step(0.5, COLOR.b));
	}
	v_maw = maw;
	if (slither > 0.0) {
		VERTEX.x += sin(ru.z * 5.0 - game_time * 2.6) * slither * smoothstep(-1.2, 0.2, ru.z);
	}
	if (dragon > 0.5) {
		// Its jaw: opened about the hinge.
		vec3 p = ru;
		vec3 nn = NORMAL;
		if (COLOR.b < 0.5) {
			float a = snake_pose.z * 0.48;
			float ca = cos(a);
			float sa = sin(a);
			vec3 q = p - jaw_hinge;
			p = jaw_hinge + vec3(q.x, q.y * ca + q.z * sa, -q.y * sa + q.z * ca);
			nn = vec3(nn.x, nn.y * ca + nn.z * sa, -nn.y * sa + nn.z * ca);
		}
		// Its body, `s` back from the neck, a serpenoid: its heading swinging to and fro along it (the wave - standing
		// in the world as it goes, its phase moving with it; wider toward the tail, nothing at the neck: the head held
		// steady; leaning by snake.w so its coils lie along its way), walked out step by step - its length kept.
		// Reared: its front up in an S, the head level; striking: its front thrown forward.
		float s = max(p.z - snake_body.x, 0.0);
		float L = max(snake_body.y, 0.01);
		float X = 0.0;
		float Zf = 0.0;
		float th = 0.0;
		if (s > 0.0) {
			float ds = s / 12.0;
			for (int i = 0; i < 12; i++) {
				float sg = (float(i) + 0.5) * ds;
				float ug = sg / L;
				float a = snake.y * smoothstep(0.0, 0.25, ug) * (0.6 + 0.4 * ug) * sin(snake.x - snake.z * sg) + snake.w * smoothstep(0.0, 0.2, ug);
				X += sin(a) * ds;
				Zf += cos(a) * ds;
			}
			float u = s / L;
			th = snake.y * smoothstep(0.0, 0.25, u) * (0.6 + 0.4 * u) * sin(snake.x - snake.z * s) + snake.w * smoothstep(0.0, 0.2, u);
		}
		float lr = 0.32 * L;
		float xr = clamp(s / lr, 0.0, 1.0);
		float rise = snake_pose.x * snake_body.z;
		float up = 1.0 - xr * xr * (3.0 - 2.0 * xr);
		float dY = -rise * 6.0 * xr * (1.0 - xr) / lr;
		float xs = clamp(s / (0.45 * L), 0.0, 1.0);
		float Z = -snake_pose.y * snake_body.w * (1.0 - xs * xs * (3.0 - 2.0 * xs)) + rise * 0.5 * up;
		vec3 T = normalize(vec3(sin(th), dY, cos(th)));
		vec3 R = normalize(cross(vec3(0.0, 1.0, 0.0), T));
		vec3 U = cross(T, R);
		float yc = mix(snake_c.x, snake_c.y, smoothstep(0.0, snake_c.z, s));
		vec3 o = vec3(p.x, p.y - yc, p.z - snake_body.x - s);   // (across it from its middle - the head: before the neck too)
		vec3 c = vec3(X, yc + rise * up, snake_body.x + Zf + Z);
		VERTEX += c + o.x * R + o.y * U + o.z * T - ru;
		NORMAL = normalize(nn.x * R + nn.y * U + nn.z * T);
	}
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Round spots scattered through space (one a cell, each its own size): how far inside the nearest `p` is (over 0:
// in it, 1 at its middle), and that spot's own number.
vec2 spots(vec3 p) {
	vec3 ip = floor(p - 0.5);
	float best = -1.0;
	float id = 0.0;
	for (int i = 0; i < 8; i++) {
		vec3 c = ip + vec3(float(i & 1), float((i >> 1) & 1), float((i >> 2) & 1));
		vec3 hh = hash3(c);
		float r = 0.2 + 0.2 * hh.x * hh.x + 0.06 * hh.y;
		float v = 1.0 - length(p - (c + 0.3 + 0.4 * hh)) / r;
		if (v > best) {
			best = v;
			id = hh.z;
		}
	}
	return vec2(best, id);
}

// Rows of round-ended scales lapping down the flow (+y): 1 at each one's middle, 0 at its edge.
float scales(vec2 p) {
	vec2 a = vec2(fract(p.x) - 0.5, fract(p.y) - 0.5);
	vec2 b = vec2(fract(p.x + 0.5) - 0.5, fract(p.y + 0.5) - 0.5);
	float ha = (1.0 - length(a) / 0.66) * (0.7 + 0.6 * (a.y + 0.5));
	float hb = (1.0 - length(b) / 0.66) * (0.7 + 0.6 * (b.y + 0.5));
	return clamp(max(ha, hb), 0.0, 1.0);
}

// A drakaina's scales at `q` (x round its body, y along it - in scales): rows staggered by half a scale, each lapping
// over the one behind. x: its height (a dome rising to its free edge, a keel down its middle), y: its shade (dark
// where the one ahead laps it), z: where along its middle is, w: its own number (0-1).
vec4 dscale(vec2 q) {
	float r0 = floor(q.y * 2.0);
	float e1 = -1.0;
	for (int i = 1; i >= 0; i--) {
		float r = r0 - float(i);
		float off = 0.5 * mod(r, 2.0);
		float u = q.x - off - floor(q.x - off) - 0.5;
		float w = q.y - r * 0.5;
		float e = 1.0 - length(vec2(u * 1.9, max(w - 0.42, 0.0) * 1.72));
		if (i == 1) {
			e1 = e;
		}
		if (e > 0.0 || i == 0) {
			float rim = smoothstep(0.0, 0.1, e);
			float h = rim * (0.25 + 0.75 * w) + (1.0 - smoothstep(0.0, 0.08, abs(u))) * 0.12 * w * rim;
			return vec4(h, i == 1 ? 1.0 : mix(0.5, 1.0, smoothstep(0.0, 0.22, -e1)), r * 0.5 + 0.5, hash3(vec3(q.x - u, r, 5.3)).x);
		}
	}
	return vec4(0.0, 1.0, 0.0, 0.0);
}

// Plates across its belly (q.y along it), each lapping the next: as dscale.
vec4 dscute(float y) {
	float w = fract(y);
	return vec4(smoothstep(0.0, 0.1, w) * (0.3 + 0.7 * w) * (1.0 - 0.4 * smoothstep(0.9, 1.0, w)), mix(0.6, 1.0, smoothstep(0.0, 0.18, w)), floor(y) + 0.5, hash3(vec3(floor(y), 2.1, 7.7)).x);
}

// The scales at `q` in a zone (0 big on its back, 1 small on its flanks, 2 its belly's plates, 3 its head): as dscale.
vec4 dzone(vec2 q, int z) {
	if (z == 2) {
		return dscute(q.y);
	}
	return dscale(q);
}

// The normal `nrm` tilted by a relief whose slope over its pattern's coordinates is `g` (`amt` metres a unit of
// height), the coordinates changing across the screen by `dqx`, `dqy` - a normal map worked out where it's drawn.
vec3 relief_q(vec3 nrm, vec3 pos, vec2 g, vec2 dqx, vec2 dqy, float amt) {
	vec3 dpx = dFdx(pos);
	vec3 dpy = dFdy(pos);
	vec3 r1 = cross(dpy, nrm);
	vec3 r2 = cross(nrm, dpx);
	float det = dot(dpx, r1);
	vec3 gg = sign(det) * (dot(g, dqx) * r1 + dot(g, dqy) * r2) * amt;
	return normalize(abs(det) * nrm - gg);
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

// How the coat lies here (fragment): across it and along it, seen from its side, its back and its front, and each one's share.
struct Lie {
	vec2 x;
	vec2 y;
	vec2 z;
	vec3 w;
};

// Its hairs, `k` a metre across and along.
float hairs(Lie lie, vec2 k, float w) {
	float o = 0.0;
	if (lie.w.x > 0.0) {
		o += textureLod(noise_tex, vec3(lie.x * k, w), 0.0).r * lie.w.x;
	}
	if (lie.w.y > 0.0) {
		o += textureLod(noise_tex, vec3(lie.y * k, w), 0.0).r * lie.w.y;
	}
	if (lie.w.z > 0.0) {
		o += textureLod(noise_tex, vec3(lie.z * k, w), 0.0).r * lie.w.z;
	}
	return o;
}

// Its scales or feathers, `k` a metre.
float laid(Lie lie, vec2 k) {
	return scales(lie.x * k) * lie.w.x + scales(lie.y * k) * lie.w.y + scales(lie.z * k) * lie.w.z;
}

// A saddle's colours over `base` (`saddle` 1: a beast's on legs - its body's and neck's only; 2: a serpent's, all along
// it): its fourth colour on its back, slim bars across it, an edge of its third.
vec3 saddled(vec3 base, vec3 n, float n1, float n2) {
	float se = n.y + (n1 - 0.5) * 0.45 + sin(ru.z * 11.0 + ru.y * 5.0) * 0.12;
	float on = saddle > 1.5 ? 1.0 : smoothstep(orn.z - orn.w * 1.15, orn.z - orn.w * 0.75, ru.y);
	float sa = smoothstep(0.1, 0.16, se);
	base = mix(base, c3.rgb * (0.8 + 0.4 * n1), smoothstep(0.0, 0.05, se) * (1.0 - sa) * on);
	base = mix(base, c4.rgb * (0.7 + 0.6 * n2), sa * on);
	float bar = smoothstep(0.86, 0.93, sin(ru.z * (saddle > 1.5 ? 16.0 : 20.0) + ru.y * 9.0 + n1 * 4.0));   // (slim bars across it)
	base = mix(base, mix(c3.rgb, c2.rgb, 0.3), bar * sa * on * smoothstep(0.95, 0.6, n.y));
	return base;
}

void fragment() {
	int kind = int(floor(COLOR.g * 16.0 + 0.5));
	vec3 n = normalize(rn);
	vec3 rm = ru * unit;
	// Along the coat: back and down over its flanks, back over its back, down its front (across the hairs, along
	// them - metres; lie.w: how much of each) - laid through the whole animal, so the hairs run on from piece to piece.
	Lie lie;
	lie.x = vec2(rm.y * 0.912 + rm.z * 0.41, rm.z * 0.912 - rm.y * 0.41);
	lie.y = rm.xz;
	lie.z = vec2(rm.x, -rm.y);
	lie.w = pow(abs(n), vec3(5.0));
	lie.w = max(lie.w / (lie.w.x + lie.w.y + lie.w.z) - 0.04, vec3(0.0));
	lie.w /= lie.w.x + lie.w.y + lie.w.z;
	float px = length(fwidth(rm));
	float fine = 1.0 - smoothstep(0.004, 0.022, px);
	float mid = 1.0 - smoothstep(0.02, 0.14, px);
	float n1 = texture(noise_tex, ru * 0.9 + 0.17).r;
	float n2 = texture(noise_tex, ru * 2.7 + 0.31).r;
	float strand = hairs(lie, vec2(120.0, 9.0), 0.37);
	float clump = hairs(lie, vec2(22.0, 3.0), 0.71);
	float grain = texture(noise_tex, rm * 11.0).r;
	float under = smoothstep(0.1, 0.85, -n.y);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - ndv, 3.0);

	// Its markings: stripes down its flanks, or round spots - clean-edged, each spot its own size.
	float k = 0.0;
	float ring = 0.0;
	float aa = clamp(px / max(unit, 0.01) * 12.0 / spot_size, 0.03, 0.6);
	if (pattern == 1) {
		float s = ru.z * 24.0 + ru.y * 7.0 + (n1 - 0.5) * 5.0;
		float sv = sin(s) * 0.5 + 0.5;
		// (a fire world's: thin fissures, forking where the noise bends them)
		k = mix(smoothstep(0.56, 0.72, sv), smoothstep(0.9, 0.99, sv) * smoothstep(0.3, 0.55, n2 + 0.25 * sv), molten) * (1.0 - under * 0.85);
	} else if (pattern == 2) {
		vec2 sp = spots(ru * 5.2 / spot_size + (n1 - 0.5) * 0.25);
		k = smoothstep(-aa, aa, sp.x - 0.12) * (1.0 - under * 0.85);
		ring = (smoothstep(-aa, aa, sp.x + 0.1) - smoothstep(-aa, aa, sp.x - 0.12)) * (1.0 - under) * (1.0 - molten);
	}
	vec3 belly = pattern == 0 ? c2.rgb : mix(c1.rgb, vec3(0.9, 0.86, 0.78), 0.55);
	if (molten > 0.0) {
		belly = c1.rgb * 1.15;
	}
	// (a fire world's: the marking scorched dark - its light comes from within, EMISSION below)
	vec3 base = mix(c1.rgb, mix(c2.rgb, c1.rgb * 0.3 + c2.rgb * 0.06, molten), k);
	base = mix(base, c1.rgb * 0.55, ring * 0.45);
	base = mix(base, belly, under * 0.75 * (1.0 - k));
	base = mix(base, c2.rgb, COLOR.r * (kind == 0 ? 0.85 : 0.0) * (1.0 - molten));   // (a pale tip)
	base *= 0.8 + 0.4 * n1;
	if (saddle > 0.0 && kind == 0 && dragon < 0.5) {
		base = saddled(base, n, n1, n2);
	}
	// The ringed marks: on its shoulder and its haunch, each side.
	if (ornament > 0.0 && kind == 0) {
		float d1 = length(vec2(ru.z - orn.x, ru.y - orn.z));
		float d2 = length(vec2(ru.z - orn.y, ru.y - orn.z));
		float dd = min(d1, d2) / orn.w;
		float rings = smoothstep(0.5, 0.9, sin(dd * 9.4 - 1.2)) * (1.0 - smoothstep(0.85, 1.0, dd)) * smoothstep(0.35, 0.8, abs(n.x));
		base = mix(base, c3.rgb, rings * ornament);
	}

	base *= mix(1.0, 0.8, smoothstep(0.5, 0.95, n.y) * float(kind == 0 && coat != 6));   // (darker along its back)

	float rough = 0.8;
	float spec = 0.35;
	float h = 0.0;
	float amt = 0.0;
	float rim = 0.0;
	vec3 back = vec3(0.0);
	vec3 emit = vec3(0.0);
	float coatk = 0.0;      // (how much of this is the coat itself: moss, dust and glow lie on it)
	float glowk = pattern == 0 ? under : k;

	if (kind == 0 || kind == 12) {
		coatk = 1.0;
		if (coat == 0) {            // fur: strands, clumped, a soft rim
			base *= mix(1.0, 0.8 + 0.4 * clump, mid) * mix(1.0, 0.76 + 0.48 * strand, fine);
			h = strand * 0.6 + clump * 0.4;
			amt = 0.003 * fine;
			rough = 0.82;
			spec = 0.3;
			rim = 0.4;
		} else if (coat == 1) {     // wool: lumps, dark between them
			float lump = texture(noise_tex, rm * 3.4 + 0.5).r;
			base *= mix(1.0, 0.62 + 0.62 * lump, mid) * mix(1.0, 0.85 + 0.3 * grain, fine);
			h = lump * 0.75 + grain * 0.25;
			amt = 0.014 * mid;
			rough = 0.95;
			spec = 0.2;
			rim = 0.6;
		} else if (coat == 2 && dragon > 0.5) {   // a drakaina's scales
			// Where: its head (small), its back (big), its flanks (smaller), its belly (plates) - blended at their edges.
			float dux = dFdx(UV.x);
			float duy = dFdy(UV.x);
			dux -= round(dux);   // (round its seam)
			duy -= round(duy);
			float cb = snake_scale.x / 20.0;
			float cf = snake_scale.x / 34.0;
			float ch = snake_scale.y / 24.0;
			float hw = smoothstep(snake_c.w - 0.03, snake_c.w + 0.03, ru.z);   // (0 its head, 1 its body)
			float wb = smoothstep(-0.3, -0.08, rn.y) * hw;
			float wv = (1.0 - smoothstep(-0.82, -0.66, rn.y)) * hw;
			float wf = max(hw - wb - wv, 0.0);
			float wh = 1.0 - hw;
			vec4 zq[4] = vec4[4](vec4(20.0, cb, wb, 0.0), vec4(34.0, cf, wf, 1.0), vec4(34.0, cf * 1.15, wv, 2.0), vec4(24.0, ch, wh, 3.0));
			float hh = 0.0;
			float shade = 0.0;
			vec2 gsum = vec2(0.0);
			vec2 dqx = vec2(0.0);
			vec2 dqy = vec2(0.0);
			float cell = 0.0;
			float wsum = 0.0;
			float kq = 0.0;
			float tone = 0.0;
			for (int i = 0; i < 4; i++) {
				float wz = zq[i].z;
				if (wz <= 0.001) {
					continue;
				}
				vec2 q = vec2(UV.x * zq[i].x, ru.z / zq[i].y);
				vec4 h0 = dzone(q, int(zq[i].w));
				float hx = dzone(q + vec2(0.03, 0.0), int(zq[i].w)).x;
				float hy = dzone(q + vec2(0.0, 0.03), int(zq[i].w)).x;
				hh += h0.x * wz;
				shade += h0.y * wz;
				// (its markings by the scale: each scale one colour, its stripes stepping scale by scale)
				float sv = sin(h0.z * zq[i].y * 24.0 + ru.y * 7.0 + (n1 - 0.5) * 5.0) * 0.5 + 0.5;
				kq += (pattern == 1 ? smoothstep(0.5, 0.62, sv) : (pattern == 2 ? k : 0.0)) * wz;
				tone += h0.w * wz;
				gsum += vec2(hx - h0.x, hy - h0.x) / 0.03 * wz;
				dqx += vec2(dux * zq[i].x, dFdx(ru.z) / zq[i].y) * wz;
				dqy += vec2(duy * zq[i].x, dFdy(ru.z) / zq[i].y) * wz;
				cell += zq[i].y * wz;
				wsum += wz;
			}
			hh /= max(wsum, 1e-4);
			shade /= max(wsum, 1e-4);
			gsum /= max(wsum, 1e-4);
			cell /= max(wsum, 1e-4);
			kq /= max(wsum, 1e-4);
			tone /= max(wsum, 1e-4);
			// (seen from far, a scale a pixel or less: the relief fades, the shading evens out)
			float fs = 1.0 - smoothstep(0.3, 0.75, max(length(dqx), length(dqy)));
			// Its colours laid scale by scale: the coat and its markings, golden plates under it, paler low on its flanks,
			// darker down its back; each scale a little lighter or darker than the next.
			if (molten < 0.5) {
				base = mix(c1.rgb, c2.rgb, kq);
				base = mix(base, mix(base, c2.rgb, 0.45), smoothstep(-0.2, -0.6, rn.y) * hw);
				base = mix(base, mix(c2.rgb, c1.rgb, 0.25), wv);
				if (saddle > 0.0) {   // (its back's colour down to its belly's plates, patches of its third on it)
					base = saddled(base, rn + vec3(0.0, 0.42 * hw, 0.0), n1, n2);
					base = mix(base, mix(c3.rgb, c2.rgb, 0.35 * tone), smoothstep(0.57, 0.6, n1 + (n2 - 0.5) * 0.12) * (1.0 - wv) * hw * 0.9);
				}
				base *= (0.82 + 0.3 * n1) * mix(1.0, 0.82, smoothstep(0.5, 0.95, rn.y));
			}
			base *= mix(1.0, (0.88 + 0.24 * tone) * (0.62 + 0.5 * hh) * shade, fs);
			rough = mix(0.68, 0.44, hh * fs) + (tone - 0.5) * 0.08;
			spec = 0.5;
			NORMAL = relief_q(NORMAL, VERTEX, gsum, dqx, dqy, cell * unit * 0.09 * fs);
			coatk = 1.0;
		} else if (coat == 2) {     // scales
			float sc = scale_size > 1.5 ? scales(vec2(atan(ru.x, ru.y - orn.z) * 0.34, ru.z) * 30.0 / scale_size) : laid(lie, vec2(30.0 / (unit * scale_size)));
			base *= mix(1.0, 0.58 + 0.55 * sc, mid);
			h = sc;
			amt = 0.004 * unit * min(scale_size, 2.0) * mid;
			rough = mix(0.62, 0.38, sc);
			spec = 0.5;
		} else if (coat == 3) {     // chitin: glossy, a sheen of the second colour
			base *= 0.86 + 0.28 * grain * fine;
			base += c2.rgb * fres * 0.3;
			h = grain;
			amt = 0.0012 * fine;
			rough = 0.3;
			spec = 0.6;
		} else if (coat == 4) {     // hide: creased, bristled
			float crease = smoothstep(0.0, 0.1, abs(texture(noise_tex, rm * vec3(2.2, 3.4, 1.3) + 0.2).r - 0.5));
			base *= mix(1.0, 0.92 + 0.08 * crease, mid) * mix(1.0, 0.8 + 0.4 * strand, fine);
			h = crease * 0.7 + strand * 0.3;
			amt = 0.003 * mid;
			rough = 0.74;
			spec = 0.35;
			rim = 0.22;
		} else if (coat == 5) {     // feathers lapping
			float fs = laid(lie, vec2(22.0, 13.2) / unit);
			base *= mix(1.0, 0.62 + 0.5 * fs, mid) * mix(1.0, 0.86 + 0.28 * strand, fine);
			h = fs;
			amt = 0.004 * unit * mid;
			rough = 0.7;
			spec = 0.3;
			rim = 0.35;
		} else if (coat == 6) {     // jelly: wet, light through it
			// (a bell of glass: ribs down it from its crown, thin - pale - at its edge, light held inside it)
			float rib = pow(abs(sin(atan(ru.x, ru.z) * 8.0)), 6.0) * smoothstep(0.1, 0.5, length(ru.xz));
			float deep = pow(ndv, 1.5);
			base = mix(base, c2.rgb, clamp(fres * 0.75, 0.0, 1.0) * (1.0 - 0.6 * molten));
			base *= mix(1.0, 0.72, deep * (1.0 - k)) * (1.0 - rib * 0.22);
			rough = 0.1;
			spec = 0.7;
			rim = 0.9;
			back = base * 0.8;
			emit += base * (0.14 + 0.2 * fres) * (1.0 - 0.7 * molten);
		} else {                    // rock: plates, cracks lit from within
			// (slabs of rock: its markings are where the fire shows through the cracks between them, not paint)
			float cr = abs(n2 - 0.5) * 2.0;
			float crack = (1.0 - smoothstep(0.012, 0.06, cr)) * smoothstep(0.4, 0.6, texture(noise_tex, ru * 0.7 + 0.4).r + 0.25 * k);
			float slab = texture(noise_tex, ru * 1.6 + 0.6).r;
			base = c1.rgb * (0.55 + 0.5 * slab) * (0.7 + 0.6 * grain) * (0.8 + 0.4 * n1);
			base = mix(base, belly * 0.8, under * 0.3);
			base *= 1.0 - (1.0 - smoothstep(0.012, 0.09, cr)) * 0.6;
			h = smoothstep(0.0, 0.3, cr) + grain * 0.3 + slab * 0.4;
			amt = 0.02 * mid;
			rough = 0.9;
			spec = 0.25;
			glowk = crack * (0.5 + 0.5 * max(k, under * 0.6)) + k * 0.6;
		}
		if (kind == 12) {           // an ear: its inside bare, light through it
			vec3 inner = mix(c3.rgb, vec3(0.78, 0.5, 0.45), 0.35) * (0.75 + 0.3 * grain);
			base = mix(base, inner, COLOR.r);
			back = mix(vec3(0.0), vec3(0.9, 0.35, 0.25) * 0.5, 0.4 + 0.6 * COLOR.r);
			rough = mix(rough, 0.6, COLOR.r);
		}
		// Hard ends (a hoof, a nose) and bare skin (a bird's shanks).
		float hard = smoothstep(0.75, 0.9, COLOR.a) * float(kind == 0);
		float skin = smoothstep(0.3, 0.45, COLOR.a) * (1.0 - hard) * float(kind == 0);
		base = mix(base, bare.rgb * (0.75 + 0.5 * laid(lie, vec2(32.0 / unit))), skin);
		base = mix(base, vec3(0.05, 0.043, 0.04) * (0.7 + 0.6 * grain), hard);
		rough = mix(mix(rough, 0.55, skin), 0.34, hard);
		spec = mix(spec, 0.5, hard);
		amt *= 1.0 - max(hard, skin);
		rim *= 1.0 - max(hard, skin);
		coatk = 1.0 - hard;
	} else if (kind == 1) {         // horn: ridged rings, pale to its tip
		float ridge = sin(UV.y * 150.0 + grain * 2.0) * 0.5 + 0.5;
		vec3 hc = mix(horn_c.rgb * vec3(0.26, 0.22, 0.2), horn_c.rgb, smoothstep(0.0, 0.85, UV.y + COLOR.a));
		base = hc * (0.88 + 0.12 * ridge * (1.0 - UV.y) * (1.0 - COLOR.a)) * (0.85 + 0.3 * n1);
		h = ridge * (1.0 - UV.y) * (1.0 - COLOR.a);
		amt = 0.0035 * unit * mid;
		rough = 0.48;
		spec = 0.45;
		if (dragon > 0.5) {         // (a drakaina's: its horns dark at the root, pale-tipped; its teeth ivory)
			base = COLOR.a > 0.9 ? vec3(0.8, 0.74, 0.6) * (0.85 + 0.25 * grain) : mix(horn_c.rgb * 0.5, vec3(0.72, 0.66, 0.54), smoothstep(0.45, 1.0, UV.y)) * (0.85 + 0.3 * n1);
			rough = COLOR.a > 0.9 ? 0.3 : 0.45;
			base *= 0.92 + 0.08 * sin(UV.y * 40.0 + grain * 3.0) * (1.0 - UV.y);   // (faint growth rings, no ridges)
			h = 0.0;
			amt = 0.0;
		}
		emit += c2.rgb * glow * molten * 0.8 * (1.0 - smoothstep(0.0, 0.3, UV.y)) * (1.0 - COLOR.a);   // (hot at its root)
	} else if (kind == 2) {         // a claw, a beak
		base = mix(vec3(0.06, 0.05, 0.045), bare.rgb * mix(1.0, 0.25, smoothstep(0.0, 0.3, 0.3 - UV.y)), COLOR.a) * (0.8 + 0.4 * grain);
		rough = 0.32;
		spec = 0.5;
	} else if (kind == 3) {         // bare, wet skin
		base = vec3(0.045, 0.04, 0.04);
		rough = 0.25;
		spec = 0.5;
	} else if (kind == 4) {         // an eye: a dark rim, the iris, the pupil, a wet glint
		float cs = COLOR.a * 2.0 - 1.0;
		float sn = sqrt(max(1.0 - cs * cs, 0.0));
		vec2 q = vec2(sin(UV.x * TAU), cos(UV.x * TAU)) * sn;
		float iris = (1.0 - smoothstep(0.6, 0.68, sn)) * step(0.0, cs);
		vec2 pr = pupil == 1 ? vec2(0.4, 0.15) : (pupil == 2 ? vec2(0.1, 0.44) : vec2(0.27, 0.27));
		float pup = pupil == 3 ? 0.0 : 1.0 - smoothstep(0.85, 1.1, length(q / pr));
		vec3 ic = eye.rgb * (0.55 + 0.6 * (sin(UV.x * TAU * 17.0) * 0.5 + 0.5)) * mix(1.0, 0.35, smoothstep(0.4, 0.66, sn));
		if (pupil == 3) {
			ic = eye.rgb * (0.5 + 0.8 * scales(vec2(UV.x * 26.0, UV.y * 12.0)));
			iris = 1.0;
		}
		base = mix(c1.rgb * 0.22, ic, iris);
		base = mix(base, vec3(0.004), pup * iris);
		base = mix(base, vec3(1.0), (1.0 - smoothstep(0.07, 0.11, length(q - vec2(0.2, 0.24)))) * step(0.0, cs) * 0.9);
		emit += eye.rgb * eye_glow * iris * (1.0 - pup);
		rough = 0.05;
		spec = 0.8;
	} else if (kind == 5) {         // a wing's membrane: veins, eye-spots, light through it
		float cz = sin(UV.x * TAU);
		float vein = smoothstep(0.75, 0.95, abs(sin(cz * 7.0 + UV.y * 5.0 + n1 * 2.0)));
		base = mix(c1.rgb, c2.rgb, smoothstep(0.35, 0.8, UV.y) * 0.6) * (0.85 + 0.3 * grain);
		if (pattern == 2) {
			float dd = length(vec2((UV.y - 0.58) * 2.4, cz - 0.05));
			base = mix(base, c2.rgb, 1.0 - smoothstep(0.3, 0.36, dd));
			base = mix(base, vec3(0.03), (1.0 - smoothstep(0.17, 0.21, dd)));
			base = mix(base, c3.rgb, (1.0 - smoothstep(0.07, 0.1, dd)));
		}
		base *= 1.0 - vein * 0.45;
		rough = 0.5;
		back = base * 0.7;
		glowk = smoothstep(0.3, 0.7, UV.y);
		coatk = 0.0;
	} else if (kind == 6) {         // shell: plates, their growth rings, dark seams
		if (coat == 3) {            // (a beetle's wing cases: glossy, ribbed, a seam down the middle)
			float rib = sin(ru.x * 60.0) * 0.5 + 0.5;
			float seam = 1.0 - smoothstep(0.0, 0.03, abs(ru.x));
			base = c1.rgb * (0.8 + 0.25 * rib) * (0.85 + 0.3 * n1) + c2.rgb * fres * 0.45;
			base *= 1.0 - seam * 0.7;
			h = rib * 0.5 - seam;
			amt = 0.004 * unit * mid;
			rough = 0.22;
			spec = 0.7;
			coatk = 0.3;
		} else if (coat == 7) {     // (slabs of rock, fire in the seams between them)
			float seam = 1.0 - smoothstep(0.015, 0.07, abs(n2 - 0.5) * 2.0);
			base = c1.rgb * (0.5 + 0.6 * grain) * (0.75 + 0.5 * n1) * (1.0 - seam * 0.8);
			h = (1.0 - seam) + grain * 0.4;
			amt = 0.02 * mid;
			rough = 0.9;
			spec = 0.25;
			emit += c2.rgb * vec3(1.0, 0.5, 0.25) * glow * seam * 0.7;
			coatk = 0.0;
		} else if (COLOR.a > 0.75) {   // (armour in bands across its back, each lapping the next)
			float bz = ru.z * 7.0 / scale_size;
			float f = fract(bz);
			float lap = smoothstep(0.0, 0.12, f);
			base = c1.rgb * (0.62 + 0.42 * f) * (0.85 + 0.3 * n1);
			base = mix(base, c2.rgb, smoothstep(0.82, 0.98, f) * 0.45 + k * 0.5);
			base *= 0.35 + 0.65 * lap;
			h = f * lap;
			amt = 0.012 * unit * mid;
			rough = mix(0.5, 0.34, f);
			spec = 0.5;
			coatk = 0.8;
		} else if (COLOR.a > 0.25) {   // (a leaf: its midrib, the veins off it, paler to its edge)
			float side = abs(ru.x);
			float vein = max(1.0 - smoothstep(0.0, 0.012, side), (1.0 - smoothstep(0.0, 0.5, abs(fract((ru.z + side * 0.8) * 7.0) - 0.5))) * 0.6);
			base = mix(c1.rgb, c2.rgb, smoothstep(0.1, 0.5, side) * 0.5) * (0.85 + 0.3 * n1);
			base = mix(base, c2.rgb * 1.1, vein * 0.55);
			h = vein;
			amt = 0.004 * unit * mid;
			rough = 0.45;
			spec = 0.45;
			back = base * 0.45;
			coatk = 0.3;
		} else {
			float sc = scales(ru.xz * 5.5 / scale_size + vec2(0.25, 0.0));
			base = mix(c1.rgb * 0.35, mix(c1.rgb, c2.rgb, smoothstep(0.35, 0.95, sc)), smoothstep(0.0, 0.16, sc));
			base *= 0.84 + 0.2 * sin(sc * 34.0) * fine + 0.2 * (n1 - 0.5);
			h = smoothstep(0.0, 0.3, sc) + sin(sc * 34.0) * 0.08;
			amt = 0.012 * unit * mid;
			rough = 0.42;
			spec = 0.5;
			coatk = 0.8;
		}
	} else if (kind == 7 || kind == 8) {   // a mushroom's cap (8: glowing): warts, gills under it, a pale stalk
		vec3 cc = kind == 8 ? c3.rgb : c2.rgb;
		float wart = smoothstep(0.62, 0.68, texture(noise_tex, ru * 6.0 + 0.4).r);
		vec3 capc = mix(cc, vec3(0.95, 0.92, 0.82), wart * 0.8) * (0.85 + 0.3 * grain);
		vec3 gill = vec3(0.86, 0.8, 0.68) * (0.6 + 0.4 * smoothstep(0.2, 0.8, sin(UV.x * TAU * 30.0) * 0.5 + 0.5));
		base = mix(capc, gill, COLOR.r);
		if (kind == 8) {
			base = mix(vec3(0.75, 0.8, 0.8), cc, COLOR.a);
			emit += cc * (1.0 + glow) * (0.25 + 0.9 * COLOR.a) * (0.85 + 0.15 * sin(game_time * 1.7 + ru.z * 9.0));
		}
		rough = 0.5;
		spec = 0.4;
		back = base * 0.25;
	} else if (kind == 9) {         // a plume, a quill: the accent colour from a dark root, a pale tip, its barbs
		float cz = sin(UV.x * TAU);
		float barb = sin((abs(cz) * 5.0 + UV.y * 26.0) * 3.0) * 0.5 + 0.5;
		base = mix(c1.rgb * 0.5, c3.rgb, smoothstep(0.05, 0.45, UV.y));
		base = mix(base, mix(c3.rgb, c2.rgb, 0.7), smoothstep(0.78, 0.98, UV.y));
		base *= (0.8 + 0.25 * barb * fine) * (1.0 - 0.5 * (1.0 - smoothstep(0.0, 0.12, abs(cz))) * mid);
		rough = 0.6;
		spec = 0.35;
		rim = 0.3;
		back = c3.rgb * 0.3;
	} else if (kind == 15) {        // a painted feather, tuft or petal: its colour to its tip's, a shaft, barbs, a darker edge
		vec3 pal[7] = vec3[7](c1.rgb, c2.rgb, c3.rgb, c4.rgb, vec3(0.045, 0.035, 0.03), vec3(0.17, 0.24, 0.05), mix(vec3(0.55, 0.85, 1.0), min(c2.rgb * 1.15, vec3(1.0)), molten));   // (lit: pale blue - a fire world's, its own fire)
		int ia = clamp(int(floor(COLOR.r * 8.0 + 0.5)), 0, 6);
		int ib = clamp(int(floor(COLOR.a * 8.0 + 0.5)), 0, 6);
		float cz = sin(UV.x * TAU);
		float barb = sin((UV.y * 30.0 - abs(cz) * 4.0) * 3.0) * 0.5 + 0.5;
		base = mix(pal[ia], pal[ib], smoothstep(0.5, 0.86, UV.y + (abs(cz) - 0.5) * 0.16));
		if (eyespot > 0.0 && ia == 3 && ib == 3) {   // (an eye-spot near its end)
			float dd = length(vec2(cz * 0.62, (UV.y - 0.66) * 3.4));
			base = mix(base, c3.rgb, (1.0 - smoothstep(0.56, 0.62, dd)) * eyespot);
			base = mix(base, c2.rgb, (1.0 - smoothstep(0.4, 0.45, dd)) * eyespot);
			base = mix(base, c4.rgb * 0.35, (1.0 - smoothstep(0.26, 0.3, dd)) * eyespot);
		}
		base *= (0.78 + 0.34 * n1 + 0.12 * (barb - 0.5) * fine) * mix(0.62, 1.0, smoothstep(0.0, 0.3, UV.y));   // (dark where it goes under the next)
		if (ia == 5) {   // (moss: tufted)
			base *= mix(1.0, 0.45 + 1.1 * texture(noise_tex, rm * 5.0).r, mid) * mix(1.0, 0.7 + 0.6 * grain, fine);
		}
		base *= 1.0 - 0.42 * smoothstep(0.72, 0.98, abs(cz)) * mid;
		base *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.09, abs(cz))) * mid;
		emit = pal[6] * (ia == 6 ? 0.25 + 1.5 * molten : 0.0) + pal[6] * (ib == 6 ? smoothstep(0.5, 0.95, UV.y) : 0.0) * (0.12 + 1.2 * molten);
		h = barb;
		amt = 0.0015 * unit * fine;
		rough = 0.62;
		spec = 0.35;
		rim = 0.25;
		back = base * 0.15;
	} else if (kind == 10) {        // flight feathers: rows along the wing, barred, pale-tipped
		float cz = sin(UV.x * TAU);
		float span = UV.y;
		float row = fract(span * 16.0);
		float gap = smoothstep(0.0, 0.12, row) * smoothstep(1.0, 0.84, row);
		float bar = smoothstep(0.3, 0.7, sin(cz * 14.0 + n1 * 3.0) * 0.5 + 0.5);
		base = c1.rgb * (0.7 + 0.32 * gap);
		base = mix(base, c2.rgb, bar * (pattern == 2 ? 0.32 : 0.12));
		base = mix(base, c2.rgb, smoothstep(0.6, 0.98, cz) * 0.5);
		if (eyespot > 0.0) {        // (eye-spots at every third feather's end)
			float sp3 = span * 16.0 / 3.0;
			float dd = length(vec2((fract(sp3) - 0.5) * 2.2, (cz - 0.66) * 2.6));
			base = mix(base, c3.rgb, (1.0 - smoothstep(0.4, 0.46, dd)) * eyespot);
			base = mix(base, c2.rgb, (1.0 - smoothstep(0.26, 0.3, dd)) * eyespot);
			base = mix(base, vec3(0.03), (1.0 - smoothstep(0.13, 0.16, dd)) * eyespot);
		}
		base *= 0.85 + 0.3 * strand * fine;
		h = gap;
		amt = 0.004 * unit * mid;
		rough = 0.66;
		spec = 0.3;
		rim = 0.3;
		back = base * 0.2;
	} else if (kind == 13) {        // a crystal: ice lit through - or, a fire world's, obsidian with embers in its tip
		vec3 fn = cross(dFdx(VERTEX), dFdy(VERTEX));
		fn = dot(fn, fn) > 1e-24 ? normalize(fn) : NORMAL;
		float tip = clamp(UV.y, 0.0, 1.0);
		NORMAL = dot(fn, VIEW) < 0.0 ? -fn : fn;
		float facet = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		vec3 ice = mix(c2.rgb * vec3(0.3, 0.55, 0.8), mix(c2.rgb, vec3(0.92, 0.97, 1.0), 0.45), smoothstep(0.05, 1.0, UV.y + 0.35 * (n2 - 0.5)));
		float crackle = smoothstep(0.42, 0.5, abs(fract(n1 * 5.0 + UV.y * 1.7) - 0.5));
		ice = mix(ice, vec3(0.9, 0.97, 1.0), crackle * 0.3 * mid);
		vec3 obs = mix(vec3(0.028, 0.025, 0.032), c2.rgb * 0.2, pow(tip, 5.0));
		base = mix(ice * (0.6 + 0.4 * facet), obs, molten);
		rough = mix(0.06, 0.12, molten);
		spec = 0.9;
		back = mix(ice * 0.35, vec3(0.0), molten);
		emit += mix(c2.rgb * (0.03 + 0.3 * glow) * (0.3 + 0.7 * pow(tip, 3.0)), c2.rgb * vec3(1.0, 0.55, 0.3) * (0.25 + 0.35 * min(glow, 1.0)) * pow(tip, 7.0), molten);
	} else if (kind == 14) {        // a vent: rock, its mouth lit by what burns inside
		float hot = smoothstep(0.72, 0.98, UV.y);
		base = c1.rgb * (0.5 + 0.6 * grain) * (0.8 + 0.4 * n1) * (1.0 - hot * 0.6);
		h = grain;
		amt = 0.01 * mid;
		rough = 0.9;
		spec = 0.2;
		emit += c2.rgb * (1.0 + glow) * hot * (0.8 + 0.2 * sin(game_time * 3.1 + ru.z * 7.0));
	} else {                        // a pack: wicker (a: its cloth, dyed)
		float weave = sin(UV.x * TAU * 22.0) * sin(UV.y * 70.0);
		vec3 wick = vec3(0.5, 0.36, 0.2) * (0.7 + 0.3 * weave);
		vec3 cloth = c3.rgb * (0.75 + 0.3 * sin(UV.y * 60.0) * sin(UV.x * TAU * 3.0)) * (0.85 + 0.3 * grain);
		base = mix(wick, cloth, COLOR.a);
		h = weave;
		amt = 0.003 * (1.0 - COLOR.a) * mid;
		rough = 0.85;
	}

	// Moss on what faces the sky, dust low on its legs.
	float mossk = moss * coatk * smoothstep(0.25, 0.75, n.y + (n2 - 0.5) * 0.9);
	base = mix(base, vec3(0.16, 0.27, 0.07) * (0.6 + 0.8 * grain), mossk);
	rough = mix(rough, 0.95, mossk);
	float dust = dusty * coatk * (1.0 - smoothstep(0.0, 0.2 * tall, ru.y)) * (0.35 + 0.4 * n1);
	base = mix(base, vec3(0.22, 0.18, 0.13), dust);

	if (wet > 0.0 && (kind == 0 || kind == 12)) {   // (a wet skin: smooth, shining)
		rough = mix(rough, 0.16, wet);
		spec = mix(spec, 0.6, wet);
		rim *= 1.0 - wet;
	}
	if (amt > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, h, amt);
	}
	base = mix(base, vec3(0.28, 0.025, 0.03), smoothstep(0.04, 0.12, v_maw) * (1.0 - smoothstep(0.5, 0.6, v_maw)));
	ALBEDO = base + base * fres * rim * 0.5;
	ROUGHNESS = rough;
	SPECULAR = spec;
	RIM = rim * 0.5;
	RIM_TINT = 0.7;
	BACKLIGHT = back;
	if (coat == 3 && (kind == 0 || kind == 6)) {
		CLEARCOAT = 0.5;
		CLEARCOAT_ROUGHNESS = 0.2;
	} else if (wet > 0.0 && kind == 0) {
		CLEARCOAT = 0.6 * wet;
		CLEARCOAT_ROUGHNESS = 0.15;
	} else if (dragon > 0.5 && kind == 0) {   // (a drakaina's scales: a dry sheen)
		CLEARCOAT = 0.15;
		CLEARCOAT_ROUGHNESS = 0.4;
	}
	// Its glow: its second colour lit where it's marked - a fire world's hotter (paler) at each fissure's middle.
	vec3 lit = mix(c2.rgb, c2.rgb * mix(vec3(0.85, 0.3, 0.1), vec3(1.25, 0.8, 0.4), smoothstep(0.4, 1.0, glowk)), molten);
	EMISSION = emit + vec3(1.0, 0.25, 0.15) * flash + lit * glow * (1.0 + 0.4 * molten) * glowk * coatk * (0.7 + 0.3 * sin(game_time * 2.0 + n1 * 6.0));
}
