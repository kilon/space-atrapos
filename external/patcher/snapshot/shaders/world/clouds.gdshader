// A planet's cloud layer (CosmosPlanet: three of them - low, thick and dark
// under the weather; mid, heaped; high, thin streaks racing) - a shell above
// its mountains, drifting at its own pace: coverage from the 3D noise at
// three scales (stretched for the streaks), thickened and darkened where the
// weather is (PlanetWeather's cells: their middles, reach, strength, storm),
// lit by the star (gold and rose from below at dawn and dusk), seen from above
// and below.
// A cyclone (PlanetWeather.cyclone_uniforms; WeatherStorms.band - the same
// shape) is drawn a pixel at a time: its spiral arms of cloud winding in to a
// dense overcast round a clear eye, the sky clear in the gaps between them.
// Over a twister (twister_uniforms): a dark, lowering patch of cloud.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float amb_cloud_t;   // (the ambient motion clips - ambient_clips.gd: the drift's clock shift; 0 = as ever)
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);   // (towards the star in its own frame - CosmosPlanet.spin_sun)
uniform float cover = 0.5;
uniform float scale = 2.2;
uniform float seed = 0.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float speed = 1.0;          // (its drift, against the others')
uniform vec3 stretch = vec3(0.55, 1.0, 0.55);   // (its shapes: heaps; streaks long one way)
uniform float soft = 0.16;          // (its edges: crisp heaps, soft veils)
uniform float opacity = 0.92;
uniform float weather_k = 1.0;      // (how much the weather thickens it)
uniform float storm_dark = 0.65;    // (how dark a storm makes it)
uniform vec4 cell_a[8];             // (the weather: middle xyz, reach in radians)
uniform vec4 cell_b[8];             // (strength, wet, snow, storm - 2: the cyclone's cell, drawn below)
uniform vec4 cyc_a = vec4(0.0, 1.0, 0.0, 0.0);   // (the cyclone: middle xyz, reach in radians - 0: none)
uniform vec4 cyc_b = vec4(0.0);     // (its strength, how far its spiral's turned, its eye in radians, its spin)
uniform vec4 twist[2];              // (the twisters: where xyz, how strong)
uniform float twist_r = 0.08;       // (the dark cloud over one: its reach in radians)

const float CYC_ARMS = 2.0;         // (WeatherStorms.CYCLONE_ARMS, CYCLONE_TWIST)
const float CYC_TWIST = 2.6;

varying vec3 v_obj;
varying vec2 v_w;                   // (the weather under this bit of sky: how thick, how dark - a vertex's, the cells kilometres wide)

void vertex() {
	v_obj = VERTEX;
	vec3 up = normalize(VERTEX);
	v_w = vec2(0.0);
	for (int i = 0; i < 8; i++) {
		vec4 ca = cell_a[i];
		vec4 cb = cell_b[i];
		if (cb.w > 1.5) {
			continue;   // (the cyclone: its own shape, a pixel at a time)
		}
		float k = ca.w > 0.0 ? smoothstep(cos(ca.w * 1.35), cos(ca.w * 0.5), dot(up, ca.xyz)) : 0.0;   // (its clouds overhanging where it rains)
		v_w.x = max(v_w.x, k * (0.35 + 0.65 * cb.x));
		v_w.y = max(v_w.y, k * cb.x * (0.55 + 0.45 * cb.w));
	}
}

void fragment() {
	vec3 up = normalize(v_obj);
	float a = (game_time + amb_cloud_t) * 0.004 * speed;
	vec3 q = vec3(cos(a) * up.x - sin(a) * up.z, up.y, sin(a) * up.x + cos(a) * up.z);
	vec3 p = q * scale * stretch + vec3(seed * 0.013);
	float n = texture(noise_tex, p).r * 0.62 + texture(noise_tex, p * 3.1 + 0.4).r * 0.28 + texture(noise_tex, p * 9.0).r * 0.1;
	// (the weather over here: thicker, darker under it - a storm's anvil black)
	float wcov = v_w.x;
	float wdark = v_w.y;
	// (a twister under here: the cloud lowering over it, dark)
	for (int i = 0; i < 2; i++) {
		float tk = twist[i].w > 0.0 ? smoothstep(cos(twist_r), cos(twist_r * 0.35), dot(up, twist[i].xyz)) * twist[i].w : 0.0;
		wcov = max(wcov, tk);
		wdark = max(wdark, tk * 1.25);
	}
	float cv = clamp(cover + wcov * weather_k * 0.75, 0.0, 1.0);
	float thr = mix(0.72, 0.3, cv);
	float c = smoothstep(thr, thr + soft, n);
	c = mix(c, 1.0, smoothstep(0.55, 0.95, wcov * weather_k) * 0.9);   // (under strong weather: one sheet, no gaps - overcast)
	// (the cyclone: its spiral's arms winding in to the overcast round its eye; clear between them, clear in the eye)
	float cyc_in = 0.0;      // (how far into it this bit of sky is)
	float cyc_thick = 0.0;   // (how deep its cloud is here)
	float cyc_wall = 0.0;    // (the eye's wall)
	if (cyc_a.w > 0.0) {
		float x = acos(clamp(dot(up, cyc_a.xyz), -1.0, 1.0)) / cyc_a.w;
		if (x < 1.2) {
			vec3 mid = cyc_a.xyz;
			vec3 e1 = normalize(cross(abs(mid.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0), mid));
			vec3 e2 = cross(mid, e1);
			float th = atan(dot(up, e2), dot(up, e1));
			// (ragged: its arms' edges and its rim torn by the noise - turning with it)
			float ca2 = cyc_b.y * cyc_b.w;
			vec3 uq = up * cos(ca2) + cross(mid, up) * sin(ca2) + mid * dot(mid, up) * (1.0 - cos(ca2));
			float rn = texture(noise_tex, uq * 2.6 + vec3(seed * 0.021)).r - 0.5;
			float fn = texture(noise_tex, uq * 9.0 + vec3(seed * 0.017)).r - 0.5;
			float e = cyc_b.z / cyc_a.w;
			float xx = x * (1.0 + rn * 0.3);
			float ph = CYC_ARMS * (cyc_b.w * th + CYC_TWIST * log(max(xx, 0.02)) - cyc_b.y);
			float band = smoothstep(-0.25, 0.55, cos(ph) + rn * 1.1 + fn * 0.5);
			// (feeder bands: thinner arms between the great ones, further out)
			float band2 = smoothstep(0.45, 0.9, cos(ph * 2.0 + 1.3) + rn * 1.4 + fn * 0.6) * smoothstep(0.3, 0.55, xx) * 0.6;
			float core = 1.0 - smoothstep(0.2, 0.42, xx);
			float arms = max(band, band2) * (1.0 - smoothstep(0.55, 1.0, xx));
			float eye = 1.0 - smoothstep(e * 0.7, e * 1.2, x * (1.0 + fn * 0.12));
			cyc_in = (1.0 - smoothstep(0.82, 1.12, xx)) * min(1.0, cyc_b.x * 1.6);
			cyc_thick = max(core, arms) * (1.0 - eye);
			cyc_wall = smoothstep(e * 0.9, e * 1.5, x) * (1.0 - smoothstep(e * 1.5, e * 4.5, x)) * smoothstep(0.25, 0.6, cyc_b.x);
			float lk = clamp(weather_k * 1.4, 0.3, 1.0);   // (the low layers its rain's; the high one its thin outflow)
			float cc = smoothstep(0.22, 0.5, cyc_thick + fn * 0.35 * (1.0 - core)) * mix(0.75, 1.0, lk);
			c = mix(c, max(cc, c * 0.12 * (1.0 - eye)), cyc_in);
			c *= 1.0 - eye * smoothstep(0.25, 0.6, cyc_b.x);
			wcov = mix(wcov, cyc_thick, cyc_in);
			wdark = mix(wdark, cyc_thick * (0.7 + 0.3 * cyc_wall), cyc_in);
		}
	}
	float sd = dot(up, sun_dir);
	float lit = smoothstep(-0.2, 0.4, sd);
	// (by the dawn and the dusk: lit gold and rose from below, the sun's last light - under
	// them, as the sun stands where you are; from above, where they are)
	float shell = length(MODEL_MATRIX[0].xyz);   // (its radius: a unit sphere, scaled)
	vec3 eye_at = transpose(mat3(MODEL_MATRIX)) * (CAMERA_POSITION_WORLD - NODE_POSITION_WORLD) / shell;   // (in its own frame, as sun_dir and `up`: its world turns)
	float below = 1.0 - smoothstep(0.98, 1.02, length(eye_at) / max(shell, 1.0));
	float se = mix(sd, dot(normalize(eye_at), sun_dir), below);
	float glow = exp(-pow((se - 0.03) / 0.14, 2.0));
	vec3 dusk = mix(vec3(1.0, 0.46, 0.2), vec3(0.92, 0.36, 0.48), smoothstep(0.1, -0.1, se));
	vec3 col = mix(tint.rgb, dusk, glow) * (0.06 + 0.94 * max(lit, glow * 0.8)) * (0.85 + 0.3 * n);
	// (heavy with rain: grey, the storm's black - from under it; a cyclone from above: its tops white in the sun,
	// shaded blue-grey in the troughs between its bands)
	float dark = wdark * storm_dark * smoothstep(0.3, 1.0, n + 0.3);
	float top_k = cyc_in * (1.0 - below);
	col *= 1.0 - dark * (1.0 - top_k);
	col = mix(col, col * mix(vec3(0.62, 0.68, 0.78), vec3(1.12), smoothstep(0.25, 0.85, cyc_thick + (n - 0.5) * 0.5)) * (1.0 + 0.15 * cyc_wall), top_k);
	ALBEDO = col;
	ALPHA = c * opacity * mix(1.0, 1.08, wcov);
}
