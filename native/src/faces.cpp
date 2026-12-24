#include "faces.h"
extern "C" double acos(double);

static const double TURN = 6.2831853071795864769252867666;
static V3 on(const float *t, V3 v) {   // (a Transform3D's)
	return V3(t[0] * v.x + t[1] * v.y + t[2] * v.z + t[9], t[3] * v.x + t[4] * v.y + t[5] * v.z + t[10], t[6] * v.x + t[7] * v.y + t[8] * v.z + t[11]);
}
static V2 uv(double x, double y) { return V2{ (float)x, (float)y }; }
static const V2 Q0 = { 0, 0 }, Q1 = { 1, 0 }, Q2 = { 1, 1 }, Q3 = { 0, 1 };
static double sign(double x) { return x > 0.0 ? 1.0 : (x < 0.0 ? -1.0 : 0.0); }
static float signf32(float x) { return (float)sign((double)x); }
static bool same(float a, float b) {   // (is_equal_approx)
	if (a == b) return true;
	float tol = 0.00001f * __builtin_fabsf(a);
	if (tol < 0.00001f) tol = 0.00001f;
	return __builtin_fabsf(a - b) < tol;
}
static bool near_(V3 a, V3 b) { return same(a.x, b.x) && same(a.y, b.y) && same(a.z, b.z); }
static double number(GDExtensionConstVariantPtr v) { return gd::is_int(v) ? (double)gd::whole(v) : gd::num(v); }

int Faces::tri(V3 a, V3 b, V3 c, V4 col, V3 inner, V2 ua, V2 ub, V2 uc) {
	V3 n = (b - a).cross(c - a);
	if ((double)n.len2() < 1e-12) return 0;
	n = n.unit();
	if (n.dot(per(a + b + c, 3.0) - inner) < 0.0f) {
		n = -n;
		V3 t = b; b = c; c = t;
		V2 w = ub; ub = uc; uc = w;
	}
	// (Godot's front faces wind clockwise seen from the front)
	C.add(Corner{ a, n, col, ua });
	C.add(Corner{ c, n, col, uc });
	C.add(Corner{ b, n, col, ub });
	return 1;
}

int Faces::tri_n(V3 a, V3 b, V3 c, V3 na, V3 nb, V3 nc, V4 col, V2 ua, V2 ub, V2 uc) {
	V3 n = (b - a).cross(c - a);
	if ((double)n.len2() < 1e-12) return 0;
	if (n.dot(na + nb + nc) < 0.0f) {
		V3 t = b; b = c; c = t;
		t = nb; nb = nc; nc = t;
		V2 w = ub; ub = uc; uc = w;
	}
	C.add(Corner{ a, na, col, ua });
	C.add(Corner{ c, nc, col, uc });
	C.add(Corner{ b, nb, col, ub });
	return 1;
}

int Faces::quad(V3 a, V3 b, V3 c, V3 d, V4 col, V3 inner) {
	return tri(a, b, c, col, inner, Q0, Q1, Q2) + tri(a, c, d, col, inner, Q0, Q2, Q3);
}

int Faces::quad_n(V3 a, V3 b, V3 c, V3 d, V3 na, V3 nb, V3 nc, V3 nd, V4 col) {
	return tri_n(a, b, c, na, nb, nc, col, Q0, Q1, Q2) + tri_n(a, c, d, na, nc, nd, col, Q0, Q2, Q3);
}

int Faces::plate(V3 a, V3 b, V3 c, V3 d, double h, V4 col, V3 inner) {
	V3 n = (b - a).cross(d - a).unit();
	if (n.dot((a + c) * 0.5 - inner) < 0.0f) n = -n;
	V3 up = n * h, mid = (a + b + c + d) * 0.25;
	int k = quad(a + up, b + up, c + up, d + up, col, mid - n);
	V3 lo[4] = { a, b, c, d };
	for (int i = 0; i < 4; i++) {
		int j = (i + 1) % 4;
		k += quad(lo[i], lo[j], lo[j] + up, lo[i] + up, col, mid + up * 0.5);
	}
	return k;
}

int Faces::box(V3 size, const float *xf, V4 col) {
	static const int F[6][4] = { { 0, 1, 3, 2 }, { 4, 5, 7, 6 }, { 0, 1, 5, 4 }, { 2, 3, 7, 6 }, { 0, 2, 6, 4 }, { 1, 3, 7, 5 } };
	V3 h = size * 0.5, p[8], o(xf[9], xf[10], xf[11]);
	for (int i = 0; i < 8; i++) p[i] = on(xf, V3(i & 1 ? h.x : -h.x, i & 2 ? h.y : -h.y, i & 4 ? h.z : -h.z));
	int k = 0;
	for (auto &f : F) k += quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], col, o);
	return k;
}

int Faces::panel(V3 mid, V3 right, V3 down, V4 col, V3 facing) {
	V3 a = mid - right - down, b = mid + right - down, c = mid + right + down, d = mid - right + down, inner = mid - facing;
	return tri(a, b, c, col, inner, Q0, Q1, Q2) + tri(a, c, d, col, inner, Q0, Q2, Q3);
}

int Faces::disc(V3 mid, V3 normal, V3 up, double r, V4 col, int64_t seg) {
	V3 right = up.cross(normal).unit() * r, u2 = normal.cross(right).unit() * r;
	int k = 0;
	for (int64_t i = 0; i < seg; i++) {
		double a0 = TURN * (double)i / (double)seg, a1 = TURN * (double)(i + 1) / (double)seg;
		double c0 = cos(a0), s0 = sin(a0), c1 = cos(a1), s1 = sin(a1);
		V3 p0 = mid + right * c0 + u2 * s0, p1 = mid + right * c1 + u2 * s1;
		k += tri(mid, p0, p1, col, mid - normal, uv(0.5, 0.5), uv(0.5 + 0.5 * c0, 0.5 - 0.5 * s0), uv(0.5 + 0.5 * c1, 0.5 - 0.5 * s1));
	}
	return k;
}

int Faces::cyl(V3 a, V3 b, double ra, double rb, V4 col, int64_t seg, bool caps, double phase) {
	if ((double)(b - a).len2() < 1e-8) return 0;
	V3 ax = (b - a).unit();
	V3 side = ax.cross(absd((double)ax.y) < 0.9 ? V3(0.0f, 1.0f, 0.0f) : V3(1.0f, 0.0f, 0.0f)).unit();
	V3 up = ax.cross(side);
	int k = 0;
	for (int64_t i = 0; i < seg; i++) {
		double a0 = TURN * (double)i / (double)seg + phase, a1 = TURN * (double)(i + 1) / (double)seg + phase;
		V3 d0 = side * cos(a0) + up * sin(a0), d1 = side * cos(a1) + up * sin(a1);
		k += quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, col, (a + b) * 0.5);
		if (caps) {
			k += tri(a, a + d0 * ra, a + d1 * ra, col, a + ax, Q0, Q0, Q0);
			k += tri(b, b + d1 * rb, b + d0 * rb, col, b - ax, Q0, Q0, Q0);
		}
	}
	return k;
}

int64_t Faces::loft(const GDExtensionConstVariantPtr *a) {
	const void *keys = gd::inside(a[0], GDEXTENSION_VARIANT_TYPE_ARRAY);
	int64_t nk = gd::count(keys, GDEXTENSION_VARIANT_TYPE_ARRAY);
	List<int32_t> zone;
	zone.take(a[1], T_I32);
	bool cap[2] = { gd::yes(a[2]), gd::yes(a[3]) };
	int seg = (int)gd::whole(a[4]);
	double g = gd::num(a[5]), tone = gd::num(a[6]);
	int last = (int)nk - 1;
	int64_t out = 0;
	Grow<V3> mid, P, N, M;
	if (last >= 1 && zone.n >= last && seg > 0) {
		P.room(nk * seg);
		N.room(nk * seg);
		for (int64_t i = 0; i < nk; i++) {
			const void *k = gd::inside(gd::item(keys, i), GDEXTENSION_VARIANT_TYPE_ARRAY);
			V3 o = gd::vec3(gd::item(k, 0)), r = gd::vec3(gd::item(k, 1)), u = gd::vec3(gd::item(k, 2));
			double sq = number(gd::item(k, 3)), e = sq - 1.0;
			mid.add(o);
			V3 ru = r.unit(), uu = u.unit();
			double rl = maxd((double)r.len(), 1e-4), ul = maxd((double)u.len(), 1e-4);
			for (int j = 0; j < seg; j++) {
				double t = TURN * (double)j / (double)seg, c = cos(t), s = sin(t);
				float x = (float)(absd(c) > 1e-6 ? sign(c) * pow(absd(c), 2.0 / sq) : 0.0);
				float y = (float)(absd(s) > 1e-6 ? sign(s) * pow(absd(s), 2.0 / sq) : 0.0);
				P.add(o + r * (double)x + u * (double)y);
				N.add(per(ru * (double)signf32(x) * pow(absd((double)x), e), rl) + per(uu * (double)signf32(y) * pow(absd((double)y), e), ul));
			}
		}
		// (closed on itself - a station's ring: smooth over its join)
		bool ring = last > 3 && near_(mid[0], mid[last]);
		M.room(nk * seg);
		for (int i = 0; i <= last; i++) {
			int hi = ring && i == last ? 1 : (i + 1 < last ? i + 1 : last), lo = ring && i == 0 ? last - 1 : (i > 0 ? i - 1 : 0);
			for (int j = 0; j < seg; j++) {
				V3 al = (P[hi * seg + j] - P[lo * seg + j]).unit(), n = N[i * seg + j];
				M.add((n - al * (double)n.dot(al)).unit());
			}
		}
		for (int i = 0; i < last; i++) {
			V4 col = { (float)((double)zone[i] / 16.0), (float)g, (float)tone, 1.0f };
			const V3 *p = &P[i * seg], *q = p + seg, *n = &M[i * seg], *m = n + seg;
			for (int j = 0; j < seg; j++) {
				int o = (j + 1) % seg;
				out += quad_n(p[j], p[o], q[o], q[j], n[j], n[o], m[o], m[j], col);
			}
		}
		for (int e = 0; e < 2; e++) {
			if (!cap[e]) continue;
			int i = e == 0 ? 0 : last;
			V4 col = { (float)((double)zone[i < last - 1 ? i : last - 1] / 16.0), 0.0f, (float)tone, 1.0f };
			V3 in = mid[e == 0 ? 1 : last - 1];
			in = in + (in - mid[i]) * 0.01;
			for (int j = 1; j < seg - 1; j++) out += tri(P[i * seg], P[i * seg + j], P[i * seg + j + 1], col, in, Q0, Q0, Q0);
		}
	}
	zone.drop();
	return out;
}

// --- a ship's armour ---
struct Side { V3 p[5], n[5]; int k = 0; };   // (a rounded ring's side: its points)
struct Hoops {
	const V3 *r;
	int rings, n;
	const bool *skip;
	bool fine;
	const V3 *ring(int i) const { return r + i * n; }
	V3 mid(const V3 *p) const {
		V3 c;
		for (int i = 0; i < n; i++) c = c + p[i];
		return per(c, (double)n);
	}
	static float slope1(float a, float b) { return (double)a * (double)b <= 0.0 ? 0.0f : (float)(2.0 * (double)a * (double)b / ((double)a + (double)b)); }
	static V3 slope(V3 a, V3 b) { return V3(slope1(a.x, b.x), slope1(a.y, b.y), slope1(a.z, b.z)); }
	void at(int i, double f, V3 *o) const {
		int last = rings - 1;
		const V3 *a = ring(i), *b = ring(i + 1);
		if (f <= 0.0 || f >= 1.0) {
			for (int k = 0; k < n; k++) o[k] = f <= 0.0 ? a[k] : b[k];
			return;
		}
		const V3 *p = ring(i > 0 ? i - 1 : 0), *q = ring(i + 2 < last ? i + 2 : last);
		double f2 = f * f, f3 = f2 * f;
		for (int k = 0; k < n; k++) {
			V3 A = a[k], B = b[k], d = B - A;
			double h = maxd((double)d.len(), 1e-4);
			V3 d0 = i > 0 ? (A - p[k]) * (h / maxd((double)(p[k] - A).len(), 1e-4)) : d;
			V3 d1 = i + 2 <= last ? (q[k] - B) * (h / maxd((double)(q[k] - B).len(), 1e-4)) : d;
			V3 m0 = i == 0 ? d : slope(d0, d), m1 = i + 2 > last ? d : slope(d, d1);
			o[k] = A * (2.0 * f3 - 3.0 * f2 + 1.0) + m0 * (f3 - 2.0 * f2 + f) + B * (3.0 * f2 - 2.0 * f3) + m1 * (f3 - f2);
		}
	}
	void round(const V3 *ring, Side *o) const {
		static const double U1[3] = { 0.5, 0.75, 1.0 }, U2[2] = { 0.5, 1.0 }, W1[2] = { 0.25, 0.5 }, W2[1] = { 0.5 };
		for (int j = 0; j < n; j++) {
			Side &s = o[j];
			s.k = 0;
			if (skip[j]) continue;
			int before = (j + n - 1) % n, after = (j + 1) % n;
			V3 a = ring[j], b = ring[after], m = (a + b) * 0.5;
			V3 ma = (ring[before] + a) * 0.5, mb = (b + ring[(j + 2) % n]) * 0.5;
			for (int q = 0; q < (fine ? 3 : 2); q++) {
				double u = fine ? U1[q] : U2[q];
				s.p[s.k++] = skip[before] ? mixed(a, m, (u - 0.5) * 2.0) : ma * (1.0 - u) * (1.0 - u) + a * 2.0 * u * (1.0 - u) + m * u * u;
			}
			for (int q = 0; q < (fine ? 2 : 1); q++) {
				double u = fine ? W1[q] : W2[q];
				s.p[s.k++] = skip[after] ? mixed(m, b, u * 2.0) : m * (1.0 - u) * (1.0 - u) + b * 2.0 * u * (1.0 - u) + mb * u * u;
			}
		}
	}
	void norms(Side *c, const Side *fore, const Side *aft, V3 mid) const {
		for (int j = 0; j < n; j++) {
			Side &l = c[j];
			const Side &pv = c[(j + n - 1) % n], &nx = c[(j + 1) % n];
			for (int k = 0; k < l.k; k++) {
				V3 p0 = l.p[k > 0 ? k - 1 : 0], p1 = l.p[k + 1 < l.k ? k + 1 : l.k - 1];
				if (k == 0 && pv.k) p0 = pv.p[pv.k - 2];
				else if (k == l.k - 1 && nx.k) p1 = nx.p[1];
				V3 v = (p1 - p0).cross(aft[j].p[k] - fore[j].p[k]);
				v = (double)v.len2() > 1e-14 ? v.unit() : (l.p[k] - mid).unit();
				l.n[k] = v.dot(l.p[k] - mid) < 0.0f ? -v : v;
			}
		}
	}
};

static double apart(V3 a, V3 b) { return (double)(b - a).len(); }

int64_t Faces::shell(const GDExtensionConstVariantPtr *a) {
	List<V3> pts;
	List<int32_t> zones, off;
	pts.take(a[0], T_V3);
	zones.take(a[2], T_I32);
	off.take(a[3], T_I32);
	int n = (int)gd::whole(a[1]);
	bool cap[2] = { gd::yes(a[4]), gd::yes(a[5]) };
	int64_t cap_zone = gd::whole(a[6]);
	double groove = gd::num(a[7]), depth = gd::num(a[8]);
	float tone = (float)gd::num(a[9]);
	int64_t out = 0;
	int rings = n > 0 ? pts.n / n : 0;
	auto col = [&](int64_t z) { return V4{ (float)((double)z / 16.0), 0.0f, tone, 1.0f }; };
	if (rings >= 2 && n >= 3 && zones.n >= (rings - 1) * n) {
		bool *skip = (bool *)gd::mem_alloc((size_t)n);
		for (int j = 0; j < n; j++) skip[j] = false;
		for (int i = 0; i < off.n; i++) if (off[i] >= 0 && off[i] < n) skip[off[i]] = true;
		Hoops H = { pts.p, rings, n, skip, n < 8 };
		Side *mem = (Side *)gd::mem_alloc(sizeof(Side) * (size_t)n * 6);
		Side *cs[4] = { mem, mem + n, mem + 2 * n, mem + 3 * n }, *fore = mem + 4 * n, *aft = mem + 5 * n;
		V3 *raw = (V3 *)gd::mem_alloc(sizeof(V3) * (size_t)n * 3), *other = raw + n, *between = raw + 2 * n;
		int last = rings - 2;
		for (int i = 0; i <= last; i++) {
			V3 mi = H.mid(H.ring(i)), mj = H.mid(H.ring(i + 1));
			double ln = maxd(apart(mi, mj), 0.01), g = mind(groove / ln, 0.3);
			double f0 = i == 0 ? 0.0 : g, f1 = i == last ? 1.0 : 1.0 - g;
			int rows = ln > apart(mi, H.ring(i)[0]) * 0.7 ? 3 : 2;
			for (int k = 0; k <= rows; k++) {
				double f = lerpd(f0, f1, (double)k / (double)rows);
				H.at(i, maxd(f - 0.05, 0.0), other);
				H.round(other, fore);
				H.at(i, mind(f + 0.05, 1.0), other);
				H.round(other, aft);
				H.at(i, f, raw);
				H.round(raw, cs[k]);
				H.norms(cs[k], fore, aft, H.mid(raw));
			}
			for (int k = 0; k < rows; k++) {
				for (int j = 0; j < n; j++) {
					const Side &p = cs[k][j], &q = cs[k + 1][j];
					V4 c = col(zones[i * n + j]);
					for (int s = 0; s < p.k - 1; s++) out += quad_n(p.p[s], p.p[s + 1], q.p[s + 1], q.p[s], p.n[s], p.n[s + 1], q.n[s + 1], q.n[s], c);
				}
			}
			if (i < last) {   // (the groove after it: down and up)
				double gn = mind(groove / maxd(apart(mj, H.mid(H.ring(i + 2))), 0.01), 0.3);
				H.at(i, f1, raw);
				H.at(i + 1, gn, other);
				for (int k = 0; k < n; k++) between[k] = mixed(raw[k], other[k], 0.5);
				H.round(raw, cs[0]);
				H.round(other, cs[2]);
				V3 c = H.mid(between);
				for (int k = 0; k < n; k++) {   // (_in)
					V3 p = between[k], v = c - p;
					float by = (float)mind(depth, apart(p, c) * 0.5), l = v.len();
					between[k] = l <= by || l < 0.00001f ? c : p + V3(v.x / l * by, v.y / l * by, v.z / l * by);
				}
				H.round(between, cs[1]);
				for (int w = 0; w < 2; w++) {
					for (int j = 0; j < n; j++) {
						const Side &p = cs[w][j], &q = cs[w + 1][j];
						for (int s = 0; s < p.k - 1; s++) out += quad(p.p[s], p.p[s + 1], q.p[s + 1], q.p[s], col(gd::whole(a[10])), mj);
					}
				}
			}
		}
		Grow<V3> line;
		for (int e = 0; e < 2; e++) {
			if (!cap[e]) continue;
			const V3 *r = H.ring(e == 0 ? 0 : last + 1);
			V3 mid = H.mid(r), way = (mid - H.mid(H.ring(e == 0 ? 1 : last))).unit();
			H.round(r, cs[0]);
			line.n = 0;
			for (int j = 0; j < n; j++)
				for (int q = 0; q < cs[0][j].k; q++)
					if (line.n == 0 || apart(line[line.n - 1], cs[0][j].p[q]) > 1e-4) line.add(cs[0][j].p[q]);
			if (line.n == 0) continue;
			if (apart(line[0], line[line.n - 1]) < 1e-4) line.n--;
			int64_t m = line.n;
			if (m % 2 == 1) {
				line.add(mixed(line[m - 1], line[0], 0.5));
				m++;
			}
			for (int64_t q = 0; q < m; q += 2) out += quad(mid, line[q], line[q + 1], line[(q + 2) % m], col(cap_zone), mid - way);
		}
		gd::mem_free(skip);
		gd::mem_free(mem);
		gd::mem_free(raw);
	}
	pts.drop();
	zones.drop();
	off.drop();
	return out;
}

int64_t Faces::copy(const GDExtensionConstVariantPtr *a) {
	const void *av = gd::inside(a[0], T_V3), *an = gd::inside(a[1], T_V3), *ac = gd::inside(a[2], T_COL), *au = gd::inside(a[3], T_V2);
	int64_t n = gd::count(av, T_V3);
	if (n <= 0 || gd::count(an, T_V3) < n || gd::count(ac, T_COL) < n) return 0;
	const V3 *v = (const V3 *)gd::first(av, T_V3), *m = (const V3 *)gd::first(an, T_V3);
	const V4 *c = (const V4 *)gd::first(ac, T_COL);
	const V2 *u = gd::count(au, T_V2) >= n ? (const V2 *)gd::first(au, T_V2) : nullptr;
	const float *t = gd::placing(a[4]), *b = gd::placing(a[5]);
	bool one = gd::yes(a[6]);
	C.room(C.n + n);
	for (int64_t i = 0; i < n; i++) {
		V3 w(b[0] * m[i].x + b[1] * m[i].y + b[2] * m[i].z, b[3] * m[i].x + b[4] * m[i].y + b[5] * m[i].z, b[6] * m[i].x + b[7] * m[i].y + b[8] * m[i].z);
		C.add(Corner{ on(t, v[i]), one ? w.unit() : w, c[i], u ? u[i] : Q0 });
	}
	return n / 3;
}

void Faces::index() {
	if (indexed || C.n == 0) return;
	indexed = true;
	int64_t cap = 64;
	while (cap < C.n * 2) cap *= 2;
	int32_t *slot = (int32_t *)gd::mem_alloc(sizeof(int32_t) * (size_t)cap);
	for (int64_t i = 0; i < cap; i++) slot[i] = -1;
	I.room(C.n);
	int32_t kept = 0;
	for (int64_t i = 0; i < C.n; i++) {
		uint32_t w[sizeof(Corner) / 4];
		__builtin_memcpy(w, &C[i], sizeof(Corner));
		uint64_t h = 1469598103934665603ull;
		for (uint32_t x : w) h = (h ^ x) * 1099511628211ull;
		h ^= h >> 32;
		int64_t s = (int64_t)(h & (uint64_t)(cap - 1));
		while (slot[s] >= 0 && __builtin_memcmp(&C[slot[s]], w, sizeof(Corner)) != 0) s = (s + 1) & (cap - 1);
		if (slot[s] < 0) {
			slot[s] = kept;
			C[kept++] = C[i];
		}
		I.add(slot[s]);
	}
	C.n = kept;
	gd::mem_free(slot);
}

void Faces::arrays(GDExtensionVariantPtr r) {
	gd::make_array(r, 13);
	if (C.n == 0) return;
	const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	V3 *p = (V3 *)gd::make_packed(gd::item(o, 0), T_V3, C.n), *n = (V3 *)gd::make_packed(gd::item(o, 1), T_V3, C.n);
	V4 *c = (V4 *)gd::make_packed(gd::item(o, 3), T_COL, C.n);
	V2 *u = (V2 *)gd::make_packed(gd::item(o, 4), T_V2, C.n);
	for (int64_t i = 0; i < C.n; i++) {
		p[i] = C[i].p;
		n[i] = C[i].n;
		c[i] = C[i].c;
		u[i] = C[i].u;
	}
	if (indexed) __builtin_memcpy(gd::make_packed(gd::item(o, 12), T_I32, I.n), I.p, sizeof(int32_t) * (size_t)I.n);
}

void Skin::setup(GDExtensionConstVariantPtr v) {
	List<double> l;
	l.take(v, T_F64);
	S.n = 0;
	for (int i = 0; i < l.n; i++) S.add(l[i]);
	l.drop();
}

void Skin::sec(double z, double *o) const {
	int64_t n = count();
	if (n == 0) { for (int i = 0; i < 7; i++) o[i] = 0.0; return; }
	const double *s = S.p, *from = nullptr;
	if (z <= s[0]) from = s;
	else {
		for (int64_t k = 0; k < n - 1; k++) {
			const double *a = s + k * 7, *b = a + 7;
			if (z <= b[0]) {
				double f = (z - a[0]) / maxd(b[0] - a[0], 1e-5);
				o[0] = z;
				for (int i = 1; i < 7; i++) o[i] = lerpd(a[i], b[i], f);
				return;
			}
		}
		from = s + (n - 1) * 7;
	}
	for (int i = 0; i < 7; i++) o[i] = from[i];
}

V3 Skin::at(const double *s, double t) {
	double a = TURN * t, sx = sin(a), cy = cos(a), e = cy >= 0.0 ? s[5] : s[6];
	double x = s[1] * sign(sx) * pow(absd(sx), 2.0 / e), y;
	if (cy >= 0.0) y = s[4] + (s[2] - s[4]) * pow(cy, 2.0 / e);
	else y = s[4] - (s[4] - s[3]) * pow(-cy, 2.0 / e);
	return V3(x, y, s[0]);
}

V3 Skin::nrm(double z, double t) const {
	if (count() == 0) return V3(0.0f, 1.0f, 0.0f);
	double e = 0.004, dz = maxd((S[(count() - 1) * 7] - S[0]) * 0.004, 0.01);
	V3 n = (pt(z, t + e) - pt(z, t - e)).cross(pt(z + dz, t) - pt(z - dz, t));
	if ((double)n.len2() < 1e-12) return V3(0.0f, 1.0f, 0.0f);
	n = n.unit();
	double s[7];
	sec(z, s);
	if (n.dot(at(s, t) - V3(0.0, s[4], z)) < 0.0f) n = -n;
	return n;
}

double Skin::hw_at(double z, double y) const {
	double s[7];
	sec(z, s);
	bool up = y >= s[4];
	double e = up ? s[5] : s[6], span = up ? s[2] - s[4] : s[4] - s[3];
	double f = clampd(absd(y - s[4]) / maxd(span, 1e-4), 0.0, 1.0), cy = pow(f, e * 0.5);
	return s[1] * pow(__builtin_sqrt(maxd(1.0 - cy * cy, 0.0)), 2.0 / e);
}

double Skin::t_at(double z, double y) const {
	double s[7];
	sec(z, s);
	bool up = y >= s[4];
	double e = up ? s[5] : s[6], span = up ? s[2] - s[4] : s[4] - s[3];
	double cy = pow(clampd(absd(y - s[4]) / maxd(span, 1e-4), 0.0, 1.0), e * 0.5);
	return acos(clampd(up ? cy : -cy, -1.0, 1.0)) / TURN;
}
