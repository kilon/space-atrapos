// The further trees' shadows' casters (CosmosPlanet._nf_setup, from NF_CAST_FINE_M): leaf_cast.gdshader without the leaf
// cards - trunk, limbs and the crown's clumps, whole: no fragment stage, nothing cut out.
shader_type spatial;
render_mode cull_disabled, unshaded;

#define LEAF_CARDS
#define CAST_ONLY
#define CAST_SOLID
#include "res://shaders/world/flora.gdshaderinc"
