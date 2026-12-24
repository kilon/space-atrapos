#include "town.h"

static constexpr double INF = __builtin_inf(), TAU = 6.2831853071795864769252867666;
#define ARR GDEXTENSION_VARIANT_TYPE_ARRAY

namespace {
struct Out {   // (a builder's lists, grown by so many corners and indices)
	V3 *v, *n;
	V4 *c;
	int32_t *x;
	int32_t base;
	Out(const GDExtensionConstVariantPtr *l, int64_t corners, int64_t indices) {
		int64_t at = 0;
		v = (V3 *)gd::more(l[0], T_V3, corners, &at);
		base = (int32_t)at;
		n = (V3 *)gd::more(l[1], T_V3, corners, &at);
		c = (V4 *)gd::more(l[2], T_COL, corners, &at);
		x = (int32_t *)gd::more(l[3], T_I32, indices, &at);
	}
	void quad(const V3 *p, const V3 *nn, V3 facing, V4 col) {
		for (int i = 0; i < 4; i++) { *v++ = p[i]; *n++ = nn[i]; *c++ = col; }
		bool turn = (p[1] - p[0]).cross(p[2] - p[0]).dot(facing) > 0.0f;
		static const int A[2][6] = { { 0, 1, 2, 0, 2, 3 }, { 0, 2, 1, 0, 3, 2 } };
		for (int i : A[turn]) *x++ = base + i;
		base += 4;
	}
	void flat(V3 a, V3 b, V3 c_, V3 d, V3 f, V4 col) {
		const V3 p[4] = { a, b, c_, d }, nn[4] = { f, f, f, f };
		quad(p, nn, f, col);
	}
};
}

void Town::quad(const GDExtensionConstVariantPtr *l, V3 a, V3 b, V3 c, V3 d, V3 n, V4 col) { Out(l, 4, 6).flat(a, b, c, d, n, col); }
void Town::quad_n(const GDExtensionConstVariantPtr *l, const V3 *p, const V3 *n, V4 col) { Out(l, 4, 6).quad(p, n, n[0] + n[1] + n[2] + n[3], col); }

void Town::box(const GDExtensionConstVariantPtr *l, V3 mn, V3 mx, V4 col, int64_t skip) {
	bool on[6] = { !(skip & 1), (double)mn.y > -0.5 && !(skip & 2), !(skip & 4), !(skip & 8), !(skip & 16), !(skip & 32) };
	int k = 0;
	for (bool b : on) k += b;
	if (!k) return;
	Out o(l, k * 4, k * 6);
	const V3 p[8] = { V3(mn.x, mn.y, mn.z), V3(mx.x, mn.y, mn.z), V3(mx.x, mn.y, mx.z), V3(mn.x, mn.y, mx.z),
		V3(mn.x, mx.y, mn.z), V3(mx.x, mx.y, mn.z), V3(mx.x, mx.y, mx.z), V3(mn.x, mx.y, mx.z) };
	static const int F[6][4] = { { 4, 5, 6, 7 }, { 0, 3, 2, 1 }, { 0, 1, 5, 4 }, { 2, 3, 7, 6 }, { 1, 2, 6, 5 }, { 3, 0, 4, 7 } };
	const V3 N[6] = { V3(0.0, 1.0, 0.0), V3(0.0, -1.0, 0.0), V3(0.0, 0.0, -1.0), V3(0.0, 0.0, 1.0), V3(1.0, 0.0, 0.0), V3(-1.0, 0.0, 0.0) };
	for (int i = 0; i < 6; i++) if (on[i]) o.flat(p[F[i][0]], p[F[i][1]], p[F[i][2]], p[F[i][3]], N[i], col);
}

// One stretch of a lathe (Builder.lathe): p0 .. p1 (radius, height) turned round `at`, its ends' normals n0, n1.
void Town::ring(const GDExtensionConstVariantPtr *l, V3 at, V2 p0, V2 p1, V2 n0, V2 n1, int64_t segs, V4 col) {
	if (segs <= 0) return;
	Out o(l, segs * 4, segs * 6);
	V3 y0(0.0f, p0.y, 0.0f), y1(0.0f, p1.y, 0.0f), m0(0.0f, n0.y, 0.0f), m1(0.0f, n1.y, 0.0f);
	for (int64_t k = 0; k < segs; k++) {
		double a0 = TAU * (double)k / (double)segs, a1 = TAU * (double)(k + 1) / (double)segs;
		V3 d0(cos(a0), 0.0, sin(a0)), d1(cos(a1), 0.0, sin(a1));
		const V3 p[4] = { at + d0 * p0.x + y0, at + d1 * p0.x + y0, at + d1 * p1.x + y1, at + d0 * p1.x + y1 };
		const V3 n[4] = { (d0 * n0.x + m0).unit(), (d1 * n0.x + m0).unit(), (d1 * n1.x + m1).unit(), (d0 * n1.x + m1).unit() };
		o.quad(p, n, n[0] + n[1] + n[2] + n[3], col);
	}
}

// (Builder._slit_bridge) which of `solids` rise just past the parapet a..b on its side `n`, a slit between.
void Town::slits(GDExtensionConstVariantPtr solids, V3 a, V3 b, V3 n, GDExtensionVariantPtr r) {
	const void *l = gd::inside(solids, ARR);
	int64_t m = gd::count(l, ARR);
	Grow<int32_t> got;
	int ax = n.x != 0.0f ? 0 : 2, al = 2 - ax;
	const float *A = &a.x, *B = &b.x;
	bool plus = (&n.x)[ax] > 0.0f;
	double face = plus ? B[ax] : A[ax];
	for (int64_t i = 0; i < m; i++) {
		GDExtensionVariantPtr s = gd::item(l, i);
		if (gd::type(s) != GDEXTENSION_VARIANT_TYPE_AABB) continue;
		const float *w = (const float *)gd::inside(s, GDEXTENSION_VARIANT_TYPE_AABB);   // (where, size)
		float end[3] = { w[0] + w[3], w[1] + w[4], w[2] + w[5] };
		if ((double)w[4] < 1.0 || (double)w[1] > (double)a.y + 0.05 || (double)end[1] < (double)b.y - 0.05) continue;
		double near = plus ? (double)w[ax] - face : face - (double)end[ax];
		double lo = maxd(A[al], w[al]), hi = mind(B[al], end[al]);
		if (near <= 0.01 || near >= 1.0 || hi - lo < 0.05) continue;
		got.add((int32_t)i);
	}
	int32_t *o = (int32_t *)gd::make_packed(r, T_I32, got.n);
	for (int64_t i = 0; i < got.n; i++) o[i] = got[i];
}

// (Builder._repaint) [colours, from, foot, hue, opening, WALL, PAINTED, WOOD, GILT]
void Town::repaint(const GDExtensionConstVariantPtr *a) {
	int64_t n = 0, from = gd::whole(a[1]);
	V4 *end = (V4 *)gd::more(a[0], T_COL, 0, &n);
	V4 *c = end - n;
	double foot = gd::num(a[2]), wall = (double)gd::whole(a[5]) / 255.0, wood = (double)gd::whole(a[7]) / 255.0;
	int64_t hue = gd::whole(a[3]);
	bool opening = gd::yes(a[4]);
	float painted = (float)((double)gd::whole(a[6]) / 255.0), gilt = (float)((double)gd::whole(a[8]) / 255.0);
	for (int64_t k = from; k < n; k++) {
		if (absd((double)c[k].x - wall) < 0.001) {
			c[k] = V4{ painted, (float)((double)(hue * 32 + (int64_t)((double)c[k].y * 31.0)) / 255.0), (float)foot, c[k].w };
		} else if (opening && absd((double)c[k].x - wood) < 0.001) c[k].x = gilt;
	}
}

// --- The plants' pictures ------------------------------------------------------------------

static double ceil_(double v) { return -floor(-v); }
static int whole(double v, int lo, int hi) { return clampi((int64_t)v, lo, hi); }

// [mesh arrays, r, h, VIEWS, CELL, COLS, LEAF_SHADE, stop] -> [colours, normals] (RGBA8, COLS cells wide): flora_lods.gd's _raster, every view
void Pictures::row(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r_) {
	const void *arr = gd::inside(a[0], ARR);
	List<V3> vs, ns;
	List<V4> cs;
	List<V2> u2;
	List<int32_t> ix;
	vs.take(gd::item(arr, 0), T_V3);
	ns.take(gd::item(arr, 1), T_V3);
	cs.take(gd::item(arr, 3), T_COL);
	u2.take(gd::item(arr, 5), T_V2);
	ix.take(gd::item(arr, 12), T_I32);
	double r = gd::num(a[1]), h = gd::num(a[2]);
	int VIEWS = (int)gd::whole(a[3]), N = (int)gd::whole(a[4]), COLS = (int)gd::whole(a[5]), w = COLS * N;
	double SHADE = gd::num(a[6]);
	Halt stop(a[7]);
	gd::make_array(r_, 2);
	const void *l = gd::inside(r_, ARR);
	int64_t bytes = (int64_t)w * N * 4;
	uint8_t *data = (uint8_t *)gd::make_packed(gd::item(l, 0), T_U8, bytes);
	uint8_t *nd = (uint8_t *)gd::make_packed(gd::item(l, 1), T_U8, bytes);
	__builtin_memset(data, 0, (size_t)bytes);
	__builtin_memset(nd, 0, (size_t)bytes);
	List<V3> px;
	List<float> zb;
	px.size(vs.n);
	zb.size((int64_t)N * N);
	for (int view = 0; view <= VIEWS && !stop.on(); view++) {
		int ox = view * N;
		bool top = view >= VIEWS;
		double ang = (double)view * TAU / (double)VIEWS;
		V3 toward = top ? V3(0.0, 1.0, 0.0) : V3(sin(ang), 0.0, cos(ang));
		V3 across(cos(ang), 0.0, -sin(ang));
		for (int i = 0; i < vs.n; i++) {
			V3 p = vs[i];
			if (top) px[i] = V3(((double)p.x + r) / (2.0 * r) * N, ((double)p.z + r) / (2.0 * r) * N, (double)p.y);
			else px[i] = V3(((double)p.dot(across) + r) / (2.0 * r) * N, (h - (double)p.y) / h * N, (double)p.dot(toward));
		}
		for (int i = 0; i < N * N; i++) zb[i] = (float)-INF;
		for (int t = 0; t + 2 < ix.n; t += 3) {
			int i0 = ix[t], i1 = ix[t + 1], i2 = ix[t + 2];
			V3 a_ = px[i0], b = px[i1], c = px[i2];
			double ax = a_.x, ay = a_.y, bx = b.x, by = b.y, cx = c.x, cy = c.y;
			double area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
			if (absd(area) < 1e-6) continue;
			bool leafy = (double)u2[i0].x > 0.5;
			bool clump = leafy && (double)u2[i0].x < 2.5 && u2[i0].y <= 0.0f;
			float shade = clump ? (float)SHADE : 1.0f;
			const V4 &c0 = cs[i0], &c1 = cs[i1], &c2 = cs[i2];
			uint8_t cr = (uint8_t)whole((double)(((c0.x + c1.x) + c2.x) / 3.0f * shade) * 255.0, 0, 255);
			uint8_t cg = (uint8_t)whole((double)(((c0.y + c1.y) + c2.y) / 3.0f * shade) * 255.0, 0, 255);
			uint8_t cb = (uint8_t)whole((double)(((c0.z + c1.z) + c2.z) / 3.0f * shade) * 255.0, 0, 255);
			V3 na = ns[i0], nb = ns[i1], nc = ns[i2];
			double span = maxd(maxd((b - a_).len(), (c - b).len()), (a_ - c).len());
			double inv = 1.0 / area;
			bool wide = !leafy && span >= 1.0;
			auto across2 = [](double x, double y) { float fx = (float)x, fy = (float)y; return (double)__builtin_sqrtf(fx * fx + fy * fy); };
			double e0 = wide ? 0.5 * across2(cx - bx, cy - by) * absd(inv) : 0.0;
			double e1 = wide ? 0.5 * across2(ax - cx, ay - cy) * absd(inv) : 0.0;
			double e2 = wide ? 0.5 * across2(bx - ax, by - ay) * absd(inv) : 0.0;
			int64_t x0 = (int64_t)floor(mind(ax, mind(bx, cx)) - 0.5), x1 = (int64_t)ceil_(maxd(ax, maxd(bx, cx)) + 0.5);
			int64_t y0 = (int64_t)floor(mind(ay, mind(by, cy)) - 0.5), y1 = (int64_t)ceil_(maxd(ay, maxd(by, cy)) + 0.5);
			if (x0 < 0) x0 = 0;
			if (y0 < 0) y0 = 0;
			if (x1 > N - 1) x1 = N - 1;
			if (y1 > N - 1) y1 = N - 1;
			double d0 = (by - cy) * inv, d1 = (cy - ay) * inv;
			for (int64_t y = y0; y <= y1; y++) {
				double fy = (double)y + 0.5, fx0 = (double)x0 + 0.5;
				double r0 = ((bx - fx0) * (cy - fy) - (by - fy) * (cx - fx0)) * inv;
				double r1 = ((cx - fx0) * (ay - fy) - (cy - fy) * (ax - fx0)) * inv;
				for (int64_t x = x0; x <= x1; x++) {
					double w0 = r0, w1 = r1;
					r0 += d0;
					r1 += d1;
					double w2 = 1.0 - w0 - w1;
					if (w0 < -e0 || w1 < -e1 || w2 < -e2) continue;
					if (wide) {
						w0 = maxd(w0, 0.0);
						w1 = maxd(w1, 0.0);
						w2 = maxd(w2, 0.0);
						double s = w0 + w1 + w2;
						w0 /= s;
						w1 /= s;
						w2 /= s;
					}
					double z = (double)a_.z * w0 + (double)b.z * w1 + (double)c.z * w2;
					int64_t q = y * N + x;
					if (!(z > (double)zb[q])) continue;
					zb[q] = (float)z;
					int64_t o = (y * w + ox + x) * 4;
					data[o] = cr;
					data[o + 1] = cg;
					data[o + 2] = cb;
					data[o + 3] = 255;
					V3 n = (na * w0 + nb * w1 + nc * w2).unit();
					if (n.dot(toward) < 0.0f) n = -n;
					nd[o] = (uint8_t)whole(((double)n.x * 0.5 + 0.5) * 255.0, 0, 255);
					nd[o + 1] = (uint8_t)whole(((double)n.y * 0.5 + 0.5) * 255.0, 0, 255);
					nd[o + 2] = (uint8_t)whole(((double)n.z * 0.5 + 0.5) * 255.0, 0, 255);
					nd[o + 3] = clump ? 255 : 128;
				}
			}
		}
	}
	vs.drop(); ns.drop(); cs.drop(); u2.drop(); ix.drop(); px.drop(); zb.drop();
}

// (flora_lods.gd's _compact) [mesh arrays, bark (4 a vertex), indices] -> [the vertices kept, points, normals, colours, UV, UV2, CUSTOM0, CUSTOM1, indices]
void Pictures::compact(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	const void *arr = gd::inside(a[0], ARR);
	auto from = [](GDExtensionConstVariantPtr v, GDExtensionVariantType t) { return gd::first(gd::inside(v, t), t); };
	const V3 *vs = (const V3 *)from(gd::item(arr, 0), T_V3), *ns = (const V3 *)from(gd::item(arr, 1), T_V3);
	const V4 *cs = (const V4 *)from(gd::item(arr, 3), T_COL), *cu = (const V4 *)from(gd::item(arr, 6), T_F32), *bark = (const V4 *)from(a[1], T_F32);
	const V2 *u1 = (const V2 *)from(gd::item(arr, 4), T_V2), *u2 = (const V2 *)from(gd::item(arr, 5), T_V2);
	const void *li_ = gd::inside(a[2], T_I32);
	const int32_t *li = (const int32_t *)gd::first(li_, T_I32);
	int64_t m = gd::count(li_, T_I32), n = gd::count(gd::inside(gd::item(arr, 0), T_V3), T_V3);
	List<int32_t> remap;
	remap.size(n);
	for (int64_t i = 0; i < n; i++) remap[i] = -1;
	Grow<int32_t> keep;
	gd::make_array(r, 9);
	const void *l = gd::inside(r, ARR);
	int32_t *ni = (int32_t *)gd::make_packed(gd::item(l, 8), T_I32, m);
	for (int64_t i = 0; i < m; i++) {
		int32_t v = li[i];
		if (remap[v] < 0) {
			remap[v] = (int32_t)keep.n;
			keep.add(v);
		}
		ni[i] = remap[v];
	}
	int64_t k = keep.n;
	int32_t *ok = (int32_t *)gd::make_packed(gd::item(l, 0), T_I32, k);
	V3 *ov = (V3 *)gd::make_packed(gd::item(l, 1), T_V3, k), *on = (V3 *)gd::make_packed(gd::item(l, 2), T_V3, k);
	V4 *oc = (V4 *)gd::make_packed(gd::item(l, 3), T_COL, k);
	V2 *o1 = (V2 *)gd::make_packed(gd::item(l, 4), T_V2, k), *o2 = (V2 *)gd::make_packed(gd::item(l, 5), T_V2, k);
	V4 *ou = (V4 *)gd::make_packed(gd::item(l, 6), T_F32, k * 4), *ob = (V4 *)gd::make_packed(gd::item(l, 7), T_F32, k * 4);
	for (int64_t j = 0; j < k; j++) {
		int32_t v = keep[j];
		ok[j] = v;
		ov[j] = vs[v];
		on[j] = ns[v];
		oc[j] = cs[v];
		o1[j] = u1[v];
		o2[j] = u2[v];
		ou[j] = cu[v];
		ob[j] = bark[v];
	}
	remap.drop();
}
