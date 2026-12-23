#include "economy.h"

enum { MAKE, USE, DEMAND, DRIFT };

void Economy::run(const GDExtensionConstVariantPtr *a, GDExtensionVariantPtr r) {
	List<double> stock, amount, other, more;
	List<int32_t> what, slot, input;
	stock.take(a[0], T_F64);
	what.take(a[1], T_I32);
	slot.take(a[2], T_I32);
	amount.take(a[3], T_F64);
	other.take(a[4], T_F64);
	more.take(a[5], T_F64);
	input.take(a[6], T_I32);
	int64_t ticks = gd::whole(a[7]);
	double output = gd::num(a[8]), eff = 0.0;
	for (int64_t t = 0; t < ticks; t++) {
		eff = 1.0;
		for (int i = 0; i < input.n; i++) eff = mind(eff, clampd((input[i] < 0 ? 0.0 : stock[input[i]]) / 40.0, 0.0, 1.0));
		double use = 0.5 + 0.5 * eff;
		eff = (0.25 + 0.75 * eff) * output;
		for (int i = 0; i < what.n; i++) {
			double &s = stock[slot[i]], k = amount[i], o = other[i];
			switch (what[i]) {
				case MAKE: s = mind(o, s + k * eff); break;             // (o: the most it holds)
				case USE: s = maxd(0.0, s - k * (o * use * more[i])); break;
				case DEMAND: s = maxd(0.0, s - k); break;
				case DRIFT: s = absd(o - s) <= k ? o : s + (o - s > 0.0 ? 1.0 : (o - s < 0.0 ? -1.0 : 0.0)) * k; break;   // (o: its resting level)
			}
		}
	}
	double *out = (double *)gd::make_packed(r, T_F64, stock.n + 1);
	for (int i = 0; i < stock.n; i++) out[i] = stock[i];
	out[stock.n] = eff;
	stock.drop(); amount.drop(); other.drop(); more.drop(); what.drop(); slot.drop(); input.drop();
}
