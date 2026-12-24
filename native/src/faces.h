// Faces gathered for one mesh - scripts/world/models/empire_kit.gd's Mesher and ship_kit.gd's loft - and a fuselage's skin
// asked where it is (ship_kit.gd's Hull), step for step (change a formula in both - tests/test_native_faces.gd).
#pragma once
#include "curve.h"

struct Corner { V3 p, n; V4 c; V2 u; };

struct Faces {
	Grow<Corner> C;
	Grow<int32_t> I;            // (after index(): the corners' numbers)
	Corner now = {};            // (SurfaceTool's way, a corner at a time: what the next one has)
	bool indexed = false;

	void drop() { C.free(); I.free(); }
	int tri(V3 a, V3 b, V3 c, V4 col, V3 inner, V2 ua, V2 ub, V2 uc);
	int tri_n(V3 a, V3 b, V3 c, V3 na, V3 nb, V3 nc, V4 col, V2 ua, V2 ub, V2 uc);
	int quad(V3 a, V3 b, V3 c, V3 d, V4 col, V3 inner);
	int quad_n(V3 a, V3 b, V3 c, V3 d, V3 na, V3 nb, V3 nc, V3 nd, V4 col);
	int plate(V3 a, V3 b, V3 c, V3 d, double h, V4 col, V3 inner);
	int box(V3 size, const float *xf, V4 col);
	int panel(V3 mid, V3 right, V3 down, V4 col, V3 facing);
	int disc(V3 mid, V3 normal, V3 up, double r, V4 col, int64_t seg);
	int cyl(V3 a, V3 b, double ra, double rb, V4 col, int64_t seg, bool caps, double phase);
	// [keys, a zone a span, the first end closed, the last, seg, g, tone] -> triangles
	int64_t loft(const GDExtensionConstVariantPtr *a);
	// ship_armour.gd's shell: [the rings' points one after another, how many a ring, a zone a side a stretch, the sides never
	// seen, the first end closed, the last, the ends' zone, groove, depth, tone] -> triangles
	int64_t shell(const GDExtensionConstVariantPtr *a);
	// [points, normals, colours, uvs, transform, 0: normals turned by its basis / 1: by its inverse transposed, made one long] -> triangles
	int64_t copy(const GDExtensionConstVariantPtr *a);
	void add(V3 p) { now.p = p; C.add(now); }
	void index();
	void arrays(GDExtensionVariantPtr r);   // (as SurfaceTool.commit_to_arrays gives them)
};

struct Skin {
	Grow<double> S;             // (a station: z, hw, top, bot, mid, et, eb)
	void drop() { S.free(); }
	int64_t count() const { return S.n / 7; }
	void setup(GDExtensionConstVariantPtr v);
	void sec(double z, double *o) const;
	static V3 at(const double *s, double t);
	V3 pt(double z, double t) const { double s[7]; sec(z, s); return at(s, t); }
	V3 nrm(double z, double t) const;
	double hw_at(double z, double y) const;
	double t_at(double z, double y) const;
};
