#include "topo.h"
extern "C" float atan2f(float, float);

namespace {
struct Pairs {   // (a number for each two points, in the order they came: x < y)
	Grow<int32_t> tab, keys;
	int n = 0;
	int64_t cap;
	Pairs(int64_t most) {
		cap = 64;
		while (cap < most * 2) cap *= 2;
		tab.fill(cap, -1);
	}
	static uint32_t mix(int x, int y) {
		uint32_t h = ((uint32_t)x * 2654435761u) ^ ((uint32_t)y * 2246822519u);
		return h ^ (h >> 15);
	}
	int look(int x, int y, bool make) {
		if (x > y) { int s = x; x = y; y = s; }
		for (uint32_t h = mix(x, y);; h++) {
			int i = tab[h & (cap - 1)];
			if (i < 0) {
				if (!make) return -1;
				tab[h & (cap - 1)] = n;
				keys.add(x);
				keys.add(y);
				return n++;
			}
			if (keys[(int64_t)i * 2] == x && keys[(int64_t)i * 2 + 1] == y) return i;
		}
	}
};
struct Rings {
	List<int32_t> f, ng, ngc;
	Grow<int32_t> at;   // (each face's first corner, and the end)
	bool ok;
	Rings(GDExtensionConstVariantPtr quads, GDExtensionConstVariantPtr gons, GDExtensionConstVariantPtr counts) {
		f.take(quads, T_I32);
		ng.take(gons, T_I32);
		ngc.take(counts, T_I32);
		ok = f.n % 4 == 0;
		int64_t n = 0;
		for (int i = 0; i < f.n / 4; i++, n += 4) at.add((int32_t)n);
		for (int i = 0; i < ngc.n; i++) { at.add((int32_t)n); ok = ok && ngc[i] > 0; n += ngc[i]; }
		at.add((int32_t)n);
		ok = ok && n == (int64_t)f.n + ng.n;
	}
	~Rings() { f.drop(); ng.drop(); ngc.drop(); }
	int count() const { return (int)at.n - 1; }
	int size(int i) const { return at[i + 1] - at[i]; }
	int corner(int i, int s) const { int k = at[i] + s; return k < f.n ? f[k] : ng[k - f.n]; }
};
void give(GDExtensionVariantPtr v, const int32_t *p, int64_t n) {
	int32_t *o = (int32_t *)gd::make_packed(v, T_I32, n);
	if (n) __builtin_memcpy(o, p, sizeof(int32_t) * (size_t)n);
}
void give(GDExtensionVariantPtr v, const Grow<uint8_t> &g) {
	void *o = gd::make_packed(v, T_U8, g.n);
	if (g.n) __builtin_memcpy(o, g.p, (size_t)g.n);
}
void give(GDExtensionVariantPtr v, const Grow<int32_t> &g) { give(v, g.p, g.n); }

struct Chains {   // (many short lists of numbers, each in the order it was added to)
	Grow<int32_t> head, tail, n, next, val;
	void size(int64_t m) { head.fill(m, -1); tail.fill(m, -1); n.fill(m, 0); }
	void more(int64_t m) { while (head.n < m) { head.add(-1); tail.add(-1); n.add(0); } }
	void add(int i, int v) {
		int k = (int)val.n;
		val.add(v);
		next.add(-1);
		if (head[i] < 0) head[i] = k;
		else next[tail[i]] = k;
		tail[i] = k;
		n[i]++;
	}
	bool has(int i, int v) const { for (int k = head[i]; k >= 0; k = next[k]) if (val[k] == v) return true; return false; }
	void out(int i, GDExtensionVariantPtr v) const {
		int32_t *o = (int32_t *)gd::make_packed(v, T_I32, n[i]);
		for (int k = head[i]; k >= 0; k = next[k]) *o++ = val[k];
	}
};
}

void Topo::adj(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	Rings c(a[0], a[2], a[3]);
	const int np = (int)gd::whole(a[1]);
	gd::make_array(r, c.ok ? 3 : 0);
	if (!c.ok) return;
	Pairs ids((int64_t)c.f.n + c.ng.n + 1);
	Chains ef, pf, pe;
	pf.size(np);
	pe.size(np);
	for (int f = 0; f < c.count(); f++) {
		const int n = c.size(f);
		for (int s = 0; s < n; s++) {
			int x = c.corner(f, s), y = c.corner(f, (s + 1) % n);
			if (x < 0 || y < 0 || x >= np || y >= np) continue;
			int was = ids.n, e = ids.look(x, y, true);
			if (e == was) {
				ef.more(e + 1);
				pe.add(x, y);
				pe.add(y, x);
			}
			ef.add(e, f);
			if (!pf.has(x, f)) pf.add(x, f);
		}
	}
	const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
	void *d = gd::make_dict(gd::item(o, 0));
	for (int e = 0; e < ids.n; e++) ef.out(e, gd::slot(d, ids.keys[(int64_t)e * 2], ids.keys[(int64_t)e * 2 + 1]));
	gd::make_array(gd::item(o, 1), np);
	gd::make_array(gd::item(o, 2), np);
	const void *fs = gd::inside(gd::item(o, 1), GDEXTENSION_VARIANT_TYPE_ARRAY), *es = gd::inside(gd::item(o, 2), GDEXTENSION_VARIANT_TYPE_ARRAY);
	for (int i = 0; i < np; i++) {
		pf.out(i, gd::item(fs, i));
		pe.out(i, gd::item(es, i));
	}
}

int64_t Topo::sound(const GDExtensionConstVariantPtr *a) {
	List<V3> P;
	P.take(a[0], T_V3);
	Rings c(a[1], a[2], a[3]);
	const double least = gd::num(a[4]);
	bool ok = c.ok;
	Pairs ids((int64_t)c.f.n + c.ng.n + 1);
	Grow<uint8_t> uses;   // (1: run from the smaller point, 2: from the larger)
	for (int f = 0; f < c.count() && ok; f++) {
		const int n = c.size(f);
		for (int s = 0; s < n && ok; s++) ok = c.corner(f, s) >= 0 && c.corner(f, s) < P.n;
		for (int s = 0; s < n && ok; s++) for (int t = s + 1; t < n; t++) ok = ok && c.corner(f, s) != c.corner(f, t);
		for (int s = 0; s < n && ok; s++) {
			int x = c.corner(f, s), y = c.corner(f, (s + 1) % n);
			if ((double)(P[y] - P[x]).len() < least) { ok = false; break; }
			int e = ids.look(x, y, true);
			while (uses.n <= e) uses.add(0);
			uint8_t way = x < y ? 1 : 2;
			if (uses[e] & way) ok = false;   // (wound alike; more than two faces: one way twice at the least)
			uses[e] |= way;
		}
	}
	P.drop();
	return ok ? 1 : 0;
}

namespace {
const double COPLANAR = 0.99985, STRAIGHT = -0.99985;
struct Surf { List<int32_t> vp, idx, face; };
struct Mesh {
	List<V3> P;
	Surf *s = nullptr;
	int ns = 0;
	Grow<int32_t> tris, tsurf, tat, tface, edges, etris, etn, adj_start, adj, parent;
	int root(int t) {
		while (parent[t] != t) {
			parent[t] = parent[parent[t]];
			t = parent[t];
		}
		return t;
	}
	int vert_at(int t, int p) const {
		const Surf &q = s[tsurf[t]];
		for (int k = 0; k < 3; k++) {
			int v = q.idx[tat[t] + k];
			if (q.vp[v] == p) return v;
		}
		return -1;
	}
	int third(int t, int a, int b) const {
		for (int k = 0; k < 3; k++) {
			int p = tris[(int64_t)t * 3 + k];
			if (p != a && p != b) return p;
		}
		return -1;
	}
	double quality(int e) const {
		const int t0 = etris[(int64_t)e * 2], t1 = etris[(int64_t)e * 2 + 1], ia = edges[(int64_t)e * 2], ib = edges[(int64_t)e * 2 + 1];
		const int i0 = third(t0, ia, ib), i1 = third(t1, ia, ib);
		if (i0 < 0 || i1 < 0 || i0 == i1) return -1.0;
		const V3 a = P[ia], b = P[ib], c0 = P[i0], c1 = P[i1];
		const double l = (double)(b - a).len() / 1.001;
		if ((c0 - a).len() >= l || (c0 - b).len() >= l || (c1 - a).len() >= l || (c1 - b).len() >= l) return -1.0;
		const V3 nn = (b - a).cross(c0 - a);
		const double sa = (c1 - c0).cross(a - c0).dot(nn), sb = (c1 - c0).cross(b - c0).dot(nn);
		if (sa * sb >= 0.0) return -1.0;
		const V3 cs[4][3] = { { a, c0, c1 }, { b, c0, c1 }, { c0, a, b }, { c1, a, b } };
		double q = 0.0;
		for (auto &c : cs) {
			V3 u = c[1] - c[0], v = c[2] - c[0];
			double ang = (double)atan2f(u.cross(v).len(), u.dot(v)) * (180.0 / 3.1415926535897932384626433833);
			if (ang < 20.0 || ang > 160.0) return -1.0;
			q += absd(ang - 90.0);
		}
		return q;
	}
	bool joinable(int v, int r0, int r1, const Grow<int32_t> &eid) {
		int q1 = -1, q2 = -1;
		for (int k = adj_start[v]; k < adj_start[v + 1]; k++) {
			const int q = adj[k], e = eid[k];
			const int tn = etn[e];
			if (tn > 2) return false;
			int r = root(etris[(int64_t)e * 2]);
			bool in0 = r == r0 || r == r1, in1 = false;
			if (tn == 2) {
				r = root(etris[(int64_t)e * 2 + 1]);
				in1 = r == r0 || r == r1;
			}
			if (in0 == in1) continue;
			if (q1 < 0) q1 = q;
			else if (q2 < 0) q2 = q;
			else return false;
		}
		if (q2 < 0) return false;
		return (double)(P[q1] - P[v]).unit().dot((P[q2] - P[v]).unit()) > STRAIGHT;
	}
	void group(const Grow<uint8_t> &flag, const Grow<int32_t> &eid) {
		const int nt = (int)tface.n;
		Grow<V3> nrm;
		nrm.fill(nt, V3());
		for (int t = 0; t < nt; t++) {
			if (!flag[t]) continue;
			V3 a = P[tris[(int64_t)t * 3]];
			V3 fn = (P[tris[(int64_t)t * 3 + 1]] - a).cross(P[tris[(int64_t)t * 3 + 2]] - a);
			double l = fn.len();
			nrm[t] = l > 1e-20 ? per(fn, l) : V3();
		}
		parent.fill(nt, 0);
		for (int t = 0; t < nt; t++) parent[t] = t;
		Grow<int32_t> cand;
		Grow<uint8_t> rim, paired;
		rim.fill(P.n, 0);
		for (int e = 0; e < etn.n; e++) {
			const int a = edges[(int64_t)e * 2], b = edges[(int64_t)e * 2 + 1];
			bool ok = etn[e] == 2;
			const int t0 = etris[(int64_t)e * 2], t1 = etris[(int64_t)e * 2 + 1];
			if (ok) ok = flag[t0] == 1 && flag[t1] == 1 && tsurf[t0] == tsurf[t1] && (nrm[t0].x != 0 || nrm[t0].y != 0 || nrm[t0].z != 0)
				&& (double)nrm[t0].dot(nrm[t1]) > COPLANAR;
			if (ok) {
				if (vert_at(t0, a) == vert_at(t1, a) && vert_at(t0, b) == vert_at(t1, b)) cand.add(e);
			} else rim[a] = rim[b] = 1;
		}
		Grow<int64_t> keys, spare;   // (quads, the squarest first)
		for (int64_t i = 0; i < cand.n; i++) {
			double q = quality(cand[i]);
			if (q >= 0.0) keys.add(((int64_t)(q * 1000.0) << 32) | i);
		}
		spare.fill(keys.n, 0);
		for (int64_t w = 1; w < keys.n; w *= 2) {   // (merge sort)
			for (int64_t i = 0; i < keys.n; i += w * 2) {
				int64_t m = i + w < keys.n ? i + w : keys.n, z = i + w * 2 < keys.n ? i + w * 2 : keys.n, x = i, y = m;
				for (int64_t k = i; k < z; k++) spare[k] = x < m && (y >= z || keys[x] <= keys[y]) ? keys[x++] : keys[y++];
			}
			int64_t *p = keys.p; keys.p = spare.p; spare.p = p;
			int64_t c = keys.cap; keys.cap = spare.cap; spare.cap = c;
		}
		paired.fill(nt, 0);
		for (int64_t i = 0; i < keys.n; i++) {
			const int e = cand[keys[i] & 0xFFFFFFFF], t0 = etris[(int64_t)e * 2], t1 = etris[(int64_t)e * 2 + 1];
			if (paired[t0] || paired[t1]) continue;
			paired[t0] = paired[t1] = 1;
			parent[t1] = t0;
		}
		for (int round = 0; round < 3; round++) {   // (n-gons)
			bool merged = false;
			for (int64_t i = 0; i < cand.n; i++) {
				const int e = cand[i], a = edges[(int64_t)e * 2], b = edges[(int64_t)e * 2 + 1];
				if (!rim[a] || !rim[b]) continue;
				const int r0 = root(etris[(int64_t)e * 2]), r1 = root(etris[(int64_t)e * 2 + 1]);
				if (r0 == r1) continue;
				if (joinable(a, r0, r1, eid) && joinable(b, r0, r1, eid)) {
					parent[r1] = r0;
					merged = true;
				}
			}
			if (!merged) break;
		}
		int base = 0;
		for (int t = 0; t < nt; t++) if (tface[t] + 1 > base) base = tface[t] + 1;
		for (int t = 0; t < nt; t++) if (flag[t]) tface[t] = base + root(t);
	}
};
}

void Topo::derive(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	Mesh m;
	m.P.take(a[0], T_V3);
	const int n = m.P.n;
	const void *in[3];
	for (int i = 0; i < 3; i++) in[i] = gd::inside(a[1 + i], GDEXTENSION_VARIANT_TYPE_ARRAY);
	m.ns = (int)gd::count(in[0], GDEXTENSION_VARIANT_TYPE_ARRAY);
	m.s = (Surf *)gd::mem_alloc(sizeof(Surf) * (size_t)(m.ns + 1));
	bool ok = true, loose = false;
	int64_t all = 0;
	for (int i = 0; i < m.ns; i++) {
		m.s[i] = Surf();
		Surf &s = m.s[i];
		s.vp.take(gd::item(in[0], i), T_I32);
		s.idx.take(gd::item(in[1], i), T_I32);
		s.face.take(gd::item(in[2], i), T_I32);
		for (int k = 0; k < s.vp.n && ok; k++) ok = s.vp[k] >= 0 && s.vp[k] < n;
		for (int k = 0; k < s.idx.n && ok; k++) ok = s.idx[k] >= 0 && s.idx[k] < s.vp.n;
		if (s.face.n != s.idx.n / 3) {
			s.face.drop();
			s.face.size(s.idx.n / 3);
			for (int k = 0; k < s.face.n; k++) s.face[k] = -1;
		}
		all += s.idx.n;
	}
	gd::make_array(r, ok ? 18 : 0);
	if (ok) {
		Grow<int32_t> start, fill, pv, tedges, deg, eid;
		Grow<uint8_t> flag, inner;
		start.fill(n + 1, 0);
		for (int i = 0; i < m.ns; i++) {
			const Surf &s = m.s[i];
			for (int t = 0; t < s.face.n; t++) {
				for (int k = 0; k < 3; k++) m.tris.add(s.vp[s.idx[t * 3 + k]]);
				m.tsurf.add(i);
				m.tat.add(t * 3);
				m.tface.add(s.face[t]);
				flag.add(s.face[t] < 0);
				loose = loose || s.face[t] < 0;
			}
			for (int k = 0; k < s.vp.n; k++) start[s.vp[k] + 1]++;
		}
		for (int p = 0; p < n; p++) start[p + 1] += start[p];
		pv.fill(start[n], 0);
		fill.fill(n + 1, 0);
		for (int p = 0; p <= n; p++) fill[p] = start[p];
		for (int i = 0; i < m.ns; i++) for (int v = 0; v < m.s[i].vp.n; v++) pv[fill[m.s[i].vp[v]]++] = (i << 24) | v;
		Pairs ids(all + 1);
		Chains more;
		Grow<int32_t> more_e;
		tedges.fill(m.tris.n, 0);
		deg.fill(n + 1, 0);
		for (int64_t i = 0; i < m.tris.n; i++) {
			const int t = (int)(i / 3);
			int x = m.tris[i], y = m.tris[i % 3 != 2 ? i + 1 : i - 2];
			if (x == y) { tedges[i] = -1; continue; }
			if (x > y) { int s = x; x = y; y = s; }
			const int was = ids.n, e = ids.look(x, y, true);
			if (e == was) {
				m.edges.add(x);
				m.edges.add(y);
				m.etris.add(t);
				m.etris.add(-1);
				m.etn.add(1);
				deg[x + 1]++;
				deg[y + 1]++;
			} else {
				if (m.etn[e] == 1) m.etris[(int64_t)e * 2 + 1] = t;
				else {
					int j = 0;
					while (j < more_e.n && more_e[j] != e) j++;
					if (j == more_e.n) { more_e.add(e); more.more(more_e.n); }
					more.add(j, t);
				}
				m.etn[e]++;
			}
			tedges[i] = e;
		}
		for (int p = 0; p < n; p++) deg[p + 1] += deg[p];
		m.adj_start.fill(n + 1, 0);
		for (int p = 0; p <= n; p++) m.adj_start[p] = deg[p];
		m.adj.fill(deg[n], 0);
		eid.fill(deg[n], 0);
		for (int e = 0; e < m.etn.n; e++) {
			const int x = m.edges[(int64_t)e * 2], y = m.edges[(int64_t)e * 2 + 1];
			eid[deg[x]] = e;
			m.adj[deg[x]++] = y;
			eid[deg[y]] = e;
			m.adj[deg[y]++] = x;
		}
		if (loose) m.group(flag, eid);
		// The faces numbered in the triangles' order.
		int top = -1, nf = 0;
		for (int64_t t = 0; t < m.tface.n; t++) if (m.tface[t] > top) top = m.tface[t];
		Grow<int32_t> map;
		map.fill(top + 1, -1);
		for (int64_t t = 0; t < m.tface.n; t++) {
			int &g = map[m.tface[t]];
			if (g < 0) g = nf++;
			m.tface[t] = g;
			m.s[m.tsurf[t]].face[m.tat[t] / 3] = g;
		}
		inner.fill(m.etn.n, 0);
		for (int e = 0; e < m.etn.n; e++)
			if (m.etn[e] == 2 && m.tface[m.etris[(int64_t)e * 2]] == m.tface[m.etris[(int64_t)e * 2 + 1]]) inner[e] = 1;
		const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
		give(gd::item(o, 0), m.tris);
		give(gd::item(o, 1), m.tsurf);
		give(gd::item(o, 2), m.tat);
		give(gd::item(o, 3), m.tface);
		give(gd::item(o, 4), start);
		give(gd::item(o, 5), pv);
		give(gd::item(o, 6), m.edges);
		void *d = gd::make_dict(gd::item(o, 7));
		for (int e = 0; e < m.etn.n; e++) gd::ret_int(gd::slot(d, ((int64_t)m.edges[(int64_t)e * 2] << 32) + m.edges[(int64_t)e * 2 + 1]), e);
		give(gd::item(o, 8), m.etris);
		give(gd::item(o, 9), m.etn);
		d = gd::make_dict(gd::item(o, 10));
		for (int64_t j = 0; j < more_e.n; j++) more.out((int)j, gd::slot(d, (int64_t)more_e[j]));
		give(gd::item(o, 11), tedges);
		give(gd::item(o, 12), m.adj_start);
		give(gd::item(o, 13), m.adj);
		give(gd::item(o, 14), inner);
		gd::ret_int(gd::item(o, 15), nf);
		gd::make_array(gd::item(o, 16), m.ns);
		const void *fs = gd::inside(gd::item(o, 16), GDEXTENSION_VARIANT_TYPE_ARRAY);
		for (int i = 0; i < m.ns; i++) give(gd::item(fs, i), m.s[i].face.p, m.s[i].face.n);
		gd::ret_int(gd::item(o, 17), loose);
	}
	for (int i = 0; i < m.ns; i++) { m.s[i].vp.drop(); m.s[i].idx.drop(); m.s[i].face.drop(); }
	gd::mem_free(m.s);
	m.P.drop();
}
