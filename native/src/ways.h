// Ways over the world and what's spread over it - the sea routes' search (scripts/world/sea/sea_routes.gd), the roads'
// (cosmos_roads.gd's path), the rivers' flood and their points' hash (planet_water.gd), a hull's grid of distances
// (cosmos_hull_grid.gd): step for step as the scripts have them (change a formula in both - tests/test_native_ways.gd).
#pragma once
#include "curve.h"
#include "ground.h"

struct Halt {   // (a script's `stop` [bool]: whether to give up)
	const void *a = nullptr;
	Halt() {}
	Halt(GDExtensionConstVariantPtr v) {
		if (gd::type(v) != GDEXTENSION_VARIANT_TYPE_ARRAY) return;
		const void *l = gd::inside(v, GDEXTENSION_VARIANT_TYPE_ARRAY);
		if (gd::count(l, GDEXTENSION_VARIANT_TYPE_ARRAY) > 0) a = l;
	}
	bool on() const { return a && gd::yes(gd::item(a, 0)); }
};

struct Heap {   // (the nearest first)
	Grow<float> f;
	Grow<int32_t> k;
	void push(double v, int32_t key);   // (`v` compared as it's given, kept as a float)
	void pop();
	void clear() { f.n = k.n = 0; }
};

// The sea in cells: what each costs a ship, kept from search to search.
struct Sea {
	struct Node { int32_t x, y, z, epoch; double cost, dist; V3 u; int32_t prev; bool shell, done; };
	const Ground *g = nullptr;
	double R = 1.0, CELL = 64.0, DEEP = 0.0, FAIR = 0.0;
	Grow<Node> N;
	Grow<int32_t> slot;
	int32_t epoch = 0;
	void drop() { N.free(); slot.free(); }
	void setup(const GDExtensionConstVariantPtr *a);
	int32_t node(int x, int y, int z);
	double cost(int32_t i);
	void near(V3 d, GDExtensionVariantPtr r);
	void spread(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};

struct Ways {
	void drop() {}
	void road(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void flood(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void hash(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void hull(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void sea_way(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void lake(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void weld(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void facing(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
	void bounds(GDExtensionConstVariantPtr v, GDExtensionVariantPtr r);
};
