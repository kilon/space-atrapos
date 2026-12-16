// The ECurve shader's vertex and fragment (ec_material.gdshader: opaque; ec_glass.gdshader: EC_GLASS defined).
// The mesher's vertices (design §2.2): UV metres along the face, UV2 the face's 0..1, COLOR the face's aux colour,
// CUSTOM0 (material number = the table's row, level, face index, 0).
// Vertex motion by the material's flags: sway (banners: the palette's `sway` metres at the cloth's foot - UV2.y 0 at
// the top), wind (leaves: a few centimetres, their own phase).
#include "res://shaders/world/ecurve/ec_layers.gdshaderinc"

varying flat int v_row;
varying vec3 v_obj;
varying vec3 v_nrm;
varying vec4 v_aux;

void vertex() {
	v_row = int(CUSTOM0.x + 0.5);
#ifdef EC_REST
	v_obj = CUSTOM1.xyz;   // (a skinned mesh: where the vertex is at rest - ec_material_rest.gdshader)
	v_nrm = CUSTOM2.xyz;
#else
	v_obj = VERTEX;
	v_nrm = NORMAL;
#endif
	v_aux = COLOR;
	int fl = ec_flags(v_row);
	if ((fl & 1) != 0 && sway > 0.0) {
		float w = UV2.y * UV2.y;
		VERTEX += NORMAL * sin(game_time * 0.9 + VERTEX.x * 0.031 + VERTEX.z * 0.027 + UV.x * 1.3) * w * sway;
	}
	if ((fl & 32) != 0) {   // (a town lamp's flame - its corners' COLOR.g how far up, .b its height: swaying, sunk by day)
		float up = COLOR.g;
		float h = COLOR.b;
		float ph = VERTEX.x * 1.7 + VERTEX.z * 2.3;
		float sw = up * up * h * 0.16 * lamp_lit;
		VERTEX.x += sin(game_time * 5.3 + ph + up * 2.0) * sw;
		VERTEX.z += cos(game_time * 4.1 + ph * 1.3 + up * 1.6) * sw;
		VERTEX.y += up * h * (0.1 * sin(game_time * 9.0 + ph * 2.0) * lamp_lit - (1.0 - lamp_lit));
	}
	if ((fl & 16) != 0 && lamp_lit < 0.02) {
		VERTEX = vec3(0.0);   // (a lit window's lamplight by day: folded to a point - the room seen through it)
	}
	if ((fl & 2) != 0) {
		float ph = VERTEX.x * 0.7 + VERTEX.z * 0.53 + VERTEX.y * 0.31;
		VERTEX += vec3(sin(game_time * 1.7 + ph), 0.0, cos(game_time * 1.3 + ph * 1.2)) * 0.03 * clamp(VERTEX.y * 0.5, 0.0, 1.0);
	}
}

void fragment() {
	vec3 fw = fwidth(v_obj);
	float px = max(max(fw.x, fw.y), fw.z);   // (metres a pixel: the patterns' edges, the noise's fade)
	vec2 fw2 = fwidth(UV2);
	float px2 = max(fw2.x, fw2.y);
	EcSurface s = ec_surface(v_row, v_obj, normalize(v_nrm), UV, UV2, v_aux, px, px2);
	NORMAL = ec_bump(NORMAL, VERTEX, s.height);
	ALBEDO = s.albedo;
	ROUGHNESS = clamp(s.rough, 0.02, 1.0);
	METALLIC = clamp(s.metal, 0.0, 1.0) * (1.0 - inside * 0.6);
	EMISSION = s.emission;
#ifdef EC_GLASS
	ALPHA = clamp(s.alpha, 0.0, 1.0);
#endif
}
