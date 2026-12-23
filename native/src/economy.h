// A port's market over many economy ticks (scripts/sim/galaxy.gd's _economy_tick_station, step for step): a new game's
// warm-up - every station's goods made, used and drifting, sixty ticks - at once.
#pragma once
#include "gd.h"

struct Economy {
	void drop() {}
	// [stock: PackedFloat64Array (a slot a good), what each step does, its slot: PackedInt32Array, its amount, its other
	// number, a last factor: PackedFloat64Array, the chain's inputs' slots (-1: none in stock): PackedInt32Array, ticks: int, the empire's
	// state's output: float] -> PackedFloat64Array: the stock after them, the last efficiency at its end
	void run(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r);
};
