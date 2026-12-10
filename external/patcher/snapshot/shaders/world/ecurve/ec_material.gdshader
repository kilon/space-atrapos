// ECurve objects' one shader (design §5.3): each face's material a row of the table texture (ec_layers.gdshaderinc),
// the palette these uniforms (ec_materials.palette_mat: an empire a material). The see-through family: ec_glass.gdshader.
shader_type spatial;
render_mode cull_back;
#include "res://shaders/world/ecurve/ec_body.gdshaderinc"
