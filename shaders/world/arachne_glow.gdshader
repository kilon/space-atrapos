// The clouds behind Arachne lit by the lightning (ArachneLook.glow_material; CosmosArachne): a card of light
// (a QuadMesh, UV 0..1), brightest round where the stroke is (centre), textured as billowing cloud, faded at its
// edges and by the mist with the distance. Its shadow (arachne.gdshader) is drawn over it.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform vec3 col : source_color = vec3(0.62, 0.7, 1.0);
uniform float energy = 1.5;
uniform float fog_m = 2600.0;
instance uniform float flash = 0.0;           // the light now (CosmosArachne's flicker)
instance uniform vec2 centre = vec2(0.5, 0.5); // where the stroke is on the card

varying float v_dist;

void vertex() {
	v_dist = length(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec2 q = (UV - centre) * 2.0;
	float r = length(q);
	float fall = exp(-r * r * 6.0) + 0.35 * exp(-r * 2.2);   // (bright round the stroke; the rest of the web lit dimmer)
	float n = texture(noise_tex, vec3(UV * 2.3, game_time * 0.02)).r * 0.65 + texture(noise_tex, vec3(UV * 5.7 + 0.37, game_time * 0.03)).r * 0.35;
	float c = smoothstep(0.35, 0.75, n);
	vec2 e = abs(UV * 2.0 - 1.0);
	float edge = 1.0 - smoothstep(0.7, 1.0, max(e.x, e.y));
	ALBEDO = col * energy * flash * fall * (0.12 + 1.1 * c) * edge * exp(-v_dist / fog_m * 0.693);
}
