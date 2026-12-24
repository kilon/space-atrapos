// Morpheas's heavy work on ECurve cages, step for step as its scripts do it (change a formula in both -
// tests/test_native_cage.gd): a mesh's cage made economical (morpheas_exact.gd's economise).
#pragma once
#include "gd.h"

struct Cage {
	void drop() {}
	// [points, faces, face materials, point flags, edge records' points (x, y ...), their flags, tolerance, a corner's cosine]
	// -> [alive (a byte a face, the merged ones after), the merged faces (6 numbers each: a1 a0 b0 b1, from A, from B), what
	// happens to the edge records in turn (what: 0 taken out / 1 a Bezier, from, to), the Beziers' handles (2 each),
	// (loops, the farthest a dropped point lies)] - []: a face's point that isn't there
	void economise(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	// Curved edges' points by arc length (ec_mesher.gd's edge_samples) -> [positions (n + 1 an edge), tangents, lengths]
	void samples(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
