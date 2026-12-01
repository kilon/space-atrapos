// A planet's animal (CosmosCreature): its skin - two colours in its
// species' pattern (0 plain with a paler belly, 1 stripes, 2 spots) from the
// 3D noise in its own space - a soft rim, a flash when it's hit. Its model's
// COLOR marks the parts that aren't skin: r 0 an eye (dark, lit in `eyes`),
// g 0 a mushroom cap (plain c2).
shader_type spatial;

uniform vec4 c1 : source_color = vec4(0.5, 0.4, 0.3, 1.0);
uniform vec4 c2 : source_color = vec4(0.8, 0.7, 0.5, 1.0);
uniform int pattern = 0;
uniform float flash = 0.0;
uniform float glow = 0.0;      // (glowing species: their second colour lit)
uniform vec4 eyes : source_color = vec4(0.25, 0.2, 0.12, 1.0);   // (its eyes' light)
uniform sampler3D noise_tex : filter_linear, repeat_enable;

varying vec3 v_obj;
varying vec3 v_n;
varying vec2 v_mark;

void vertex() {
	v_obj = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - NODE_POSITION_WORLD;
	v_n = NORMAL;
	v_mark = vec2(1.0 - COLOR.r, 1.0 - COLOR.g);
}

void fragment() {
	float n = texture(noise_tex, v_obj * 0.35).r;
	float k;
	if (pattern == 1) {
		k = smoothstep(0.35, 0.65, sin(v_obj.z * 6.0 + n * 6.0) * 0.5 + 0.5);
	} else if (pattern == 2) {
		k = smoothstep(0.58, 0.66, texture(noise_tex, v_obj * 1.1).r);
	} else {
		k = smoothstep(0.1, -0.6, v_n.y) * 0.8;
	}
	vec3 col = mix(c1.rgb, c2.rgb, k) * (0.85 + 0.3 * n);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float eye = step(0.5, v_mark.x);
	float cap = step(0.5, v_mark.y) * (1.0 - eye);
	vec3 skin = col + vec3(rim * 0.12);
	ALBEDO = mix(mix(skin, c2.rgb, cap), vec3(0.0), eye);
	ROUGHNESS = mix(0.8, 0.7, cap);
	EMISSION = vec3(1.0, 0.25, 0.15) * flash + c2.rgb * glow * k * (0.7 + 0.3 * sin(TIME * 2.0 + n * 6.0)) * (1.0 - eye - cap) + eyes.rgb * eye;
}
