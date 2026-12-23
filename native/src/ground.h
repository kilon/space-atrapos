#pragma once
#include "gd.h"

inline void *operator new(size_t, void *p) noexcept { return p; }   // (placement: no C++ library)

// Lists by cell, looked up by the cell's number (planet_water.gd's dictionaries).
struct Cells {
	struct Slot { int32_t key, at, n; };
	List<Slot> slots;
	List<int32_t> items;
	int mask = 0;
	void take(const GDExtensionConstVariantPtr *a);
	const Slot *find(int key) const;
	void drop() { slots.drop(); items.drop(); }
};

// A world's lakes and rivers (PlanetWater's lists, as it made them).
struct Water {
	static constexpr int NEAR = 48;   // (rivers by one point at most)
	struct Dep { List<float> a; Dep *old = nullptr; };
	double radius = 1.0, lc_size = 40.0;
	int hm = 1, lhm = 1, lake_cells = 0;
	GDExtensionObjectPtr shore = nullptr;
	List<V3> pts, lc_p;
	List<int32_t> rid, lc_l;
	List<float> hw, lvl, reach, lc_b, lk_level, lk_depth, lk_bmax;
	Cells rivers, lakes;
	Dep *dep = nullptr;

	void setup(const GDExtensionConstVariantPtr *a);
	void set_dep(GDExtensionConstVariantPtr v);
	void drop();
	double carve(V3 d, double h) const;
	double wet(V3 d) const;
	bool covered(V3 d) const;

private:
	static int qkey(V3 d, int m);
	V3 lake_field(V3 d, int key) const;
	double lake_ground(int li, double m, double J, double h) const;
	int near(V3 p, int key, int *idx, float *dd) const;
	V3 seg(int i, V3 p) const;
};

// A world's ground (PlanetShape's numbers and noises).
struct Ground {
	enum { CLIFF = 1, WATER = 2, CRAGS = 4 };
	struct Flats {
		List<V3> dir;
		List<float> in, out, h, rects, clear;
		List<uint8_t> round;
		List<int32_t> cell, list, part;
		List<double> dug;
		Flats *old = nullptr;
	};
	struct Off { List<V4> a; Off *old = nullptr; };
	struct Bluff { List<double> a; Bluff *old = nullptr; };
	double radius = 1.0, amp = 0.0, ridges = 0.0, craters = 0.0, shift = 0.0, mountains = 0.0, valleys = 0.0, canyons = 0.0;
	int sea = 0;
	GDExtensionObjectPtr cont = nullptr, ridge = nullptr, mid = nullptr, fine = nullptr, crater = nullptr, belt = nullptr, valley = nullptr, canyon = nullptr;
	List<V3> ab_dir;
	List<float> ab_cos, ab_r, ab_floor;
	Flats *flats = nullptr;
	Off *off = nullptr;
	Bluff *bluff = nullptr;
	const Water *water = nullptr;

	void setup(const GDExtensionConstVariantPtr *a);
	void set_flats(const GDExtensionConstVariantPtr *a);
	void set_crags_off(GDExtensionConstVariantPtr v);
	void set_bluff(GDExtensionConstVariantPtr v);
	void drop();
	double raw(V3 d) const;
	double crag(V3 d, double h) const;
	double height(V3 d, int how) const;
	bool cleared(V3 d) const;
	void patch(const GDExtensionConstVariantPtr *in, GDExtensionVariantPtr ret) const;

private:
	double bluff_of(V3 d, const List<double> &B) const;
};
