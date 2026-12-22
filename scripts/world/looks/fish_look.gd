extends RefCounted
## A catch's model (cosmos_fishing.gd's catch reveal, the underwater sharks; the species are Fish's -
## scripts/sim/fish.gd): one mesh of one surface in vertex colours, at the animal's real size (metres), its head to
## -z, its back up (+y). Every species by its LOOKS entry - its body plan and its shape, fins and colours, true to the
## real animal:
##   fish     a lofted body (its depth and width along it), its tail (forked, lunate, rounded, square), its fins
##            (a spiny dorsal, a second, an adipose, the anal, the pectorals and pelvics, finlets), barbels, a sword;
##            "flat": a flatfish (the sole) - its body flat, a fringe of fin all round, both eyes on top;
##   eel      long and round, one fin running along its back and belly into the tail; a moray's open toothy jaw and
##            no pectoral fins, a conger's and an eel's small pectorals;
##   shark    a torpedo with a pointed snout, gill slits (five or six), a tall first dorsal, the tail's upper lobe
##            longer (a thresher's as long as its body), big pectorals, its countershading; "angel": flattened, wide
##            pectoral wings;
##   octopus  a mantle, a head with eyes, eight curling arms with their suckers;
##   squid    a long mantle with fins at its end, eyes, eight arms and two long tentacles with clubs; "cuttle": a broad
##            mantle fringed with fin;
##   crab     a carapace (round, spined, pear-shaped, square), eyes on stalks, four walking legs a side, two claws;
##   lobster  a carapace, a segmented tail ending in a fan, two great claws, long antennae, its legs.
## Colours: its back and belly (countershaded), fins, and its patterns (bars, stripes, spots, mottling, a saddle, a
## gold brow, wavy bars, chromatophores) - painted on per vertex. Tunables: LOOKS. build(seed, params) is the entry
## point (any thread); material() the one material (CosmosWarm draws it at the title). No class_name (live code).

const RINGS := 60
## The ECurve cages (track D6; creature_ec.gd - off unless its Engine meta "creature_ec" says so).
const CEC := preload("res://scripts/world/life/creature_ec.gd")
const SIDES := 26
const SHEEN := 0.55            # (the wet look: a clear coat)

## Each species' look (Fish.SPECIES ids): plan, depth (its body's height / length), width (its thickness / its
## height), head (0 pointed .. 1 blunt), the colours (back, belly, fin), pat (patterns), tail, its fins and extras.
const LOOKS := {
	"tsipoura": {"plan": "fish", "depth": 0.36, "width": 0.38, "head": 0.8, "back": Color(0.42, 0.48, 0.52), "belly": Color(0.86, 0.87, 0.86), "fin": Color(0.42, 0.44, 0.48),
		"pat": [{"k": "brow", "c": Color(0.95, 0.75, 0.2)}, {"k": "lines", "n": 7, "c": Color(0.32, 0.36, 0.42)}], "tail": "fork", "dorsal": "spiny", "eye": 0.05},
	"lavraki": {"plan": "fish", "depth": 0.22, "width": 0.45, "head": 0.45, "back": Color(0.35, 0.42, 0.46), "belly": Color(0.9, 0.9, 0.9), "fin": Color(0.4, 0.43, 0.46),
		"pat": [{"k": "gillspot", "c": Color(0.15, 0.17, 0.2)}], "tail": "fork", "dorsal": "two", "eye": 0.04},
	"barbouni": {"plan": "fish", "depth": 0.24, "width": 0.55, "head": 0.95, "back": Color(0.82, 0.32, 0.28), "belly": Color(0.98, 0.84, 0.78), "fin": Color(0.92, 0.6, 0.45),
		"pat": [{"k": "stripes", "n": 2, "c": Color(0.95, 0.7, 0.35), "y0": -0.1}], "tail": "fork", "dorsal": "two", "eye": 0.065, "barbels": [2, 0.2]},
	"synagrida": {"plan": "fish", "depth": 0.34, "width": 0.38, "head": 0.85, "back": Color(0.6, 0.48, 0.5), "belly": Color(0.9, 0.86, 0.86), "fin": Color(0.62, 0.5, 0.5),
		"pat": [{"k": "spots", "n": 26, "r": 0.012, "c": Color(0.3, 0.45, 0.75), "y0": 0.1}], "tail": "fork", "dorsal": "spiny", "eye": 0.04},
	"fagri": {"plan": "fish", "depth": 0.38, "width": 0.38, "head": 0.9, "back": Color(0.82, 0.45, 0.45), "belly": Color(0.97, 0.85, 0.82), "fin": Color(0.85, 0.5, 0.5),
		"pat": [{"k": "spots", "n": 30, "r": 0.008, "c": Color(0.4, 0.6, 0.9), "y0": 0.15}], "tail": "fork", "dorsal": "spiny", "eye": 0.05},
	"sargos": {"plan": "fish", "depth": 0.42, "width": 0.36, "head": 0.8, "back": Color(0.55, 0.58, 0.58), "belly": Color(0.9, 0.9, 0.88), "fin": Color(0.45, 0.47, 0.5),
		"pat": [{"k": "bars", "n": 8, "w": 0.35, "c": Color(0.25, 0.27, 0.3), "y0": -0.2}, {"k": "saddle", "c": Color(0.06, 0.06, 0.07)}], "tail": "fork", "dorsal": "spiny", "eye": 0.055},
	"melanouri": {"plan": "fish", "depth": 0.3, "width": 0.42, "head": 0.75, "back": Color(0.46, 0.52, 0.58), "belly": Color(0.9, 0.91, 0.92), "fin": Color(0.5, 0.52, 0.56),
		"pat": [{"k": "saddle", "c": Color(0.04, 0.04, 0.05), "ring": Color(0.95, 0.95, 0.95)}, {"k": "lines", "n": 8, "c": Color(0.38, 0.42, 0.48)}], "tail": "fork", "dorsal": "spiny", "eye": 0.075},
	"skaros": {"plan": "fish", "depth": 0.32, "width": 0.5, "head": 0.95, "back": Color(0.6, 0.18, 0.2), "belly": Color(0.85, 0.45, 0.4), "fin": Color(0.55, 0.3, 0.32),
		"pat": [{"k": "saddle_band", "c": Color(0.95, 0.8, 0.2)}, {"k": "mottle", "s": 18.0, "c": Color(0.45, 0.45, 0.5), "k2": 0.35}], "tail": "trunc", "dorsal": "spiny", "eye": 0.045, "beak": true},
	"rofos": {"plan": "fish", "depth": 0.3, "width": 0.55, "head": 0.6, "back": Color(0.3, 0.22, 0.17), "belly": Color(0.55, 0.45, 0.35), "fin": Color(0.28, 0.2, 0.15),
		"pat": [{"k": "mottle", "s": 9.0, "c": Color(0.85, 0.75, 0.45), "k2": 0.55}], "tail": "round", "dorsal": "spiny", "eye": 0.035, "mouth": 0.12, "fin_edge": Color(0.95, 0.9, 0.8)},
	"sfyrida": {"plan": "fish", "depth": 0.28, "width": 0.55, "head": 0.6, "back": Color(0.42, 0.38, 0.32), "belly": Color(0.75, 0.72, 0.65), "fin": Color(0.4, 0.36, 0.3),
		"pat": [{"k": "cheek", "c": Color(0.85, 0.85, 0.82)}], "tail": "round", "dorsal": "spiny", "eye": 0.035, "mouth": 0.11},
	"skorpios": {"plan": "fish", "depth": 0.3, "width": 0.6, "head": 0.5, "back": Color(0.72, 0.22, 0.15), "belly": Color(0.9, 0.6, 0.45), "fin": Color(0.7, 0.25, 0.18),
		"pat": [{"k": "mottle", "s": 14.0, "c": Color(0.35, 0.12, 0.08), "k2": 0.6}, {"k": "mottle", "s": 30.0, "c": Color(0.95, 0.85, 0.7), "k2": 0.25}], "tail": "round", "dorsal": "spiny_tall", "eye": 0.06, "mouth": 0.13, "flaps": true},
	"sardella": {"plan": "fish", "depth": 0.18, "width": 0.55, "head": 0.4, "back": Color(0.2, 0.42, 0.5), "belly": Color(0.92, 0.94, 0.95), "fin": Color(0.6, 0.65, 0.68),
		"pat": [{"k": "spotrow", "n": 6, "c": Color(0.15, 0.2, 0.25)}], "tail": "deep_fork", "dorsal": "one_small", "eye": 0.06},
	"gavros": {"plan": "fish", "depth": 0.14, "width": 0.7, "head": 0.3, "back": Color(0.25, 0.42, 0.45), "belly": Color(0.9, 0.92, 0.92), "fin": Color(0.6, 0.66, 0.68),
		"pat": [{"k": "stripes", "n": 1, "c": Color(0.85, 0.9, 0.95), "y0": 0.0, "w": 0.6}], "tail": "deep_fork", "dorsal": "one_small", "eye": 0.065, "snout": 0.04},
	"kolios": {"plan": "fish", "depth": 0.18, "width": 0.7, "head": 0.35, "back": Color(0.2, 0.42, 0.42), "belly": Color(0.9, 0.9, 0.82), "fin": Color(0.45, 0.5, 0.5),
		"pat": [{"k": "wavy", "n": 24, "c": Color(0.08, 0.15, 0.15)}, {"k": "spots", "n": 30, "r": 0.01, "c": Color(0.5, 0.55, 0.55), "y1": -0.05}], "tail": "deep_fork", "dorsal": "two", "eye": 0.05, "finlets": 5},
	"skoumbri": {"plan": "fish", "depth": 0.18, "width": 0.7, "head": 0.35, "back": Color(0.16, 0.45, 0.4), "belly": Color(0.92, 0.93, 0.92), "fin": Color(0.4, 0.45, 0.45),
		"pat": [{"k": "wavy", "n": 28, "c": Color(0.04, 0.08, 0.08), "bold": true}], "tail": "deep_fork", "dorsal": "two", "eye": 0.05, "finlets": 5},
	"palamida": {"plan": "fish", "depth": 0.22, "width": 0.7, "head": 0.4, "back": Color(0.18, 0.3, 0.45), "belly": Color(0.9, 0.92, 0.94), "fin": Color(0.3, 0.35, 0.45),
		"pat": [{"k": "slants", "n": 8, "c": Color(0.06, 0.1, 0.2)}], "tail": "lunate", "dorsal": "two", "eye": 0.035, "finlets": 7},
	"tonnos": {"plan": "fish", "depth": 0.26, "width": 0.75, "head": 0.55, "back": Color(0.07, 0.12, 0.3), "belly": Color(0.86, 0.88, 0.9), "fin": Color(0.15, 0.18, 0.28),
		"pat": [{"k": "stripes", "n": 1, "c": Color(0.35, 0.45, 0.6), "y0": 0.05, "w": 0.15}], "tail": "lunate", "dorsal": "two", "eye": 0.03, "finlets": 9, "finlet_c": Color(0.95, 0.82, 0.2)},
	"xifias": {"plan": "fish", "depth": 0.17, "width": 0.7, "head": 0.4, "back": Color(0.22, 0.18, 0.2), "belly": Color(0.65, 0.62, 0.62), "fin": Color(0.2, 0.17, 0.2),
		"pat": [], "tail": "lunate", "dorsal": "sickle", "eye": 0.035, "sword": 0.32},
	"kefalos": {"plan": "fish", "depth": 0.2, "width": 0.65, "head": 0.7, "back": Color(0.35, 0.42, 0.42), "belly": Color(0.9, 0.9, 0.88), "fin": Color(0.45, 0.48, 0.5),
		"pat": [{"k": "lines", "n": 7, "c": Color(0.25, 0.3, 0.32)}], "tail": "fork", "dorsal": "two", "eye": 0.04, "flathead": true},
	"glossa": {"plan": "flat", "depth": 0.38, "width": 0.12, "head": 0.9, "back": Color(0.42, 0.33, 0.24), "belly": Color(0.92, 0.9, 0.86), "fin": Color(0.36, 0.28, 0.2),
		"pat": [{"k": "mottle", "s": 16.0, "c": Color(0.25, 0.2, 0.15), "k2": 0.4}, {"k": "pecspot", "c": Color(0.05, 0.05, 0.05)}], "tail": "round", "eye": 0.035},
	"mourmoura": {"plan": "fish", "depth": 0.3, "width": 0.4, "head": 0.55, "back": Color(0.65, 0.66, 0.66), "belly": Color(0.92, 0.92, 0.9), "fin": Color(0.6, 0.6, 0.6),
		"pat": [{"k": "bars", "n": 13, "w": 0.22, "c": Color(0.2, 0.2, 0.22), "y0": -0.3}], "tail": "fork", "dorsal": "spiny", "eye": 0.05, "snout": 0.05},
	"smarida": {"plan": "fish", "depth": 0.2, "width": 0.55, "head": 0.5, "back": Color(0.4, 0.47, 0.55), "belly": Color(0.88, 0.88, 0.9), "fin": Color(0.55, 0.58, 0.62),
		"pat": [{"k": "blotch", "c": Color(0.1, 0.1, 0.12)}], "tail": "fork", "dorsal": "spiny", "eye": 0.07},
	"gopa": {"plan": "fish", "depth": 0.2, "width": 0.6, "head": 0.6, "back": Color(0.55, 0.58, 0.45), "belly": Color(0.9, 0.88, 0.8), "fin": Color(0.6, 0.6, 0.5),
		"pat": [{"k": "stripes", "n": 4, "c": Color(0.9, 0.75, 0.3), "y0": -0.15, "w": 0.18}], "tail": "fork", "dorsal": "spiny", "eye": 0.085},
	"lithrini": {"plan": "fish", "depth": 0.32, "width": 0.4, "head": 0.65, "back": Color(0.85, 0.42, 0.45), "belly": Color(0.98, 0.86, 0.86), "fin": Color(0.9, 0.5, 0.5),
		"pat": [{"k": "spots", "n": 26, "r": 0.008, "c": Color(0.45, 0.6, 0.95), "y0": 0.2}], "tail": "fork", "dorsal": "spiny", "eye": 0.055},
	"drakaina": {"plan": "fish", "depth": 0.18, "width": 0.55, "head": 0.6, "back": Color(0.62, 0.55, 0.35), "belly": Color(0.9, 0.88, 0.78), "fin": Color(0.6, 0.52, 0.3),
		"pat": [{"k": "slants", "n": 12, "c": Color(0.35, 0.5, 0.75)}], "tail": "trunc", "dorsal": "weever", "eye": 0.05, "eyes_up": true},
	"chelli": {"plan": "eel", "depth": 0.065, "width": 0.85, "head": 0.6, "back": Color(0.24, 0.26, 0.16), "belly": Color(0.78, 0.72, 0.4), "fin": Color(0.25, 0.25, 0.16),
		"pat": [], "eye": 0.012, "pecs": true},
	"pestrofa": {"plan": "fish", "depth": 0.22, "width": 0.55, "head": 0.6, "back": Color(0.38, 0.35, 0.2), "belly": Color(0.9, 0.82, 0.6), "fin": Color(0.45, 0.4, 0.28),
		"pat": [{"k": "spots", "n": 40, "r": 0.012, "c": Color(0.08, 0.07, 0.06), "y0": -0.05}, {"k": "spots", "n": 14, "r": 0.01, "c": Color(0.8, 0.2, 0.15), "y1": 0.05, "ring": Color(0.95, 0.9, 0.8)}], "tail": "trunc", "dorsal": "trout", "eye": 0.045},
	"kyprinos": {"plan": "fish", "depth": 0.3, "width": 0.55, "head": 0.75, "back": Color(0.42, 0.36, 0.18), "belly": Color(0.88, 0.75, 0.4), "fin": Color(0.5, 0.38, 0.22),
		"pat": [{"k": "scales", "s": 28.0, "c": Color(0.25, 0.2, 0.08)}], "tail": "fork", "dorsal": "carp", "eye": 0.035, "barbels": [4, 0.05]},
	"gourna": {"plan": "fish", "depth": 0.28, "width": 0.6, "head": 0.8, "back": Color(0.18, 0.28, 0.14), "belly": Color(0.65, 0.62, 0.3), "fin": Color(0.16, 0.22, 0.12),
		"pat": [], "tail": "trunc", "dorsal": "round", "eye": 0.03, "eye_c": Color(0.75, 0.15, 0.1), "barbels": [2, 0.03]},
	"tsima": {"plan": "fish", "depth": 0.21, "width": 0.65, "head": 0.6, "back": Color(0.4, 0.36, 0.26), "belly": Color(0.85, 0.82, 0.72), "fin": Color(0.55, 0.45, 0.32),
		"pat": [{"k": "spots", "n": 45, "r": 0.008, "c": Color(0.18, 0.15, 0.1), "y0": -0.1}], "tail": "fork", "dorsal": "one_small", "eye": 0.04, "barbels": [4, 0.08]},
	"glanidi": {"plan": "fish", "depth": 0.16, "width": 0.8, "head": 0.95, "back": Color(0.22, 0.24, 0.2), "belly": Color(0.75, 0.73, 0.65), "fin": Color(0.2, 0.2, 0.18),
		"pat": [{"k": "mottle", "s": 12.0, "c": Color(0.45, 0.45, 0.38), "k2": 0.45}], "tail": "round", "dorsal": "tiny", "eye": 0.02, "barbels": [4, 0.25], "flathead": true, "long_anal": true},
	# --- sharks
	"skylopsaro": {"plan": "shark", "depth": 0.1, "width": 0.95, "head": 0.6, "back": Color(0.62, 0.52, 0.38), "belly": Color(0.9, 0.86, 0.78), "fin": Color(0.55, 0.45, 0.32),
		"pat": [{"k": "spots", "n": 120, "r": 0.008, "c": Color(0.2, 0.15, 0.12), "y0": -0.2}], "tail": "cat", "gills": 5, "d1": [0.55, 0.06], "d2": [0.68, 0.04], "eye": 0.018, "pec": 0.12},
	"galeos": {"plan": "shark", "depth": 0.11, "width": 0.9, "head": 0.5, "back": Color(0.45, 0.47, 0.48), "belly": Color(0.9, 0.9, 0.9), "fin": Color(0.42, 0.44, 0.45),
		"pat": [], "tail": "hetero", "gills": 5, "d1": [0.33, 0.09], "d2": [0.62, 0.06], "eye": 0.016, "pec": 0.15},
	"galazios_karcharias": {"plan": "shark", "depth": 0.11, "width": 0.85, "head": 0.25, "back": Color(0.12, 0.22, 0.6), "belly": Color(0.95, 0.96, 0.97), "fin": Color(0.14, 0.25, 0.6),
		"pat": [{"k": "side", "c": Color(0.35, 0.5, 0.85)}], "tail": "hetero", "gills": 5, "d1": [0.4, 0.08], "d2": [0.68, 0.03], "eye": 0.012, "pec": 0.26, "snout": 0.06},
	"karcharias": {"plan": "shark", "depth": 0.19, "width": 0.88, "head": 0.55, "back": Color(0.24, 0.26, 0.28), "belly": Color(0.94, 0.94, 0.93), "fin": Color(0.3, 0.32, 0.34),
		"pat": [{"k": "sharp_shade"}], "tail": "lunate_shark", "gills": 5, "d1": [0.36, 0.12], "d2": [0.72, 0.02], "eye": 0.01, "pec": 0.2, "teeth": true, "pec_tip": Color(0.08, 0.08, 0.09), "keel": true},
	"isouros": {"plan": "shark", "depth": 0.16, "width": 0.85, "head": 0.3, "back": Color(0.12, 0.2, 0.42), "belly": Color(0.95, 0.95, 0.95), "fin": Color(0.12, 0.2, 0.4),
		"pat": [{"k": "sharp_shade"}], "tail": "lunate_shark", "gills": 5, "d1": [0.37, 0.1], "d2": [0.72, 0.02], "eye": 0.014, "pec": 0.16, "teeth": true, "snout": 0.04, "keel": true},
	"alepou": {"plan": "shark", "depth": 0.2, "width": 0.85, "head": 0.6, "back": Color(0.36, 0.33, 0.42), "belly": Color(0.93, 0.93, 0.94), "fin": Color(0.33, 0.3, 0.4),
		"pat": [], "tail": "thresher", "gills": 5, "d1": [0.4, 0.13], "d2": [0.8, 0.02], "eye": 0.024, "pec": 0.24, "body": 0.52},
	"rina": {"plan": "angel", "depth": 0.08, "width": 2.2, "head": 0.95, "back": Color(0.55, 0.5, 0.4), "belly": Color(0.9, 0.88, 0.84), "fin": Color(0.5, 0.45, 0.36),
		"pat": [{"k": "spots", "n": 70, "r": 0.01, "c": Color(0.85, 0.82, 0.72), "y0": -0.5}, {"k": "mottle", "s": 10.0, "c": Color(0.35, 0.3, 0.22), "k2": 0.35}], "eye": 0.014},
	"kentroni": {"plan": "shark", "depth": 0.1, "width": 0.9, "head": 0.45, "back": Color(0.32, 0.36, 0.4), "belly": Color(0.88, 0.88, 0.88), "fin": Color(0.3, 0.33, 0.37),
		"pat": [{"k": "spots", "n": 26, "r": 0.008, "c": Color(0.9, 0.9, 0.9), "y0": 0.05}], "tail": "hetero", "gills": 5, "d1": [0.36, 0.06], "d2": [0.62, 0.05], "spines": true, "no_anal": true, "eye": 0.022, "pec": 0.12},
	"exavrangchos": {"plan": "shark", "depth": 0.13, "width": 0.95, "head": 0.85, "back": Color(0.3, 0.27, 0.24), "belly": Color(0.62, 0.58, 0.52), "fin": Color(0.28, 0.25, 0.22),
		"pat": [], "tail": "sixgill", "gills": 6, "d1": [0.63, 0.05], "eye": 0.014, "eye_c": Color(0.25, 0.85, 0.55), "pec": 0.13},
	# --- morays and the conger
	"smerna": {"plan": "eel", "depth": 0.085, "width": 0.7, "head": 0.4, "back": Color(0.2, 0.14, 0.1), "belly": Color(0.32, 0.24, 0.16), "fin": Color(0.2, 0.14, 0.1),
		"pat": [{"k": "mottle", "s": 11.0, "c": Color(0.9, 0.78, 0.35), "k2": 0.5}, {"k": "mottle", "s": 26.0, "c": Color(0.95, 0.92, 0.75), "k2": 0.25}], "eye": 0.012, "moray": true},
	"mavrosmerna": {"plan": "eel", "depth": 0.09, "width": 0.7, "head": 0.4, "back": Color(0.3, 0.19, 0.12), "belly": Color(0.38, 0.25, 0.17), "fin": Color(0.12, 0.08, 0.06),
		"pat": [{"k": "mottle", "s": 18.0, "c": Color(0.22, 0.13, 0.08), "k2": 0.3}], "eye": 0.012, "moray": true},
	"mougri": {"plan": "eel", "depth": 0.075, "width": 0.8, "head": 0.55, "back": Color(0.3, 0.32, 0.33), "belly": Color(0.82, 0.82, 0.8), "fin": Color(0.12, 0.12, 0.13),
		"pat": [], "eye": 0.016, "pecs": true, "fin_edge": Color(0.05, 0.05, 0.05)},
	# --- cephalopods
	"chtapodi": {"plan": "octopus", "back": Color(0.6, 0.32, 0.22), "belly": Color(0.92, 0.78, 0.7), "fin": Color(0.6, 0.32, 0.22),
		"pat": [{"k": "mottle", "s": 14.0, "c": Color(0.35, 0.15, 0.1), "k2": 0.55}, {"k": "mottle", "s": 30.0, "c": Color(0.9, 0.75, 0.6), "k2": 0.3}], "arm": 0.78, "suckers": 2, "eye": 0.035},
	"moschoctapodo": {"plan": "octopus", "back": Color(0.5, 0.45, 0.4), "belly": Color(0.9, 0.85, 0.8), "fin": Color(0.5, 0.45, 0.4),
		"pat": [{"k": "mottle", "s": 9.0, "c": Color(0.2, 0.17, 0.14), "k2": 0.6}], "arm": 0.66, "suckers": 1, "eye": 0.04},
	"sepia": {"plan": "cuttle", "back": Color(0.55, 0.45, 0.35), "belly": Color(0.92, 0.88, 0.82), "fin": Color(0.75, 0.7, 0.6),
		"pat": [{"k": "zebra", "n": 18, "c": Color(0.18, 0.14, 0.1)}], "eye": 0.045},
	"kalamari": {"plan": "squid", "back": Color(0.88, 0.62, 0.58), "belly": Color(0.96, 0.88, 0.86), "fin": Color(0.9, 0.7, 0.66),
		"pat": [{"k": "chroma", "n": 220, "r": 0.008, "c": Color(0.55, 0.18, 0.12)}], "fins": "rhomb", "mantle": 0.7, "eye": 0.04},
	"thrapsalo": {"plan": "squid", "back": Color(0.82, 0.55, 0.45), "belly": Color(0.94, 0.86, 0.8), "fin": Color(0.86, 0.62, 0.52),
		"pat": [{"k": "chroma", "n": 160, "r": 0.01, "c": Color(0.5, 0.15, 0.08)}], "fins": "short", "mantle": 0.62, "eye": 0.05},
	# --- crabs and lobsters (their size: the carapace's)
	"kavouras": {"plan": "crab", "shell": "round", "back": Color(0.22, 0.3, 0.14), "belly": Color(0.75, 0.7, 0.4), "fin": Color(0.3, 0.35, 0.16),
		"pat": [{"k": "mottle", "s": 10.0, "c": Color(0.12, 0.16, 0.08), "k2": 0.4}], "claw": 0.32, "legs": 0.8},
	"galazios_kavouras": {"plan": "crab", "shell": "spined", "back": Color(0.3, 0.38, 0.28), "belly": Color(0.9, 0.9, 0.86), "fin": Color(0.35, 0.55, 0.85),
		"pat": [], "claw": 0.42, "legs": 0.75, "claw_tip": Color(0.8, 0.15, 0.1), "paddles": true},
	"kavouromana": {"plan": "crab", "shell": "pear", "back": Color(0.65, 0.3, 0.2), "belly": Color(0.9, 0.7, 0.55), "fin": Color(0.65, 0.32, 0.22),
		"pat": [{"k": "mottle", "s": 12.0, "c": Color(0.4, 0.3, 0.2), "k2": 0.4}], "claw": 0.28, "legs": 1.3},
	"petrokavouras": {"plan": "crab", "shell": "square", "back": Color(0.2, 0.18, 0.2), "belly": Color(0.55, 0.5, 0.45), "fin": Color(0.28, 0.25, 0.25),
		"pat": [{"k": "marble", "s": 12.0, "c": Color(0.75, 0.7, 0.6)}], "claw": 0.3, "legs": 0.9},
	"astakos": {"plan": "lobster", "back": Color(0.1, 0.16, 0.32), "belly": Color(0.75, 0.65, 0.45), "fin": Color(0.12, 0.18, 0.34),
		"pat": [{"k": "spots", "n": 80, "r": 0.008, "c": Color(0.85, 0.8, 0.6), "y0": 0.0}], "claw": 0.35, "claw_k": 1.0},
	"karavida": {"plan": "lobster", "back": Color(0.95, 0.6, 0.48), "belly": Color(0.98, 0.85, 0.78), "fin": Color(0.95, 0.65, 0.52),
		"pat": [{"k": "bands", "c": Color(0.9, 0.45, 0.4)}], "claw": 0.42, "claw_k": 0.35},
}

static var _mat: StandardMaterial3D = null


static func look_of(sp: String) -> Dictionary:
	return LOOKS.get(sp, LOOKS["tsipoura"])


## The one material: the vertex colours, wet and glossy.
static func material() -> StandardMaterial3D:
	if _mat == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.38
		m.metallic = 0.12
		m.metallic_specular = 0.6
		m.clearcoat_enabled = true
		m.clearcoat = SHEEN
		m.clearcoat_roughness = 0.2
		m.cull_mode = BaseMaterial3D.CULL_BACK
		_mat = m
	return _mat


static var _skin: ShaderMaterial


## A catch's own: the colours, with its scales, its gills, its fins' rays and its eyes drawn in (shaders/world/fish.gdshader).
static func skin_material() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = load("res://shaders/world/fish.gdshader")
	return _skin


## Species `params.species` (Fish's ids), `params.length` m long (its size as caught; default its range's middle):
## {arrays (one surface: vertices, normals, colours, indices), length, species, made {tris, build_ms}}. Any thread.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var sp := str(params.get("species", "tsipoura"))
	var L: Dictionary = look_of(sp)
	var F: Dictionary = load("res://scripts/sim/fish.gd").SPECIES.get(sp, {})
	var length := float(params.get("length", lerpf(float(F.get("len", [0.3, 0.3])[0]), float(F.get("len", [0.3, 0.3])[1]), 0.5)))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := {"v": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "L": L, "rng": rng, "noise": FastNoiseLite.new()}
	(m["noise"] as FastNoiseLite).seed = seed
	(m["noise"] as FastNoiseLite).frequency = 1.0
	match str(L.get("plan", "fish")):
		"fish", "flat":
			_fish(m, L)
		"eel":
			_eel(m, L)
		"shark":
			_shark(m, L)
		"angel":
			_angel(m, L)
		"octopus":
			_octopus(m, L)
		"squid", "cuttle":
			_squid(m, L)
		"crab":
			_crab(m, L)
		"lobster":
			_lobster(m, L)
	# (made one unit long: brought to its length)
	var vs: PackedVector3Array = m["v"]
	for i in vs.size():
		vs[i] *= length
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = _normals(vs, m["i"])
	# (made counter-clockwise round their outward normals: Godot's front faces are clockwise - turned round)
	var ix: PackedInt32Array = m["i"]
	for t in range(0, ix.size(), 3):
		var k := ix[t + 1]
		ix[t + 1] = ix[t + 2]
		ix[t + 2] = k
	arrays[Mesh.ARRAY_COLOR] = m["c"]
	arrays[Mesh.ARRAY_TEX_UV] = m["uv"]
	arrays[Mesh.ARRAY_TEX_UV2] = m["uv2"]
	arrays[Mesh.ARRAY_INDEX] = ix
	# (as ECurve cages: a smooth object a tube or a ball, the fins flat)
	var r := CEC.to_cages(arrays, {"grids": m.get("ec_grids", []), "mat": "creature.fish", "name": sp})
	arrays = r["arrays"]
	var ecm := CEC.model(sp, r["objects"])
	return {"arrays": arrays, "length": length, "species": sp, "ecm": ecm,
		"made": {"tris": (m["i"] as PackedInt32Array).size() / 3, "build_ms": (Time.get_ticks_usec() - t0) / 1000.0}}


## The look as a mesh (main thread or a worker).
static func mesh_of(sp: String, length := -1.0, seed := 1) -> ArrayMesh:
	var p := {"species": sp}
	if length > 0.0:
		p["length"] = length
	return mesh_from(build(seed, p))


## A built look's (build()'s) mesh - the cheap half, for the main thread after a worker built it.
static func mesh_from(d: Dictionary) -> ArrayMesh:
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, d["arrays"])
	am.surface_set_material(0, skin_material())
	return am


static var _line_mat: StandardMaterial3D = null


## The fishing line's material: thin, pale, unlit, a little see-through.
static func line_material() -> StandardMaterial3D:
	if _line_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.92, 0.92, 0.86, 0.75)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_line_mat = m
	return _line_mat


## The float (a cork bobber: red above, white below, a thin red antenna), its waterline at y = 0 - in the fish material.
static func float_mesh() -> ArrayMesh:
	var m := {"v": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "L": {}, "rng": RandomNumberGenerator.new(), "noise": FastNoiseLite.new()}
	_ball(m, Vector3(0, 0.01, 0), Vector3(0.028, 0.045, 0.028), Color(0.95, 0.95, 0.92), 8, 12, Vector3.UP, Color(0.85, 0.12, 0.08))
	_limb(m, [Vector3(0, 0.05, 0), Vector3(0, 0.13, 0)], 0.004, 0.0025, Color(0.9, 0.15, 0.1), Color(1.0, 0.85, 0.2), 6)
	_limb(m, [Vector3(0, -0.03, 0), Vector3(0, -0.06, 0)], 0.003, 0.002, Color(0.2, 0.2, 0.2), null, 5)
	var vs: PackedVector3Array = m["v"]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = _normals(vs, m["i"])
	var ix: PackedInt32Array = m["i"]
	for t in range(0, ix.size(), 3):
		var k := ix[t + 1]
		ix[t + 1] = ix[t + 2]
		ix[t + 2] = k
	arrays[Mesh.ARRAY_COLOR] = m["c"]
	arrays[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, material())
	return am


# --- the makers -------------------------------------------------------------------------------------------------

## Smooth normals per vertex (area-weighted faces; parts don't share vertices).
static func _normals(vs: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var ns := PackedVector3Array()
	ns.resize(vs.size())
	for t in range(0, idx.size(), 3):
		var a := idx[t]
		var b := idx[t + 1]
		var c := idx[t + 2]
		var fn := (vs[b] - vs[a]).cross(vs[c] - vs[a])
		ns[a] += fn
		ns[b] += fn
		ns[c] += fn
	for i in ns.size():
		ns[i] = ns[i].normalized() if ns[i].length_squared() > 1e-20 else Vector3.UP
	return ns


## A tube along `spine` (points), each ring an ellipse of half-sizes `rad[i]` (x across, y up) in the plane across the
## spine (its "up" kept near `up`), coloured by `col` (Callable(p, ring t, angle, nrm) -> Color). Closed at the ends
## (a fan) when `caps`.
static func _tube(m: Dictionary, spine: Array, rad: Array, sides: int, col: Callable, up := Vector3.UP, caps := true) -> void:
	var vs: PackedVector3Array = m["v"]
	var cs: PackedColorArray = m["c"]
	var ix: PackedInt32Array = m["i"]
	var base := vs.size()
	var n := spine.size()
	CEC.note_grid_d(m, base, n, sides, true)
	for r in n:
		var a: Vector3 = spine[maxi(r - 1, 0)]
		var b: Vector3 = spine[mini(r + 1, n - 1)]
		var fwd := (b - a).normalized()
		var side := fwd.cross(up).normalized()
		if side.length_squared() < 0.5:
			side = fwd.cross(Vector3.RIGHT).normalized()
		var upv := side.cross(fwd).normalized()
		var rv: Vector2 = rad[r]
		for s in sides:
			var ang := TAU * s / sides
			var p: Vector3 = spine[r] + side * cos(ang) * rv.x + upv * sin(ang) * rv.y
			vs.append(p)
			cs.append(col.call(p, float(r) / maxf(n - 1, 1), ang, side * cos(ang) + upv * sin(ang)))
	for r in n - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			var a := base + r * sides + s
			var b := base + r * sides + s2
			var c := base + (r + 1) * sides + s2
			var d := base + (r + 1) * sides + s
			ix.append_array([a, c, b, a, d, c])
	if caps:
		for e in [0, n - 1]:
			var ci := vs.size()
			vs.append(spine[e])
			cs.append(cs[base + e * sides])
			for s in sides:
				var s2 := (s + 1) % sides
				if e == 0:
					ix.append_array([ci, base + s, base + s2])
				else:
					ix.append_array([ci, base + e * sides + s2, base + e * sides + s])
	if m.has("uv"):   # (what it's made of - fish.gdshader: the first tube its body, the rest plain)
		var uv: PackedVector2Array = m["uv"]
		var uv2: PackedVector2Array = m["uv2"]
		var plan := str((m["L"] as Dictionary).get("plan", "fish"))
		var kind := 3.0 if plan in ["crab", "lobster"] else (4.0 if base > 0 or plan != "fish" else 0.0)
		for r in n:
			for s in sides:
				var ang := TAU * s / sides
				uv.append(Vector2(float(r) / maxf(n - 1, 1), sin(ang)))
				uv2.append(Vector2(cos(ang), kind))
		while uv.size() < vs.size():
			uv.append(Vector2(0.0 if uv.size() == base + n * sides else 1.0, 0.0))
			uv2.append(Vector2(1.0, kind))
		m["uv"] = uv
		m["uv2"] = uv2
	m["v"] = vs
	m["c"] = cs
	m["i"] = ix


## The outline `pts` with its corners rounded (its first and last points - its root - kept).
static func _round(pts: Array) -> Array:
	var out: Array = [pts[0]]
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		if i > 0:
			out.append(a.lerp(b, 0.22))
		if i < pts.size() - 2:
			out.append(a.lerp(b, 0.78))
	out.append(pts[-1])
	return out


## A thin fin: the polygon `pts` (3D, in order round it) as a fan from its middle, both faces a little apart along
## `thick` (its normal x half-thickness), in colour `c` (and `edge` towards its rim).
static func _fin(m: Dictionary, pts: Array, thick: Vector3, c: Color, edge: Variant = null) -> void:
	var vs: PackedVector3Array = m["v"]
	var cs: PackedColorArray = m["c"]
	var ix: PackedInt32Array = m["i"]
	var mid := Vector3.ZERO
	for p in pts:
		mid += p
	mid /= pts.size()
	var membrane := m.has("uv") and pts.size() > 3 and c.get_luminance() > 0.1 and str((m["L"] as Dictionary).get("plan", "")) not in ["crab", "lobster", "shark", "angel"]
	var root: Vector3 = (pts[0] as Vector3).lerp(pts[-1], 0.5)   # (its rays spread from before its root)
	var across := thick.normalized().cross(Vector3.BACK).normalized()
	if m.has("uv") and pts.size() > 3 and pts.size() < 30:
		pts = _round(_round(pts)) if pts.size() < 12 else _round(pts)
	if membrane:
		var out := (mid - root).dot(across)
		root -= Vector3(0, 0, 0.05) if absf(root.x) < 0.001 and root.z > 0.2 else Vector3(0, 0, 0.16) + across * signf(out) * 0.2
	var far := Vector2((mid - root).z, (mid - root).dot(across)).length()
	for sd: float in [1.0, -1.0]:
		var base := vs.size()
		vs.append(mid + thick * sd * 1.6)
		cs.append(c)
		for p in pts:
			vs.append(p + thick * sd * 0.3)
			cs.append(c if edge == null else (c as Color).lerp(edge as Color, 0.75))
		var k := pts.size()
		for q in k:
			var a := base + 1 + q
			var b := base + 1 + (q + 1) % k
			if sd > 0.0:
				ix.append_array([base, a, b])
			else:
				ix.append_array([base, b, a])
	if m.has("uv"):
		var uv: PackedVector2Array = m["uv"]
		var uv2: PackedVector2Array = m["uv2"]
		for i in range(uv.size(), vs.size()):
			var d := vs[i] - root
			uv.append(Vector2(d.z, d.dot(across)))
			uv2.append(Vector2(far / 0.011, 1.0 if membrane else 3.0))
		m["uv"] = uv
		m["uv2"] = uv2
	m["v"] = vs
	m["c"] = cs
	m["i"] = ix


## A ball (an eye, a sucker, a joint): centre, radii, colour (`c2` on its front - towards `front`: a pupil).
static func _ball(m: Dictionary, at: Vector3, r: Vector3, c: Color, rings := 6, sides := 10, front := Vector3.ZERO, c2 := Color.BLACK) -> void:
	var vs: PackedVector3Array = m["v"]
	var cs: PackedColorArray = m["c"]
	var ix: PackedInt32Array = m["i"]
	var base := vs.size()
	var eye := m.has("uv") and front != Vector3.ZERO
	if eye:   # (rounder: it catches the light)
		rings = 10
		sides = 16
	CEC.note_grid_d(m, base, rings + 1, sides, true)
	for i in rings + 1:
		var th := PI * i / rings
		for s in sides:
			var ph := TAU * s / sides
			var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			vs.append(at + d * r)
			cs.append(c2 if front != Vector3.ZERO and d.dot(front) > (0.88 if eye else 0.55) else c)
			if m.has("uv"):
				m["uv"].append(Vector2(d.dot(front.normalized()), ph / TAU) if eye else Vector2(float(i) / rings, sin(ph)))
				m["uv2"].append(Vector2(cos(ph), 2.0 if eye else (3.0 if str((m["L"] as Dictionary).get("plan", "")) in ["crab", "lobster"] else 4.0)))
	for i in rings:
		for s in sides:
			var s2 := (s + 1) % sides
			var a := base + i * sides + s
			var b := base + i * sides + s2
			var c3 := base + (i + 1) * sides + s2
			var d2 := base + (i + 1) * sides + s
			ix.append_array([a, b, c3, a, c3, d2])
	m["v"] = vs
	m["c"] = cs
	m["i"] = ix


## A tapering limb through `pts` (radii `r0` .. `r1`), coloured `c` (`c2` at its end).
static func _limb(m: Dictionary, pts: Array, r0: float, r1: float, c: Color, c2: Variant = null, sides := 7, flat := 1.0) -> void:
	var rad: Array = []
	for i in pts.size():
		var t := float(i) / maxf(pts.size() - 1, 1)
		var r := lerpf(r0, r1, t)
		rad.append(Vector2(r, r * flat))
	var end: Color = c if c2 == null else c2
	_tube(m, pts, rad, sides, func(_p, t, _a, _n): return c.lerp(end, smoothstep(0.6, 1.0, t)), Vector3.UP, true)


# --- the colours ----------------------------------------------------------------------------------------------

## The colour of a body point: its back to its belly by how far up it faces (countershading), then its patterns -
## `u` along it (0 head .. 1 tail), `h` its height on the body (-1 belly .. 1 back), `p` the point.
static func _paint(m: Dictionary, u: float, h: float, p: Vector3) -> Color:
	var L: Dictionary = m["L"]
	var back: Color = L["back"]
	var belly: Color = L["belly"]
	var sharp := false
	for pt: Dictionary in L.get("pat", []):
		if str(pt.get("k", "")) == "sharp_shade":
			sharp = true
	var c := belly.lerp(back, smoothstep(-0.05, 0.05, h) if sharp else smoothstep(-0.55, 0.45, h))
	var nz: FastNoiseLite = m["noise"]
	for pt: Dictionary in L.get("pat", []):
		var pc: Color = pt.get("c", Color.BLACK)
		match str(pt.get("k", "")):
			"bars":
				var n := float(pt.get("n", 6))
				var w := float(pt.get("w", 0.4))
				if u > 0.15 and u < 0.92 and h > float(pt.get("y0", -1.0)):
					var f := fposmod((u - 0.15) * n, 1.0)
					if f < w:
						c = c.lerp(pc, 0.75 * smoothstep(float(pt.get("y0", -1.0)), float(pt.get("y0", -1.0)) + 0.25, h))
			"stripes", "lines":
				var n := int(pt.get("n", 3))
				var y0 := float(pt.get("y0", -0.5))
				var w := float(pt.get("w", 0.25)) * (0.5 if str(pt["k"]) == "lines" else 1.0)
				if u > 0.12 and u < 0.95:
					for k in n:
						var yy := y0 + (0.9 - y0) * (k + 0.5) / n if str(pt["k"]) == "lines" else y0 + k * 0.18
						if absf(h - yy) < w * 0.25:
							c = c.lerp(pc, 0.6)
			"spots", "chroma":
				var y0 := float(pt.get("y0", -1.0))
				var y1 := float(pt.get("y1", 1.0))
				var r := maxf(float(pt.get("r", 0.01)), 0.014)   # (painted per vertex: no smaller than the vertices are apart)
				var cell := r * 3.2
				var q := Vector3(floor(p.x / cell), floor(p.y / cell), floor(p.z / cell))
				var hv := absi(hash(q)) % 1000 / 1000.0
				var dens := clampf(float(pt.get("n", 30)) / 200.0, 0.02, 0.9)
				if hv < dens and h > y0 and h < y1:
					var cc := (q + Vector3(0.5, 0.5, 0.5)) * cell
					var d := p.distance_to(cc)
					if d < r:
						c = c.lerp(pc, 0.85)
					elif pt.has("ring") and d < r * 1.6:
						c = c.lerp(pt["ring"], 0.7)
			"mottle", "scales", "marble":
				var s := float(pt.get("s", 10.0))
				var v := nz.get_noise_3d(p.x * s, p.y * s, p.z * s)
				var k2 := float(pt.get("k2", 0.4))
				match str(pt["k"]):
					"scales":
						var g := absf(sin(p.z * s * 6.0 + sin(p.y * s * 6.0) * 1.2)) * absf(sin(p.y * s * 6.0))
						c = c.lerp(pc, 0.25 * smoothstep(0.7, 1.0, g))
					"marble":
						var g := absf(sin((p.x + p.z) * s * 4.0 + v * 6.0))
						if g < 0.18:
							c = c.lerp(pc, 0.7)
					_:
						if v > 0.6 - k2:
							c = c.lerp(pc, 0.7 * smoothstep(0.6 - k2, 0.75 - k2, v))
			"saddle":
				if u > 0.8 and u < 0.9 and h > -0.6:
					c = pc
				elif pt.has("ring") and u > 0.77 and u < 0.93 and h > -0.7:
					c = pt["ring"]
			"saddle_band":
				c = c.lerp(pc, 0.8 * smoothstep(0.43, 0.48, u) * (1.0 - smoothstep(0.59, 0.64, u)) * smoothstep(0.05, 0.35, h))
			"brow":
				c = c.lerp(pc, 0.85 * smoothstep(0.045, 0.075, u) * (1.0 - smoothstep(0.105, 0.14, u)) * smoothstep(0.15, 0.5, h))
			"gillspot", "blotch":
				var at := 0.2 if str(pt["k"]) == "gillspot" else 0.42
				c = c.lerp(pc, 0.85 * (1.0 - smoothstep(0.6, 1.2, Vector2((u - at) / 0.035, (h - 0.25) / 0.25).length())))
			"cheek":
				if u < 0.25 and fposmod((u * 40.0) + h * 3.0, 1.0) < 0.25:
					c = c.lerp(pc, 0.6)
			"spotrow":
				var n := float(pt.get("n", 6))
				if u > 0.22 and u < 0.6 and absf(h - 0.35) < 0.12 and fposmod((u - 0.22) * n / 0.38, 1.0) < 0.35:
					c = c.lerp(pc, 0.8)
			"wavy":
				if h > 0.15:
					var f := sin((u * float(pt.get("n", 20)) + sin(h * 9.0 + u * 20.0) * 0.6) * PI)
					if f > (0.2 if pt.get("bold", false) else 0.55):
						c = c.lerp(pc, 0.8)
			"slants":
				if h > 0.0 and fposmod(u * float(pt.get("n", 8)) - h * 1.4, 1.0) < 0.22:
					c = c.lerp(pc, 0.7)
			"zebra":
				if h > 0.2 and fposmod(p.x * 60.0 + sin(p.z * 30.0) * 0.8, 1.0) < 0.35:
					c = c.lerp(pc, 0.75)
			"side":
				if absf(h) < 0.25:
					c = c.lerp(pc, 0.35)
			"pecspot":
				pass
			"bands":
				if fposmod(u * 6.0, 1.0) < 0.2:
					c = c.lerp(pc, 0.6)
	var rng_v := nz.get_noise_3d(p.x * 40.0, p.y * 40.0, p.z * 40.0) * 0.04
	return Color(clampf(c.r + rng_v, 0.0, 1.0), clampf(c.g + rng_v, 0.0, 1.0), clampf(c.b + rng_v, 0.0, 1.0))


## A body point's height on its ring (-1 belly .. 1 back) from its normal.
static func _hgt(nrm: Vector3) -> float:
	return clampf(nrm.y * 1.2, -1.0, 1.0)


# --- a fish -----------------------------------------------------------------------------------------------------

## A bony fish one unit long: its body (head at z -0.5), its tail and fins, eyes, extras.
static func _fish(m: Dictionary, L: Dictionary) -> void:
	var flat := str(L.get("plan", "")) == "flat"
	var depth := float(L.get("depth", 0.25))
	var width := float(L.get("width", 0.5))
	var head := float(L.get("head", 0.6))
	var finc: Color = L.get("fin", Color.GRAY)
	var edge: Variant = L.get("fin_edge", null)
	var body := 0.82   # (the body's share of its length: the tail fin the rest)
	var spine: Array = []
	var rad: Array = []
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		var z := -0.5 + t * body
		# (the profile: rising from the snout - blunter heads rise sooner - fullest a third along, down to the tail's stock)
		var rise := pow(sin(PI * 0.5 * clampf(t / 0.33, 0.0, 1.0)), lerpf(1.3, 0.45, head))
		var fall := 1.0 - smoothstep(0.33, 1.0, t)
		var hh := depth * 0.5 * rise * lerpf(0.16, 1.0, fall)
		if t > 0.98:
			hh *= 0.75
		var snout := float(L.get("snout", 0.0))
		if t < 0.06 and snout > 0.0:
			hh *= 0.75
		var ww := hh * width
		if bool(L.get("flathead", false)) and t < 0.25:
			ww *= lerpf(1.35, 1.0, t / 0.25)
		if flat:
			spine.append(Vector3(0, 0, z))
			rad.append(Vector2(maxf(hh, 0.003), maxf(hh * width, 0.002)))
		else:
			spine.append(Vector3(0, hh * 0.08, z))
			rad.append(Vector2(maxf(ww, 0.002), maxf(hh, 0.003)))
	if float(L.get("snout", 0.0)) > 0.0:
		spine[0] = (spine[0] as Vector3) + Vector3(0, 0, -float(L["snout"]))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t * body, (_hgt(nrm) if not flat else (1.0 if nrm.y > 0.0 else -1.0)), p), Vector3.UP, true)
	var tail_z := -0.5 + body
	var stock: Vector2 = rad[RINGS - 1]
	if flat:
		# (the sole: a fringe of fin all round its flat body, the eyes on its upper side)
		var ring_a: Array = []
		var ring_b: Array = []
		for r in range(2, RINGS):
			var p: Vector3 = spine[r]
			var rv: Vector2 = rad[r]
			ring_a.append(p + Vector3(rv.x, 0, 0))
			ring_b.append(p + Vector3(-rv.x, 0, 0))
		for sd in [ring_a, ring_b]:
			var pts: Array = []
			for p: Vector3 in sd:
				pts.append(p)
			for k in range(sd.size() - 1, -1, -1):
				var p2: Vector3 = sd[k]
				pts.append(p2 + Vector3(signf(p2.x) * 0.045, 0, 0))
			_fin(m, pts, Vector3(0, 0.002, 0), finc)
		_fin(m, [Vector3(0.0, 0, tail_z - 0.02), Vector3(0.07, 0, tail_z + 0.1), Vector3(0, 0, tail_z + 0.16), Vector3(-0.07, 0, tail_z + 0.1)], Vector3(0, 0.002, 0), finc)
		var eye := float(L.get("eye", 0.035))
		_ball(m, Vector3(0.02, rad[3].y + eye * 0.3, -0.43), Vector3(eye, eye * 0.7, eye) * 0.5, Color(0.85, 0.8, 0.6), 5, 8, Vector3.UP, Color.BLACK)
		_ball(m, Vector3(-0.01, rad[5].y + eye * 0.3, -0.39), Vector3(eye, eye * 0.7, eye) * 0.5, Color(0.85, 0.8, 0.6), 5, 8, Vector3.UP, Color.BLACK)
		return
	# The tail fin.
	var tl := 1.0 - body
	var tail_c := finc
	match str(L.get("tail", "fork")):
		"fork":
			_fin(m, [Vector3(0, stock.y, tail_z - 0.02), Vector3(0, depth * 0.42, tail_z + tl), Vector3(0, 0.0, tail_z + tl * 0.55), Vector3(0, -depth * 0.42, tail_z + tl), Vector3(0, -stock.y, tail_z - 0.02)], Vector3(0.003, 0, 0), tail_c, edge)
		"deep_fork":
			_fin(m, [Vector3(0, stock.y, tail_z - 0.02), Vector3(0, depth * 0.55, tail_z + tl), Vector3(0, 0.0, tail_z + tl * 0.35), Vector3(0, -depth * 0.55, tail_z + tl), Vector3(0, -stock.y, tail_z - 0.02)], Vector3(0.003, 0, 0), tail_c, edge)
		"lunate":
			_fin(m, [Vector3(0, stock.y, tail_z - 0.02), Vector3(0, depth * 0.85, tail_z + tl * 0.95), Vector3(0, depth * 0.7, tail_z + tl), Vector3(0, 0.0, tail_z + tl * 0.3), Vector3(0, -depth * 0.7, tail_z + tl), Vector3(0, -depth * 0.85, tail_z + tl * 0.95), Vector3(0, -stock.y, tail_z - 0.02)], Vector3(0.003, 0, 0), tail_c)
			for sd: float in [1.0, -1.0]:   # (the keels on the tail's stock)
				_fin(m, [Vector3(sd * stock.x, 0, tail_z - 0.08), Vector3(sd * (stock.x + 0.012), 0, tail_z - 0.02), Vector3(sd * stock.x, 0, tail_z + 0.01)], Vector3(0, 0.002, 0), tail_c)
		"round":
			var pts: Array = [Vector3(0, stock.y, tail_z - 0.02)]
			for k in 9:
				var a := lerpf(0.9, -0.9, k / 8.0)
				pts.append(Vector3(0, sin(a) * depth * 0.4, tail_z + cos(a) * tl * 0.95))
			pts.append(Vector3(0, -stock.y, tail_z - 0.02))
			_fin(m, pts, Vector3(0.003, 0, 0), tail_c, edge)
		_:   # "trunc": a square-cut tail
			_fin(m, [Vector3(0, stock.y, tail_z - 0.02), Vector3(0, depth * 0.38, tail_z + tl), Vector3(0, -depth * 0.38, tail_z + tl), Vector3(0, -stock.y, tail_z - 0.02)], Vector3(0.003, 0, 0), tail_c, edge)
	# The dorsal fins: their base along the back.
	var top := func(z: float) -> float:
		var t := clampf((z + 0.5) / body, 0.0, 1.0)
		var i := clampi(int(round(t * (RINGS - 1))), 0, RINGS - 1)
		return (spine[i] as Vector3).y + (rad[i] as Vector2).y * 0.92
	var bot := func(z: float) -> float:
		var t := clampf((z + 0.5) / body, 0.0, 1.0)
		var i := clampi(int(round(t * (RINGS - 1))), 0, RINGS - 1)
		return (spine[i] as Vector3).y - (rad[i] as Vector2).y * 0.92
	var dfin := func(z0: float, z1: float, hgt: float, spiny := false, sickle := false) -> void:
		var pts: Array = []
		var n := 10
		for k in n + 1:
			var z := lerpf(z0, z1, k / float(n))
			pts.append(Vector3(0, top.call(z) - 0.004, z))
		for k in range(n, -1, -1):
			var tt := k / float(n)
			var z := lerpf(z0, z1, tt)
			var hk := hgt * (sin(PI * clampf(tt * 1.3, 0.0, 1.0)) if not sickle else pow(1.0 - tt, 0.4) * (1.0 + 0.3 * (1.0 - tt)))
			if spiny and k % 2 == 0:
				hk *= 1.12
			pts.append(Vector3(0, top.call(z) + hk, z + (0.06 * (1.0 - tt) if sickle else 0.0)))
		_fin(m, pts, Vector3(0.0025, 0, 0), finc, edge)
	match str(L.get("dorsal", "spiny")):
		"spiny":
			dfin.call(-0.25, 0.18, depth * 0.28, true)
		"spiny_tall":
			dfin.call(-0.28, 0.2, depth * 0.45, true)
		"two":
			dfin.call(-0.22, -0.02, depth * 0.35, true)
			dfin.call(0.05, 0.2, depth * 0.3)
		"sickle":
			dfin.call(-0.3, -0.12, depth * 1.4, false, true)
			dfin.call(0.2, 0.24, depth * 0.15)
		"weever":
			dfin.call(-0.3, -0.24, depth * 0.45, true)
			_fin(m, [Vector3(0, top.call(-0.29) + depth * 0.05, -0.29), Vector3(0, top.call(-0.26) + depth * 0.4, -0.27), Vector3(0, top.call(-0.25) + depth * 0.05, -0.25)], Vector3(0.003, 0, 0), Color(0.05, 0.05, 0.05))
			dfin.call(-0.2, 0.25, depth * 0.25)
		"trout":
			dfin.call(-0.12, 0.05, depth * 0.45)
			dfin.call(0.18, 0.22, depth * 0.15)   # (the adipose)
		"carp":
			dfin.call(-0.15, 0.17, depth * 0.3, true)
		"round":
			dfin.call(-0.08, 0.1, depth * 0.32)
		"one_small":
			dfin.call(-0.08, 0.04, depth * 0.38)
		"tiny":
			dfin.call(-0.2, -0.16, depth * 0.2)
	# The anal fin (under the tail's half), the pelvics, the pectorals.
	var az0 := 0.0 if not bool(L.get("long_anal", false)) else -0.15
	var apts: Array = []
	for k in 9:
		var z := lerpf(az0, 0.22, k / 8.0)
		apts.append(Vector3(0, bot.call(z) + 0.004, z))
	for k in range(8, -1, -1):
		var tt := k / 8.0
		var z := lerpf(az0, 0.22, tt)
		apts.append(Vector3(0, bot.call(z) - depth * 0.24 * sin(PI * clampf(tt * 1.25, 0.0, 1.0)), z))
	_fin(m, apts, Vector3(0.0025, 0, 0), finc, edge)
	var pr: Vector2 = rad[int(RINGS * 0.25)]
	var pz := -0.5 + body * 0.25
	for sd: float in [1.0, -1.0]:
		var o := Vector3(sd * pr.x * 0.85, -pr.y * 0.15, pz)
		_fin(m, [o, o + Vector3(sd * depth * 0.18, -depth * 0.1, depth * 0.3), o + Vector3(sd * depth * 0.1, -depth * 0.18, depth * 0.36), o + Vector3(0, -depth * 0.05, 0.02)], Vector3(0, 0.0025, 0), finc, edge)
		var vz := pz + 0.08
		var vo := Vector3(sd * pr.x * 0.4, (bot.call(vz) as float) + 0.005, vz)
		_fin(m, [vo, vo + Vector3(sd * depth * 0.05, -depth * 0.22, depth * 0.25), vo + Vector3(0, -depth * 0.1, depth * 0.3), vo + Vector3(0, 0, 0.03)], Vector3(0.0025, 0, 0), finc, edge)
	# Finlets (the mackerels' and tunas').
	var nf := int(L.get("finlets", 0))
	if nf > 0:
		var fc: Color = L.get("finlet_c", finc)
		for k in nf:
			var z := lerpf(0.2, 0.31, k / maxf(nf - 1, 1))
			for up: float in [1.0, -1.0]:
				var y: float = top.call(z) if up > 0.0 else bot.call(z)
				_fin(m, [Vector3(0, y, z - 0.008), Vector3(0, y + up * depth * 0.07, z + 0.006), Vector3(0, y, z + 0.008)], Vector3(0.002, 0, 0), fc)
	# The eyes.
	var eye := float(L.get("eye", 0.04))
	var ez := -0.5 + body * 0.07 + eye * 0.5
	var er: Vector2 = rad[int(RINGS * 0.07) + 1]
	var ec: Color = L.get("eye_c", Color(0.82, 0.78, 0.62))
	for sd: float in [1.0, -1.0]:
		var ey := er.y * (0.35 if not bool(L.get("eyes_up", false)) else 0.75)
		_ball(m, Vector3(sd * er.x * 0.9, ey, ez), Vector3(eye * 0.3, eye * 0.5, eye * 0.5), ec, 6, 10, Vector3(sd, 0, 0), Color(0.02, 0.02, 0.03))
	# Barbels, a sword, a beak, a wide mouth, skin flaps.
	var bb: Array = L.get("barbels", [])
	if not bb.is_empty():
		for k in int(bb[0]):
			var sd := 1.0 if k % 2 == 0 else -1.0
			var o := Vector3(sd * 0.012 * (1 + k / 2), -depth * 0.12, -0.49 + 0.02 * (k / 2))
			_limb(m, [o, o + Vector3(sd * 0.02, -float(bb[1]) * 0.4, float(bb[1]) * 0.3), o + Vector3(sd * 0.03, -float(bb[1]) * 0.7, float(bb[1]) * 0.8)], 0.004, 0.0015, L["back"], L["belly"], 5)
	if float(L.get("sword", 0.0)) > 0.0:
		var sw := float(L["sword"])
		_limb(m, [Vector3(0, 0.0, -0.48), Vector3(0, 0.005, -0.5 - sw * 0.5), Vector3(0, 0.01, -0.5 - sw)], 0.02, 0.002, L["back"], L["back"], 6, 0.35)
	if bool(L.get("beak", false)):
		_ball(m, Vector3(0, -0.01, -0.49), Vector3(0.025, 0.02, 0.02), Color(0.85, 0.82, 0.75), 4, 8)
	if float(L.get("mouth", 0.0)) > 0.0:
		var mw := float(L["mouth"])
		_fin(m, [Vector3(-mw * 0.3, -0.005, -0.497), Vector3(mw * 0.3, -0.005, -0.497), Vector3(mw * 0.25, -0.02, -0.44), Vector3(-mw * 0.25, -0.02, -0.44)], Vector3(0, 0.002, 0), Color(0.15, 0.08, 0.06))
	if bool(L.get("flaps", false)):
		var rng: RandomNumberGenerator = m["rng"]
		for k in 8:
			var z := rng.randf_range(-0.47, -0.3)
			var sd := 1.0 if k % 2 == 0 else -1.0
			var o := Vector3(sd * 0.03, top.call(z) * 0.8, z)
			_fin(m, [o, o + Vector3(sd * 0.01, 0.02, 0.005), o + Vector3(0, 0.004, 0.012)], Vector3(0.002, 0, 0), (L["back"] as Color).darkened(0.2))


# --- an eel or a moray ------------------------------------------------------------------------------------------

static func _eel(m: Dictionary, L: Dictionary) -> void:
	var depth := float(L.get("depth", 0.07))
	var width := float(L.get("width", 0.8))
	var moray := bool(L.get("moray", false))
	var finc: Color = L.get("fin", Color.GRAY)
	var edge: Variant = L.get("fin_edge", null)
	var spine: Array = []
	var rad: Array = []
	var n := RINGS + 12
	for r in n:
		var t := float(r) / (n - 1)
		var z := -0.5 + t
		var hh := depth * 0.5 * pow(sin(PI * 0.5 * clampf(t / 0.1, 0.0, 1.0)), 0.5) * lerpf(1.0, 0.18, smoothstep(0.55, 1.0, t))
		spine.append(Vector3(sin(t * PI * 2.2) * 0.025, 0, z))   # (a gentle S)
		rad.append(Vector2(maxf(hh * width * (1.0 - 0.4 * smoothstep(0.6, 1.0, t)), 0.002), maxf(hh, 0.002)))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t, _hgt(nrm), p), Vector3.UP, true)
	# The fin along its back (from behind the head; a moray's from its head) and its belly (from its middle), into the tail.
	for up: float in [1.0, -1.0]:
		var s0 := (0.12 if moray else 0.3) if up > 0.0 else 0.52
		var pts: Array = []
		var outer: Array = []
		for r in range(int(s0 * (n - 1)), n):
			var t := float(r) / (n - 1)
			var p: Vector3 = spine[r]
			var rv: Vector2 = rad[r]
			pts.append(p + Vector3(0, up * rv.y * 0.9, 0))
			outer.append(p + Vector3(0, up * (rv.y * 0.9 + depth * lerpf(0.16, 0.28, smoothstep(0.7, 1.0, t)) * smoothstep(s0, s0 + 0.08, t)), 0))
		outer.reverse()
		_fin(m, pts + outer, Vector3(0.002, 0, 0), finc, edge)
	# Pectorals (an eel's, a conger's: not a moray's).
	if bool(L.get("pecs", false)):
		for sd: float in [1.0, -1.0]:
			var o := Vector3(sd * (rad[6] as Vector2).x, 0, (spine[6] as Vector3).z)
			_fin(m, [o, o + Vector3(sd * depth * 0.3, depth * 0.15, depth * 0.25), o + Vector3(sd * depth * 0.25, -depth * 0.1, depth * 0.35)], Vector3(0, 0.002, 0), finc)
	var eye := float(L.get("eye", 0.012))
	for sd: float in [1.0, -1.0]:
		_ball(m, Vector3(sd * (rad[3] as Vector2).x * 0.8, (rad[3] as Vector2).y * 0.45, (spine[3] as Vector3).z), Vector3(eye * 0.3, eye * 0.5, eye * 0.5), Color(0.8, 0.75, 0.55), 5, 8, Vector3(sd, 0, 0), Color(0.02, 0.02, 0.02))
	if moray:
		# (the open jaw: the lower jaw dropped, a row of teeth along each, the throat dark)
		var jw := (rad[4] as Vector2).x * 0.9
		var zj := (spine[5] as Vector3).z
		_fin(m, [Vector3(-jw, -0.002, zj), Vector3(jw, -0.002, zj), Vector3(jw * 0.5, -depth * 0.18, -0.5), Vector3(-jw * 0.5, -depth * 0.18, -0.5)], Vector3(0, 0.003, 0), Color(0.12, 0.05, 0.05))
		_fin(m, [Vector3(-jw, -depth * 0.05, zj + 0.01), Vector3(jw, -depth * 0.05, zj + 0.01), Vector3(jw * 0.6, -depth * 0.32, -0.49), Vector3(-jw * 0.6, -depth * 0.32, -0.49)], Vector3(0, 0.004, 0), L["back"])
		for k in 7:
			var z := lerpf(-0.495, zj, k / 6.0)
			for sd: float in [1.0, -1.0]:
				var x := sd * jw * lerpf(0.5, 0.9, k / 6.0)
				_fin(m, [Vector3(x, -0.004, z - 0.003), Vector3(x, -depth * 0.12, z), Vector3(x, -0.004, z + 0.003)], Vector3(0.001, 0, 0), Color(0.95, 0.94, 0.9))
				_fin(m, [Vector3(x * 0.95, -depth * 0.26, z - 0.003), Vector3(x * 0.95, -depth * 0.15, z), Vector3(x * 0.95, -depth * 0.26, z + 0.003)], Vector3(0.001, 0, 0), Color(0.95, 0.94, 0.9))


# --- a shark ----------------------------------------------------------------------------------------------------

static func _shark(m: Dictionary, L: Dictionary) -> void:
	var depth := float(L.get("depth", 0.14))
	var width := float(L.get("width", 0.9))
	var head := float(L.get("head", 0.5))
	var finc: Color = L.get("fin", Color.GRAY)
	var tail := str(L.get("tail", "hetero"))
	var body := float(L.get("body", 0.76))   # (the rest its tail's upper lobe reaching back)
	var spine: Array = []
	var rad: Array = []
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		var z := -0.5 + t * body
		var rise := pow(sin(PI * 0.5 * clampf(t / 0.36, 0.0, 1.0)), lerpf(1.1, 0.5, head))
		var fall := 1.0 - smoothstep(0.36, 1.0, t)
		var hh := depth * 0.5 * rise * lerpf(0.12, 1.0, pow(fall, 0.8))
		spine.append(Vector3(0, -depth * 0.06 * (1.0 - t) + depth * 0.05 * smoothstep(0.85, 1.0, t), z))
		rad.append(Vector2(maxf(hh * width, 0.002), maxf(hh, 0.002)))
	if float(L.get("snout", 0.0)) > 0.0:
		spine[0] = (spine[0] as Vector3) + Vector3(0, 0, -float(L["snout"]))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t * body, _hgt(nrm), p), Vector3.UP, true)
	var at := func(f: float) -> Array:
		var i := clampi(int(round(f * (RINGS - 1))), 0, RINGS - 1)
		return [spine[i], rad[i]]
	# The gill slits behind the head.
	var ng := int(L.get("gills", 5))
	for k in ng:
		var f := 0.16 + k * 0.022
		var a: Array = at.call(f)
		var c: Vector3 = a[0]
		var rv: Vector2 = a[1]
		for sd: float in [1.0, -1.0]:
			var x := sd * (rv.x * 0.97 + 0.0015)
			_fin(m, [Vector3(x, c.y + rv.y * 0.35, c.z - 0.003), Vector3(x, c.y + rv.y * 0.35, c.z + 0.003), Vector3(x, c.y - rv.y * 0.3, c.z + 0.004), Vector3(x, c.y - rv.y * 0.3, c.z - 0.002)], Vector3(sd * 0.0008, 0, 0), Color(0.12, 0.1, 0.1))
	# The dorsals (a spine before each: the dogfish's).
	var dor := func(spec: Array) -> void:
		if spec.is_empty():
			return
		var f := float(spec[0])
		var hgt := float(spec[1])
		var a: Array = at.call(f)
		var c: Vector3 = a[0]
		var rv: Vector2 = a[1]
		var y := c.y + rv.y * 0.9
		var len := hgt * 1.1
		_fin(m, [Vector3(0, y, c.z - len * 0.5), Vector3(0, y + hgt, c.z + len * 0.2), Vector3(0, y + hgt * 0.92, c.z + len * 0.42), Vector3(0, y + hgt * 0.15, c.z + len * 0.4), Vector3(0, y, c.z + len * 0.55)], Vector3(0.003, 0, 0), finc)
		if bool(L.get("spines", false)):
			_limb(m, [Vector3(0, y, c.z - len * 0.5), Vector3(0, y + hgt * 0.8, c.z - len * 0.35)], 0.004, 0.001, Color(0.85, 0.85, 0.8), null, 5)
	dor.call(L.get("d1", []))
	dor.call(L.get("d2", []))
	# The pectorals: big, swept back and down; the pelvics, the anal.
	var pec := float(L.get("pec", 0.18))
	var pa: Array = at.call(0.3)
	var pc: Vector3 = pa[0]
	var prv: Vector2 = pa[1]
	var tip: Color = L.get("pec_tip", finc)
	for sd: float in [1.0, -1.0]:
		var o := Vector3(sd * prv.x * 0.8, pc.y - prv.y * 0.55, pc.z - pec * 0.25)
		_fin(m, [o, o + Vector3(sd * pec * 0.75, -pec * 0.32, pec * 0.55), o + Vector3(sd * pec * 0.68, -pec * 0.32, pec * 0.68), o + Vector3(sd * 0.01, 0, pec * 0.45)], Vector3(0, 0.003, 0), finc, tip if tip != finc else null)
		var va: Array = at.call(0.62)
		var vc: Vector3 = va[0]
		var vrv: Vector2 = va[1]
		var vo := Vector3(sd * vrv.x * 0.5, vc.y - vrv.y * 0.8, vc.z)
		_fin(m, [vo, vo + Vector3(sd * 0.03, -0.035, 0.05), vo + Vector3(0, -0.01, 0.07)], Vector3(0, 0.002, 0), finc)
	if not bool(L.get("no_anal", false)):
		var aa: Array = at.call(0.8)
		var ac: Vector3 = aa[0]
		var arv: Vector2 = aa[1]
		var y := ac.y - arv.y * 0.85
		_fin(m, [Vector3(0, y, ac.z - 0.02), Vector3(0, y - 0.03, ac.z + 0.02), Vector3(0, y, ac.z + 0.035)], Vector3(0.002, 0, 0), finc)
	if bool(L.get("keel", false)):
		var ka: Array = at.call(0.96)
		var kc: Vector3 = ka[0]
		var krv: Vector2 = ka[1]
		for sd: float in [1.0, -1.0]:
			_fin(m, [Vector3(sd * krv.x, kc.y, kc.z - 0.05), Vector3(sd * (krv.x + 0.012), kc.y, kc.z), Vector3(sd * krv.x, kc.y, kc.z + 0.02)], Vector3(0, 0.002, 0), finc)
	# The tail: the upper lobe longer (a cat shark's low and long, a white's and a mako's nearly even - lunate, a
	# thresher's as long as its body, a sixgill's long and low).
	var e: Array = at.call(1.0)
	var ez: float = (e[0] as Vector3).z
	var ey: float = (e[0] as Vector3).y
	var srv: Vector2 = e[1]
	var tl := 1.0 - body
	var pts: Array = []
	match tail:
		"lunate_shark":
			pts = [Vector3(0, ey + srv.y, ez - 0.02), Vector3(0, ey + depth * 0.95, ez + tl * 0.95), Vector3(0, ey + depth * 0.85, ez + tl), Vector3(0, ey, ez + tl * 0.35), Vector3(0, ey - depth * 0.75, ez + tl * 0.85), Vector3(0, ey - depth * 0.7, ez + tl * 0.9), Vector3(0, ey - srv.y, ez - 0.02)]
		"thresher":
			pts = [Vector3(0, ey + srv.y, ez - 0.02), Vector3(0, ey + depth * 0.55, ez + tl * 0.5), Vector3(0, ey + depth * 0.75, ez + tl), Vector3(0, ey + depth * 0.62, ez + tl * 0.98), Vector3(0, ey + depth * 0.25, ez + tl * 0.45), Vector3(0, ey - depth * 0.05, ez + 0.06), Vector3(0, ey - depth * 0.35, ez + 0.07), Vector3(0, ey - srv.y, ez - 0.02)]
		"cat", "sixgill":
			pts = [Vector3(0, ey + srv.y, ez - 0.02), Vector3(0, ey + depth * 0.25, ez + tl * 0.9), Vector3(0, ey + depth * 0.1, ez + tl), Vector3(0, ey - depth * 0.2, ez + tl * 0.75), Vector3(0, ey - depth * 0.35, ez + tl * 0.25), Vector3(0, ey - srv.y, ez - 0.02)]
		_:
			pts = [Vector3(0, ey + srv.y, ez - 0.02), Vector3(0, ey + depth * 0.75, ez + tl * 0.95), Vector3(0, ey + depth * 0.6, ez + tl), Vector3(0, ey + depth * 0.05, ez + tl * 0.45), Vector3(0, ey - depth * 0.45, ez + tl * 0.55), Vector3(0, ey - depth * 0.4, ez + tl * 0.62), Vector3(0, ey - srv.y, ez - 0.02)]
	_fin(m, pts, Vector3(0.003, 0, 0), finc)
	# The eyes, and the teeth of a white or a mako (a row along each jaw, showing).
	var eye := float(L.get("eye", 0.015))
	var ea: Array = at.call(0.075)
	var ec: Color = L.get("eye_c", Color(0.03, 0.03, 0.04))
	for sd: float in [1.0, -1.0]:
		var c: Vector3 = ea[0]
		var rv: Vector2 = ea[1]
		_ball(m, Vector3(sd * rv.x * 0.88, c.y + rv.y * 0.25, c.z), Vector3(eye * 0.3, eye * 0.55, eye * 0.7), ec, 5, 8, Vector3(sd, 0, 0), Color(0.01, 0.01, 0.01))
	if bool(L.get("teeth", false)):
		var ma: Array = at.call(0.1)
		var mc: Vector3 = ma[0]
		var mrv: Vector2 = ma[1]
		var my := mc.y - mrv.y * 0.55
		_fin(m, [Vector3(-mrv.x * 0.8, my, mc.z + 0.01), Vector3(mrv.x * 0.8, my, mc.z + 0.01), Vector3(mrv.x * 0.3, my - 0.004, mc.z - 0.05), Vector3(-mrv.x * 0.3, my - 0.004, mc.z - 0.05)], Vector3(0, 0.002, 0), Color(0.4, 0.15, 0.15))
		for k in 9:
			var f := float(k) / 8.0
			for sd: float in [1.0, -1.0]:
				var x := sd * lerpf(mrv.x * 0.25, mrv.x * 0.8, f)
				var z := lerpf(mc.z - 0.045, mc.z + 0.008, f)
				_fin(m, [Vector3(x, my + 0.001, z - 0.004), Vector3(x, my - 0.014, z), Vector3(x, my + 0.001, z + 0.004)], Vector3(0.001, 0, 0), Color(0.96, 0.95, 0.9))


## The angelshark: a flat body, the pectorals spread as wings, small dorsals on its tail.
static func _angel(m: Dictionary, L: Dictionary) -> void:
	var finc: Color = L.get("fin", Color.GRAY)
	var spine: Array = []
	var rad: Array = []
	for r in RINGS:
		var t := float(r) / (RINGS - 1)
		var z := -0.5 + t * 0.92
		var wv := 0.09 * pow(sin(PI * 0.5 * clampf(t / 0.2, 0.0, 1.0)), 0.5) * lerpf(1.0, 0.25, smoothstep(0.3, 1.0, t))
		spine.append(Vector3(0, 0, z))
		rad.append(Vector2(maxf(wv, 0.004), maxf(wv * 0.45, 0.003)))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t, _hgt(nrm), p), Vector3.UP, true)
	for sd: float in [1.0, -1.0]:
		_fin(m, [Vector3(sd * 0.07, 0, -0.38), Vector3(sd * 0.24, 0, -0.22), Vector3(sd * 0.26, 0, -0.12), Vector3(sd * 0.08, 0, -0.08)], Vector3(0, 0.006, 0), _paint(m, 0.3, 1.0, Vector3(sd * 0.15, 0, -0.2)))
		_fin(m, [Vector3(sd * 0.05, 0, -0.06), Vector3(sd * 0.15, 0, 0.0), Vector3(sd * 0.06, 0, 0.06)], Vector3(0, 0.004, 0), finc)
	for f in [0.62, 0.74]:
		var c: Vector3 = spine[int(f * (RINGS - 1))]
		var rv: Vector2 = rad[int(f * (RINGS - 1))]
		_fin(m, [Vector3(0, rv.y, c.z - 0.03), Vector3(0, rv.y + 0.04, c.z + 0.01), Vector3(0, rv.y, c.z + 0.03)], Vector3(0.002, 0, 0), finc)
	var e: Vector3 = spine[RINGS - 1]
	_fin(m, [Vector3(0, 0.005, e.z - 0.01), Vector3(0, 0.035, e.z + 0.08), Vector3(0, -0.025, e.z + 0.07), Vector3(0, -0.005, e.z - 0.01)], Vector3(0.002, 0, 0), finc)
	var eye := float(L.get("eye", 0.014))
	for sd: float in [1.0, -1.0]:
		_ball(m, Vector3(sd * 0.04, 0.035, -0.43), Vector3(eye * 0.5, eye * 0.35, eye * 0.6), Color(0.6, 0.55, 0.45), 5, 8, Vector3.UP, Color(0.02, 0.02, 0.02))


# --- the cephalopods ------------------------------------------------------------------------------------------

## An octopus, one unit across its arms' reach: the mantle up and back, the head and eyes, eight arms curling out.
static func _octopus(m: Dictionary, L: Dictionary) -> void:
	var rng: RandomNumberGenerator = m["rng"]
	var back: Color = L["back"]
	var belly: Color = L["belly"]
	var arm := float(L.get("arm", 0.75)) * 0.5
	# (the mantle: a sac swelling up and back from the head)
	var spine: Array = []
	var rad: Array = []
	for r in 16:
		var t := float(r) / 15.0
		spine.append(Vector3(0, 0.04 + t * 0.14, 0.02 + t * 0.12))
		var rr := 0.085 * pow(sin(PI * clampf(t * 0.95 + 0.05, 0.0, 1.0)), 0.6)
		rad.append(Vector2(maxf(rr, 0.004), maxf(rr * 1.1, 0.004)))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, 0.5, maxf(_hgt(nrm), 0.2), p), Vector3(0, 0.6, -0.8).normalized(), true)
	_ball(m, Vector3(0, 0.03, -0.01), Vector3(0.06, 0.05, 0.06), back, 7, 12)
	var eye := float(L.get("eye", 0.035))
	for sd: float in [1.0, -1.0]:
		_ball(m, Vector3(sd * 0.05, 0.06, -0.02), Vector3(eye * 0.5, eye * 0.6, eye * 0.5), Color(0.85, 0.75, 0.45), 5, 8, Vector3(sd, 0.2, -0.3).normalized(), Color(0.03, 0.03, 0.03))
	# The arms: each out from the crown under the head, along the ground, curling at its end; suckers under it.
	var su := int(L.get("suckers", 2))
	for a in 8:
		var ang := TAU * (a + 0.5) / 8.0 + rng.randf_range(-0.12, 0.12)
		var dir := Vector3(sin(ang), 0, -cos(ang))
		var side := dir.cross(Vector3.UP)
		var curl := rng.randf_range(2.5, 5.5) * (1.0 if a % 2 == 0 else -1.0)
		var pts: Array = []
		var n := 18
		var p := Vector3(0, -0.01, 0) + dir * 0.03
		var d := dir
		for k in n:
			pts.append(p)
			var tt := float(k) / (n - 1)
			d = d.rotated(Vector3.UP, curl * 0.02 * tt * tt * 3.0).normalized()
			p += d * arm / n + Vector3(0, 0.012 * sin(tt * 5.0 + a) - 0.002, 0)
		var col := func(pp, t, _an, nrm):
			var c := _paint(m, 0.5, _hgt(nrm), pp)
			return c.lerp(belly, 0.75) if nrm.y < -0.2 else c
		var rad2: Array = []
		for k in n:
			var tt := float(k) / (n - 1)
			var r := lerpf(0.026, 0.0025, pow(tt, 0.8))
			rad2.append(Vector2(r, r * 0.9))
		_tube(m, pts, rad2, 8, col, Vector3.UP, true)
		for k in range(1, n - 3):
			var tt := float(k) / (n - 1)
			var r := lerpf(0.026, 0.0025, pow(tt, 0.8))
			for s in su:
				var off := 0.0 if su == 1 else (0.35 if s == 0 else -0.35) * r
				var q: Vector3 = pts[k]
				var nd: Vector3 = ((pts[k + 1] as Vector3) - q).normalized().cross(Vector3.UP).normalized()
				_ball(m, q + Vector3(0, -r * 0.8, 0) + nd * off, Vector3(r * 0.38, r * 0.2, r * 0.38), belly.lightened(0.15), 3, 6)
		var _s := side


## A squid (or a cuttlefish: "cuttle"), one unit long with its tentacles: the mantle, its fins, the head and eyes,
## eight arms and two long tentacles with clubs.
static func _squid(m: Dictionary, L: Dictionary) -> void:
	var cuttle := str(L.get("plan", "")) == "cuttle"
	var back: Color = L["back"]
	var finc: Color = L.get("fin", back)
	var mantle := float(L.get("mantle", 0.65)) if not cuttle else 0.55
	var spine: Array = []
	var rad: Array = []
	var n := 22
	for r in n:
		var t := float(r) / (n - 1)
		var z := -0.5 + t * mantle   # (the mantle's tip at the front: a squid swims tip first - its head and arms behind)
		var rr := (0.06 if not cuttle else 0.11) * pow(sin(PI * 0.5 * clampf(t / (0.35 if not cuttle else 0.2), 0.0, 1.0)), 0.6) * (1.0 - 0.15 * t)
		spine.append(Vector3(0, 0, z))
		rad.append(Vector2(maxf(rr * (1.0 if not cuttle else 1.35), 0.003), maxf(rr * (1.0 if not cuttle else 0.55), 0.003)))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t, _hgt(nrm), p), Vector3.UP, true)
	if cuttle:
		# (a fin all round the mantle's sides)
		for sd: float in [1.0, -1.0]:
			var inner: Array = []
			var outer: Array = []
			for r in range(1, n):
				var p: Vector3 = spine[r]
				var rv: Vector2 = rad[r]
				inner.append(p + Vector3(sd * rv.x * 0.95, 0, 0))
				outer.append(p + Vector3(sd * (rv.x * 0.95 + 0.025 * sin(PI * float(r) / (n - 1))), -0.004, 0))
			outer.reverse()
			_fin(m, inner + outer, Vector3(0, 0.002, 0), finc)
	else:
		var fins := str(L.get("fins", "rhomb"))
		var fl := 0.36 if fins == "rhomb" else 0.16
		for sd: float in [1.0, -1.0]:
			var z0 := -0.5
			var w := 0.11 if fins == "rhomb" else 0.07
			_fin(m, [Vector3(0, 0.0, z0 - 0.01), Vector3(sd * w, 0, z0 + fl * 0.75), Vector3(sd * 0.03, 0, z0 + fl), Vector3(sd * 0.01, 0, z0 + fl * 0.4)], Vector3(0, 0.002, 0), finc)
	# The head (behind the mantle's open end), its eyes, the arms and the two tentacles.
	var hz := -0.5 + mantle + 0.03
	_ball(m, Vector3(0, 0, hz), Vector3(0.045 if not cuttle else 0.07, 0.04 if not cuttle else 0.045, 0.045), back.lerp(L["belly"], 0.3), 6, 12)
	var eye := float(L.get("eye", 0.045))
	for sd: float in [1.0, -1.0]:
		_ball(m, Vector3(sd * (0.04 if not cuttle else 0.06), 0.005, hz), Vector3(eye * 0.35, eye * 0.5, eye * 0.5), Color(0.75, 0.8, 0.85), 5, 8, Vector3(sd, 0, 0), Color(0.02, 0.02, 0.03))
	var rng: RandomNumberGenerator = m["rng"]
	var arm_len := (0.2 if not cuttle else 0.14)
	for a in 8:
		var ang := TAU * a / 8.0
		var o := Vector3(cos(ang) * 0.02, sin(ang) * 0.02, hz + 0.04)
		var d := Vector3(cos(ang) * 0.35, sin(ang) * 0.35, 1.0).normalized()
		var pts: Array = []
		for k in 8:
			var tt := k / 7.0
			pts.append(o + d * arm_len * tt + Vector3(0, -0.01 * tt * tt + rng.randf_range(-0.004, 0.004), 0))
		_limb(m, pts, 0.012, 0.002, back.lerp(L["belly"], 0.25), null, 6)
	var tlen := 0.45 if not cuttle else 0.2
	for sd: float in [1.0, -1.0]:
		var o := Vector3(sd * 0.01, -0.01, hz + 0.04)
		var pts: Array = []
		for k in 12:
			var tt := k / 11.0
			pts.append(o + Vector3(sd * 0.04 * sin(tt * 2.0), -0.02 * tt, tlen * tt))
		_limb(m, pts, 0.006, 0.004, back.lerp(L["belly"], 0.3), null, 6)
		_ball(m, (pts.back() as Vector3) + Vector3(0, 0, 0.015), Vector3(0.012, 0.008, 0.03), back, 4, 8)


# --- crabs and lobsters ---------------------------------------------------------------------------------------

## A jointed leg from `o` out along `dir` (horizontal) and down to the ground: three segments.
static func _leg(m: Dictionary, o: Vector3, dir: Vector3, len: float, r: float, c: Color, paddle := false) -> void:
	var knee := o + dir * len * 0.4 + Vector3(0, len * 0.22, 0)
	var ank := knee + dir * len * 0.38 + Vector3(0, -len * 0.18, 0)
	var foot := ank + dir * len * 0.22 + Vector3(0, -len * 0.25, 0)
	_limb(m, [o, knee], r, r * 0.85, c, null, 6)
	_limb(m, [knee, ank], r * 0.85, r * 0.7, c, null, 6)
	if paddle:
		_limb(m, [ank, foot], r * 0.7, r * 0.6, c, null, 6, 0.25)
		_ball(m, foot, Vector3(r * 1.6, r * 0.3, r * 1.6), c, 4, 8)
	else:
		_limb(m, [ank, foot], r * 0.7, r * 0.15, c, null, 6)


## A claw at the end of an arm: the arm's two segments from `o`, the palm, two fingers.
static func _claw(m: Dictionary, o: Vector3, dir: Vector3, size: float, c: Color, tip: Color, slim := false) -> void:
	var elbow := o + dir * size * 0.45 + Vector3(0, size * 0.1, 0)
	var wrist := elbow + (dir + Vector3(0, 0, -0.8)).normalized() * size * 0.45
	_limb(m, [o, elbow], size * 0.09, size * 0.1, c, null, 7)
	_limb(m, [elbow, wrist], size * 0.1, size * 0.12, c, null, 7)
	var fwd := (wrist - elbow).normalized()
	var palm_l := size * (0.55 if not slim else 0.75)
	var palm_r := size * (0.17 if not slim else 0.08)
	var palm_c := wrist + fwd * palm_l * 0.5
	_tube(m, [wrist, palm_c, wrist + fwd * palm_l], [Vector2(palm_r * 0.8, palm_r * 0.6), Vector2(palm_r, palm_r * 0.75), Vector2(palm_r * 0.75, palm_r * 0.55)], 10, func(_p, _t, _a, _n): return c, Vector3.UP, true)
	var base := wrist + fwd * palm_l
	var side := fwd.cross(Vector3.UP).normalized()
	_limb(m, [base + side * palm_r * 0.3, base + fwd * size * 0.4 + side * palm_r * 0.1], palm_r * 0.45, palm_r * 0.08, c, tip, 6)
	_limb(m, [base - side * palm_r * 0.3, base + fwd * size * 0.38 - side * palm_r * 0.15], palm_r * 0.4, palm_r * 0.08, c, tip, 6)


## A crab, one unit = its carapace's width.
static func _crab(m: Dictionary, L: Dictionary) -> void:
	var back: Color = L["back"]
	var limb: Color = L.get("fin", back)
	var shell := str(L.get("shell", "round"))
	var w := 0.5
	var lng := 0.4 if shell != "pear" else 0.62
	var hgt := 0.16 if shell != "pear" else 0.24
	# (the carapace: a flattened dome, its outline by its kind)
	var spine: Array = []
	var rad: Array = []
	var n := 14
	for r in n:
		var t := float(r) / (n - 1)
		var z := -lng * 0.5 + t * lng
		var s := sin(PI * clampf(t * 0.96 + 0.02, 0.0, 1.0))
		var ww := w * pow(s, 0.5)
		match shell:
			"pear":
				ww = w * 0.75 * pow(s, 0.6) * lerpf(0.6, 1.1, t)
			"square":
				ww = w * pow(s, 0.2)
		spine.append(Vector3(0, 0.12, z))
		rad.append(Vector2(maxf(ww, 0.01), maxf(hgt * pow(s, 0.5) * 0.5, 0.005)))
	_tube(m, spine, rad, 18, func(p, t, _a, nrm): return _paint(m, t, _hgt(nrm), p) if nrm.y > -0.2 else (L["belly"] as Color), Vector3.UP, true)
	if shell == "spined":
		for sd: float in [1.0, -1.0]:
			_limb(m, [Vector3(sd * w * 0.9, 0.12, -0.02), Vector3(sd * (w + 0.3), 0.13, -0.05)], 0.03, 0.003, back, null, 6)
	if shell == "pear":
		var rng: RandomNumberGenerator = m["rng"]
		for k in 26:
			var t := rng.randf_range(0.1, 0.9)
			var a := rng.randf_range(0.3, PI - 0.3)
			var r: Vector2 = rad[int(t * (n - 1))]
			var c: Vector3 = spine[int(t * (n - 1))]
			var p := c + Vector3(cos(a) * r.x, sin(a) * r.y, 0)
			_limb(m, [p, p + Vector3(cos(a) * 0.04, sin(a) * 0.05, -0.01)], 0.012, 0.002, back.darkened(0.1), null, 5)
		_limb(m, [Vector3(0.03, 0.14, -lng * 0.5), Vector3(0.05, 0.15, -lng * 0.5 - 0.1)], 0.02, 0.004, back, null, 5)
		_limb(m, [Vector3(-0.03, 0.14, -lng * 0.5), Vector3(-0.05, 0.15, -lng * 0.5 - 0.1)], 0.02, 0.004, back, null, 5)
	# Eyes on stalks.
	for sd: float in [1.0, -1.0]:
		var o := Vector3(sd * 0.07, 0.17, -lng * 0.48)
		_limb(m, [o, o + Vector3(sd * 0.02, 0.05, -0.02)], 0.014, 0.012, back, null, 5)
		_ball(m, o + Vector3(sd * 0.02, 0.065, -0.02), Vector3(0.022, 0.022, 0.022), Color(0.05, 0.05, 0.05), 4, 8)
	# Four walking legs a side, then the claws.
	var legs := float(L.get("legs", 0.8))
	for sd: float in [1.0, -1.0]:
		for k in 4:
			var z := lerpf(-0.08, 0.17, k / 3.0)
			var dir := Vector3(sd, 0, (k - 1.2) * 0.35).normalized()
			_leg(m, Vector3(sd * w * 0.75, 0.09, z), dir, legs * 0.6, 0.035, limb, bool(L.get("paddles", false)) and k == 3)
		var claw := float(L.get("claw", 0.3))
		_claw(m, Vector3(sd * w * 0.55, 0.1, -lng * 0.35), Vector3(sd * 0.7, 0, -0.7).normalized(), claw * 1.2, limb, L.get("claw_tip", Color(0.1, 0.08, 0.06)), shell == "pear")


## A lobster (or a Norway lobster), one unit long without its antennae.
static func _lobster(m: Dictionary, L: Dictionary) -> void:
	var back: Color = L["back"]
	var limb: Color = L.get("fin", back)
	var spine: Array = []
	var rad: Array = []
	var n := 26
	for r in n:
		var t := float(r) / (n - 1)
		var z := -0.5 + t * 0.85
		var rr := 0.07 * pow(sin(PI * 0.5 * clampf(t / 0.18, 0.0, 1.0)), 0.5) * lerpf(1.0, 0.6, smoothstep(0.4, 1.0, t))
		if t > 0.42:   # (the tail's segments)
			rr *= 1.0 - 0.08 * absf(sin(t * 46.0))
		spine.append(Vector3(0, 0.08 - 0.03 * smoothstep(0.5, 1.0, t), z))
		rad.append(Vector2(maxf(rr * 0.95, 0.005), maxf(rr * 0.8, 0.005)))
	_tube(m, spine, rad, SIDES, func(p, t, _a, nrm): return _paint(m, t, _hgt(nrm), p) if nrm.y > -0.3 else (L["belly"] as Color), Vector3.UP, true)
	# The tail fan.
	var e: Vector3 = spine[n - 1]
	for k in 5:
		var a := lerpf(-0.9, 0.9, k / 4.0)
		var d := Vector3(sin(a), 0, cos(a))
		_fin(m, [e, e + d * 0.12 + d.cross(Vector3.UP) * 0.025, e + d * 0.13, e + d * 0.12 - d.cross(Vector3.UP) * 0.025], Vector3(0, 0.003, 0), back)
	# A rostrum, eyes, the antennae.
	_limb(m, [Vector3(0, 0.1, -0.5), Vector3(0, 0.1, -0.57)], 0.012, 0.002, back, null, 5)
	for sd: float in [1.0, -1.0]:
		_ball(m, Vector3(sd * 0.03, 0.11, -0.49), Vector3(0.018, 0.018, 0.018), Color(0.08, 0.06, 0.05), 4, 8)
		var o := Vector3(sd * 0.03, 0.09, -0.5)
		_limb(m, [o, o + Vector3(sd * 0.15, 0.05, -0.3), o + Vector3(sd * 0.35, 0.02, -0.4), o + Vector3(sd * 0.55, -0.03, -0.3)], 0.008, 0.0015, limb, null, 5)
		for k in 4:
			var z := lerpf(-0.3, -0.12, k / 3.0)
			_leg(m, Vector3(sd * 0.05, 0.05, z), Vector3(sd, 0, (k - 1.5) * 0.2).normalized(), 0.28, 0.012, limb)
	var ck := float(L.get("claw_k", 1.0))
	var claw := float(L.get("claw", 0.35))
	_claw(m, Vector3(0.05, 0.07, -0.42), Vector3(0.45, 0, -0.9).normalized(), claw * 1.4, limb, back.darkened(0.3), ck < 0.6)
	_claw(m, Vector3(-0.05, 0.07, -0.42), Vector3(-0.45, 0, -0.9).normalized(), claw * 1.25, limb, back.darkened(0.3), ck < 0.6)
