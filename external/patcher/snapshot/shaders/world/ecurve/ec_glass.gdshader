// ECurve objects' see-through family (glass, canopies): ec_material.gdshader's body with the material's alpha.
shader_type spatial;
render_mode cull_back, blend_mix, depth_draw_opaque;
#define EC_GLASS
#include "res://shaders/world/ecurve/ec_body.gdshaderinc"
