// A gas giant's air from inside it (CosmosGas, GasSkyLook): a shell just over its cloud tops, drawn from the
// inside (its far side) - each pixel's view ray marched through the giant's layers, lit by its star:
// the haze over the tops, the tops' broken deck, the clear layer with towers of cloud rising out of the cloud
// sea under it, then the deep - thicker, darker and redder the further down, lightning in it (flashes: each
// stroke lights the clouds round it brightly and the whole sky near it softly, kilometres off).
// Everything in the giant's own frame (it turns with it), lengths in its radii: depth d = 1 - |p|.
// The march stops at the first solid thing (the depth buffer): bases, whales, ships fade into the haze.
// Cheap: `steps` samples a pixel, further apart the further off, jittered; two noise taps a sample and one
// more toward the sun for the clouds' shade.
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 sun_local = vec3(0.0, 1.0, 0.0);
uniform float radius = 5000.0;      // m: its cloud tops
uniform float shell = 1.03;         // the shell's radius, in radii
uniform vec4 gas_a : source_color = vec4(0.85, 0.75, 0.6, 1.0);
uniform vec4 gas_b : source_color = vec4(0.6, 0.45, 0.3, 1.0);
uniform vec4 gas_c : source_color = vec4(0.95, 0.9, 0.8, 1.0);
uniform vec4 gas_d : source_color = vec4(0.4, 0.5, 0.65, 1.0);
uniform float band_count = 7.0;
// The clouds' own colours, cloud by cloud (as on the largest real gas giants): white ice clouds high up, cream
// and ochre, orange-tan and rust in the belts, brown deeper, blue-grey where the deep shows through - each
// tinted by the giant's own bands (tint_own) so every giant keeps its look.
uniform vec3 c_cream : source_color = vec3(0.94, 0.89, 0.79);
uniform vec3 c_ochre : source_color = vec3(0.84, 0.63, 0.38);
uniform vec3 c_rust : source_color = vec3(0.7, 0.34, 0.2);
uniform vec3 c_brown : source_color = vec3(0.43, 0.29, 0.21);
uniform vec3 c_salmon : source_color = vec3(0.88, 0.6, 0.5);
uniform vec3 c_blue : source_color = vec3(0.47, 0.56, 0.66);
uniform float variety = 0.65;       // how much the clouds' own colours show over the bands'
uniform float tint_own = 0.45;      // ... tinted by the giant's own colours this much
uniform float seed = 0.0;
uniform vec4 flashes[3];            // lightning strokes: where (radii, its own frame), how bright (w; 0 - none)
uniform float flash_near = 60.0;    // the strong light round a stroke: half at 1/sqrt(this) radii
uniform float flash_far = 0.3;      // radii: the soft light over the sky round it falls off this fast
uniform float flash_soft = 0.035;   // ... how strong it is (the clouds glow; the sky never washes out)
uniform float veil = 0.0;           // the mist right over the tops, as you sink into them (CosmosGas)
uniform int steps = 22;
uniform float reach = 1.25;         // radii: the furthest the march goes
uniform float clock = -1.0;         // (its own time when >= 0: Morpheas)
// The layers (x radius; GasGiants' / GasSkyLook's numbers).
uniform float deck = 0.03;
uniform float safe = 0.16;
uniform float sea = 0.24;
uniform float cloud_k = 220.0;      // the clouds' thickness (extinction a radius)
uniform float haze_k = 2.2;         // the clear air's

varying vec3 v_pos;
varying flat vec3 v_cam;

void vertex() {
	v_pos = VERTEX * shell;
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz * shell;
}

// How much noise it takes to be cloud at depth d: low - nearly all cloud, high - hardly any.
float cover(float d) {
	float t = 0.5;                                                  // the tops' deck: broken
	t = mix(t, 0.8, smoothstep(deck * 0.7, deck * 1.4, d));         // under it: clear
	t = mix(t, 0.5, smoothstep(deck * 1.6, safe * 0.95, d));        // towers, wider the lower
	t = mix(t, 0.16, smoothstep(safe * 0.86, safe * 1.2, d));       // the cloud sea
	t = mix(t, -0.4, smoothstep(sea * 0.85, sea * 1.4, d));         // the deep: all of it
	return t;
}

vec3 band(vec3 dir) {
	float v = dir.y * band_count;
	float b1 = 0.5 + 0.5 * sin(v * PI + seed);
	float b2 = 0.5 + 0.5 * sin(v * 1.37 * PI + seed * 1.7);
	vec3 col = mix(gas_a.rgb, gas_b.rgb, smoothstep(0.15, 0.85, b1));
	return mix(col, gas_c.rgb, smoothstep(0.55, 0.92, b2) * 0.85);
}

// A cloud's own colour: from `h` (a slow noise, 0 .. 1) and the depth d - the palette's run through.
vec3 cloud_colour(float h, float h2, float d) {
	vec3 c = mix(c_rust, c_ochre, smoothstep(0.22, 0.42, h));
	c = mix(c, c_cream, smoothstep(0.46, 0.62, h));
	c = mix(c, c_blue, smoothstep(0.7, 0.86, h) * smoothstep(deck, safe, d));   // (the deep's blue-grey: below the deck)
	c = mix(c, c_salmon, smoothstep(0.62, 0.85, h2) * 0.5);
	c = mix(c, c_brown, smoothstep(safe * 0.8, sea * 1.3, d) * 0.7);           // (browner the deeper)
	return c;
}

void fragment() {
	vec3 ro = v_cam;
	vec3 rd = normalize(v_pos - v_cam);
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_d = length(vpos.xyz / vpos.w) / radius;
	float b = dot(ro, rd);
	float cc = dot(ro, ro) - shell * shell;
	float disc = b * b - cc;
	if (disc <= 0.0) discard;
	float sq = sqrt(disc);
	float t0 = max(-b - sq, 0.0);
	float t_out = -b + sq;
	float t1 = min(min(t_out, scene_d), t0 + reach);
	if (t1 <= t0) discard;
	float tm = (clock < 0.0 ? game_time : clock);
	vec3 drift = vec3(tm * 0.0011, 0.0, tm * 0.0007);
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float n = float(steps);
	float kx = 3.2;
	float norm = 1.0 / (exp(kx) - 1.0);
	float span = t1 - t0;
	float mu = dot(rd, sun_local);
	float fwd = 0.6 + 1.6 * pow(max(mu, 0.0), 6.0) + 0.25 * max(-mu, 0.0);   // (the light through a cloud's edge towards the sun; a little thrown back)
	vec3 acc = vec3(0.0);
	vec3 last = vec3(0.0);   // (the light of the last cloud or haze passed through: the sky's colour from inside)
	float T = 1.0;
	float ta = t0;
	for (int i = 0; i < steps; i++) {
		float tb = t0 + span * (exp(kx * (float(i) + 1.0) / n) - 1.0) * norm;
		float dt = tb - ta;
		vec3 p = ro + rd * (ta + dt * jit);
		ta = tb;
		float r = length(p);
		float d = 1.0 - r;
		vec3 up = p / r;
		// (the towers stand tall: the noise read half as fast up and down as across)
		vec3 w = up * (1.0 - d * 0.5);
		float n1 = texture(noise_tex, w * 2.6 + drift).r;
		float n2 = texture(noise_tex, w * 10.7 - drift * 2.3).r;
		float nz = clamp((n1 * 0.72 + n2 * 0.28 - 0.5) * 2.3 + 0.5, 0.0, 1.0);
		float c = cover(d);
		float cloud = smoothstep(c, c + 0.14, nz) * step(0.0, d);
		float air = haze_k * (d < 0.0 ? exp(d / 0.008) : 1.0 + 14.0 * smoothstep(safe * 0.6, sea, d) + 160.0 * smoothstep(sea * 0.8, sea * 2.2, d));
		float mist = veil * 900.0 * smoothstep(-0.013, -0.009, d) * (1.0 - smoothstep(0.0, 0.004, d));
		float sig = cloud * cloud_k + air + mist;
		if (sig * dt < 0.0004) continue;
		// The light here: the sun down through what's over it (one tap towards it, and the depth), its clouds'
		// own colour; the sky's light from above; redder and dimmer the deeper; a stroke of lightning.
		float dd = max(d, 0.0);
		vec3 ws = normalize(p + sun_local * 0.035);
		float ds = 1.0 - length(p + sun_local * 0.035);
		float ns = clamp((texture(noise_tex, ws * (1.0 - ds * 0.5) * 2.6 + drift).r - 0.5) * 2.3 + 0.5, 0.0, 1.0);
		float shade = 1.0 - 0.8 * smoothstep(cover(ds), cover(ds) + 0.2, ns) * step(0.0, ds);
		float day = smoothstep(-0.2, 0.25, dot(up, sun_local));
		vec3 deep = vec3(exp(-dd * 5.0), exp(-dd * 9.0), exp(-dd * 15.0));   // (what's left of the light this far down: the red last)
		// (the bands' edges torn by the clouds; each cloud its own colour, the giant's tint over it)
		vec3 bc = band(normalize(up + vec3(n1 - 0.5, (n2 - 0.5) * 0.4, n1 - 0.5) * 0.06));
		float h = texture(noise_tex, w * 6.3 + vec3(seed * 0.071, 0.31, -seed * 0.053) + drift * 0.8).r;   // (a cloud's colour: kilometres across)
		float lb = max(dot(bc, vec3(0.3, 0.55, 0.15)), 0.15);
		vec3 own = cloud_colour(clamp((h - 0.5) * 2.4 + 0.5, 0.0, 1.0), n2, dd);
		own = mix(own, own * bc / lb, tint_own);
		bc = mix(bc, own, variety);
		vec3 alb = mix(mix(bc, vec3(0.97, 0.96, 0.93), 0.45), bc, smoothstep(0.0, safe * 1.4, dd));   // (the high ice clouds whiter)
		vec3 sun = vec3(1.0, 0.95, 0.86) * deep * shade * fwd * day * (0.35 + 0.65 * exp(-dd * 6.0));
		vec3 sky = mix(vec3(0.62, 0.7, 0.85), bc, 0.5) * deep * (0.05 + 0.5 * day) * (0.4 + 0.6 * (1.0 - cloud));
		vec3 lit = alb * (sun * 1.25 + sky);
		for (int f = 0; f < 3; f++) {
			vec4 fl = flashes[f];
			if (fl.w > 0.0) {
				float q = length(p - fl.xyz);
				// (strong in the clouds round it, a soft glow over the sky kilometres off; brighter in cloud)
				lit += mix(alb, vec3(1.0), 0.3) * vec3(0.72, 0.8, 1.0) * fl.w * (0.5 / (1.0 + q * q * flash_near) + flash_soft * exp(-q / flash_far)) * (0.4 + 0.6 * cloud);
			}
		}
		float a = 1.0 - exp(-sig * dt);
		last = lit;
		acc += T * a * lit;
		T *= 1.0 - a;
		if (T < 0.02) break;
	}
	// From under the tops, what's out past the shell (the sky, the stars, the rings) is behind the deck and the
	// haze over it: shut out, in the light of the air you saw last - the deeper you are, the more of it.
	float d_cam = 1.0 - length(ro);
	if (d_cam > 0.0 && scene_d >= t_out && t_out < t0 + reach) {
		float block = smoothstep(0.0, deck * 0.8, d_cam);
		acc += T * block * last;
		T *= 1.0 - block;
	}
	ALBEDO = acc;
	ALPHA = 1.0 - T;
}
