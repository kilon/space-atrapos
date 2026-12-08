shader_type spatial;
// The ships' canopies and bridges' glass (EmpireKit.canopy): tinted glass that reads against black space - more
// opaque and a cool glow at grazing angles (a fresnel rim: its curve always seen), a faint sheen on its upward
// faces (the sky in it), a hard sun glint (clear coat). Its back faces aren't drawn: from inside, the view clear.
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.16, 0.24, 0.3);
uniform vec3 rim_color : source_color = vec3(0.4, 0.62, 0.8);
uniform float rim_glow = 0.45;
uniform float sheen = 0.07;

varying vec3 v_n;

void vertex() {
	v_n = NORMAL;   // (the model's own up: the sky's sheen on the glass's top, however the ship lies)
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = tint;
	METALLIC = 0.55;
	ROUGHNESS = 0.05;
	SPECULAR = 0.9;
	CLEARCOAT = 1.0;
	CLEARCOAT_ROUGHNESS = 0.03;
	ALPHA = mix(0.45, 0.94, f);
	EMISSION = rim_color * (f * rim_glow + sheen * smoothstep(0.15, 0.95, normalize(v_n).y));
}
