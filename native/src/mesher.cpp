#include "mesher.h"

static constexpr int SHARP = 1, SEAM = 2, AUTO = 4, CORNER = 1;   // (ec_mesher.gd's)

static inline uint32_t mix(int x, int y) { return ((uint32_t)x * 2654435761u) ^ ((uint32_t)y * 2246822519u); }

int Mesher::find(int x, int y) const {
	uint32_t h = mix(x, y);
	h ^= h >> 15;
	while (true) {
		int s = slot[h & mask];
		if (s < 0 || (edges[s].x == x && edges[s].y == y)) return s;
		h++;
	}
}

// [faces, how many points, its edge records' keys, the records] -> [edges with one face, the curved ones' x, y ...] - the
// script's samples of those go to mesh() (nothing: a face's point that isn't there).
void Mesher::prepare(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	drop();
	fc.take(a[0], T_I32);
	nf = fc.n / 4;
	np = (int)gd::whole(a[1]);
	ne = 0;
	for (int i = 0; i < nf * 4; i++) {
		if (fc[i] < 0 || fc[i] >= np) {
			gd::make_packed(r, T_I32, 0);
			return;
		}
	}
	int size = 16;
	while (size < nf * 8) size *= 2;
	mask = size - 1;
	slot.size(size);
	for (int i = 0; i < size; i++) slot[i] = -1;
	side.size(nf * 4);
	edges.size(nf * 4);
	for (int f = 0; f < nf; f++) {
		for (int s = 0; s < 4; s++) {
			int p = fc[f * 4 + s], q = fc[f * 4 + (s + 1) % 4], x = p < q ? p : q, y = p < q ? q : p;
			int e = find(x, y);
			if (e < 0) {
				e = ne++;
				uint32_t h = mix(x, y);
				h ^= h >> 15;
				while (slot[h & mask] >= 0) h++;
				slot[h & mask] = e;
				edges[e] = { x, y, 0, f, s, 0, 0, 0, -1 };
			} else if (edges[e].users == 1) {
				edges[e].f1 = f;
				edges[e].s1 = s;
			}
			edges[e].users++;
			side[f * 4 + s] = e;
		}
	}
	int open = 0;
	for (int e = 0; e < ne; e++) open += edges[e].users == 1;
	const void *ka = gd::inside(a[2], GDEXTENSION_VARIANT_TYPE_ARRAY), *va = gd::inside(a[3], GDEXTENSION_VARIANT_TYPE_ARRAY);
	const int n = (int)gd::count(ka, GDEXTENSION_VARIANT_TYPE_ARRAY);
	int curved = 0;
	for (int i = 0; i < n; i++) {
		const int32_t *k = (const int32_t *)gd::inside(gd::item(ka, i), GDEXTENSION_VARIANT_TYPE_VECTOR2I);
		int e = find(k[0], k[1]);
		if (e < 0) continue;
		GDExtensionConstVariantPtr v = gd::item(va, i);
		edges[e].flags = (int)gd::field(v, gd::KEY_S);
		if (gd::field(v, gd::KEY_K) != 0 || edges[e].flags & AUTO) {
			edges[e].at = -2;
			curved++;
		}
	}
	int32_t *out = (int32_t *)gd::make_packed(r, T_I32, 1 + curved * 2);
	*out++ = open;
	for (int e = 0; e < ne; e++) {
		if (edges[e].at != -2) continue;
		*out++ = edges[e].x;
		*out++ = edges[e].y;
	}
}

namespace {
struct Run {   // (an edge's samples, one way or the other)
	const V3 *p, *d;
	int n;
	bool back;
	V3 at(int k) const { return back ? p[n - k] : p[k]; }
	V3 to(int k) const { return back ? -d[n - k] : d[k]; }
};
struct Bounds { Run c0, c1, d0, d1; };
struct Box {
	V3 at, size;
	void grow(V3 q) {
		V3 lo = at, hi = at + size;
		if (q.x < lo.x) lo.x = q.x;
		if (q.y < lo.y) lo.y = q.y;
		if (q.z < lo.z) lo.z = q.z;
		if (q.x > hi.x) hi.x = q.x;
		if (q.y > hi.y) hi.y = q.y;
		if (q.z > hi.z) hi.z = q.z;
		at = lo;
		size = hi - lo;
	}
};
struct Herm {
	double h[4], d[4];
	explicit Herm(double t) {
		double t2 = t * t, t3 = t2 * t;
		h[0] = 2.0 * t3 - 3.0 * t2 + 1.0; h[1] = 3.0 * t2 - 2.0 * t3; h[2] = t3 - 2.0 * t2 + t; h[3] = t3 - t2;
		d[0] = 6.0 * t2 - 6.0 * t; d[1] = 6.0 * t - 6.0 * t2; d[2] = 3.0 * t2 - 4.0 * t + 1.0; d[3] = 3.0 * t2 - 2.0 * t;
	}
	Herm() {}
};
}

static inline V3 per(V3 p, double k) { float f = (float)k; return V3(p.x / f, p.y / f, p.z / f); }
static inline V3 mixed(V3 a, V3 b, double t) {
	float w = (float)t;
	return V3(a.x + (b.x - a.x) * w, a.y + (b.y - a.y) * w, a.z + (b.z - a.z) * w);
}
template <class T>
static T *room(int64_t n) { return (T *)gd::mem_alloc(sizeof(T) * (size_t)(n > 0 ? n : 1)); }

static int root(int32_t *par, int x) {
	while (par[x] != x) {
		par[x] = par[par[x]];
		x = par[x];
	}
	return x;
}
static void join(int32_t *par, int a, int b) {
	int ra = root(par, a), rb = root(par, b);
	if (ra == rb) return;
	if (ra < rb) par[rb] = ra;
	else par[ra] = rb;
}

static void indices(int32_t *w, int m, int n, int step, const V3 *vp, bool flip) {
	const int V = (n + 1) * (n + 1), c = n / step;
	for (int f = 0; f < m; f++) {
		for (int jj = 0; jj < c; jj++) {
			for (int ii = 0; ii < c; ii++, w += 6) {
				int a = f * V + jj * step * (n + 1) + ii * step, b = a + step, d = a + step * (n + 1), e = d + step;
				if ((vp[e] - vp[a]).len2() <= (vp[d] - vp[b]).len2()) {
					w[0] = a; w[1] = e; w[2] = b; w[3] = a; w[4] = d; w[5] = e;
				} else {
					w[0] = a; w[1] = d; w[2] = b; w[3] = b; w[4] = d; w[5] = e;
				}
				if (flip) {
					int t = w[1]; w[1] = w[2]; w[2] = t;
					t = w[4]; w[4] = w[5]; w[5] = t;
				}
			}
		}
	}
}

// [points, smooth, n, level, the sampled edges' x, y..., their samples' places, slopes, lengths, each face's slot, the slots'
// numbers, glass, a face without one's number, glass, split by material, the points' flags, more joins (face, grid, face, grid),
// its placing (columns, origin, the normals' columns: 21 floats), colours, uvs, the face each shows, its bone (-1: none),
// detail levels, mirrored] -> [bounds, then opaque's and glass's: faces, places, normals, uv, uv2, colours, custom0, indices,
// levels' errors, bones, weights, the levels' indices...]
void Mesher::mesh(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	auto list = [&](int i, GDExtensionVariantType t, int &n) -> const void * {
		const void *v = gd::inside(a[i], t);
		n = (int)gd::count(v, t);
		return n ? gd::first(v, t) : nullptr;
	};
	int cnt, ns, nsl, nfm, npf, nex, nfa, nfuv, nmap;
	const V3 *p = (const V3 *)list(0, T_V3, cnt);
	const bool smoothed = gd::whole(a[1]), split = gd::whole(a[13]);
	const int n = (int)gd::whole(a[2]), level = (int)gd::whole(a[3]), W = n + 1, V = W * W;
	const int32_t *sk = (const int32_t *)list(4, T_I32, ns);
	const V3 *spos = (const V3 *)list(5, T_V3, cnt), *stan = (const V3 *)list(6, T_V3, cnt);
	const double *slen = (const double *)list(7, T_F64, cnt);
	const int32_t *fm = (const int32_t *)list(8, T_I32, nfm), *snum = (const int32_t *)list(9, T_I32, nsl);
	const uint8_t *sglass = (const uint8_t *)list(10, T_U8, cnt), *pf = (const uint8_t *)list(14, T_U8, npf);
	const int dnum = (int)gd::whole(a[11]), dglass = (int)gd::whole(a[12]);
	const int32_t *extra = (const int32_t *)list(15, T_I32, nex);
	const float *xf = (const float *)list(16, T_F32, cnt);
	const V4 *fa = (const V4 *)list(17, T_COL, nfa);
	const float *fuv = (const float *)list(18, T_F32, nfuv);
	const int32_t *fmap = (const int32_t *)list(19, T_I32, nmap);
	const int rigid = (int)gd::whole(a[20]);
	const bool want = gd::whole(a[21]), flip = gd::whole(a[22]);

	// Each edge's samples, from its lower point to its higher.
	for (int e = 0; e < ne; e++) edges[e].at = -1;
	for (int i = 0; i * 2 < ns; i++) {
		int e = find(sk[i * 2], sk[i * 2 + 1]);
		if (e >= 0) edges[e].at = i;
	}
	V3 *ep = room<V3>((int64_t)ne * W), *et = room<V3>((int64_t)ne * W);
	double *el = room<double>(ne);
	for (int e = 0; e < ne; e++) {
		const Edge &E = edges[e];
		V3 *q = ep + (int64_t)e * W, *t = et + (int64_t)e * W;
		if (E.at >= 0) {
			__builtin_memcpy(q, spos + (int64_t)E.at * W, sizeof(V3) * (size_t)W);
			__builtin_memcpy(t, stan + (int64_t)E.at * W, sizeof(V3) * (size_t)W);
			el[e] = slen[E.at];
			continue;
		}
		const V3 x = p[E.x], y = p[E.y];
		for (int k = 0; k < W; k++) {
			q[k] = mixed(x, y, (double)k / n);
			t[k] = y - x;
		}
		q[0] = x;
		q[n] = y;
		el[e] = (y - x).len();
	}
	auto run = [&](int f, int s, bool with) {   // (face f's side s, from its first corner to its second - or against that)
		int e = side[f * 4 + s], u = fc[f * 4 + s], v = fc[f * 4 + (s + 1) % 4];
		return Run{ ep + (int64_t)e * W, et + (int64_t)e * W, n, with ? !(u < v) : !(v < u) };
	};
	auto bounds = [&](int f) { return Bounds{ run(f, 0, true), run(f, 2, false), run(f, 3, false), run(f, 1, true) }; };
	const double inv = 1.0 / n;
	const int64_t all = (int64_t)nf * V;
	V3 *pos = room<V3>(all), *du = room<V3>(all), *dv = room<V3>(all), *nrm = room<V3>(all);

	if (smoothed && n > 1) {
		// The slopes across each face's sides (_cross_table), then the bicubic patches (_patch_cubic).
		V3 *own = room<V3>((int64_t)nf * 4 * W), *cross = room<V3>((int64_t)nf * 4 * W);
		for (int f = 0; f < nf; f++) {
			const Bounds b = bounds(f);
			const V3 p00 = b.c0.at(0), p10 = b.c0.at(n), p01 = b.c1.at(0), p11 = b.c1.at(n);
			V3 *o = own + (int64_t)f * 4 * W;
			for (int k = 0; k < W; k++) {
				const double t = (double)k / n;
				const V3 over = (p01 - p00) * (1.0 - t) + (p11 - p10) * t, along = (p10 - p00) * (1.0 - t) + (p11 - p01) * t;
				o[k] = b.c1.at(k) - b.c0.at(k) + b.d0.to(0) * (1.0 - t) + b.d1.to(0) * t - over;
				o[W * 2 + n - k] = -(b.c1.at(k) - b.c0.at(k) + b.d0.to(n) * (1.0 - t) + b.d1.to(n) * t - over);
				o[W * 3 + n - k] = b.c0.to(0) * (1.0 - t) + b.c1.to(0) * t - b.d0.at(k) + b.d1.at(k) - along;
				o[W + k] = -(b.c0.to(n) * (1.0 - t) + b.c1.to(n) * t - b.d0.at(k) + b.d1.at(k) - along);
			}
		}
		__builtin_memcpy(cross, own, sizeof(V3) * (size_t)nf * 4 * (size_t)W);
		auto far = [&](const Bounds &b, int s, int k) { return s == 0 ? b.c1.at(k) : s == 1 ? b.d0.at(k) : s == 2 ? b.c0.at(n - k) : b.d1.at(n - k); };
		auto near = [&](const Bounds &b, int s, int k) { return s == 0 ? b.c0.at(k) : s == 1 ? b.d1.at(k) : s == 2 ? b.c1.at(n - k) : b.d0.at(n - k); };
		for (int e = 0; e < ne; e++) {
			const Edge &E = edges[e];
			if (E.users != 2 || E.flags & (SHARP | SEAM)) continue;
			const Bounds ba = bounds(E.f0), bb = bounds(E.f1);
			const V3 *da = own + ((int64_t)E.f0 * 4 + E.s0) * W, *db = own + ((int64_t)E.f1 * 4 + E.s1) * W;
			V3 *na = cross + ((int64_t)E.f0 * 4 + E.s0) * W, *nb = cross + ((int64_t)E.f1 * 4 + E.s1) * W;
			for (int k = 0; k < W; k++) {
				const V3 at = near(ba, E.s0, k), xa = far(ba, E.s0, k) - at, xb = far(bb, E.s1, n - k) - at;
				const double wa = xa.len(), wb = xb.len();
				if (wa < 1e-12 || wb < 1e-12) {
					const V3 m = (da[k] - db[n - k]) * 0.5;
					na[k] = m;
					nb[n - k] = -m;
					continue;
				}
				V3 dir = per(xa * (wb / wa) - xb * (wa / wb), wa + wb);
				if (dir.len2() < 1e-24) dir = per(xa, wa);
				dir = dir.unit();
				na[k] = dir * wa;
				nb[n - k] = -dir * wb;
			}
			na[0] = da[0];
			na[n] = da[n];
			nb[0] = db[0];
			nb[n] = db[n];
		}
		Herm *hh = room<Herm>(W);
		for (int k = 0; k < W; k++) hh[k] = Herm(k * inv);
		V3 *S = room<V3>(W * 8), *tv0 = S, *tv1 = S + W, *tu0 = S + W * 2, *tu1 = S + W * 3, *sl = S + W * 4;
		for (int f = 0; f < nf; f++) {
			const Bounds b = bounds(f);
			const V3 *c = cross + (int64_t)f * 4 * W;
			for (int k = 0; k < W; k++) {
				tv0[k] = c[k];
				tu1[k] = -c[W + k];
				tv1[k] = -c[W * 2 + n - k];
				tu0[k] = c[W * 3 + n - k];
			}
			for (int q = 0; q < 4; q++) {
				const V3 *s = S + W * q;
				for (int k = 0; k < W; k++) {
					int lo = k > 0 ? k - 1 : 0, hi = k < n ? k + 1 : n;
					sl[W * q + k] = (s[hi] - s[lo]) * ((double)n / (hi - lo));
				}
			}
			const V3 *tv0d = sl, *tv1d = sl + W, *tu0d = sl + W * 2, *tu1d = sl + W * 3;
			const V3 M[4][4] = { { b.c0.at(0), b.c1.at(0), tv0[0], tv1[0] }, { b.c0.at(n), b.c1.at(n), tv0[n], tv1[n] },
				{ tu0[0], tu0[n], V3(), V3() }, { tu1[0], tu1[n], V3(), V3() } };
			const struct { int a, b; V3 A, B; bool x, y; } tws[4] = { { 2, 2, tv0d[0], tu0d[0], true, true }, { 3, 2, tv0d[n], tu1d[0], true, false },
				{ 2, 3, tv1d[0], tu0d[n], false, true }, { 3, 3, tv1d[n], tu1d[n], false, false } };
			for (int i = 0; i < W; i++) {
				const double u = i * inv;
				const double *hu = hh[i].h, *hud = hh[i].d;
				for (int j = 0; j < W; j++) {
					const double v = j * inv;
					const double *hj = hh[j].h, *hjd = hh[j].d;
					const int64_t g = (int64_t)f * V + j * W + i;
					V3 luv, luv_u, luv_v;
					for (int q = 0; q < 4; q++) {
						for (int w = 0; w < 4; w++) {
							if (q >= 2 && w >= 2) continue;
							luv = luv + M[q][w] * (hu[q] * hj[w]);
							luv_u = luv_u + M[q][w] * (hud[q] * hj[w]);
							luv_v = luv_v + M[q][w] * (hu[q] * hjd[w]);
						}
					}
					for (const auto &t : tws) {
						const double x = t.x ? v : 1.0 - v, y = t.y ? u : 1.0 - u, s = x + y;
						V3 m, mu, mv;
						if (s < 1e-9) {
							m = (t.A + t.B) * 0.5;
						} else {
							m = per(t.A * x + t.B * y, s);
							mv = (t.A - t.B) * (y / (s * s)) * (t.x ? 1.0 : -1.0);
							mu = (t.B - t.A) * (x / (s * s)) * (t.y ? 1.0 : -1.0);
						}
						luv = luv + m * (hu[t.a] * hj[t.b]);
						luv_u = luv_u + (m * (hud[t.a] * hj[t.b]) + mu * (hu[t.a] * hj[t.b]));
						luv_v = luv_v + (m * (hu[t.a] * hjd[t.b]) + mv * (hu[t.a] * hj[t.b]));
					}
					const V3 c0 = b.c0.at(i), c1 = b.c1.at(i), d0 = b.d0.at(j), d1 = b.d1.at(j);
					if (j == 0) pos[g] = c0;
					else if (j == n) pos[g] = c1;
					else if (i == 0) pos[g] = d0;
					else if (i == n) pos[g] = d1;
					else pos[g] = (d0 * hu[0] + d1 * hu[1] + tu0[j] * hu[2] + tu1[j] * hu[3]) + (c0 * hj[0] + c1 * hj[1] + tv0[i] * hj[2] + tv1[i] * hj[3]) - luv;
					du[g] = (d0 * hud[0] + d1 * hud[1] + tu0[j] * hud[2] + tu1[j] * hud[3])
							+ (b.c0.to(i) * hj[0] + b.c1.to(i) * hj[1] + tv0d[i] * hj[2] + tv1d[i] * hj[3]) - luv_u;
					dv[g] = (b.d0.to(j) * hu[0] + b.d1.to(j) * hu[1] + tu0d[j] * hu[2] + tu1d[j] * hu[3])
							+ (c0 * hjd[0] + c1 * hjd[1] + tv0[i] * hjd[2] + tv1[i] * hjd[3]) - luv_v;
				}
			}
		}
		gd::mem_free(S);
		gd::mem_free(hh);
		gd::mem_free(own);
		gd::mem_free(cross);
	} else {
		for (int f = 0; f < nf; f++) {   // (_patch)
			const Bounds b = bounds(f);
			const V3 p00 = b.c0.at(0), p10 = b.c0.at(n), p01 = b.c1.at(0), p11 = b.c1.at(n);
			for (int j = 0; j < W; j++) {
				const double v = j * inv;
				const V3 d0 = b.d0.at(j), d1 = b.d1.at(j), d0d = b.d0.to(j), d1d = b.d1.to(j);
				for (int i = 0; i < W; i++) {
					const double u = i * inv;
					const int64_t g = (int64_t)f * V + j * W + i;
					const V3 c0 = b.c0.at(i), c1 = b.c1.at(i);
					if (j == 0) pos[g] = c0;
					else if (j == n) pos[g] = c1;
					else if (i == 0) pos[g] = d0;
					else if (i == n) pos[g] = d1;
					else pos[g] = c0 * (1.0 - v) + c1 * v + d0 * (1.0 - u) + d1 * u
							- (p00 * ((1.0 - u) * (1.0 - v)) + p10 * (u * (1.0 - v)) + p01 * ((1.0 - u) * v) + p11 * (u * v));
					du[g] = b.c0.to(i) * (1.0 - v) + b.c1.to(i) * v - d0 + d1 - ((p10 - p00) * (1.0 - v) + (p11 - p01) * v);
					dv[g] = c1 - c0 + d0d * (1.0 - u) + d1d * u - ((p01 - p00) * (1.0 - u) + (p11 - p10) * u);
				}
			}
		}
	}

	// Each face's material number and family.
	int32_t *fnum = room<int32_t>(nf);
	uint8_t *fglass = room<uint8_t>(nf);
	for (int f = 0; f < nf; f++) {
		int s = f < nfm ? fm[f] : -1;
		bool has = s >= 0 && s < nsl;
		fnum[f] = has ? snum[s] : dnum;
		fglass[f] = has ? sglass[s] : (uint8_t)dglass;
	}

	// Normals (_normals): joined across smooth edges.
	for (int f = 0; f < nf; f++) {
		const int32_t *c = &fc[f * 4];
		V3 fn = (p[c[2]] - p[c[0]]).cross(p[c[3]] - p[c[1]]);
		fn = fn.len2() > 1e-24 ? fn.unit() : V3(0.0f, 1.0f, 0.0f);
		for (int64_t g = (int64_t)f * V; g < (int64_t)(f + 1) * V; g++) {
			const V3 x = du[g].cross(dv[g]);
			nrm[g] = x.len2() > maxd(1e-24, 4e-4 * du[g].len2() * dv[g].len2()) ? x.unit() : fn;
		}
	}
	int32_t *par = room<int32_t>(all);
	for (int64_t i = 0; i < all; i++) par[i] = (int32_t)i;
	bool joined = false;
	auto apart = [&](int x, int y) { return fglass[x] != fglass[y] || (split && fnum[x] != fnum[y]); };
	auto grid = [&](int f, int s, int x, int k) {
		int t = fc[f * 4 + s] == x ? k : n - k;
		return s == 0 ? t : s == 1 ? t * W + n : s == 2 ? n * W + (n - t) : (n - t) * W;
	};
	for (int e = 0; e < ne; e++) {
		const Edge &E = edges[e];
		if (E.users < 2 || E.flags & (SHARP | SEAM) || apart(E.f0, E.f1)) continue;
		for (int k = 0; k < W; k++) {
			if (k == 0 && E.x < npf && pf[E.x] & CORNER) continue;
			if (k == n && E.y < npf && pf[E.y] & CORNER) continue;
			join(par, E.f0 * V + grid(E.f0, E.s0, E.x, k), E.f1 * V + grid(E.f1, E.s1, E.x, k));
			joined = true;
		}
	}
	for (int i = 0; i + 4 <= nex; i += 4) {
		if (apart(extra[i], extra[i + 2])) continue;
		join(par, extra[i] * V + extra[i + 1], extra[i + 2] * V + extra[i + 3]);
		joined = true;
	}
	if (joined) {
		V3 *acc = dv;   // (done with)
		uint8_t *has = room<uint8_t>(all);
		__builtin_memset(has, 0, (size_t)all);
		for (int64_t i = 0; i < all; i++) {
			int q = root(par, (int)i);
			if (q == i) continue;
			acc[q] = (has[q] ? acc[q] : nrm[q]) + nrm[i];
			has[q] = 1;
		}
		for (int64_t i = 0; i < all; i++) {
			int q = root(par, (int)i);
			if (has[q] && acc[q].len2() > 1e-24) nrm[i] = acc[q].unit();
		}
		gd::mem_free(has);
	}
	gd::mem_free(par);

	// The surfaces: opaque, then glass.
	gd::make_array(r, 1 + 12 * 2);
	const void *out = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	const V3 r0(xf[0], xf[3], xf[6]), r1(xf[1], xf[4], xf[7]), r2(xf[2], xf[5], xf[8]), org(xf[9], xf[10], xf[11]);
	const V3 n0(xf[12], xf[15], xf[18]), n1(xf[13], xf[16], xf[19]), n2(xf[14], xf[17], xf[20]);
	Box box;
	bool begun = false;
	for (int fam = 0; fam < 2; fam++) {
		const int o = 1 + fam * 12;
		int m = 0;
		for (int f = 0; f < nf; f++) m += fglass[f] == fam;
		int32_t *faces = (int32_t *)gd::make_packed(gd::item(out, o), T_I32, m);
		if (!m) continue;
		for (int f = 0, w = 0; f < nf; f++) if (fglass[f] == fam) faces[w++] = f;
		const int64_t t = (int64_t)m * V;
		V3 *vp = (V3 *)gd::make_packed(gd::item(out, o + 1), T_V3, t), *vn = (V3 *)gd::make_packed(gd::item(out, o + 2), T_V3, t);
		V2 *uv = (V2 *)gd::make_packed(gd::item(out, o + 3), T_V2, t), *uv2 = (V2 *)gd::make_packed(gd::item(out, o + 4), T_V2, t);
		V4 *col = (V4 *)gd::make_packed(gd::item(out, o + 5), T_COL, t);
		float *c0 = (float *)gd::make_packed(gd::item(out, o + 6), T_F32, t * 4);
		int32_t *bo = rigid >= 0 ? (int32_t *)gd::make_packed(gd::item(out, o + 9), T_I32, t * 4) : nullptr;
		float *wo = rigid >= 0 ? (float *)gd::make_packed(gd::item(out, o + 10), T_F32, t * 4) : nullptr;
		Box bb;
		int64_t w = 0;
		for (int fi = 0; fi < m; fi++) {
			const int f = faces[fi];
			const V4 c = f < nfa ? fa[f] : V4{ 1.0f, 1.0f, 1.0f, 1.0f };
			const double l0 = el[side[f * 4]], l1 = el[side[f * 4 + 1]], l2 = el[side[f * 4 + 2]], l3 = el[side[f * 4 + 3]];
			const float *q = nfuv >= (f + 1) * 8 ? fuv + f * 8 : nullptr;
			const float shows = (float)(f < nmap ? fmap[f] : f);
			for (int j = 0; j < W; j++) {
				const double v = j * inv;
				for (int i = 0; i < W; i++, w++) {
					const double u = i * inv;
					const int64_t g = (int64_t)f * V + j * W + i;
					const V3 x = pos[g], nn = nrm[g];
					const V3 at(r0.dot(x) + org.x, r1.dot(x) + org.y, r2.dot(x) + org.z);
					vp[w] = at;
					vn[w] = V3(n0.dot(nn), n1.dot(nn), n2.dot(nn)).unit();
					if (q) {
						const float k0 = (float)((1.0 - u) * (1.0 - v)), k1 = (float)(u * (1.0 - v)), k2 = (float)(u * v), k3 = (float)((1.0 - u) * v);
						uv[w] = { q[0] * k0 + q[2] * k1 + q[4] * k2 + q[6] * k3, q[1] * k0 + q[3] * k1 + q[5] * k2 + q[7] * k3 };
					} else {
						uv[w] = { (float)(u * ((1.0 - v) * l0 + v * l2)), (float)(v * ((1.0 - u) * l3 + u * l1)) };
					}
					uv2[w] = { (float)u, (float)v };
					col[w] = c;
					c0[w * 4] = (float)fnum[f];
					c0[w * 4 + 1] = (float)level;
					c0[w * 4 + 2] = shows;
					c0[w * 4 + 3] = 0.0f;
					if (bo) {
						bo[w * 4] = rigid;
						bo[w * 4 + 1] = bo[w * 4 + 2] = bo[w * 4 + 3] = 0;
						wo[w * 4] = 1.0f;
						wo[w * 4 + 1] = wo[w * 4 + 2] = wo[w * 4 + 3] = 0.0f;
					}
					if (!begun) box.at = at;
					else box.grow(at);
					begun = true;
					if (!w) bb.at = at;
					bb.grow(at);
				}
			}
		}
		indices((int32_t *)gd::make_packed(gd::item(out, o + 7), T_I32, (int64_t)m * n * n * 6), m, n, 1, vp, flip);
		const int lv = want ? level : 0;
		double *errs = (double *)gd::make_packed(gd::item(out, o + 8), T_F64, lv);
		gd::make_array(gd::item(out, o + 11), lv);
		const void *ls = gd::inside(gd::item(out, o + 11), GDEXTENSION_VARIANT_TYPE_ARRAY);
		const float longest = bb.size.x > bb.size.y ? (bb.size.x > bb.size.z ? bb.size.x : bb.size.z) : (bb.size.y > bb.size.z ? bb.size.y : bb.size.z);
		const double size = maxd(longest, 1e-6);
		double prev = 0.0;
		for (int k = 1; k <= lv; k++) {   // (_lods)
			const int step = 1 << k;
			double err = 0.0;
			for (int f = 0; f < m; f++) {
				const V3 *b = vp + (int64_t)f * V;
				for (int j = 0; j < W; j++) {
					const int j0 = j / step * step, j1 = j0 + step < n ? j0 + step : n;
					const double fv = j1 == j0 ? 0.0 : (double)(j - j0) / (j1 - j0);
					for (int i = 0; i < W; i++) {
						if (i % step == 0 && j % step == 0) continue;
						const int i0 = i / step * step, i1 = i0 + step < n ? i0 + step : n;
						const double fu = i1 == i0 ? 0.0 : (double)(i - i0) / (i1 - i0);
						const V3 q = mixed(mixed(b[j0 * W + i0], b[j0 * W + i1], fu), mixed(b[j1 * W + i0], b[j1 * W + i1], fu), fv);
						err = maxd(err, (b[j * W + i] - q).len());
					}
				}
			}
			err = maxd(err, maxd(prev * 1.001, size * 1e-5));
			prev = err;
			errs[k - 1] = err;
			const int c = n / step;
			indices((int32_t *)gd::make_packed(gd::item(ls, k - 1), T_I32, (int64_t)m * c * c * 6), m, n, step, vp, flip);
		}
	}
	V3 *bx = (V3 *)gd::make_packed(gd::item(out, 0), T_V3, 2);
	bx[0] = box.at;
	bx[1] = box.size;
	gd::mem_free(fnum); gd::mem_free(fglass); gd::mem_free(nrm); gd::mem_free(dv); gd::mem_free(du); gd::mem_free(pos);
	gd::mem_free(el); gd::mem_free(et); gd::mem_free(ep);
}
