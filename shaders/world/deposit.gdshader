// Mineral deposits on the planets (CosmosDeposits): one material for them all,
// each instance its own mineral - `tint`, how metallic, how glassy, a faint
// inner glow (instance uniforms: no material per mineral). Ore boulders are
// rock grained by the 3D noise with the metal in veins through it; crystals
// (v_crystal from the mesh's colour: red = 1) are clear-ish and glossy.
shader_type spatial;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
instance uniform vec4 tint : source_color = vec4(0.6, 0.4, 0.3, 1.0);
instance uniform float metal = 0.0;
instance uniform float glow = 0.0;
instance uniform float heat = 0.0;     // (being cut: it glows hot where the beam is)

varying vec3 v_obj;
varying float v_crystal;

void vertex() {
	v_obj = VERTEX;
	v_crystal = COLOR.r;
}

float fine(vec3 p) {   // (the rock's grain and its cracks: 0 .. 1, a height)
	float a = texture(noise_tex, p * 1.3).r;
	float b = texture(noise_tex, p * 4.7 + vec3(0.37)).r;
	float crack = smoothstep(0.0, 0.05, abs(texture(noise_tex, p * 0.8 + vec3(1.7)).r - 0.5));
	return (a * 0.55 + b * 0.45) * mix(0.45, 1.0, crack);
}

void fragment() {
	float n = texture(noise_tex, v_obj * 0.55).r * 0.6 + texture(noise_tex, v_obj * 2.1).r * 0.4;
	vec3 fn = normalize(cross(dFdy(v_obj), dFdx(v_obj)));   // (the face's own way, in the deposit's space)
	float px = length(fwidth(v_obj));                        // (how much of it a pixel covers: fine detail fades with distance)
	float near = 1.0 - smoothstep(0.012, 0.05, px);
	vec3 col;
	float rough;
	float met;
	if (v_crystal > 0.5) {
		NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));   // (flat faces, hard edges: a crystal's)
		if (dot(NORMAL, VIEW) < 0.0) {
			NORMAL = -NORMAL;
		}
		vec3 eye = normalize((inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - v_obj);
		float rim = pow(clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
		// (what's inside, seen through the face: veils and fractures at three depths, sliding as you move)
		vec3 bent = normalize(mix(-eye, -fn, 0.45));
		float veil = 0.0;
		for (int i = 1; i <= 3; i++) {
			vec3 q = v_obj + bent * float(i) * 0.075;
			float s = texture(noise_tex, q * vec3(1.6, 0.7, 1.6) + float(i) * 0.31).r;
			float cloud = smoothstep(0.5, 0.66, texture(noise_tex, q * 0.9 + float(i) * 0.57).r);   // (here and there, not everywhere)
			veil += smoothstep(0.09, 0.0, abs(s - 0.52)) * cloud * (1.0 - 0.22 * float(i));
		}
		float facet = 0.5 + 0.5 * sin(dot(fn, vec3(7.1, 3.7, 5.3)) * 3.0);   // (each face its own depth of colour)
		float grown = 0.5 + 0.5 * sin(v_obj.y * 160.0 + n * 9.0);             // (fine growth lines across it)
		float foot = smoothstep(0.02, 0.6, v_obj.y);                          // (cloudy and dark at its root, clear at its tip)
		float glass = (1.0 - metal) * smoothstep(0.02, 0.5, dot(tint.rgb, vec3(0.333)));   // (a dark or metal one: nothing seen inside)
		col = tint.rgb * mix(0.34, 1.0, foot) * mix(0.66, 1.12, facet) * (0.86 + 0.28 * n);
		col = mix(col, mix(tint.rgb, vec3(1.0), 0.6), clamp(veil * 0.55 * glass + rim * 0.4 * glass, 0.0, 0.8));
		rough = mix(0.09, 0.2, n) + 0.05 * grown * near + (1.0 - foot) * 0.18;
		met = metal * 0.92;
		EMISSION = tint.rgb * (glow * (0.35 + 0.9 * veil + 1.2 * rim) + glass * 0.05 * foot);
		SPECULAR = 0.65;
	} else {
		// (an ore boulder: split rock, layered, the metal in seams through it - raised a little, and bright where it's worn)
		float bed = texture(noise_tex, vec3(v_obj.x * 0.3, v_obj.y * 2.4 + v_obj.x * 0.5, v_obj.z * 0.3)).r;
		float h = fine(v_obj);
		vec3 rock = mix(vec3(0.13, 0.12, 0.115), vec3(0.36, 0.33, 0.3), smoothstep(0.3, 0.7, bed * 0.6 + n * 0.4)) * mix(0.55, 1.15, h);
		float seam = abs(texture(noise_tex, v_obj * 0.62 + vec3(3.1)).r - 0.52);
		float vein = smoothstep(0.034, 0.012, seam + (h - 0.5) * 0.02) ;
		float stain = smoothstep(0.13, 0.02, seam) * (0.35 + 0.65 * n);   // (the rock coloured beside it)
		float grit = smoothstep(0.71, 0.78, texture(noise_tex, v_obj * 6.3 + vec3(0.9)).r) * near;   // (specks of it all through)
		col = mix(mix(rock, rock * mix(vec3(1.0), tint.rgb * 2.0, 0.6), stain), tint.rgb * mix(0.75, 1.15, h), max(vein, grit * 0.7));
		rough = mix(mix(0.92, 0.72, h), mix(0.5, 0.26, h), vein);
		met = metal * vein;
		EMISSION = tint.rgb * glow * vein * 2.0;
		AO = mix(0.55, 1.0, h) * mix(0.5, 1.0, smoothstep(-0.05, 0.25, v_obj.y));
		AO_LIGHT_AFFECT = 0.5;
		// (its grain as relief: the height's slope, taken in the deposit's own space)
		if (near > 0.01) {
			const float ST = 0.012;
			vec3 slope = vec3(fine(v_obj + vec3(ST, 0, 0)), fine(v_obj + vec3(0, ST, 0)), fine(v_obj + vec3(0, 0, ST))) - h;
			vec3 vs = (VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * slope, 0.0)).xyz * 2.6;
			NORMAL = normalize(NORMAL - (vs - NORMAL * dot(vs, NORMAL)) * near * mix(1.0, 0.35, vein));
		}
		SPECULAR = 0.45;
	}
	// (where it's being cut it glows hot: the low parts, near the ground, most)
	EMISSION += vec3(1.0, 0.42, 0.12) * heat * 0.5 * (0.4 + 0.6 * n);
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = met;
}
