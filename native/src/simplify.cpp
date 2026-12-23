#include "simplify.h"

namespace {
struct Col { float r, g, b, a; };
static const double INF_ = __builtin_inf();

bool near_eq(float a, float b) {   // (Math::is_equal_approx, floats)
	if (a == b) return true;
	const float eps = (float)0.00001;
	float tol = eps * __builtin_fabsf(a);
	if (tol < eps) tol = eps;
	return __builtin_fabsf(a - b) < tol;
}
bool same(const Col &a, const Col &b) { return near_eq(a.r, b.r) && near_eq(a.g, b.g) && near_eq(a.b, b.b) && near_eq(a.a, b.a); }
float snap(float v, float s) { return s != 0 ? (float)floor((double)(v / s + 0.5f)) * s : v; }
V3 low(V3 a, V3 b) { return V3(a.x < b.x ? a.x : b.x, a.y < b.y ? a.y : b.y, a.z < b.z ? a.z : b.z); }
V3 high(V3 a, V3 b) { return V3(a.x > b.x ? a.x : b.x, a.y > b.y ? a.y : b.y, a.z > b.z ? a.z : b.z); }
uint32_t bits(float f) { uint32_t u; f += 0.0f; __builtin_memcpy(&u, &f, 4); return u; }
uint64_t mix(uint64_t h) { h ^= h >> 33; h *= 0xff51afd7ed558ccdull; h ^= h >> 33; h *= 0xc4ceb9fe1a85ec53ull; return h ^ (h >> 33); }
void half(uint8_t *at, double value) {   // (PackedByteArray.encode_half: Math::make_half_float)
	float f = (float)value;
	uint32_t x;
	__builtin_memcpy(&x, &f, 4);
	uint32_t sign = x >> 31, man = x & ((1u << 23) - 1), ex = x & (0xFFu << 23);
	uint16_t h;
	if (ex >= 0x47800000u) h = (uint16_t)((sign << 15) | (0x1Fu << 10) | ((man && ex == (0xFFu << 23) ? (1u << 23) - 1 : 0u) >> 13));
	else if (ex <= 0x38000000u) h = 0;
	else h = (uint16_t)((sign << 15) | ((ex - 0x38000000u) >> 13) | (man >> 13));
	__builtin_memcpy(at, &h, 2);
}
double sign(double v) { return v > 0 ? 1.0 : (v < 0 ? -1.0 : 0.0); }
V2 oct(V3 n) {
	double a = absd(n.x) + absd(n.y) + absd(n.z);
	if (a < 1e-9) return { 0, 0 };
	float k = (float)a;
	V2 p = { n.x / k, n.y / k };
	if (n.z < 0.0f) p = { (float)((1.0 - absd(p.y)) * sign(p.x)), (float)((1.0 - absd(p.x)) * sign(p.y)) };
	return p;
}

struct Tris { int *p; int n, cap; };   // (a vertex's triangles)
struct Best { double cost; int v; double err; };

struct Work {
	// What's given (read in place: the caller's arrays live through the call).
	const V3 *vs, *ns;
	const Col *cs;
	const int32_t *ix;
	int nv, nn, nc, full;
	double seam_cost, border, flip, slack;
	// What's made: all of it from blocks given back at once.
	struct Block { Block *next; size_t used, size; };
	Block *blocks = nullptr;
	int nw = 0;
	V3 *wv;
	int32_t *weld, *wt, *tdeath, *vdeath, *target, *mstart, *mlist, *stamp, *hu, *cand;
	uint8_t *seam, *inheap;
	double *q, *hc, *costs, *errs;
	Tris *vt;
	int hn = 0, hcap = 0, mark = 0;

	void *raw(size_t n) {
		n = (n + 15) & ~(size_t)15;
		if (!blocks || blocks->used + n > blocks->size) {
			size_t size = n > (1u << 20) ? n : (1u << 20);
			Block *b = (Block *)gd::mem_alloc(size + 16 + sizeof(Block));
			b->next = blocks;
			b->used = 0;
			b->size = size;
			blocks = b;
		}
		uint8_t *at = (uint8_t *)(((uintptr_t)(blocks + 1) + 15) & ~(uintptr_t)15) + blocks->used;
		blocks->used += n;
		return at;
	}
	template <class T> T *some(int64_t n) {
		T *p = (T *)raw(sizeof(T) * (size_t)(n > 0 ? n : 1));
		__builtin_memset((void *)p, 0, sizeof(T) * (size_t)(n > 0 ? n : 1));
		return p;
	}
	void done() {
		while (blocks) {
			Block *n = blocks->next;
			gd::mem_free(blocks);
			blocks = n;
		}
	}
	static int power(int64_t n) { int p = 16; while (p < n * 2) p *= 2; return p; }

	void add_tri(int v, int t) {
		Tris &l = vt[v];
		if (l.n == l.cap) {
			int cap = l.cap ? l.cap * 2 : 8;
			int *p = (int *)raw(sizeof(int) * (size_t)cap);
			if (l.n) __builtin_memcpy(p, l.p, sizeof(int) * (size_t)l.n);
			l.p = p;
			l.cap = cap;
		}
		l.p[l.n++] = t;
	}

	void welded() {
		V3 lo((float)INF_, (float)INF_, (float)INF_), hi = -lo;
		for (int i = 0; i < nv; i++) { lo = low(lo, vs[i]); hi = high(hi, vs[i]); }
		float qs = (float)maxd((double)(hi - lo).len() * 1e-5, 1e-6);
		wv = some<V3>(nv);
		weld = some<int32_t>(nv);
		seam = some<uint8_t>(nv);
		int32_t *first = some<int32_t>(nv);
		V3 *keys = some<V3>(nv);
		int size = power(nv);
		int32_t *slot = some<int32_t>(size);   // (welded + 1)
		for (int i = 0; i < nv; i++) {
			V3 k(snap(vs[i].x, qs), snap(vs[i].y, qs), snap(vs[i].z, qs));
			uint64_t h = mix(((uint64_t)bits(k.x) << 32 | bits(k.y)) ^ mix(bits(k.z)));
			int s = (int)(h & (uint64_t)(size - 1)), w = -1;
			while (slot[s]) {
				const V3 &o = keys[slot[s] - 1];
				if (o.x == k.x && o.y == k.y && o.z == k.z) { w = slot[s] - 1; break; }
				s = (s + 1) & (size - 1);
			}
			if (w < 0) {
				w = nw++;
				slot[s] = w + 1;
				keys[w] = k;
				wv[w] = vs[i];
				first[w] = i;
			} else if (nc && !same(cs[i], cs[first[w]])) seam[w] = 1;
			weld[i] = w;
		}
		mstart = some<int32_t>(nw + 1);   // (each one's originals, in order)
		mlist = some<int32_t>(nv);
		for (int i = 0; i < nv; i++) mstart[weld[i] + 1]++;
		for (int w = 0; w < nw; w++) mstart[w + 1] += mstart[w];
		int32_t *fill = some<int32_t>(nw);
		for (int i = 0; i < nv; i++) { int w = weld[i]; mlist[mstart[w] + fill[w]++] = i; }
		wt = some<int32_t>((int64_t)full * 3);
		tdeath = some<int32_t>(full);
		vt = some<Tris>(nw);
		for (int t = 0; t < full; t++) {
			int a = weld[ix[t * 3]], b = weld[ix[t * 3 + 1]], c = weld[ix[t * 3 + 2]];
			wt[t * 3] = a; wt[t * 3 + 1] = b; wt[t * 3 + 2] = c;
			if (a == b || b == c || a == c) { tdeath[t] = -1; continue; }
			add_tri(a, t); add_tri(b, t); add_tri(c, t);
		}
	}

	void add(int w, V3 nf, double d, double a) {
		double *o = q + (int64_t)w * 10, x = nf.x, y = nf.y, z = nf.z;
		o[0] += a * x * x; o[1] += a * x * y; o[2] += a * x * z; o[3] += a * x * d; o[4] += a * y * y;
		o[5] += a * y * z; o[6] += a * y * d; o[7] += a * z * z; o[8] += a * z * d; o[9] += a * d * d;
	}

	void quadrics() {
		q = some<double>((int64_t)nw * 10);
		int size = power((int64_t)full * 3);
		struct Edge { int64_t key; int32_t code; };
		Edge *edges = (Edge *)some<Edge>((int64_t)full * 3);   // (in the order first met: the sums' order)
		int32_t *slot = some<int32_t>(size);
		int ne = 0;
		for (int t = 0; t < full; t++) {
			if (tdeath[t]) continue;
			int a = wt[t * 3], b = wt[t * 3 + 1], c = wt[t * 3 + 2];
			V3 nf = (wv[b] - wv[a]).cross(wv[c] - wv[a]);
			float l = nf.len();
			if ((double)l < 1e-12) continue;
			nf = V3(nf.x / l, nf.y / l, nf.z / l);
			double d = -(double)nf.dot(wv[a]);
			add(a, nf, d, 1.0); add(b, nf, d, 1.0); add(c, nf, d, 1.0);
			for (int k = 0; k < 3; k++) {
				int e0 = wt[t * 3 + k], e1 = wt[t * 3 + (k + 1) % 3];
				int64_t key = (int64_t)(e0 < e1 ? e0 : e1) * nw + (e0 > e1 ? e0 : e1);
				int s = (int)(mix((uint64_t)key) & (uint64_t)(size - 1));
				while (slot[s] && edges[slot[s] - 1].key != key) s = (s + 1) & (size - 1);
				if (slot[s]) edges[slot[s] - 1].code = -1;
				else { edges[ne] = { key, t * 4 + k }; slot[s] = ++ne; }
			}
		}
		for (int i = 0; i < ne; i++) {
			int code = edges[i].code;
			if (code < 0) continue;
			int t = code >> 2, k = code & 3;
			int ia = wt[t * 3 + k], ib = wt[t * 3 + (k + 1) % 3];
			V3 pa = wv[ia], dd = wv[ib] - pa;
			V3 bn = dd.cross(dd.cross(wv[wt[t * 3 + (k + 2) % 3]] - pa));
			if ((double)bn.len() < 1e-12) continue;
			bn = bn.unit();
			double d = -(double)bn.dot(pa);
			add(ia, bn, d, border); add(ib, bn, d, border);
		}
	}

	Best best(int u) {
		V3 p = wv[u];
		Tris &mine = vt[u];
		int live = 0;
		for (int i = 0; i < mine.n; i++) if (!tdeath[mine.p[i]]) mine.p[live++] = mine.p[i];
		mine.n = live;
		int m = ++mark, n = 0;
		for (int i = 0; i < live; i++) {
			for (int k = 0; k < 3; k++) {
				int c = wt[mine.p[i] * 3 + k];
				if (c != u && stamp[c] != m) { stamp[c] = m; cand[n++] = c; }
			}
		}
		const double *a = q + (int64_t)u * 10;
		for (int ci = 0; ci < n; ci++) {
			int v = cand[ci];
			V3 pv = wv[v];
			const double *b = q + (int64_t)v * 10;
			double x = pv.x, y = pv.y, z = pv.z;
			double e = (a[0] + b[0]) * x * x + 2.0 * (a[1] + b[1]) * x * y + 2.0 * (a[2] + b[2]) * x * z
				+ 2.0 * (a[3] + b[3]) * x + (a[4] + b[4]) * y * y + 2.0 * (a[5] + b[5]) * y * z
				+ 2.0 * (a[6] + b[6]) * y + (a[7] + b[7]) * z * z + 2.0 * (a[8] + b[8]) * z + (a[9] + b[9]);
			double e2 = maxd(e, 0.0);
			errs[ci] = e2;
			costs[ci] = e2 * (seam[u] && !seam[v] ? seam_cost : 1.0) + (double)(pv - p).len2() * 1e-6;
		}
		while (true) {
			int bi = -1;
			double low_ = INF_;
			for (int ci = 0; ci < n; ci++) if (costs[ci] < low_) { low_ = costs[ci]; bi = ci; }
			if (bi < 0) return { INF_, -1, 0.0 };
			int v = cand[bi];
			V3 pv = wv[v];
			bool ok = true;
			for (int i = 0; i < live; i++) {
				const int32_t *w = wt + mine.p[i] * 3;
				if (w[0] == v || w[1] == v || w[2] == v) continue;
				V3 pa = wv[w[0]], pb = wv[w[1]], pc = wv[w[2]];
				V3 n0 = (pb - pa).cross(pc - pa);
				if (w[0] == u) pa = pv;
				else if (w[1] == u) pb = pv;
				else pc = pv;
				V3 n1 = (pb - pa).cross(pc - pa);
				double l0 = n0.len(), l1 = n1.len();
				if (l0 > 1e-12 && (l1 < l0 * 1e-3 || (double)n0.dot(n1) < flip * l0 * l1)) { ok = false; break; }
			}
			if (ok) return { low_, v, errs[bi] };
			costs[bi] = INF_;
		}
	}

	void push(double c, int u) {   // (a vertex is in it once at most: nw is room enough)
		inheap[u] = 1;
		int i = hn++;
		hc[i] = c;
		hu[i] = u;
		while (i > 0) {
			int pi = (i - 1) >> 1;
			if (hc[pi] <= hc[i]) break;
			swap(pi, i);
			i = pi;
		}
	}
	void swap(int a, int b) {
		double c = hc[a]; hc[a] = hc[b]; hc[b] = c;
		int32_t u = hu[a]; hu[a] = hu[b]; hu[b] = u;
	}
	int pop() {
		int top = hu[0], n = --hn, i = 0;
		hc[0] = hc[n];
		hu[0] = hu[n];
		while (true) {
			int l = i * 2 + 1;
			if (l >= n) break;
			int m = l;
			if (l + 1 < n && hc[l + 1] < hc[l]) m = l + 1;
			if (hc[i] <= hc[m]) break;
			swap(m, i);
			i = m;
		}
		return top;
	}

	int member(int w, int o) const {
		int best_ = mlist[mstart[w]];
		double bd = -INF_;
		for (int i = mstart[w]; i < mstart[w + 1]; i++) {
			int c = mlist[i];
			double d = nn ? (double)ns[c].dot(ns[o]) : 0.0;
			if (nc && same(cs[c], cs[o])) d += 4.0;
			if (d > bd) { bd = d; best_ = c; }
		}
		return best_;
	}
};
struct Level { int step, tris; double err; };

bool stopped(GDExtensionConstVariantPtr stop) {
	const void *s = gd::inside(stop, GDEXTENSION_VARIANT_TYPE_ARRAY);
	return gd::count(s, GDEXTENSION_VARIANT_TYPE_ARRAY) > 0 && gd::yes(gd::item(s, 0));
}
}

void Simplify::chain(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	Work k;
	auto given = [](GDExtensionConstVariantPtr v, GDExtensionVariantType t, int &n) -> const void * {
		const void *p = gd::inside(v, t);
		n = (int)gd::count(p, t);
		return n ? gd::first(p, t) : nullptr;
	};
	int ni, np;
	k.vs = (const V3 *)given(a[0], T_V3, k.nv);
	k.ns = (const V3 *)given(a[1], T_V3, k.nn);
	k.cs = (const Col *)given(a[2], T_COL, k.nc);
	k.ix = (const int32_t *)given(a[3], T_I32, ni);
	const double *par = (const double *)given(a[4], T_F64, np);
	k.full = ni / 3;
	bool whole = np == 8 && k.nv > 0 && (!k.nn || k.nn == k.nv) && (!k.nc || k.nc == k.nv);
	for (int i = 0; whole && i < k.full * 3; i++) whole = k.ix[i] >= 0 && k.ix[i] < k.nv;
	if (!whole) { gd::make_array(r, 0); return; }
	const double step = par[0], never = par[7];
	const int floor_n = (int)par[1], most = (int)par[2];
	k.seam_cost = par[3]; k.border = par[4]; k.flip = par[5]; k.slack = par[6];
	k.welded();
	k.quadrics();
	const int nw = k.nw, full = k.full, nv = k.nv;
	int live = 0;
	for (int t = 0; t < full; t++) if (!k.tdeath[t]) live++;
	int next = (int)(live * (1.0 - step));
	k.vdeath = k.some<int32_t>(nw);
	k.target = k.some<int32_t>(nw);
	for (int w = 0; w < nw; w++) k.target[w] = -1;
	k.inheap = k.some<uint8_t>(nw);
	k.stamp = k.some<int32_t>(nw);
	k.cand = k.some<int32_t>(nw);
	k.costs = k.some<double>(nw);
	k.errs = k.some<double>(nw);
	k.hc = k.some<double>(nw + 1);
	k.hu = k.some<int32_t>(nw + 1);
	int32_t *near = k.some<int32_t>(nw);
	Level *levels = k.some<Level>(most + 1);
	int nl = 0;
	for (int u = 0; u < nw; u++) {
		Best b = k.best(u);
		if (b.v >= 0) k.push(b.cost, u);
	}
	int s = 0;
	double err = 0.0;
	while (k.hn > 0 && live > floor_n) {
		if (s % 512 == 0 && stopped(a[5])) { k.done(); gd::make_array(r, 0); return; }
		double c = k.hc[0];
		int u = k.pop();
		k.inheap[u] = 0;
		if (k.vdeath[u]) continue;
		Best b = k.best(u);
		int v = b.v;
		if (v < 0) continue;
		if (k.hn > 0 && b.cost > k.hc[0] * k.slack + 1e-12 && b.cost > c) { k.push(b.cost, u); continue; }
		s++;
		k.vdeath[u] = s;
		k.target[u] = v;
		int m = ++k.mark, nnear = 0;
		for (int i = 0; i < k.vt[u].n; i++) {
			int t = k.vt[u].p[i];
			if (k.tdeath[t]) continue;
			int32_t *w = k.wt + t * 3;
			int was[3] = { w[0], w[1], w[2] };
			if (was[0] == v || was[1] == v || was[2] == v) { k.tdeath[t] = s; live--; }
			else {
				for (int j = 0; j < 3; j++) if (w[j] == u) w[j] = v;
				k.add_tri(v, t);
			}
			for (int j = 0; j < 3; j++) if (k.stamp[was[j]] != m) { k.stamp[was[j]] = m; near[nnear++] = was[j]; }
		}
		for (int j = 0; j < 10; j++) k.q[(int64_t)v * 10 + j] += k.q[(int64_t)u * 10 + j];
		if (k.seam[u]) k.seam[v] = 1;
		err = maxd(err, __builtin_sqrt(maxd(b.err, 0.0)));
		for (int i = 0; i < nnear; i++) if (near[i] != u && !k.vdeath[near[i]] && !k.inheap[near[i]]) k.push(err * err, near[i]);
		if (live <= next) {
			levels[nl++] = { s, live, err };
			next = (int)(live * (1.0 - step));
			if (nl >= most) break;
		}
	}
	if (!nl) { k.done(); gd::make_array(r, 0); return; }

	// The result: _Simplifier.result().
	V3 lo((float)INF_, (float)INF_, (float)INF_), hi = -lo;
	for (int w = 0; w < nw; w++) { lo = low(lo, k.wv[w]); hi = high(hi, k.wv[w]); }
	double least = maxd((double)(hi - lo).len() * 1e-4, 1e-3), lastk = 0.0;
	double e0 = maxd(levels[0].err, least), e1 = maxd(levels[nl - 1].err, e0 * 1.03);
	double ratio = maxd(pow(e1 / e0, 1.0 / (nl > 2 ? nl - 1 : 1)), 1.03);
	gd::make_array(r, 7 + nl);
	const void *out = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	float *keys = (float *)gd::make_packed(gd::item(out, 0), T_F32, nl);
	int32_t *tris = (int32_t *)gd::make_packed(gd::item(out, 1), T_I32, nl);
	for (int i = 0; i < nl; i++) {
		lastk = maxd(maxd(levels[i].err, least), lastk * ratio);
		keys[i] = (float)lastk;
		tris[i] = levels[i].tris;
	}
	int32_t *dl = (int32_t *)gd::make_packed(gd::item(out, 5), T_I32, nw);
	for (int w = 0; w < nw; w++) {
		dl[w] = 0;
		if (k.vdeath[w]) for (int i = 0; i < nl; i++) if (levels[i].step >= k.vdeath[w]) { dl[w] = i + 1; break; }
	}
	__builtin_memcpy(gd::make_packed(gd::item(out, 6), T_I32, nv), k.weld, sizeof(int32_t) * (size_t)nv);
	int32_t *nxt = k.some<int32_t>(nv), *od = k.some<int32_t>(nv), *cur = k.some<int32_t>(nv);
	for (int o = 0; o < nv; o++) {
		int w = k.weld[o];
		od[o] = dl[w];
		nxt[o] = dl[w] > 0 ? k.member(k.target[w], o) : o;
		cur[o] = o;
	}
	for (int l = 0; l < nl; l++) {
		int sk = levels[l].step;
		for (int o = 0; o < nv; o++) {   // (where each original's got to by this level)
			int c = cur[o];
			while (od[c] > 0 && od[c] <= l + 1) c = nxt[c];
			cur[o] = c;
		}
		int64_t n = 0;
		for (int t = 0; t < full; t++) if (!k.tdeath[t] || k.tdeath[t] > sk) n++;
		int32_t *li = (int32_t *)gd::make_packed(gd::item(out, 7 + l), T_I32, n * 3);
		for (int t = 0; t < full; t++) {
			if (k.tdeath[t] && k.tdeath[t] <= sk) continue;
			for (int j = 0; j < 3; j++) *li++ = cur[k.ix[t * 3 + j]];
		}
	}
	uint8_t *c2 = (uint8_t *)gd::make_packed(gd::item(out, 2), T_U8, (int64_t)nv * 8);
	uint8_t *c3 = (uint8_t *)gd::make_packed(gd::item(out, 3), T_U8, (int64_t)nv * 8);
	V3 *slide = (V3 *)gd::make_packed(gd::item(out, 4), T_V3, nv);
	__builtin_memset(c2, 0, (size_t)nv * 8);
	__builtin_memset(c3, 0, (size_t)nv * 8);
	for (int o = 0; o < nv; o++) {
		int d = od[o];
		uint8_t *p2 = c2 + (int64_t)o * 8, *p3 = c3 + (int64_t)o * 8;
		slide[o] = V3();
		if (!d) { half(p2 + 6, never); half(p3, never); continue; }
		int m = o;
		while (od[m] > 0 && od[m] <= d) m = nxt[m];
		V3 off = k.vs[m] - k.vs[o];
		slide[o] = off;
		half(p2, off.x); half(p2 + 2, off.y); half(p2 + 4, off.z);
		half(p2 + 6, d >= 2 ? (double)keys[d - 2] * 1.003 : 0.0);
		V2 on = k.nn ? oct(k.ns[m]) : V2{ 0, 0 };
		half(p3, (double)keys[d - 1] * 0.997); half(p3 + 2, on.x); half(p3 + 4, on.y);
	}
	k.done();
}
