// A surface's morphing levels of detail (scripts/world/models/lod_morph.gd's _Simplifier, step for step: vertices joined
// into a neighbour, the cheapest first by their quadrics, never turning a face over).
#pragma once
#include "gd.h"

struct Simplify {
	void drop() {}
	// [vertices, normals, colours, indices, PackedFloat64Array(step, fewest triangles, most levels, seam cost, border
	// weight, flip, slack, never), stop: Array] -> [keys, tris, custom2, custom3, slide, dies, weld, level 1's indices, ...]
	// ([]: too few to join, or stopped)
	void chain(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
