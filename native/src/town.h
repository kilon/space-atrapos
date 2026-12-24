// A town's faces, added to its builder's own lists (scripts/world/life/cosmos_town.gd's Builder), and the plants' pictures
// (scripts/world/life/flora_lods.gd): step for step as the scripts have them (tests/test_native_ways.gd).
#pragma once
#include "curve.h"
#include "ways.h"

struct Town {
	void drop() {}
	// (l: the builder's points, normals, colours, indices - its own arrays, grown in place)
	void quad(const GDExtensionConstVariantPtr *l, V3 a, V3 b, V3 c, V3 d, V3 n, V4 col);
	void quad_n(const GDExtensionConstVariantPtr *l, const V3 *p, const V3 *n, V4 col);
	void box(const GDExtensionConstVariantPtr *l, V3 mn, V3 mx, V4 col, int64_t skip);
	void ring(const GDExtensionConstVariantPtr *l, V3 at, V2 p0, V2 p1, V2 n0, V2 n1, int64_t segs, V4 col);
	void slits(GDExtensionConstVariantPtr solids, V3 a, V3 b, V3 n, GDExtensionVariantPtr r);
	void repaint(const GDExtensionConstVariantPtr *a);
};

struct Pictures {
	void drop() {}
	void row(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void compact(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
