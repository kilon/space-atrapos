// The trees' shadows' casters (CosmosPlanet._nf_setup: drawn into the sun's shadow maps only) - the trees' own
// vertices (flora.gdshaderinc: their parts, their sway), but of their looks only the leaf cards' outline: the whole
// tree shader there was a quarter of a forest's frame. A crown's clumps cast whole.
shader_type spatial;
render_mode cull_disabled, unshaded;

#define LEAF_CARDS
#define CAST_ONLY
const float CAST_CARDS = 0.6;      // the share of a crown's leaf cards in its shadow
#include "res://shaders/world/flora.gdshaderinc"
