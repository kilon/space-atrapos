shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled, fog_disabled;
#ifndef GAME_TIME_DECL
#define GAME_TIME_DECL
global uniform float game_time;   // (the world's clock: stops while the game is paused - TIME never does; scripts/core/game_clock.gd)
#endif
// The loot's glowing outline (CosmosLoot: each thing's material_overlay): the thing drawn again, its back faces pushed out
// along their normals a few pixels on the screen (the same width near and far) - only the rim left showing round its
// silhouette - in the colour of its kind (LootItemsLook.glow_of), bright enough to bloom, breathing slowly. Its colour an
// instance uniform: one material for every thing on the ground.

// (a slot of its own: the thing's ECurve material has an instance uniform of its own - lamp_lit, slot 0 - and two on one
// instance in the same slot read each other's)
instance uniform vec4 glow_color : source_color, instance_index(4) = vec4(1.0, 0.8, 0.4, 1.0);
uniform float width_px = 3.0;
uniform float strength = 1.25;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 n = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec2 nd = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float l = length(nd);
	if (l > 1e-5) {
		clip.xy += nd / l * width_px * 2.0 / VIEWPORT_SIZE * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	float pulse = 0.8 + 0.2 * sin(game_time * 2.4);
	ALBEDO = glow_color.rgb * strength * pulse;
}
