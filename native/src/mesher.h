// An ECurve object's mesh (scripts/world/ecurve/ec_mesher.gd's mesh_object: its edge table, patches, cross slopes, normals,
// surfaces and detail levels), step for step: change a formula in both (tests/test_native_mesher.gd).
#pragma once
#include "gd.h"

struct Mesher {
	struct Edge { int32_t x, y, users, f0, s0, f1, s1, flags, at; };   // (at: where its samples begin, -1: a plain line)
	List<int32_t> fc, side, slot;   // (side: each face side's edge; slot: the edges by their two points, hashed)
	List<Edge> edges;
	int ne = 0, nf = 0, np = 0, mask = 0;

	void prepare(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void mesh(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void drop() { fc.drop(); side.drop(); slot.drop(); edges.drop(); }

private:
	int find(int x, int y) const;
};
