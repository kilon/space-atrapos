// The lit displays (EmpireKit.SCREEN): pictures of one sheet (assets/textures/screens.png, made by tools/screen_sheet.gd - red
// its lines, green its bright marks, blue a moving bar's height), brought to life here: bars rising and falling, a sweep over
// the star map and the radar, a band of light passing down, fine scan lines close to.
uniform sampler2D screens : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;

// Picture `k` on the sheet (4096 x 2560): its corner and size. In EmpireKit.SCR's order.
vec4 screen_rect(int k) {
	if (k == 12) return vec4(0.0, 1992.0, 2048.0, 568.0);
	if (k == 13) return vec4(2048.0, 1992.0, 1480.0, 568.0);
	if (k == 14) return vec4(3528.0, 1992.0, 568.0, 568.0);
	int i = k == 15 ? 0 : k;
	return vec4(float(i % 4) * 1024.0, float(i / 4) * 664.0, 1024.0, 664.0);
}

// The display's light at `uv`; `pick` 0..1: which one (EmpireKit.scr), `t` the world's clock.
vec3 screen_light(vec2 uv, float pick, float t) {
	int k = int(pick * 15.0 + 0.5);
	// (read the right way round whichever way its face was laid out)
	float turned = dFdx(uv.x) * dFdy(uv.y) - dFdx(uv.y) * dFdy(uv.x);
	if (turned < 0.0) {
		uv.x = 1.0 - uv.x;
	}
	vec4 r = screen_rect(k);
	vec3 s = texture(screens, (r.xy + clamp(uv, 0.003, 0.997) * r.zw) / vec2(4096.0, 2560.0)).rgb;
	float ph = float(k) * 1.7;
	float high = s.b / max(s.r, 0.02);
	float level = 0.5 + 0.2 * sin(uv.x * 23.0 + t * 0.9 + ph) + 0.16 * sin(uv.x * 57.0 - t * 1.7) + 0.1 * sin(uv.x * 131.0 + t * 2.6);
	float moving = smoothstep(0.02, 0.05, s.b);
	float line = pow(s.r, 2.1) * mix(1.0, mix(1.0, 0.1, smoothstep(-0.02, 0.02, high - level)), moving);
	float mark = s.g;
	if (k == 11 || k == 14) {
		vec2 q = (uv - vec2(0.5, k == 11 ? 0.563 : 0.5)) * (k == 11 ? vec2(1.0, 1.25) : vec2(1.0));
		float a = fract((atan(q.y, q.x) - t * 0.8) / 6.2831853);
		float beam = pow(a, 9.0) * (k == 14 ? step(length(q), 0.44) : step(0.21, uv.y) * step(uv.y, 0.92) * step(0.05, uv.x) * step(uv.x, 0.95));
		line = line * (0.8 + 0.9 * beam) + beam * 0.1;
		mark *= 0.75 + 0.6 * beam;
	}
	float band = fract(t * 0.16 + ph * 0.13) * 1.6 - 0.3;   // (the band of light passing down)
	float pass = exp(-pow((uv.y - band) * 9.0, 2.0));
	float px = fwidth(uv.y) * 220.0;
	float scan = mix(0.82 + 0.18 * cos(uv.y * 220.0 * 6.2831853), 0.9, smoothstep(0.15, 0.5, px));
	vec2 e = min(uv, 1.0 - uv);
	float back = 0.004 + 0.008 * smoothstep(0.0, 0.35, min(e.x, e.y)) + 0.006 * pass;
	vec3 orange = vec3(1.0, 0.22, 0.015);
	vec3 pale = vec3(1.0, 0.68, 0.36);
	return (orange * (line * 1.35 * (1.0 + 0.3 * pass) + back) + pale * mark * 1.05) * scan;
}
