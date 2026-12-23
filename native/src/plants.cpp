#include "plants.h"

extern "C" {
double atan2(double, double);
#ifndef _WIN32
float sinf(float);
float cosf(float);
#endif
}
#ifdef _WIN32
static inline float sinf(float x) { return (float)sin((double)x); }
static inline float cosf(float x) { return (float)cos((double)x); }
#endif

static constexpr double PI_ = 3.14159265358979323846, TAU_ = 6.28318530717958647692;
static constexpr int REC = 15;   // (flora_lods.gd's: floats a plant's record)
static constexpr double D0 = 120.0;

// A list that grows.
template <class T>
struct Grow {
	T *p = nullptr;
	int n = 0, room = 0;
	T *add(int k) {
		if (n + k > room) {
			int want = room ? room * 2 : 64;
			while (want < n + k) want *= 2;
			T *q = (T *)gd::mem_alloc(sizeof(T) * (size_t)want);
			if (n) __builtin_memcpy(q, p, sizeof(T) * (size_t)n);
			if (p) gd::mem_free(p);
			p = q;
			room = want;
		}
		n += k;
		return p + n - k;
	}
	void drop() { if (p) gd::mem_free(p); p = nullptr; n = room = 0; }
};

static void give(GDExtensionVariantPtr r, const Grow<float> &b) {
	float *f = (float *)gd::make_packed(r, T_F32, b.n);
	if (b.n) __builtin_memcpy(f, b.p, sizeof(float) * (size_t)b.n);
}

// Godot's RandomNumberGenerator (PCG32).
struct Rng {
	uint64_t state = 0;
	static constexpr uint64_t INC = (1442695040888963407ull << 1) | 1;
	uint32_t next() {
		uint64_t old = state;
		state = old * 6364136223846793005ull + INC;
		uint32_t x = (uint32_t)(((old >> 18) ^ old) >> 27), rot = (uint32_t)(old >> 59);
		return (x >> rot) | (x << ((32 - rot) & 31));
	}
	explicit Rng(uint64_t seed) { next(); state += seed; next(); }
	float f() {
		uint32_t e = next();
		if (e == 0) return 0.0f;
		float m = (float)(next() | 0x80000001u);
		int k = -32 - __builtin_clz(e);
		while (k < -60) { m *= 0x1p-60f; k += 60; }
		union { uint32_t i; float f; } s = { (uint32_t)(127 + k) << 23 };
		return m * s.f;
	}
	float in(float a, float b) { return f() * (b - a) + a; }
};

// The ground patch's own height at (a, b): its two triangles a cell.
struct OnPatch {
	const float *hs;
	double a0, b0, step;
	int patch, G;
	double at(double a, double b, double *dx, double *dy) const {
		double fx = clampd((a - a0) / step, 0.0, patch - 0.001), fy = clampd((b - b0) / step, 0.0, patch - 0.001);
		int gx = (int)fx, gy = (int)fy;
		fx -= gx;
		fy -= gy;
		const float *q = hs + (gy + 1) * G + gx + 1;
		double h00 = q[0], h10 = q[1], h01 = q[G], h11 = q[G + 1];
		if (fx > fy) {
			if (dx) { *dx = h10 - h00; *dy = h11 - h10; }
			return h00 + fx * (h10 - h00) + fy * (h11 - h10);
		}
		if (dx) { *dx = h11 - h01; *dy = h01 - h00; }
		return h00 + fy * (h01 - h00) + fx * (h11 - h01);
	}
};

static inline V3 side(V3 d) { return d.cross(absd(d.y) < 0.9 ? V3(0.0f, 1.0f, 0.0f) : V3(1.0f, 0.0f, 0.0f)).unit(); }
static inline V3 over(V3 p, double k) { float f = (float)k; return V3(p.x / f, p.y / f, p.z / f); }

// [the ground's handle, its noise, n, u, v, its numbers (N), its flags (F), the patch's heights, the seed]
enum { A0, B0, SPAN, RADIUS, LO, TOP, F_LO, F_HI, MANY, TILT, SMALL, GROUP, WOOD, LONE, OFF_X, OFF_Y, OFF_Z, AMP, MIN_H, MAX_H, MAX_SLOPE,
	GREEN, LAND_G, SIZE_X, SIZE_Y, GSTEP, CELL_M, STEP_, KEEP };
enum { CG, PATCH, EXACT, SEA, CRYSTAL, SHORE, LOWLAND };

void Plants::own(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const {
	const Ground *gr = (const Ground *)gd::whole(a[0]);
	GDExtensionObjectPtr nz = gd::object(a[1]);
	const V3 n = gd::vec3(a[2]), u = gd::vec3(a[3]), v = gd::vec3(a[4]);
	const double *N = (const double *)gd::first(gd::inside(a[5], T_F64), T_F64);
	const int32_t *F = (const int32_t *)gd::first(gd::inside(a[6], T_I32), T_I32);
	const void *hp = gd::inside(a[7], T_F32);
	const int patch = F[PATCH], G = patch + 3, sea = F[SEA];
	int cg = F[CG];
	const double a0 = N[A0], b0 = N[B0], span = N[SPAN], radius = N[RADIUS], lo = N[LO], top = N[TOP], amp = N[AMP];
	const bool coarse = !F[EXACT] && gd::count(hp, T_F32) == G * G;
	const OnPatch on = { coarse ? (const float *)gd::first(hp, T_F32) : nullptr, a0, b0, N[GSTEP], patch, G };
	const V3 off(N[OFF_X], N[OFF_Y], N[OFF_Z]);
	const float sx = (float)N[SIZE_X], sy = (float)N[SIZE_Y];
	Rng rng((uint64_t)gd::whole(a[8]));

	auto dir = [&](double x, double y) { return (n + u * tan(x * PI_ * 0.25) + v * tan(y * PI_ * 0.25)).unit(); };
	auto cluster = [&](V3 d) -> double {
		V3 p = d * radius;
		double woods = smooth(-0.08, 0.28, gd::noise(nz, over(p, 340.0)));
		double wood = N[WOOD], lone = N[LONE];
		double here = wood >= 0.0 ? lerpd(1.0, lone + (1.0 - lone) * woods, wood) : lerpd(1.0, lone + (1.0 - lone) * (1.0 - woods), -wood);
		if (here <= 0.001) return 0.0;
		double mine = smooth(-0.2, 0.3, gd::noise(nz, over(p, N[GROUP]) + off));
		return here * (N[KEEP] + (1.0 - N[KEEP]) * mine);
	};
	auto site = [&](double h, double slope) -> double {
		double hn = h / amp, l = N[MIN_H], t = N[MAX_H], ms = N[MAX_SLOPE];
		double k = smooth(l - 0.04, l + 0.05, hn) * (1.0 - smooth(t - 0.12, t + 0.04, hn));
		k *= 1.0 - smooth(ms * 0.55, ms, slope);
		if (sea > 0) {
			if (h < 0.6 && !F[CRYSTAL]) return 0.0;
			if (F[SHORE]) k *= 1.0 - smooth(amp * 0.05, amp * 0.14, h);
			else if (!F[CRYSTAL]) k *= smooth(amp * 0.03, amp * 0.07, h);
			if (F[LOWLAND]) k *= 1.0 - smooth(amp * 0.15, amp * 0.3, h);
		}
		double green = N[GREEN];
		if (green != 0.0) {
			double lush = N[LAND_G] * (1.0 - smooth(0.32, 0.5, h / (amp * 1.8)));
			k *= green > 0.0 ? lerpd(1.0, lush, green) : lerpd(1.0, 1.0 - lush * 0.85, -green);
		}
		return clampd(k, 0.0, 1.0);
	};

	const int cnt = (int)(N[MANY] + rng.f());
	const bool gridded = cg <= 32 && (cg + 1) * (cg + 1) * 2 < cnt;
	float *grid = nullptr;
	if (gridded) {
		grid = (float *)gd::mem_alloc(sizeof(float) * (size_t)((cg + 1) * (cg + 1)));
		for (int j = 0; j <= cg; j++)
			for (int i = 0; i <= cg; i++) grid[j * (cg + 1) + i] = (float)cluster(dir(a0 + span * i / cg, b0 + span * j / cg));
	}
	Grow<float> rec;
	for (int i = 0; i < cnt; i++) {
		double x = a0 + rng.f() * span;
		double y = b0 + rng.f() * span;
		double pick = rng.f();
		double reach_v = lerpd(N[F_HI], N[F_LO], rng.f());
		double ch = 0.0;
		if (gridded) {
			double gx = (x - a0) / span * cg, gy = (y - b0) / span * cg;
			int ix = (int)gx < cg - 1 ? (int)gx : cg - 1, iy = (int)gy < cg - 1 ? (int)gy : cg - 1;
			gx -= ix;
			gy -= iy;
			const float *q = grid + iy * (cg + 1) + ix;
			ch = lerpd(lerpd(q[0], q[1], gx), lerpd(q[cg + 1], q[cg + 2], gx), gy);
			if (pick > ch) continue;
		}
		V3 d = dir(x, y);
		if (!gridded) ch = cluster(d);
		if (pick > ch) continue;
		double h, slope;
		if (coarse) {
			double dx, dy;
			h = on.at(x, y, &dx, &dy);
			slope = __builtin_sqrt(dx * dx + dy * dy) / maxd(N[CELL_M], 0.01);
		} else {
			const int all = Ground::CLIFF | Ground::WATER | Ground::CRAGS;
			h = gr->height(d, all);
			slope = absd(gr->height((d + side(d) * N[STEP_]).unit(), all) - h) / 1.2;
		}
		if (pick > ch * site(h, slope)) continue;
		double m = rng.f();
		m += rng.f();
		m = (m + rng.f()) / 3.0;
		double k = rng.f(), sc;
		if (k < 0.1) sc = (double)sx * rng.in(0.3f, 0.6f);
		else if (k > 0.95) sc = (double)sy * rng.in(1.1f, 1.45f);
		else sc = lerpd(sx, sy, m);
		double reach = clampd(D0 / maxd(reach_v, 1e-4), lo, top);
		if (sc < N[SMALL]) reach = mind(reach, 70.0);
		float *o = rec.add(REC);
		o[0] = (float)x; o[1] = (float)y; o[2] = d.x; o[3] = d.y; o[4] = d.z; o[5] = (float)h;
		o[6] = (float)(0.06 * sc + slope * 0.4 * sc);
		o[7] = (float)sc;
		o[8] = (float)(rng.f() * TAU_);
		o[9] = (float)(rng.in(-1.0f, 1.0f) * N[TILT]);
		o[10] = (float)(rng.in(-1.0f, 1.0f) * N[TILT]);
		o[11] = rng.in(0.88f, 1.12f);
		o[12] = rng.in(0.88f, 1.15f);
		o[13] = rng.in(0.88f, 1.12f);
		o[14] = (float)reach;
	}
	give(r, rec);
	rec.drop();
	if (grid) gd::mem_free(grid);
}

// [records, a0, b0, span, more records] -> those on the square, then the others
void Plants::inherit(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const {
	const void *sa = gd::inside(a[0], T_F32), *ma = gd::inside(a[4], T_F32);
	const int n = (int)gd::count(sa, T_F32), m = (int)gd::count(ma, T_F32);
	const float *s = n ? (const float *)gd::first(sa, T_F32) : nullptr;
	const double a0 = gd::num(a[1]), b0 = gd::num(a[2]), span = gd::num(a[3]);
	Grow<float> out;
	for (int i = 0; i + REC <= n; i += REC) {
		double x = s[i], y = s[i + 1];
		if (x >= a0 && x < a0 + span && y >= b0 && y < b0 + span) __builtin_memcpy(out.add(REC), s + i, sizeof(float) * REC);
	}
	if (m) __builtin_memcpy(out.add(m), gd::first(ma, T_F32), sizeof(float) * (size_t)m);
	give(r, out);
	out.drop();
}

struct M3 {   // (Godot's Basis: rows)
	float m[3][3];
	M3 operator*(const M3 &o) const {
		M3 r;
		for (int i = 0; i < 3; i++)
			for (int j = 0; j < 3; j++) r.m[i][j] = o.m[0][j] * m[i][0] + o.m[1][j] * m[i][1] + o.m[2][j] * m[i][2];
		return r;
	}
	static M3 columns(V3 x, V3 y, V3 z) { return { { { x.x, y.x, z.x }, { x.y, y.y, z.y }, { x.z, y.z, z.z } } }; }
	static M3 scale(V3 s) { return { { { s.x, 0, 0 }, { 0, s.y, 0 }, { 0, 0, s.z } } }; }
	static M3 lean(float ex, float ez) {   // (from_euler, y 0: YXZ)
		float c = cosf(ex), s = sinf(ex);
		M3 x = { { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } } };
		float cz = cosf(ez), sz = sinf(ez);
		M3 z = { { { cz, -sz, 0 }, { sz, cz, 0 }, { 0, 0, 1 } } };
		M3 y = { { { 1, 0, 0 }, { 0, 1, 0 }, { -0.0f, 0, 1 } } };
		return y * x * z;
	}
};

static V3 turned(V3 p, V3 a, float ang) {   // (Vector3.rotated)
	float c = cosf(ang), s = sinf(ang), t = 1 - c;
	V3 q(a.x * a.x, a.y * a.y, a.z * a.z);
	M3 b;
	b.m[0][0] = q.x + c * (1.0f - q.x);
	b.m[1][1] = q.y + c * (1.0f - q.y);
	b.m[2][2] = q.z + c * (1.0f - q.z);
	float k = a.x * a.y * t, z = a.z * s;
	b.m[0][1] = k - z;
	b.m[1][0] = k + z;
	k = a.x * a.z * t; z = a.y * s;
	b.m[0][2] = k + z;
	b.m[2][0] = k - z;
	k = a.y * a.z * t; z = a.x * s;
	b.m[1][2] = k - z;
	b.m[2][1] = k + z;
	return V3(b.m[0][0] * p.x + b.m[0][1] * p.y + b.m[0][2] * p.z, b.m[1][0] * p.x + b.m[1][1] * p.y + b.m[1][2] * p.z,
			b.m[2][0] * p.x + b.m[2][1] * p.y + b.m[2][2] * p.z);
}

struct Box {
	V3 at, size;
	void merge(const Box &o) {
		V3 e1 = size + at, e2 = o.size + o.at;
		V3 lo(at.x < o.at.x ? at.x : o.at.x, at.y < o.at.y ? at.y : o.at.y, at.z < o.at.z ? at.z : o.at.z);
		V3 hi(e1.x > e2.x ? e1.x : e2.x, e1.y > e2.y ? e1.y : e2.y, e1.z > e2.z ? e1.z : e2.z);
		at = lo;
		size = hi - lo;
	}
};

struct Bunch {   // (one MultiMesh's: its buffer, how many, sizes, the furthest reach, bounds)
	Grow<float> buf;
	int n = 0;
	double lo = __builtin_inf(), hi = 0.0, reach = 0.0;
	Box box;
	void put(const M3 &b, V3 o, double c0, double c1, double c2, double c3, double sz, const Box &pb) {
		float *f = buf.add(16);
		for (int i = 0; i < 3; i++) {
			f[i * 4] = b.m[i][0]; f[i * 4 + 1] = b.m[i][1]; f[i * 4 + 2] = b.m[i][2];
		}
		f[3] = o.x; f[7] = o.y; f[11] = o.z;
		f[12] = (float)c0; f[13] = (float)c1; f[14] = (float)c2; f[15] = (float)c3;
		if (n) box.merge(pb);
		else box = pb;
		n++;
		lo = mind(lo, sz);
		hi = maxd(hi, sz);
		reach = maxd(reach, c1);
	}
	void out(const void *arr, int at) {
		give(gd::item(arr, at), buf);
		double *d = (double *)gd::make_packed(gd::item(arr, at + 1), T_F64, 4);
		d[0] = n; d[1] = lo; d[2] = hi; d[3] = reach;
		V3 *b = (V3 *)gd::make_packed(gd::item(arr, at + 2), T_V3, 2);
		b[0] = box.at; b[1] = box.size;
		buf.drop();
	}
};

static bool built_over(V3 d, const void *list, int n) {   // (flora_lods.gd's _bare)
	for (int i = 0; i < n; i++) {
		const void *b = gd::inside(gd::item(list, i), GDEXTENSION_VARIANT_TYPE_ARRAY);
		if (d.dot(gd::vec3(gd::item(b, 0))) < gd::num(gd::item(b, 1))) continue;
		const void *da = gd::inside(gd::item(b, 2), T_V3), *ca = gd::inside(gd::item(b, 3), T_F32);
		int m = (int)gd::count(da, T_V3);
		if (!m) continue;
		const V3 *dirs = (const V3 *)gd::first(da, T_V3);
		const float *cs = (const float *)gd::first(ca, T_F32);
		for (int k = 0; k < m; k++) if (d.dot(dirs[k]) > cs[k]) return true;
	}
	return false;
}

// [ground's handle, [records a species], PackedFloat64Array(7 numbers a species: h, the impostor's 4, solid, tall, glow - 8),
// PackedFloat64Array(a0, b0, step, impostors from), centre, the patch's heights, [patch, exact], carves, the ground built over]
// -> [solids' places, their sizes (radius, height), the impostors (3), then 3 a species]
void Plants::build(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const {
	const Ground *gr = (const Ground *)gd::whole(a[0]);
	const void *recs = gd::inside(a[1], GDEXTENSION_VARIANT_TYPE_ARRAY);
	const int kinds = (int)gd::count(recs, GDEXTENSION_VARIANT_TYPE_ARRAY);
	const double *P = (const double *)gd::first(gd::inside(a[2], T_F64), T_F64);
	const double *N = (const double *)gd::first(gd::inside(a[3], T_F64), T_F64);
	const V3 centre = gd::vec3(a[4]);
	const void *hp = gd::inside(a[5], T_F32);
	const int32_t *F = (const int32_t *)gd::first(gd::inside(a[6], T_I32), T_I32);
	const void *dg = gd::inside(a[7], T_F64);
	const int digs = (int)gd::count(dg, T_F64);
	const double *dig = digs ? (const double *)gd::first(dg, T_F64) : nullptr;
	const void *bare = gd::inside(a[8], GDEXTENSION_VARIANT_TYPE_ARRAY);
	const int bares = (int)gd::count(bare, GDEXTENSION_VARIANT_TYPE_ARRAY);
	const bool exact = F[1], coarse = !exact && gd::count(hp, T_F32) > 0;
	const OnPatch on = { coarse ? (const float *)gd::first(hp, T_F32) : nullptr, N[0], N[1], N[2], F[0], F[0] + 3 };
	const double radius = gr->radius;
	gd::make_array(r, 5 + kinds * 3);
	const void *out = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	Bunch imp;
	Grow<V3> sat;
	Grow<double> ssz;
	for (int k = 0; k < kinds; k++, P += 8) {
		const void *ra = gd::inside(gd::item(recs, k), T_F32);
		const int n = (int)gd::count(ra, T_F32);
		const float *s = n ? (const float *)gd::first(ra, T_F32) : nullptr;
		const double ih = P[0], solid = P[5], tall = P[6], glow = P[7];
		const float ix = (float)P[1], iy = (float)P[2], iz = (float)P[3], iw = (float)P[4];
		Bunch b;
		for (int i = 0; i + REC <= n; i += REC, s += REC) {
			const V3 d(s[2], s[3], s[4]);
			if (gr->cleared(d) || built_over(d, bare, bares)) continue;
			if (digs) {
				V3 g = d * (radius + gr->height(d, Ground::CLIFF | Ground::WATER | Ground::CRAGS));
				bool gone = false;
				for (int e = 0; e < digs && !gone; e += 6)
					gone = (V3(dig[e], dig[e + 1], dig[e + 2]) * (radius + dig[e + 4]) - g).len() < dig[e + 3] + 0.35 + 0.3;   // (PlanetShape.CRUMBLE)
				if (gone) continue;
			}
			const double h = coarse ? on.at(s[0], s[1], nullptr, nullptr) : (double)s[5];
			const double sc = s[7], reach = s[14], size = ih * sc;
			const V3 x = turned(side(d), d, s[8]);
			const M3 bs = M3::columns(x, d, x.cross(d)) * M3::lean(s[9], s[10]) * M3::scale(V3(s[11], s[12], s[13]) * sc);
			const V3 at = d * (radius + h - s[6]), o = at - centre;
			const V3 ext = V3(1.0f, 1.0f, 1.0f) * size * 1.2;
			const Box pb = { o - ext, ext * 2.0 };
			b.put(bs, o, size, reach, maxd(ix, 0.0) + iw * 0.98, glow, sc, pb);
			if (ix >= 0.0f && reach > N[3] * size) imp.put(bs * M3::scale(V3(iy, iz, iy)), o, size, reach, ix + iw * 0.98, glow, size, pb);
			if (solid > 0.0 && exact) {
				*sat.add(1) = at;
				double *q = ssz.add(2);
				q[0] = solid * sc;
				q[1] = tall * sc;
			}
		}
		b.out(out, 5 + k * 3);
	}
	V3 *sp = (V3 *)gd::make_packed(gd::item(out, 0), T_V3, sat.n);
	double *sz = (double *)gd::make_packed(gd::item(out, 1), T_F64, ssz.n);
	if (sat.n) {
		__builtin_memcpy(sp, sat.p, sizeof(V3) * (size_t)sat.n);
		__builtin_memcpy(sz, ssz.p, sizeof(double) * (size_t)ssz.n);
	}
	sat.drop();
	ssz.drop();
	imp.out(out, 2);
}

// (_nf_build) [each buffer, its patch's place, its groups from.. (one more: the end), the groups: PackedFloat64Array(7 each:
// id, from, to, nearest, furthest, tier, margin), casters: PackedInt32Array by group id, the camera, detail, sectors]
// -> [keys, a buffer and [low, high] and biggest a key...]
void Plants::near(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const {
	const void *bufs = gd::inside(a[0], GDEXTENSION_VARIANT_TYPE_ARRAY);
	const V3 *off = (const V3 *)gd::first(gd::inside(a[1], T_V3), T_V3);
	const int32_t *from = (const int32_t *)gd::first(gd::inside(a[2], T_I32), T_I32);
	const double *gs = (const double *)gd::first(gd::inside(a[3], T_F64), T_F64);
	const void *ca = gd::inside(a[4], T_I32);
	const int32_t *caster = (const int32_t *)gd::first(ca, T_I32);
	const int groups = (int)gd::count(ca, T_I32), nb = (int)gd::count(bufs, GDEXTENSION_VARIANT_TYPE_ARRAY);
	const V3 cam = gd::vec3(a[5]);
	const double det = gd::num(a[6]);
	const int S = (int)gd::whole(a[7]);
	const V3 up = cam.unit();
	const V3 e1 = up.cross(absd(up.y) < 0.9 ? V3(0.0f, 1.0f, 0.0f) : V3(1.0f, 0.0f, 0.0f)).unit(), e2 = up.cross(e1);
	struct Acc { Grow<float> b; V3 lo, hi; double big; };
	const int all = groups * S;
	Acc *acc = (Acc *)gd::mem_alloc(sizeof(Acc) * (size_t)(all ? all : 1));
	const float inf = __builtin_inff();
	for (int i = 0; i < all; i++) new (&acc[i]) Acc{ {}, V3(inf, inf, inf), V3(-inf, -inf, -inf), 0.0 };
	Grow<int32_t> keys;
	for (int e = 0; e < nb; e++) {
		const void *ba = gd::inside(gd::item(bufs, e), T_F32);
		const int n = (int)gd::count(ba, T_F32);
		if (!n) continue;
		const float *s = (const float *)gd::first(ba, T_F32);
		double margin = 0.0;
		for (int g = from[e]; g < from[e + 1]; g++) margin = maxd(margin, gs[g * 7 + 6]);
		for (int i = 0; i + 16 <= n; i += 16, s += 16) {
			const double px = (double)s[3] + off[e].x, py = (double)s[7] + off[e].y, pz = (double)s[11] + off[e].z;
			const V3 at(px, py, pz);
			const V3 rel = at - cam;
			const double d = (cam - at).len(), size = s[12];
			if (d - margin > s[13]) continue;
			const int sec = (int)floor((atan2(rel.dot(e2), rel.dot(e1)) + PI_) / TAU_ * S) % S;
			for (int gi = from[e]; gi < from[e + 1]; gi++) {
				const double *g = gs + gi * 7;
				const double gm = g[6];
				if ((d + gm) * det / size < g[1] || (d - gm) * det / size > g[2]) continue;
				if (d < g[3] || d >= g[4]) continue;
				const int id = (int)g[0], key = id * S + ((int)g[5] == 0 ? sec : sec / 2 * 2);
				Acc &c = acc[key];
				if (!c.b.n) *keys.add(1) = key;
				float *o = c.b.add(16);
				__builtin_memcpy(o, s, sizeof(float) * 16);
				if (caster[id]) o[15] = -1.0f;
				o[3] = at.x; o[7] = at.y; o[11] = at.z;
				c.lo = V3(at.x < c.lo.x ? at.x : c.lo.x, at.y < c.lo.y ? at.y : c.lo.y, at.z < c.lo.z ? at.z : c.lo.z);
				c.hi = V3(at.x > c.hi.x ? at.x : c.hi.x, at.y > c.hi.y ? at.y : c.hi.y, at.z > c.hi.z ? at.z : c.hi.z);
				c.big = maxd(c.big, s[12]);
			}
		}
	}
	gd::make_array(r, 1 + keys.n * 3);
	const void *out = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	int32_t *ko = (int32_t *)gd::make_packed(gd::item(out, 0), T_I32, keys.n);
	for (int i = 0; i < keys.n; i++) {
		Acc &c = acc[keys.p[i]];
		ko[i] = keys.p[i];
		give(gd::item(out, 1 + i * 3), c.b);
		V3 *b = (V3 *)gd::make_packed(gd::item(out, 2 + i * 3), T_V3, 2);
		b[0] = c.lo; b[1] = c.hi;
		gd::ret_num(gd::item(out, 3 + i * 3), c.big);
		c.b.drop();
	}
	keys.drop();
	gd::mem_free(acc);
}
