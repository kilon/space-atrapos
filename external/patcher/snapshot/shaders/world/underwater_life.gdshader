// The sea's animals (CosmosUnderwater), moved in the vertex shader: a school
// of fish (one MultiMesh: each fish its slot in the school, INSTANCE_CUSTOM
// rgb, and its own rhythm, a - wandering round its slot, its body waving,
// its heading wavering), a ray (its wings beating in a wave out to their
// tips), an eel or sea serpent (a wave down its length), a bloom of
// jellyfish (their bells pulsing, tentacles trailing; they glow). Vertex
// colours; the script moves only each group's node.
// Physically based: what each part is made of (UV2.y - UnderwaterLook's Kit.made: 0 skin, 1 a fin's membrane -
// rays, the light through it - 2 an eye: an iris, a pupil, a wet glint - 3 and over patterned skin, a ray's pale
// spots, an eel's flecks, as thick as it's over 3) - a fish's rows of scales and silver flanks, a ray's fine
// shagreen, an eel's slime; a jellyfish's bell a glass of its own light: its rim, the canals out from its crown,
// the four rings at its heart, beads of light running down its tentacles. Detail fades with distance.
shader_type spatial;
render_mode cull_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float more_school_amp;   // (the Animation editor's fish school clip: the body wave's amplitude - fish, rays' wings, eels, jellies' bells, 1 - today's)
global uniform float more_school_t;     // (... and its integrated pace: seconds added to the swimming's clock, 0 - today's)

uniform int kind = 0;            // 0 fish school, 1 ray, 2 eel, 3 jellyfish, 4 turtle, 5 shark
uniform float pace = 1.0;        // the swimming's tempo (fleeing: faster)
uniform float spread = 3.0;      // m: a school's size
uniform float size = 0.3;        // m: a fish's length (a school's)
uniform float glow = 0.0;
uniform vec3 fill = vec3(0.0);   // the water's own light, all round

varying float v_part;
varying float v_made;
varying vec3 v_pos;              // (where it is in the animal, at rest: its own unit)
varying vec3 v_n;
varying float v_pulse;

vec3 yaw(vec3 v, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(v.x * c + v.z * s, v.y, -v.x * s + v.z * c);
}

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
	return normalize(max(abs(det), 1e-12) * nrm - g);
}

void vertex() {
	v_part = UV.x;
	v_made = UV2.y;
	v_pos = VERTEX;
	v_n = NORMAL;
	v_pulse = 0.0;
	float t = (game_time + more_school_t) * pace;
	if (kind == 0) {
		vec4 cd = INSTANCE_CUSTOM;
		float ph = cd.a * 6.2831;
		float s = size * (0.8 + 0.4 * fract(cd.a * 13.7));
		vec3 v = VERTEX;
		// (unit fish: nose at -z 0.5, tail at +z 0.5 - the wave grows to the tail)
		float tail = clamp(v.z + 0.55, 0.0, 1.2);
		v.x += sin(v.z * 7.0 - t * 11.0 + ph) * 0.06 * more_school_amp * tail * tail;
		float a = sin(game_time * 0.7 + ph * 3.0) * 0.28 + sin(game_time * 1.9 + ph) * 0.08;
		VERTEX = yaw(v * s, a);
		NORMAL = yaw(NORMAL, a);
		vec3 slot = (cd.rgb * 2.0 - 1.0) * spread * vec3(1.0, 0.45, 1.6);
		slot += vec3(sin(game_time * 0.31 + ph * 5.0), sin(game_time * 0.23 + ph * 3.0) * 0.5, sin(game_time * 0.27 + ph * 7.0)) * spread * 0.22;
		VERTEX += slot;
	} else if (kind == 1) {
		// (a ray: wings span x, -1..1; their beat a wave travelling out to the tips)
		float ax = abs(VERTEX.x);
		VERTEX.y += sin(t * 1.7 - ax * 1.6) * pow(ax, 1.4) * 0.26 * more_school_amp;
		VERTEX.x += sin(VERTEX.z * 4.0 - t * 3.0) * 0.04 * smoothstep(0.4, 1.6, VERTEX.z);   // (its tail)
	} else if (kind == 2) {
		// (an eel: length along z, head at -0.5)
		float k = VERTEX.z + 0.5;
		VERTEX.x += sin(VERTEX.z * 11.0 - t * 4.5) * 0.045 * more_school_amp * (0.25 + k);
	} else if (kind == 4) {
		// (a turtle: its flippers beat like wings, a slow pull down and a glide, each twisting as it goes)
		float fl = UV.x * max(abs(VERTEX.x) - 0.2, 0.0);
		float b = t * 1.5 - abs(VERTEX.x) * 1.1;
		VERTEX.y += (sin(b) * 0.75 + 0.12) * fl * more_school_amp;
		VERTEX.z += cos(b) * 0.28 * fl * more_school_amp;
		VERTEX.y += sin(t * 1.5 + 2.6) * 0.02 * more_school_amp;
	} else if (kind == 5) {
		// (a shark: a wave down its length, all in its tail)
		float k = clamp(VERTEX.z + 0.45, 0.0, 1.0);
		VERTEX.x += sin(VERTEX.z * 5.2 - t * 3.4) * 0.085 * k * k * more_school_amp;
	} else {
		vec4 cd = INSTANCE_CUSTOM;
		float ph = cd.a * 6.2831;
		vec3 v = VERTEX;
		float pulse = sin(t * 1.9 + ph);
		v_pulse = pulse;
		if (UV.x < 0.5) {
			// (the bell: its rim squeezes in, then opens)
			float rim = smoothstep(0.35, 0.0, v.y + 0.05);
			v.xz *= 1.0 - 0.14 * more_school_amp * pulse * (0.4 + rim);
			v.y += 0.03 * pulse;
		} else {
			float hang = max(-v.y, 0.0);
			v.x += sin(game_time * 1.3 + ph + hang * 2.2) * 0.12 * hang;
			v.z += cos(game_time * 1.1 + ph * 1.7 + hang * 1.9) * 0.1 * hang;
			v.y += 0.05 * more_school_amp * sin(t * 1.9 + ph - hang * 1.5) * hang;
		}
		float s = size * (0.75 + 0.5 * fract(cd.a * 7.3));
		VERTEX = v * s + (cd.rgb * 2.0 - 1.0) * spread + vec3(0.0, sin(game_time * 0.35 + ph) * 0.6, 0.0);
	}
}

void fragment() {
	vec3 vert_c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (at a thin face's edge the anti-aliasing reads it past its ends - far over 1 or under 0: a flash in the glow)
	vec3 n = normalize(v_n);
	vec3 base = vert_c;
	float px = length(fwidth(v_pos));      // (the animal's own units a pixel)
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rough = 0.5;
	float metal = 0.0;
	float spec = 0.6;
	float h = 0.0;
	float amt = 0.0;
	vec3 emit = vec3(0.0);
	vec3 back = vec3(0.0);
	if (kind == 3) {
		// A jellyfish: a glass bell lit from inside - its rim, the canals out from its crown, the four rings at
		// its heart; its tentacles beaded with light running down them.
		float rim = 1.0 - ndv;
		float lit = 0.1 + 1.25 * rim * rim;
		if (v_part < 0.5) {
			float ang = atan(v_pos.z, v_pos.x);
			float rad = length(v_pos.xz);
			float canal = smoothstep(0.8, 1.0, abs(cos(ang * 8.0))) * smoothstep(0.2, 0.55, rad);
			float ring = length(abs(v_pos.xz) - vec2(0.22)) - 0.12;
			float heart = smoothstep(0.045, 0.0, abs(ring));
			float edge = smoothstep(0.82, 1.0, rad);
			lit = (lit + 0.45 * canal + 1.5 * heart + 0.5 * edge) * (0.85 + 0.25 * v_pulse);
		} else {
			float hang = max(-v_pos.y, 0.0);
			float bead = smoothstep(0.6, 1.0, sin(hang * 14.0 - game_time * 2.2));
			lit = (0.35 + 0.8 * rim * rim + 0.9 * bead) * (1.0 - 0.22 * hang);
		}
		base = vert_c * 0.22;
		emit = vert_c * glow * max(lit, 0.0);
		back = vert_c * 0.6;
		rough = 0.14;
		spec = 0.8;
	} else if (v_made > 1.5 && v_made < 2.5) {
		// An eye, looking out to its side (a ray's: up and out): the iris in its colour, a round pupil, wet.
		vec3 dir = normalize(vec3(sign(v_pos.x) * (kind == 1 ? 0.5 : 1.0), kind == 1 ? 0.8 : 0.14, -0.22));
		float f = dot(n, dir);
		float iris = smoothstep(0.2, 0.36, f);
		float pupil = smoothstep(0.74, 0.84, f);
		float fibre = vnoise(n * 9.0);
		base = mix(vert_c * 0.12, vert_c * (0.75 + 0.5 * fibre) * mix(0.6, 1.15, smoothstep(0.3, 0.6, f)), iris);   // (darker round its edge)
		base = mix(base, vec3(0.012), pupil);
		rough = mix(0.4, 0.05, iris);
		metal = 0.35 * iris * (1.0 - pupil) * float(kind == 0);    // (a fish's: a silvered ring)
		spec = 1.0;
	} else if (kind == 4) {
		// A turtle: its shell's plates, a dark seam round each and rays across it; its skin scaled in the same way, finer.
		float shell = step(v_made, 3.5);
		vec2 q = v_pos.xz * mix(17.0, 5.2, shell) + vec2(0.0, 0.25);
		q += (vec2(vnoise(vec3(q, 1.0)), vnoise(vec3(q, 7.0))) - 0.5) * 0.25;
		vec2 r = vec2(1.0, 1.7320508);
		vec2 ga = mod(q, r) - r * 0.5;
		vec2 gb = mod(q - r * 0.5, r) - r * 0.5;
		vec2 g = dot(ga, ga) < dot(gb, gb) ? ga : gb;
		vec2 ag = abs(g);
		float e = 0.5 - max(ag.x, dot(ag, vec2(0.5, 0.8660254)));   // (from its plate's edge)
		float topside = smoothstep(-0.1, 0.2, n.y);
		float f_pl = 1.0 - smoothstep(0.02, 0.09, px);
		float plate = smoothstep(0.02, 0.09, e);
		float rays = vnoise(vec3(atan(g.y, g.x) * 3.0, length(g) * 2.0, 3.0));
		vec3 pl_c = base * mix(1.0, 0.65 + 0.95 * rays, shell);
		base = mix(base, mix(mix(base * 0.45, vec3(0.62, 0.56, 0.36), 1.0 - shell), pl_c * mix(0.55, 1.0, shell), plate), f_pl * mix(0.35, 1.0, topside));
		h = plate * f_pl;
		amt = mix(0.002, 0.008, shell);
		rough = mix(0.55, 0.36, shell);
	} else if (kind == 5) {
		// A shark: skin like fine sandpaper, the slate of its back dappled, five gill slits.
		float gz = v_pos.z + 0.27;
		float slit = smoothstep(0.0022, 0.0006, abs(mod(gz, 0.017) - 0.0085)) * step(0.0, gz) * step(gz, 0.085)
				* smoothstep(0.034, 0.024, abs(v_pos.y + 0.004)) * step(0.045, abs(v_pos.x)) * step(2.5, v_made);
		base *= (0.86 + 0.26 * vnoise(v_pos * vec3(26.0, 26.0, 13.0))) * (1.0 - 0.75 * slit * (1.0 - smoothstep(0.001, 0.006, px)));
		h = vnoise(v_pos * 260.0) * (1.0 - smoothstep(0.001, 0.005, px));
		amt = 0.0008;
		rough = 0.42;
		spec = 0.55;
	} else if (v_made > 0.5 && v_made < 1.5) {
		// A fin: rays fanned back through a thin membrane - the light comes through it.
		float c = abs(v_pos.y) * 0.8 - v_pos.z * 0.6 + abs(v_pos.x) * 0.5;
		float r = abs(fract(c * 70.0) - 0.5) * 2.0;
		float f_ray = 1.0 - smoothstep(0.003, 0.011, px);
		float ray = (1.0 - smoothstep(0.1, 0.5, r)) * f_ray;
		base = mix(base * 1.1, base * 0.84, ray);
		back = base * (0.9 - 0.5 * ray);
		h = ray;
		amt = 0.0012 * size;
		rough = 0.38;
		spec = 0.55;
	} else if (kind == 0) {
		// A fish: rows of scales down its flanks, each its own glint - silver where its sides catch the light; a
		// gill's edge behind its head.
		float body = step(0.5, v_part);
		vec2 st = vec2(v_pos.y * 62.0, v_pos.z * 62.0);
		float f_sc = (1.0 - smoothstep(0.004, 0.02, px)) * body;
		float sc = scales(st);
		float id = hash(vec3(floor(st * 0.5), 1.0));
		float flank = smoothstep(0.85, 0.25, abs(n.y)) * body;
		float gill = smoothstep(0.014, 0.0, abs(v_pos.z + 0.3 - v_pos.y * v_pos.y * 9.0)) * smoothstep(0.075, 0.03, abs(v_pos.y)) * body;
		base *= mix(1.0, (0.86 + 0.2 * sc) * (0.94 + 0.12 * id), f_sc);
		base *= 1.0 - 0.3 * gill;
		h = sc * f_sc;
		amt = 0.0016 * size;
		rough = mix(0.4, 0.24 + 0.12 * id, flank) + 0.12 * (1.0 - sc) * f_sc;
		metal = 0.38 * flank;
		spec = 0.7;
	} else if (kind == 1) {
		// A ray: fine shagreen, pale spots on its back (the spotted ones), its wings' edges thin.
		float topside = smoothstep(0.0, 0.3, n.y);
		float f_sp = 1.0 - smoothstep(0.01, 0.05, px);
		float grain = vnoise(v_pos * 120.0);
		float f_gr = 1.0 - smoothstep(0.002, 0.01, px);
		if (v_made > 2.5) {
			float sp = vnoise(vec3(v_pos.xz * 8.5, 0.5));
			float spot = smoothstep(0.64, 0.7, sp) * topside * f_sp;
			float halo = (smoothstep(0.58, 0.64, sp) - smoothstep(0.64, 0.7, sp)) * topside * f_sp;
			base = mix(base, base * 1.7 + 0.06, spot);
			base *= 1.0 - 0.2 * halo;
		}
		base *= 0.94 + 0.12 * vnoise(v_pos * 4.0);
		back = base * 0.35 * smoothstep(0.45, 1.0, abs(v_pos.x));
		h = grain * f_gr;
		amt = 0.0015;
		rough = mix(0.4, 0.52, topside);
		spec = 0.55;
	} else {
		// An eel: slick with slime, pale flecks over its back and flanks (the flecked ones).
		float topside = smoothstep(-0.5, 0.3, n.y);
		float f_sp = 1.0 - smoothstep(0.003, 0.012, px);
		if (v_made > 2.5) {
			float dens = clamp((v_made - 3.0) * 2.0, 0.0, 1.0);
			float sp = vnoise(v_pos * vec3(75.0, 75.0, 34.0));
			float fleck = smoothstep(0.72 - 0.16 * dens, 0.78 - 0.16 * dens, sp) * topside * f_sp;
			base = mix(base, base * 1.55 + vec3(0.05, 0.05, 0.02), fleck);
		}
		base *= 0.92 + 0.16 * vnoise(v_pos * vec3(18.0, 18.0, 7.0));
		rough = 0.2;
		spec = 0.85;
	}
	if (amt > 0.0) {
		NORMAL = relief(NORMAL, VERTEX, h, amt);
	}
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	BACKLIGHT = back;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;   // (fins, tentacles: both sides)
	}
	EMISSION = emit + ALBEDO * fill;
}
