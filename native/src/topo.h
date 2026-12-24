// Who's next to whom: an ECurve cage's edges, faces and points (scripts/world/ecurve/ec_object.gd's adj and the first part of its
// validate) and a mesh object's in Edit mode (scripts/editor/mesh/edit_mesh.gd's derive), step for step (tests/test_native_topo.gd).
#pragma once
#include "curve.h"

struct Topo {
	void drop() {}
	// [quads, how many points, n-gons' corners, their counts] -> [{edge: faces}, a point's faces, a point's neighbours]
	void adj(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	// [points, quads, n-gons' corners, their counts, the shortest edge] -> 1: every face right (else the script says what isn't)
	int64_t sound(const GDExtensionConstVariantPtr *a);
	// [points, each surface's vertices' points, its indices, its triangles' faces] -> derive's lists, in its order
	void derive(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
