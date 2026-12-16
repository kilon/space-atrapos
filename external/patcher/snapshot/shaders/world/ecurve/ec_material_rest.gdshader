// ECurve objects on a skeleton (the dinosaurs - DinoKit): ec_material.gdshader's body, its patterns laid out in the
// mesh's REST shape (CUSTOM1 the rest position, CUSTOM2 the rest normal) - a skinned vertex reaches the shader already
// moved, and scales placed by where it is now would swim over the skin as it bends.
shader_type spatial;
render_mode cull_back;
#define EC_REST
#include "res://shaders/world/ecurve/ec_body.gdshaderinc"
