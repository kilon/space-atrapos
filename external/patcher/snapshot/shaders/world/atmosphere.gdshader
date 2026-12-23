// A planet's atmosphere (CosmosPlanet): a shell drawn from the inside (its
// far side), each pixel working out the stretch of air its view ray crosses -
// from the camera (or where the ray enters the shell) to the ground, the
// first thing in the depth buffer, or out of the shell - in six samples of a
// density thinning with height, each lit by the star (golden, orange, red where
// the light grazes - sunrise, sunset: a glow round the sun, a rosy band opposite). The light it scatters is added; the air's thickness dims what's
// behind (stars hide in a day sky). So: a halo round the planet from space,
// a sky from the ground, haze over distant hills.
shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec4 tint : source_color = vec4(0.45, 0.7, 1.0, 1.0);
uniform float strength = 0.6;
uniform float r_planet = 3000.0;
uniform float r_atmo = 3300.0;

// The air's colour along a ray, the sun `warm` low (0 high, 1 set): the sky's own blue, dimmer and deeper as it falls;
// overhead the blue deepens; low round the sky a band - orange, gold towards the sun, rose opposite it; the sun's glow.
// (by day: deep blue overhead, milky low down where you look through the most air)
vec3 air_col(vec3 blue, float warm, float hz, float mu, float mie) {
	vec3 sunc = mix(vec3(1.0, 0.97, 0.92), vec3(1.0, 0.36, 0.08), warm);
	sunc = mix(sunc, vec3(0.8, 0.18, 0.14), smoothstep(0.75, 1.0, warm));
	vec3 col = mix(blue, vec3(0.14, 0.2, 0.5), warm * 0.85) * mix(1.0, 0.75, warm);
	col = mix(col, sunc * 0.8, warm * hz * (0.25 + 0.75 * smoothstep(-0.4, 0.9, mu)));   // (low towards the sun: orange, gold)
	col = mix(col, vec3(0.78, 0.38, 0.5), warm * hz * smoothstep(0.1, -0.8, mu) * 0.55);  // (low opposite: rose)
	return col + sunc * mie * mix(0.3, 0.45, warm);
}

void fragment() {
	vec3 ro = CAMERA_POSITION_WORLD;
	vec3 c = NODE_POSITION_WORLD;
	vec3 wp = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 rd = normalize(wp - ro);
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;   // (the web's renderer: OpenGL's depth, -1..1 - raw, the ground read as at the eye and the sky came out black)
#endif
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float scene_d = length(vpos.xyz / vpos.w);
	bool down = false;
	bool open_sky = depth <= 0.0;      // (nothing drawn there: the stars)
	if (open_sky) scene_d = 1e9;
	vec3 oc = ro - c;
	float b = dot(oc, rd);
	float cc = dot(oc, oc) - r_atmo * r_atmo;
	float disc = b * b - cc;
	if (disc <= 0.0) discard;
	float sq = sqrt(disc);
	float t0 = max(-b - sq, 0.0);
	float t1 = -b + sq;
	float cp = dot(oc, oc) - r_planet * r_planet;
	float dp = b * b - cp;
	if (dp > 0.0) {
		float tp = -b - sqrt(dp);
		if (tp > 0.0) {
			t1 = min(t1, tp);
			open_sky = false;          // (its sea or its ground there, drawn or not)
			down = true;
		}
	}
	bool beyond = !down && scene_d > t1 * 1.001;   // (the sky, or something past the air: a moon, the sun)
	t1 = min(t1, scene_d);
	if (t1 <= t0) discard;
	float H = r_atmo - r_planet;
	float span = t1 - t0;
	float dens = 0.0;
	vec3 light = vec3(0.0);
	float mu = dot(rd, sun_dir);   // (the view's angle to the sun)
	// (in the air, the sunset's colours are the sun's height where you stand - a small world's
	// sky a few km off is in another hour; from space, each place's own: the ring of dusk)
	float inside = 1.0 - smoothstep(r_planet + H * 0.6, r_atmo, length(oc));
	float warm_eye = 1.0 - smoothstep(-0.06, 0.32, dot(normalize(oc), sun_dir));
	float hz = mix(1.0, 1.0 - smoothstep(-0.05, 0.55, dot(rd, normalize(oc))), inside);   // (1 low round the sky, 0 overhead)
	// (forward scattering: a glow round the sun - Henyey-Greenstein, g 0.72)
	float mie = 0.0218 / pow(1.5184 - 1.44 * mu, 1.5) * mix(1.0, 1.5, inside);
	// (standing in it, its colour's the same all along the ray - warm_eye's: worked out once, the samples only its density
	// and light; from space each place its own)
	vec3 blue = mix(tint.rgb * mix(vec3(1.0), vec3(0.36, 0.58, 0.98), inside * 0.85), mix(tint.rgb, vec3(0.82, 0.9, 1.0), 0.62), pow(hz, 3.2) * inside * 0.7 + (1.0 - inside) * 0.12);
	if (inside >= 1.0) {
		vec3 col = air_col(blue, warm_eye, hz, mu, mie);
		for (int i = 0; i < 6; i++) {
			float k0 = float(i * i) / 36.0;
			float k1 = float((i + 1) * (i + 1)) / 36.0;
			vec3 p = oc + rd * (t0 + span * (k0 + k1) * 0.5);
			float r = length(p);
			float d = exp(-clamp((r - r_planet) / H, 0.0, 1.0) * 3.4) * span * (k1 - k0) / H;
			dens += d;
			light += col * (smoothstep(-0.18, 0.25, dot(p / r, sun_dir)) * d);
		}
	} else {
		for (int i = 0; i < 6; i++) {   // (closer together near you, where the air's thickest)
			float k0 = float(i) / 6.0;
			float k1 = float(i + 1) / 6.0;
			k0 = mix(k0, k0 * k0, inside);
			k1 = mix(k1, k1 * k1, inside);
			float seg = span * (k1 - k0);
			vec3 p = oc + rd * (t0 + span * (k0 + k1) * 0.5);
			float r = length(p);
			float alt = clamp((r - r_planet) / H, 0.0, 1.0);
			float d = exp(-alt * 3.4) * seg / H;
			float sd = dot(p / r, sun_dir);
			float lit = smoothstep(-0.18, 0.25, sd);
			// The light where it lands: the lower the sun, the more air it came through -
			// white at noon, golden, orange, the last of it deep red.
			float warm = mix(1.0 - smoothstep(-0.02, 0.4, sd), warm_eye, inside);
			vec3 col = air_col(blue, warm, hz, mu, mie);
			dens += d;
			light += col * lit * d;
		}
	}
	float ext = 1.0 - exp(-dens * strength * 1.6);
	vec3 sc = light * strength * 1.1;
	sc = sc / (1.0 + sc * 0.6);
	// The sun: through the air a white-hot disc that never dims to paper, a wide soft glare round it, red and gold low down.
	vec3 disc_c = mix(vec3(1.0, 0.96, 0.88), vec3(1.0, 0.42, 0.12), warm_eye * inside);
	float up_k = smoothstep(-0.12, 0.02, dot(normalize(oc), sun_dir)) * inside * clamp(strength * 1.6, 0.0, 1.0);
	float glare = 0.0;
	if (beyond) {
		float o = 1.0 - mu;
		glare = (22.0 * exp(-pow(o * 1500.0, 2.0)) + 1.6 * exp(-o * 700.0) + 0.3 * exp(-o * 90.0) + mix(0.05, 0.14, warm_eye) * exp(-o * 11.0)) * up_k;
	}
	sc += disc_c * glare;
	ALBEDO = sc;
	float a = clamp(ext * 0.85, 0.0, 1.0) * clamp(length(light) / max(dens * length(tint.rgb), 1e-4) + 0.1, 0.0, 1.0);
	// (a bright sky drowns the stars behind it: they come out as it darkens; the sun's own disc burns through)
	float bright = dot(sc, vec3(0.3, 0.59, 0.11));
	if (open_sky) {
		a = max(a, smoothstep(0.004, 0.06, bright) * mix(0.75, 1.0, inside));
	} else if (beyond && mu > 0.985) {
		a *= 0.35;
	} else if (beyond) {   // (a moon by day: pale, behind the sky's light - its lava too)
		a = max(a, 0.72 * inside * smoothstep(0.05, 0.3, bright));
	}
	ALPHA = a;
}
