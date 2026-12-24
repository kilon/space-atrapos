// An ECurve cage seen in Edit mode: what's under the mouse, what's turned to the camera, its lines and faces to draw -
// scripts/editor/mesh/curve/ct_pick.gd and ct_view.gd, step for step (tests/test_native_cage.gd).
#pragma once
#include "curve.h"

struct Shape {
	List<V3> P, C;              // (the cage's points and controls, in its own space)
	List<int32_t> F, ring_at, ring;   // (the quads; every face's corners, the n-gons after the quads)
	Grow<int32_t> E;            // (every edge once, the smaller point first - in the faces' order)
	Grow<int32_t> E_rec;        // (its record, or -1)
	Grow<int32_t> side;         // (each quad side's record, or -1)
	List<int32_t> kd, at;       // (the records' kinds and controls)
	Grow<V3> W, poly, grid;     // (in the world: the points, the edges' lines, each face's 5 x 5 grids)
	Grow<int32_t> poly_at, grid_at;
	V3 rows[3], org;
	bool placed = false, lined = false, gridded = false;

	void drop();
	// [points, quads, n-gons' corners, their counts, records' points (x, y ...), kinds, controls' starts, controls] -> 1: fine
	int64_t setup(const GDExtensionConstVariantPtr *a);
	void place(const float *t);   // (a Transform3D's rows: 9 numbers, its origin)
	void edges(GDExtensionVariantPtr r);
	void facing(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void hit(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void box(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void fill(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void lines(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);

	V3 world(V3 p) const { return V3((double)(rows[0].dot(p) + org.x), (double)(rows[1].dot(p) + org.y), (double)(rows[2].dot(p) + org.z)); }
	Curve curve(int rec, int a, int b) const;
	void stand();   // (placed, if only where it's made)
	void line_up();
	void grid_of(int f, int n, V3 *out) const;
	void grids_of(int f, int n, V3 *out) const;   // (any face's: an n-gon's one a sub-quad round its centre - ec_ngon.gd)
	int subs(int f) const { return f < F.n / 4 ? 1 : ring_at[f + 1] - ring_at[f]; }
	int faces() const { return ring_at.n - 1; }
	void facing_of(V3 eye, bool flat, V3 axis, uint8_t *out) const;
};
