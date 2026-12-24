// Arachne (ArachneLook; CosmosArachne shows her): her body, her web, the ships caught in it, the dark silk round your
// ship - 3D meshes lit by the lightning's strokes behind them: black against the lit cloud, the light running round
// their edges (a rim from behind, key_dir), a little on their fronts, a glint on her shell; her eyes glowing red.
// COLOR is a part's albedo (a: gloss); UV.x 1 on a thread (widened so a far one still shows: min_px), UV.y 1 on an
// eye, UV2 an eye's own -1..1 (its glow's middle). `shadow`: how much shows now (the light); `eyes`: her eyes (over 1:
// a glare).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_always, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform float min_px = 0.0016;      // a thread never thinner than this x its distance (a pixel or so at 1080p)
uniform float fog_m = 1800.0;       // m: the mist halves it about this far
uniform vec3 key_dir = vec3(0.0, 0.5, -1.0);   // (world) towards the strokes' light - behind her, mostly
uniform vec3 key_col : source_color = vec3(0.86, 0.9, 1.0);
uniform vec3 mist : source_color = vec3(0.05, 0.055, 0.08);
uniform vec3 eye_col : source_color = vec3(1.0, 0.0, 0.0);
uniform float eye_energy = 2.2;     // (over 1: the bloom makes them glow)
instance uniform float shadow = 0.0;   // how much of her shows (the light behind her)
instance uniform float eyes = 0.0;     // ... of her eyes
instance uniform vec4 web_move = vec4(0.0);   // the web's own motion (the Animation editor's "arachne_web" clip; 0 - still): x how much the silk sways, y the tremble running out from her, z its clock
instance uniform vec2 web_at = vec2(0.0);     // (where she is on the web - the tremble's source)

varying float v_dist;
varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	if (web_move.x != 0.0 || web_move.y != 0.0) {
		vec2 p = VERTEX.xy;
		float r = length(p) / 6.0;   // (the web's radius is 6 units: the more the further out)
		float ph = web_move.z;
		VERTEX.xy += vec2(sin(ph * 0.7 + p.y * 0.9), cos(ph * 0.6 + p.x * 0.8)) * web_move.x * 0.04 * r * 6.0;
		VERTEX.z += sin(ph * 0.9 + p.x * 0.5 + p.y * 0.3) * web_move.x * 0.05 * r * 6.0;
		float d = length(p - web_at);
		VERTEX.z += web_move.y * 0.06 * sin(d * 5.0 - ph * 18.0) * exp(-d * 0.45);
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float d = length(CAMERA_POSITION_WORLD - w);
	float s = max(length(MODEL_MATRIX[0].xyz), 0.001);
	VERTEX += NORMAL * UV.x * d * min_px / s * 0.5;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_dist = d;
}

void fragment() {
	vec3 vert_c = clamp(COLOR.rgb, vec3(0.0), vec3(1.0));   // (at a thin face's edge the anti-aliasing reads it past its ends - far over 1 or under 0: a flash in the glow)
	float fogk = exp(-v_dist / fog_m * 0.693);
	vec3 n = normalize(v_n);
	vec3 v = normalize(CAMERA_POSITION_WORLD - v_world);
	vec3 l = normalize(key_dir);
	float ndv = max(dot(n, v), 0.0);
	float rim = pow(1.0 - ndv, 3.0) * (0.35 + 0.65 * max(dot(-v, l), 0.0) + 0.4 * max(dot(n, l), 0.0));
	float key = max(dot(n, l), 0.0);
	float fill = ndv * 0.06;   // (a little from your side: their fronts not quite black)
	float gloss = COLOR.a;
	float spec = pow(max(dot(reflect(-l, n), v), 0.0), mix(8.0, 48.0, gloss)) * gloss;
	float thin = UV.x > 0.5 ? 0.35 : 1.0;   // (a thread: all edge - its rim kept faint)
	vec3 lit = vert_c * (key * 0.4 + fill + 0.015) * key_col + key_col * (rim * (0.1 + gloss * 0.18) * thin + spec * 0.45);
	vec3 col = lit * shadow;
	col = mix(mist * shadow, col, mix(0.35, 1.0, fogk));
	float wisp = texture(noise_tex, v_world * 0.004 + vec3(0.0, game_time * 0.01, 0.0)).r;   // (cloud drifting in front)
	float a = shadow * mix(0.6, 1.0, fogk) * mix(0.9, 1.0, smoothstep(0.3, 0.7, wisp));
	if (UV.y > 0.5) {
		float r = length(UV2);
		float glare = max(eyes - 1.0, 0.0);   // (over 1: she's staring at you - brighter)
		float e = min(eyes, 1.0) * mix(0.55, 1.0, fogk);
		col = mix(col, eye_col * eye_energy * (1.0 + glare * 0.7) * (0.45 + 0.55 * (1.0 - smoothstep(0.0, 0.8, r))), clamp(e * 1.5, 0.0, 1.0));
		a = max(a, e);
	}
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
