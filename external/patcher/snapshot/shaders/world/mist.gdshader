// Mist lying in the low places (WeatherAir: a fog volume that goes with you): thick near the ground and in the hollows,
// torn into slow drifting banks, let go softly at the volume's sides. Heights and banks are the world's own (`to_world`:
// the volume's frame to the planet's), so it stays where it lies as you walk through it.
shader_type fog;

uniform float density = 0.0;
uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform mat4 to_world;
uniform float r_low = 1000.0;        // the ground's radius about you
uniform vec3 glow : source_color = vec3(0.0);
uniform float drift = 0.0;

void fog() {
	vec3 q = (UVW - 0.5) * SIZE;
	vec3 p = (to_world * vec4(q, 1.0)).xyz;
	float h = length(p) - r_low;
	float n = texture(noise_tex, p / 61.0 + vec3(drift, 0.0, drift * 0.6)).r * 0.65 + texture(noise_tex, p / 19.0 - vec3(drift * 1.7)).r * 0.35;
	float top = 1.0 + 4.5 * n;
	float side = 1.0 - smoothstep(0.36, 0.5, length(UVW.xz - 0.5));
	float d = exp(-max(h - top, 0.0) * 0.55) * smoothstep(0.24, 0.62, n + 0.12) * side;
	DENSITY = density * d;
	ALBEDO = vec3(0.60, 0.63, 0.68);
	EMISSION = glow * d;
}
