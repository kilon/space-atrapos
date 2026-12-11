// The sea's plants and corals (CosmosUnderwater): vertex colours; kelp and
// sea grass bending with the current and swaying in the swell - more the
// higher up the plant (UV.y: the vertex's height, 0 at its foot, 1 at its
// tip; UV2.x the plant's height), by how supple that part is (UV.x: 1 a
// blade, 0 a coral's stone) - each plant in its own rhythm (its place).
shader_type spatial;
render_mode cull_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

global uniform float amb_flora_t;   // (the ambient motion clips - ambient_clips.gd: the sway's clock shift and size multiplier; 0 / 1 = as ever)
global uniform float amb_flora_amp;
uniform vec3 current = vec3(1.0, 0.0, 0.0);   // world: the flow's way and strength
uniform float swell = 1.0;
uniform vec3 fill = vec3(0.0);                // the water's own light, all round (scattered: the shade's not black)

void vertex() {
	float flex = UV.x;
	float f = clamp(UV.y, 0.0, 1.0);
	float h = UV2.x;
	if (flex > 0.0) {
		float ph = fract(sin(floor(length(MODEL_MATRIX[0].xyz) * 64.0 + 0.5) * 1.433 + h * 13.1) * 43758.5) * 37.0;   // (its own phase - not from where it is: the world turns with its planet)
		mat3 m = mat3(MODEL_MATRIX);
		float s2 = max(dot(m[0], m[0]), 1e-4);
		vec3 cur = (transpose(m) * current) / s2;   // (the current in the plant's own space)
		cur.y = 0.0;
		float amp = flex * h * pow(f, 1.5) * 0.16 * amb_flora_amp;
		float gt = game_time + amb_flora_t;
		vec3 sway = cur * (0.7 + 0.3 * sin(gt * 0.45 + ph + f * 2.0))
			+ vec3(sin(gt * 0.8 + ph + f * 2.6), 0.0, cos(gt * 0.63 + ph * 1.3 + f * 2.1)) * 0.45 * swell;
		VERTEX += sway * amp;
		VERTEX.y -= dot(sway, sway) * amp * amp * 0.35 / max(h, 0.2);   // (a bent stalk is a little lower)
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.55, 0.85, UV.x);
	SPECULAR = 0.35;
	BACKLIGHT = COLOR.rgb * 0.35 * UV.x;   // (thin blades: lit through)
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
		ALBEDO *= 0.7;   // (a sponge's inside, a blade's underside)
	}
	EMISSION = ALBEDO * fill;
}
