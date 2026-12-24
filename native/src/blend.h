// Skins that run into each other (scripts/world/looks/skin_blend.gd's run, refine and facing) and arrays cut into pieces
// (morpheas_adapters.gd's split_by_vertex, creature_ec.gd's split), step for step - tests/test_native_blend.gd.
#pragma once
#include "curve.h"

struct Blend {
	void drop() {}
	// [[points, normals, reach, colours (or none)] a part...] -> a part: nil, or [points, normals, colours, how near a join, buried]
	void run(GDExtensionConstVariantPtr a, GDExtensionVariantPtr r);
	// [[points, normals, reach, triangles]...], times, FINE -> a part: [each new point's two ends, triangles]
	void refine(GDExtensionConstVariantPtr a, int times, double fine, GDExtensionVariantPtr r);
	// [[points, normals, buried]...], reach -> a part: which way it faces
	void facing(GDExtensionConstVariantPtr a, double reach, GDExtensionVariantPtr r);
	// arrays, each vertex's piece, how many, the empty ones whole -> [arrays...]
	void split(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
