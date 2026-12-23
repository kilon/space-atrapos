// Where plants stand (scripts/world/life/flora_lods.gd's own, inherit and build with cosmos_flora.gd's cluster, site and
// size_of; cosmos_planet.gd's _nf_build), step for step: change a formula in both (tests/test_native_plants.gd).
#pragma once
#include "ground.h"

struct Plants {
	void drop() {}
	void own(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const;
	void inherit(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const;
	void build(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const;
	void near(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) const;
};
