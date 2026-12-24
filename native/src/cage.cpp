#include "cage.h"
#include "curve.h"

namespace {
struct Edge { int x, y; int run_at, run_n; int tried; bool rec, sharp; };   // (run_n 0: no run; rec: it has a record)

struct Econ {
	Grow<int32_t> F, fm;
	Grow<uint8_t> alive;
	const V3 *P = nullptr;
	int np = 0;
	Grow<int32_t> vat, vfs;   // (each point's faces, one list after the other)
	Grow<Edge> edges;
	Grow<int32_t> slot;
	Grow<int32_t> store;      // (the runs' points)
	Grow<int32_t> nb, nb2;
	Grow<int32_t> mark, used, up, down, side;   // (stamps: the loop's points, those used this pass, the ones with sides)
	int stamp = 0, pass = 0;

	static uint32_t mix(int x, int y) {
		uint32_t h = ((uint32_t)x * 2654435761u) ^ ((uint32_t)y * 2246822519u);
		return h ^ (h >> 15);
	}
	void rehash(int64_t size) {
		slot.fill(size, -1);
		for (int64_t i = 0; i < edges.n; i++) {
			uint32_t h = mix(edges[i].x, edges[i].y);
			while (slot[h & (size - 1)] >= 0) h++;
			slot[h & (size - 1)] = (int32_t)i;
		}
	}
	int edge(int a, int b) {
		int x = a < b ? a : b, y = a < b ? b : a;
		uint32_t h = mix(x, y);
		while (true) {
			int s = slot[h & (slot.n - 1)];
			if (s < 0) break;
			if (edges[s].x == x && edges[s].y == y) return s;
			h++;
		}
		edges.add({ x, y, 0, 0, 0, false, false });
		if (edges.n * 2 > slot.n) rehash(slot.n * 2);
		else slot[h & (slot.n - 1)] = (int32_t)edges.n - 1;
		return (int)edges.n - 1;
	}
	void faces_of_points() {
		vat.fill(np + 1, 0);
		const int nf = (int)F.n / 4;
		for (int f = 0; f < nf; f++) if (alive[f]) for (int s = 0; s < 4; s++) vat[F[f * 4 + s] + 1]++;
		for (int i = 0; i < np; i++) vat[i + 1] += vat[i];
		vfs.fill(vat[np], 0);
		Grow<int32_t> at;
		at.fill(np, 0);
		for (int f = 0; f < nf; f++) {
			if (!alive[f]) continue;
			for (int s = 0; s < 4; s++) {
				int v = F[f * 4 + s];
				vfs[vat[v] + at[v]++] = f;
			}
		}
	}
	static void once(Grow<int32_t> &l, int v) {
		for (int64_t i = 0; i < l.n; i++) if (l[i] == v) return;
		l.add(v);
	}
	void around(Grow<int32_t> &out, int f, int v) const {
		for (int s = 0; s < 4; s++) {
			if (F[f * 4 + s] != v) continue;
			once(out, F[f * 4 + (s + 1) % 4]);
			once(out, F[f * 4 + (s + 3) % 4]);
		}
	}
	void nbrs(Grow<int32_t> &out, int v) const {
		out.n = 0;
		for (int i = vat[v]; i < vat[v + 1]; i++) around(out, vfs[i], v);
	}
	bool has(int f, int v) const { return F[f * 4] == v || F[f * 4 + 1] == v || F[f * 4 + 2] == v || F[f * 4 + 3] == v; }
	int with(int a, int b, int *two = nullptr) const {
		int n = 0;
		for (int i = vat[a]; i < vat[a + 1]; i++) {
			if (!has(vfs[i], b)) continue;
			if (two && n < 2) two[n] = vfs[i];
			n++;
		}
		return n;
	}
	int across(const Grow<int32_t> &ns, int v, int n) {   // (ns: v's neighbours)
		nb2.n = 0;
		for (int i = vat[v]; i < vat[v + 1]; i++) if (has(vfs[i], n)) around(nb2, vfs[i], v);
		int out = -1;
		for (int64_t i = 0; i < ns.n; i++) {
			bool near = false;
			for (int64_t j = 0; j < nb2.n; j++) near = near || nb2[j] == ns[i];
			if (near) continue;
			if (out >= 0) return -1;
			out = ns[i];
		}
		return out;
	}
	Grow<int32_t> fwd, back, pts;
	bool closed = false;
	// The vertex loop through a-b -> pts (closed or not); false: none.
	bool trace(int a, int b) {
		edges[edge(a, b)].tried = pass;
		if (with(a, b) != 2) return false;
		stamp++;
		mark[a] = mark[b] = stamp;
		fwd.n = back.n = 0;
		fwd.add(a); fwd.add(b);
		back.add(b); back.add(a);
		for (int dir = 0; dir < 2; dir++) {
			Grow<int32_t> &line = dir ? back : fwd;
			while (true) {
				int cur = line[line.n - 1], prev = line[line.n - 2];
				nbrs(nb, cur);
				if (nb.n == 3) {
					for (int64_t i = 0; i < 3; i++) if (nb[i] != prev && with(cur, nb[i]) != 1) return false;
					break;
				}
				if (nb.n != 4) return false;
				int nxt = across(nb, cur, prev);
				if (nxt < 0) return false;
				if (!dir && nxt == a) {
					closed = true;
					pts.n = 0;
					for (int64_t i = 0; i < fwd.n; i++) pts.add(fwd[i]);
					return true;
				}
				if (mark[nxt] == stamp) return false;
				if (with(cur, nxt) != 2) return false;
				edges[edge(cur, nxt)].tried = pass;
				line.add(nxt);
				mark[nxt] = stamp;
				if (line.n > 4096) return false;
			}
		}
		closed = false;
		pts.n = 0;
		for (int64_t i = back.n - 1; i >= 2; i--) pts.add(back[i]);
		for (int64_t i = 0; i < fwd.n; i++) pts.add(fwd[i]);
		return true;
	}
	int at(int f, int v) const {
		for (int s = 0; s < 4; s++) if (F[f * 4 + s] == v) return s;
		return -1;
	}
	struct Quad { int32_t a1, a0, b0, b1, A, B; };
	Grow<Quad> faces;
	bool plan(const uint8_t *pf, int npf) {
		const int n = (int)pts.n;
		if (n < 2) return false;
		faces.n = 0;
		const int m = closed ? n : n - 1;
		for (int i = 0; i < m; i++) {
			int v = pts[i], w = pts[(i + 1) % n];
			const Edge &e = edges[edge(v, w)];
			if (e.run_n || e.rec) return false;
			int two[2];
			if (with(v, w, two) != 2) return false;
			int A = -1, B = -1;
			for (int f : two) {
				for (int s = 0; s < 4; s++) {
					int p = F[f * 4 + s], q = F[f * 4 + (s + 1) % 4];
					if (p == v && q == w) A = f;
					if (p == w && q == v) B = f;
				}
			}
			if (A < 0 || B < 0) return false;
			if (fm.n && fm[A] != fm[B]) return false;
			int a1 = F[A * 4 + (at(A, w) + 1) % 4], a0 = F[A * 4 + (at(A, v) + 3) % 4];
			int b0 = F[B * 4 + (at(B, v) + 1) % 4], b1 = F[B * 4 + (at(B, w) + 3) % 4];
			if (a0 == b0 || a1 == b1 || a0 == a1 || b0 == b1) return false;
			if (mark[a0] == stamp || mark[a1] == stamp || mark[b0] == stamp || mark[b1] == stamp) return false;
			if (used[a0] == pass || used[a1] == pass || used[b0] == pass || used[b1] == pass) return false;
			if (side[v] == stamp && (up[v] != a0 || down[v] != b0)) return false;
			if (side[w] == stamp && (up[w] != a1 || down[w] != b1)) return false;
			side[v] = side[w] = stamp;
			up[v] = a0; down[v] = b0;
			up[w] = a1; down[w] = b1;
			faces.add({ a1, a0, b0, b1, A, B });
		}
		for (int i = 0; i < n; i++) {
			int v = pts[i];
			if (v < npf && (pf[v] & 1)) return false;
			if (edges[edge(up[v], v)].sharp || edges[edge(v, down[v])].sharp) return false;
		}
		return true;
	}
	void run_of(Grow<int32_t> &out, int a, int b) {   // (the points dropped along a-b, from a)
		const Edge e = edges[edge(a, b)];
		for (int i = 0; i < e.run_n; i++) out.add(store[e.run_at + (a < b ? i : e.run_n - 1 - i)]);
	}
};


double off_curve(V3 p0, V3 c1, V3 c2, V3 p3, V3 q) {
	double best = __builtin_inf();
	V3 prev = p0;
	for (int i = 1; i < 33; i++) {
		double t = i / 32.0, u = 1.0 - t;
		V3 b = p0 * u * u * u + c1 * 3.0 * u * u * t + c2 * 3.0 * u * t * t + p3 * t * t * t;
		V3 seg = b - prev;
		double l2 = seg.len2();
		double h = l2 > 0.0 ? clampd((double)(q - prev).dot(seg) / l2, 0.0, 1.0) : 0.0;
		best = mind(best, (double)(q - (prev + seg * h)).len());
		prev = b;
	}
	return best;
}
}

void Cage::economise(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	Econ c;
	List<V3> P;
	List<int32_t> f0, m0, ek, es;
	List<uint8_t> pf;
	P.take(a[0], T_V3);
	f0.take(a[1], T_I32);
	m0.take(a[2], T_I32);
	pf.take(a[3], T_U8);
	ek.take(a[4], T_I32);
	es.take(a[5], T_I32);
	const double tol = gd::num(a[6]), corner = gd::num(a[7]);
	c.P = P.p;
	c.np = P.n;
	bool ok = f0.n % 4 == 0 && (m0.n == 0 || m0.n >= f0.n / 4);
	for (int i = 0; i < f0.n && ok; i++) ok = f0[i] >= 0 && f0[i] < P.n;
	Grow<int32_t> added, log;
	Grow<V3> ctrl;
	int loops = 0;
	double far = 0.0;
	if (ok) {
		const int np = P.n;
		c.F.room(f0.n);
		for (int i = 0; i < f0.n; i++) c.F.add(f0[i]);
		for (int i = 0; i < m0.n; i++) c.fm.add(m0[i]);
		c.alive.fill(f0.n / 4, 1);
		int64_t size = 1024;
		while (size < f0.n * 2) size *= 2;
		c.slot.fill(size, -1);
		for (int i = 0; i < es.n; i++) {
			Edge &e = c.edges[c.edge(ek[i * 2], ek[i * 2 + 1])];
			e.rec = true;
			e.sharp = es[i] & 1;
		}
		c.mark.fill(np, 0);
		c.used.fill(np, 0);
		c.up.fill(np, 0);
		c.down.fill(np, 0);
		c.side.fill(np, 0);
		// The original runs: at a point of valence 4, the point across from each neighbour.
		Grow<int32_t> opp;
		opp.fill((int64_t)np * 8, -1);
		c.faces_of_points();
		for (int v = 0; v < np; v++) {
			c.nbrs(c.nb, v);
			if (c.nb.n != 4) continue;
			for (int i = 0; i < 4; i++) {
				opp[(int64_t)v * 8 + i] = c.nb[i];
				opp[(int64_t)v * 8 + 4 + i] = c.across(c.nb, v, c.nb[i]);
			}
		}
		auto tangent = [&](int at, int toward, bool start) {
			int x = -1;
			for (int i = 0; i < 4; i++) if (opp[(int64_t)at * 8 + i] == toward) x = opp[(int64_t)at * 8 + 4 + i];
			V3 t = (P[toward] - P[x >= 0 ? x : at]).unit();
			return start ? t : -t;
		};
		Grow<int32_t> seq, seq_at;
		Grow<V3> hs;
		bool changed = true;
		while (changed && c.pass < 8) {
			changed = false;
			c.pass++;
			if (c.pass > 1) c.faces_of_points();
			const int64_t first = added.n;
			const int nf = (int)c.F.n / 4;
			for (int f = 0; f < nf; f++) {
				if (!c.alive[f]) continue;
				for (int s = 0; s < 4; s++) {
					int va = c.F[f * 4 + s], vb = c.F[f * 4 + (s + 1) % 4];
					if (c.edges[c.edge(va, vb)].tried == c.pass) continue;
					if (!c.trace(va, vb) || !c.plan(pf.p, pf.n)) continue;
					double worst = 0.0;
					bool fits = true;
					seq.n = seq_at.n = hs.n = 0;
					for (int64_t i = 0; i < c.pts.n && fits; i++) {
						int v = c.pts[i], u = c.up[v], d = c.down[v];
						if ((double)(P[v] - P[u]).unit().dot((P[d] - P[v]).unit()) < corner) { fits = false; break; }
						const int64_t from = seq.n;
						seq_at.add((int32_t)from);
						c.run_of(seq, u, v);
						seq.add(v);
						c.run_of(seq, v, d);
						V3 t0 = tangent(u, seq[from], true), t3 = tangent(d, seq[seq.n - 1], false);
						double L = (P[d] - P[u]).len();
						V3 c1 = P[u] + per(t0 * L, 3.0), c2 = P[d] - per(t3 * L, 3.0);
						double dev = 0.0;
						for (int64_t k = from; k < seq.n; k++) dev = maxd(dev, off_curve(P[u], c1, c2, P[d], P[seq[k]]));
						if (dev > tol) fits = false;
						worst = maxd(worst, dev);
						hs.add(c1);
						hs.add(c2);
					}
					if (!fits) continue;
					seq_at.add((int32_t)seq.n);
					for (int64_t i = 0; i < c.faces.n; i++) {
						const Econ::Quad &q = c.faces[i];
						c.alive[q.A] = c.alive[q.B] = 0;
						added.add(q.a1), added.add(q.a0), added.add(q.b0), added.add(q.b1), added.add(q.A), added.add(q.B);
					}
					for (int64_t i = 0; i < c.pts.n; i++) {
						int v = c.pts[i], u = c.up[v], d = c.down[v];
						const int ends[2][2] = { { u, v }, { v, d } };
						for (auto &k : ends) {
							Edge &e = c.edges[c.edge(k[0], k[1])];
							if (e.rec) log.add(0), log.add(k[0]), log.add(k[1]);
							e.rec = e.sharp = false;
							e.run_n = 0;
						}
						log.add(1), log.add(u), log.add(d);
						ctrl.add(hs[i * 2]);
						ctrl.add(hs[i * 2 + 1]);
						Edge &e = c.edges[c.edge(u, d)];
						e.rec = true;
						e.sharp = false;
						e.run_at = (int)c.store.n;
						e.run_n = seq_at[i + 1] - seq_at[i];
						for (int k = 0; k < e.run_n; k++) c.store.add(seq[u < d ? seq_at[i] + k : seq_at[i + 1] - 1 - k]);
					}
					for (int64_t i = 0; i < c.pts.n; i++) c.used[c.pts[i]] = c.pass;
					for (int64_t i = 0; i < c.faces.n; i++) {
						const Econ::Quad &q = c.faces[i];
						c.used[q.a1] = c.used[q.a0] = c.used[q.b0] = c.used[q.b1] = c.pass;
					}
					loops++;
					far = maxd(far, worst);
					changed = true;
				}
			}
			for (int64_t i = first; i < added.n; i += 6) {   // (the merged faces join the grid the next pass walks)
				for (int k = 0; k < 4; k++) c.F.add(added[i + k]);
				c.alive.add(1);
				if (c.fm.n) c.fm.add(c.fm[added[i + 4]]);
			}
		}
	}
	gd::make_array(r, ok ? 5 : 0);
	if (ok) {
		const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
		auto give = [&](int i, GDExtensionVariantType t, const void *p, int64_t n, size_t each) {
			void *w = gd::make_packed(gd::item(o, i), t, n);
			if (n) __builtin_memcpy(w, p, each * (size_t)n);
		};
		give(0, T_U8, c.alive.p, c.alive.n, 1);
		give(1, T_I32, added.p, added.n, 4);
		give(2, T_I32, log.p, log.n, 4);
		give(3, T_V3, ctrl.p, ctrl.n, sizeof(V3));
		double st[2] = { (double)loops, far };
		give(4, T_F64, st, 2, 8);
	}
	P.drop(); f0.drop(); m0.drop(); pf.drop(); ek.drop(); es.drop();
}

// [points, edges (from, to - the smaller first), their kinds, where each one's controls start (and the end), the controls, n]
void Cage::samples(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<V3> P, C;
	List<int32_t> ek, kd, at;
	P.take(a[0], T_V3);
	ek.take(a[1], T_I32);
	kd.take(a[2], T_I32);
	at.take(a[3], T_I32);
	C.take(a[4], T_V3);
	const int n = (int)gd::whole(a[5]), ne = kd.n;
	bool ok = n > 0 && ek.n == ne * 2 && at.n == ne + 1;
	for (int i = 0; i < ek.n && ok; i++) ok = ek[i] >= 0 && ek[i] < P.n;
	for (int i = 0; i < ne && ok; i++) ok = at[i] >= 0 && at[i] <= at[i + 1] && at[i + 1] <= C.n;
	gd::make_array(r, ok ? 3 : 0);
	if (ok) {
		const void *o = gd::inside(r, GDEXTENSION_VARIANT_TYPE_ARRAY);
		V3 *pos = (V3 *)gd::make_packed(gd::item(o, 0), T_V3, (int64_t)ne * (n + 1));
		V3 *tan = (V3 *)gd::make_packed(gd::item(o, 1), T_V3, (int64_t)ne * (n + 1));
		double *len = (double *)gd::make_packed(gd::item(o, 2), T_F64, ne);
		Grow<double> tb;
		for (int i = 0; i < ne; i++) {
			Curve c(kd[i], P[ek[i * 2]], P[ek[i * 2 + 1]], C.p + at[i], at[i + 1] - at[i], false);
			len[i] = c.samples(n, pos + (int64_t)i * (n + 1), tan + (int64_t)i * (n + 1), tb);
		}
	}
	P.drop(); C.drop(); ek.drop(); kd.drop(); at.drop();
}
