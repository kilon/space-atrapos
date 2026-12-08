extends RefCounted
## What lives in a world's waters and bites on a line (cosmos_fishing.gd - fishing from the shore, a quay, a pier, a
## deck): the fish, sharks, eels, octopuses, squid, crabs and lobsters of the Greek seas, rivers and lakes - real
## species, each by its Greek name (its English and Latin names in its description), its rarity (how hard it is to
## catch), its sizes and weights as they're caught (real ranges), its price a kilo, the waters it lives in, the
## climate (by the latitude), the time of day it bites best, where it's found (on the bottom, among rocks, in the
## open water, in deep water) and how hard it fights. Their looks are FishLook's (scripts/world/looks/fish_look.gd,
## by the same ids).
## Kept with the player (PlayerData's meta "fishing", saved as "fishing"): the log - each species caught, how many,
## the biggest - and the fishing experience (its level: bites quicker, the fight easier).
## Catches are items "fish:<id>" (sold to a town's market traders, or a station's market, at their value); the rod
## is the item "fishing_rod" (bought from a town's market traders). No class_name (loaded by path - live code).

const ROD := "fishing_rod"
const ROD_PRICE := 120
const PREFIX := "fish:"
## Rarity: its word and how often it bites against the others (a weight).
const RARITY := {1: ["Common", 10.0], 2: ["Uncommon", 5.0], 3: ["Scarce", 2.0], 4: ["Rare", 0.6], 5: ["Very rare", 0.1]}
const MAX_LEVEL := 10
const DEEP := 7.0          # m of water under the float: deep water (the sharks', the tuna's)
const SHORE := 14.0        # m from the float to dry land: by the shore (the rocks' fish)
## The waters: sea (salt), estuary (a river's mouth: brackish), river, lake, canal (a town's still water).
const WATERS := ["sea", "estuary", "river", "lake", "canal"]

## id -> {name (Greek), en, sci, kind (fish / shark / eel / cephalopod / crustacean), rarity 1-5, len [m min, max],
## kg [min, max], price (dr a kilo), waters, climate (cold / temperate / warm), time (any / day / night / dusk),
## spot (any / bottom / rock / open / deep), fight (0-1: how hard it pulls), rocks (it pulls back into the rocks),
## desc}.
const SPECIES := {
	# --- the sea's breams, basses and reef fish
	"tsipoura": {"name": "Tsipoura", "en": "Gilt-head bream", "sci": "Sparus aurata", "kind": "fish", "rarity": 2, "len": [0.2, 0.6], "kg": [0.15, 3.5],
		"price": 14, "waters": ["sea", "estuary"], "climate": ["temperate", "warm"], "time": "day", "spot": "bottom", "fight": 0.5,
		"desc": "The gilt-head bream: silver, deep-bodied, a band of gold between its eyes. It crushes mussels and crabs with its strong teeth, in the shallows over sand and weed and in the lagoons."},
	"lavraki": {"name": "Lavraki", "en": "European sea bass", "sci": "Dicentrarchus labrax", "kind": "fish", "rarity": 2, "len": [0.25, 0.9], "kg": [0.2, 8.0],
		"price": 15, "waters": ["sea", "estuary"], "climate": ["cold", "temperate", "warm"], "time": "dusk", "spot": "any", "fight": 0.6,
		"desc": "The European sea bass: long, silver, a dark spot on its gill cover. A hunter of the surf and the river mouths, best at dusk and in rough water."},
	"barbouni": {"name": "Barbouni", "en": "Red mullet", "sci": "Mullus barbatus", "kind": "fish", "rarity": 1, "len": [0.12, 0.3], "kg": [0.03, 0.4],
		"price": 18, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "bottom", "fight": 0.2,
		"desc": "The red mullet: rose-red, two long barbels under its chin that it feels the sand with for worms. Small and much prized - fried whole."},
	"synagrida": {"name": "Synagrida", "en": "Common dentex", "sci": "Dentex dentex", "kind": "fish", "rarity": 3, "len": [0.3, 1.0], "kg": [0.5, 12.0],
		"price": 20, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "rock", "fight": 0.75,
		"desc": "The common dentex: a big bream with dog-like teeth, silver-pink with blue spots when young. A predator of the rocky drop-offs; it fights hard."},
	"fagri": {"name": "Fagri", "en": "Red porgy", "sci": "Pagrus pagrus", "kind": "fish", "rarity": 2, "len": [0.25, 0.75], "kg": [0.3, 7.0],
		"price": 17, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "bottom", "fight": 0.55,
		"desc": "The red porgy: pink-silver with small blue spots on its back. It feeds on the bottom over rock and gravel."},
	"sargos": {"name": "Sargos", "en": "White seabream", "sci": "Diplodus sargus", "kind": "fish", "rarity": 1, "len": [0.15, 0.45], "kg": [0.1, 1.9],
		"price": 12, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "rock", "fight": 0.45,
		"desc": "The white seabream: silver with dark upright bands and a black spot before its tail. Common along every rocky shore and breakwater."},
	"melanouri": {"name": "Melanouri", "en": "Saddled bream", "sci": "Oblada melanura", "kind": "fish", "rarity": 1, "len": [0.15, 0.34], "kg": [0.1, 0.6],
		"price": 9, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "dusk", "spot": "rock", "fight": 0.35,
		"desc": "The saddled bream: silver, a black saddle ringed in white before its tail. Shoals of them swim in mid-water off the rocks."},
	"skaros": {"name": "Skaros", "en": "Mediterranean parrotfish", "sci": "Sparisoma cretense", "kind": "fish", "rarity": 2, "len": [0.15, 0.5], "kg": [0.1, 1.5],
		"price": 13, "waters": ["sea"], "climate": ["warm"], "time": "day", "spot": "rock", "fight": 0.35,
		"desc": "The Mediterranean parrotfish: red and grey with a yellow saddle (the females), its teeth fused into a beak for grazing the algae off the rocks. Prized in Crete."},
	"rofos": {"name": "Rofos", "en": "Dusky grouper", "sci": "Epinephelus marginatus", "kind": "fish", "rarity": 4, "len": [0.4, 1.4], "kg": [1.5, 45.0],
		"price": 22, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "dusk", "spot": "rock", "fight": 0.85, "rocks": true,
		"desc": "The dusky grouper: a great dark-brown fish blotched in pale yellow, a wide mouth. It lives in a cave in the rocks for years - and, hooked, dives back into it."},
	"sfyrida": {"name": "Sfyrida", "en": "White grouper", "sci": "Epinephelus aeneus", "kind": "fish", "rarity": 4, "len": [0.4, 1.1], "kg": [1.0, 25.0],
		"price": 20, "waters": ["sea"], "climate": ["warm"], "time": "day", "spot": "bottom", "fight": 0.75, "rocks": true,
		"desc": "The white grouper: grey-brown, pale diagonal lines across its cheeks. Over sand and mud near rocks, in warm water."},
	"skorpios": {"name": "Skorpios", "en": "Red scorpionfish", "sci": "Scorpaena scrofa", "kind": "fish", "rarity": 2, "len": [0.15, 0.5], "kg": [0.15, 3.0],
		"price": 16, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "rock", "fight": 0.3,
		"desc": "The red scorpionfish: mottled red, flaps of skin on its head, venomous spines along its back. It waits among the rocks for what swims past - the heart of a kakavia."},
	# --- the shoals
	"sardella": {"name": "Sardella", "en": "European pilchard (sardine)", "sci": "Sardina pilchardus", "kind": "fish", "rarity": 1, "len": [0.1, 0.22], "kg": [0.01, 0.1],
		"price": 6, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "open", "fight": 0.1,
		"desc": "The sardine: a small silver shoaling fish, blue-green on its back, a row of dark spots along its flank."},
	"gavros": {"name": "Gavros", "en": "European anchovy", "sci": "Engraulis encrasicolus", "kind": "fish", "rarity": 1, "len": [0.08, 0.18], "kg": [0.005, 0.04],
		"price": 7, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "open", "fight": 0.05,
		"desc": "The anchovy: slender, a silver stripe along its side, a long snout over a wide mouth. In great shoals - salted, marinated, fried."},
	"kolios": {"name": "Kolios", "en": "Atlantic chub mackerel", "sci": "Scomber colias", "kind": "fish", "rarity": 1, "len": [0.15, 0.4], "kg": [0.05, 0.8],
		"price": 6, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "open", "fight": 0.4,
		"desc": "The chub mackerel: wavy dark bars on a green-blue back, a spotted silver belly. Shoals of them chase the small fish in summer."},
	"skoumbri": {"name": "Skoumbri", "en": "Atlantic mackerel", "sci": "Scomber scombrus", "kind": "fish", "rarity": 2, "len": [0.2, 0.45], "kg": [0.1, 1.2],
		"price": 7, "waters": ["sea"], "climate": ["cold", "temperate"], "time": "day", "spot": "open", "fight": 0.45,
		"desc": "The Atlantic mackerel: bold dark bars over a green-blue back, a plain silver belly. A fast swimmer of the cooler open water."},
	"palamida": {"name": "Palamida", "en": "Atlantic bonito", "sci": "Sarda sarda", "kind": "fish", "rarity": 3, "len": [0.35, 0.8], "kg": [0.6, 7.0],
		"price": 9, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "dusk", "spot": "open", "fight": 0.7,
		"desc": "The Atlantic bonito: a small tuna, dark slanting stripes along its back. It passes the straits in autumn shoals."},
	"tonnos": {"name": "Tonnos", "en": "Atlantic bluefin tuna", "sci": "Thunnus thynnus", "kind": "fish", "rarity": 5, "len": [1.0, 3.0], "kg": [30.0, 400.0],
		"price": 12, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "deep", "fight": 1.0,
		"desc": "The Atlantic bluefin tuna: a torpedo of muscle, deep blue above and silver below, yellow finlets along its tail. The hardest and the most valuable fish of the open sea - an hour's fight."},
	"xifias": {"name": "Xifias", "en": "Swordfish", "sci": "Xiphias gladius", "kind": "fish", "rarity": 5, "len": [1.2, 3.5], "kg": [25.0, 250.0],
		"price": 14, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "deep", "fight": 0.95,
		"desc": "The swordfish: a long flat sword of a bill, a tall sickle-shaped dorsal fin, bronze-dark above. It rises from the deep at night to feed."},
	"kefalos": {"name": "Kefalos", "en": "Flathead grey mullet", "sci": "Mugil cephalus", "kind": "fish", "rarity": 1, "len": [0.25, 0.7], "kg": [0.2, 4.0],
		"price": 8, "waters": ["sea", "estuary", "canal", "river"], "climate": ["temperate", "warm"], "time": "day", "spot": "any", "fight": 0.45,
		"desc": "The flathead grey mullet: grey-silver with dark stripes along its sides, a broad flat head. It grazes in the harbours and swims up the rivers - its roe is the avgotaracho."},
	"glossa": {"name": "Glossa", "en": "Common sole", "sci": "Solea solea", "kind": "fish", "rarity": 2, "len": [0.15, 0.45], "kg": [0.05, 1.2],
		"price": 22, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.2,
		"desc": "The common sole: a flatfish, both eyes on its brown upper side, lying buried in the sand by day."},
	"mourmoura": {"name": "Mourmoura", "en": "Striped seabream", "sci": "Lithognathus mormyrus", "kind": "fish", "rarity": 1, "len": [0.15, 0.4], "kg": [0.1, 1.0],
		"price": 10, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "bottom", "fight": 0.35,
		"desc": "The striped seabream: silver with thin dark upright stripes, a long snout. It roots in the sand of the shallow beaches."},
	"smarida": {"name": "Smarida", "en": "Picarel", "sci": "Spicara smaris", "kind": "fish", "rarity": 1, "len": [0.1, 0.2], "kg": [0.01, 0.08],
		"price": 5, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "open", "fight": 0.1,
		"desc": "The picarel: a small slender fish, grey-blue, a dark blotch on its side. Fried by the plateful in the tavernas."},
	"gopa": {"name": "Gopa", "en": "Bogue", "sci": "Boops boops", "kind": "fish", "rarity": 1, "len": [0.12, 0.3], "kg": [0.03, 0.35],
		"price": 4, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "any", "fight": 0.15,
		"desc": "The bogue: a slim yellow-grey bream with big eyes and three or four golden lines along its flank. Everywhere, in shoals - the first fish of every child's line."},
	"lithrini": {"name": "Lithrini", "en": "Common pandora", "sci": "Pagellus erythrinus", "kind": "fish", "rarity": 2, "len": [0.15, 0.45], "kg": [0.1, 1.8],
		"price": 14, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "bottom", "fight": 0.35,
		"desc": "The common pandora: pink-red, small blue spots on its upper flanks. Over gravel and sand, near the rocks."},
	"drakaina": {"name": "Drakaina", "en": "Greater weever", "sci": "Trachinus draco", "kind": "fish", "rarity": 2, "len": [0.15, 0.4], "kg": [0.05, 0.5],
		"price": 11, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.3,
		"desc": "The greater weever: long, yellow-brown with blue slanting lines, eyes on top of its head. It hides in the sand - its black first dorsal spines are venomous."},
	"chelli": {"name": "Chelli", "en": "European eel", "sci": "Anguilla anguilla", "kind": "eel", "rarity": 2, "len": [0.4, 1.0], "kg": [0.2, 2.5],
		"price": 16, "waters": ["estuary", "river", "lake", "canal"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.55,
		"desc": "The European eel: long and slippery, olive-brown above, yellow below. Born in the far ocean, it swims up the rivers and lives for years in the lakes and lagoons."},
	# --- the fresh waters
	"pestrofa": {"name": "Pestrofa", "en": "Brown trout", "sci": "Salmo trutta", "kind": "fish", "rarity": 3, "len": [0.2, 0.6], "kg": [0.1, 3.0],
		"price": 16, "waters": ["river", "lake"], "climate": ["cold", "temperate"], "time": "dusk", "spot": "any", "fight": 0.6,
		"desc": "The brown trout: bronze-olive, black and red spots ringed in pale. It lives in the cold, clear rivers of the mountains."},
	"kyprinos": {"name": "Kyprinos", "en": "Common carp", "sci": "Cyprinus carpio", "kind": "fish", "rarity": 1, "len": [0.3, 0.9], "kg": [0.5, 15.0],
		"price": 6, "waters": ["lake", "river", "canal"], "climate": ["temperate", "warm"], "time": "any", "spot": "bottom", "fight": 0.65,
		"desc": "The common carp (the grivadi): golden-bronze, large scales, two pairs of barbels at its mouth. In the lakes and slow rivers, rooting in the mud."},
	"gourna": {"name": "Gourna", "en": "Tench", "sci": "Tinca tinca", "kind": "fish", "rarity": 2, "len": [0.2, 0.5], "kg": [0.2, 2.5],
		"price": 7, "waters": ["lake", "canal"], "climate": ["cold", "temperate"], "time": "dusk", "spot": "bottom", "fight": 0.4,
		"desc": "The tench: thick, olive-green, tiny scales under slime, small red eyes. In the weedy lakes and still waters."},
	"tsima": {"name": "Tsima", "en": "Prespa barbel", "sci": "Barbus prespensis", "kind": "fish", "rarity": 2, "len": [0.15, 0.4], "kg": [0.1, 1.2],
		"price": 8, "waters": ["lake", "river"], "climate": ["cold", "temperate"], "time": "any", "spot": "bottom", "fight": 0.4,
		"desc": "The Prespa barbel: a brown barbel speckled dark, four barbels at its mouth - native to lake Prespa and its streams."},
	"glanidi": {"name": "Glanidi", "en": "Aristotle's catfish", "sci": "Silurus aristotelis", "kind": "fish", "rarity": 3, "len": [0.3, 1.0], "kg": [0.3, 8.0],
		"price": 9, "waters": ["lake", "river"], "climate": ["temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.7,
		"desc": "Aristotle's catfish: dark mottled, scaleless, a broad flat head with long barbels. Found nowhere but the Acheloos and its lakes - Aristotle wrote of the male guarding its eggs."},
	# --- the sharks
	"skylopsaro": {"name": "Skylopsaro", "en": "Small-spotted catshark", "sci": "Scyliorhinus canicula", "kind": "shark", "rarity": 2, "len": [0.35, 0.8], "kg": [0.3, 2.2],
		"price": 6, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.4,
		"desc": "The small-spotted catshark: a small slender shark, sandy, covered in dark spots, cat-like eyes. It hunts on the bottom by night."},
	"galeos": {"name": "Galeos", "en": "Common smooth-hound", "sci": "Mustelus mustelus", "kind": "shark", "rarity": 3, "len": [0.6, 1.5], "kg": [1.5, 20.0],
		"price": 8, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "bottom", "fight": 0.6,
		"desc": "The common smooth-hound: a slim grey shark with flat crushing teeth, for the crabs and shellfish of the sandy bottom. The galeos of the fish shops."},
	"galazios_karcharias": {"name": "Galazios karcharias", "en": "Blue shark", "sci": "Prionace glauca", "kind": "shark", "rarity": 4, "len": [1.5, 3.2], "kg": [15.0, 150.0],
		"price": 5, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "deep", "fight": 0.8, "big": true,
		"desc": "The blue shark: long and slender, a vivid indigo-blue back over a white belly, long sickle pectoral fins, a pointed snout. It roams the open sea."},
	"karcharias": {"name": "Karcharias", "en": "Great white shark", "sci": "Carcharodon carcharias", "kind": "shark", "rarity": 5, "len": [3.0, 5.5], "kg": [400.0, 1500.0],
		"price": 3, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "deep", "fight": 1.0, "big": true, "rare_x": 0.25,
		"desc": "The great white shark: a massive torpedo, slate-grey above and white below - the line between them sharp - a conical snout, black eyes, rows of serrated triangular teeth. It still swims in the Mediterranean, rarely. The rarest, hardest catch there is."},
	"isouros": {"name": "Isouros", "en": "Shortfin mako", "sci": "Isurus oxyrinchus", "kind": "shark", "rarity": 5, "len": [1.8, 3.2], "kg": [60.0, 350.0],
		"price": 5, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "deep", "fight": 0.95, "big": true,
		"desc": "The shortfin mako: the fastest shark, metallic blue above and white below, a pointed snout, long thin teeth always showing. Hooked, it leaps clear of the water."},
	"alepou": {"name": "Alepou", "en": "Common thresher shark", "sci": "Alopias vulpinus", "kind": "shark", "rarity": 4, "len": [2.5, 5.0], "kg": [50.0, 300.0],
		"price": 4, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "day", "spot": "deep", "fight": 0.85, "big": true,
		"desc": "The common thresher shark (the sea fox): the upper lobe of its tail as long as its body, whipped to stun the shoals it hunts. Purple-grey above, white below."},
	"rina": {"name": "Rina", "en": "Angelshark", "sci": "Squatina squatina", "kind": "shark", "rarity": 4, "len": [0.8, 1.8], "kg": [5.0, 60.0],
		"price": 6, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "bottom", "fight": 0.6,
		"desc": "The angelshark: flattened like a ray, wide wing-like pectoral fins, sandy-grey and speckled. It lies buried in the sand waiting - now critically endangered."},
	"kentroni": {"name": "Kentroni", "en": "Spiny dogfish", "sci": "Squalus acanthias", "kind": "shark", "rarity": 2, "len": [0.6, 1.1], "kg": [1.0, 7.0],
		"price": 6, "waters": ["sea"], "climate": ["cold", "temperate"], "time": "any", "spot": "deep", "fight": 0.5,
		"desc": "The spiny dogfish: slim, slate-grey with small white spots, a sharp spine before each of its two dorsal fins, no anal fin. In packs, in cool water."},
	"exavrangchos": {"name": "Exavrangchos", "en": "Bluntnose sixgill shark", "sci": "Hexanchus griseus", "kind": "shark", "rarity": 5, "len": [2.5, 4.8], "kg": [150.0, 550.0],
		"price": 3, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "deep", "fight": 0.9, "big": true,
		"desc": "The bluntnose sixgill shark: six gill slits where other sharks have five, a single dorsal fin far back, green glowing eyes, brown-grey. An ancient shark of the deep that rises to the shallows at night."},
	# --- the morays and the conger
	"smerna": {"name": "Smerna", "en": "Mediterranean moray", "sci": "Muraena helena", "kind": "eel", "rarity": 3, "len": [0.5, 1.3], "kg": [0.5, 8.0],
		"price": 9, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "dusk", "spot": "rock", "fight": 0.8, "rocks": true,
		"desc": "The Mediterranean moray: dark brown mottled with yellow, no pectoral fins, a fin running all along its back, an open mouth of sharp teeth. It lives in a crack in the rocks and pulls back into it with all its strength."},
	"mavrosmerna": {"name": "Mavrosmerna", "en": "Brown moray", "sci": "Gymnothorax unicolor", "kind": "eel", "rarity": 3, "len": [0.5, 1.0], "kg": [0.5, 5.0],
		"price": 8, "waters": ["sea"], "climate": ["warm"], "time": "dusk", "spot": "rock", "fight": 0.75, "rocks": true,
		"desc": "The brown moray: plain chocolate-brown, a dark edge to its long fin, the same toothy gape. Among the rocks and the harbour moles."},
	"mougri": {"name": "Mougri", "en": "European conger", "sci": "Conger conger", "kind": "eel", "rarity": 3, "len": [0.6, 2.2], "kg": [1.0, 40.0],
		"price": 7, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "rock", "fight": 0.85, "rocks": true,
		"desc": "The European conger: the great grey eel of the rocky coasts and the wrecks, pectoral fins and a black-edged fin along its back, a big jaw. Hooked, it wraps itself round the rocks."},
	# --- the octopuses, the cuttlefish, the squid
	"chtapodi": {"name": "Chtapodi", "en": "Common octopus", "sci": "Octopus vulgaris", "kind": "cephalopod", "rarity": 2, "len": [0.4, 1.2], "kg": [0.3, 6.0],
		"price": 16, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "rock", "fight": 0.55, "rocks": true,
		"desc": "The common octopus: eight arms with two rows of suckers each, a soft mantle, skin that changes colour and texture in a moment - mottled red-brown. It takes the bait and clings to the rocks. Dried in the sun by the tavernas."},
	"moschoctapodo": {"name": "Moschoctapodo", "en": "Musky octopus", "sci": "Eledone moschata", "kind": "cephalopod", "rarity": 2, "len": [0.2, 0.4], "kg": [0.1, 0.6],
		"price": 10, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "bottom", "fight": 0.3,
		"desc": "The musky octopus: smaller, grey-brown with dark blotches, a single row of suckers on each arm, and a smell of musk. On the muddy and sandy bottoms."},
	"sepia": {"name": "Sepia", "en": "Common cuttlefish", "sci": "Sepia officinalis", "kind": "cephalopod", "rarity": 2, "len": [0.2, 0.5], "kg": [0.2, 2.0],
		"price": 13, "waters": ["sea", "estuary"], "climate": ["temperate", "warm"], "time": "dusk", "spot": "bottom", "fight": 0.3,
		"desc": "The common cuttlefish: a broad flat mantle fringed with a fin all round, zebra-striped and shimmering, eight short arms and two tentacles. Cooked in its own ink."},
	"kalamari": {"name": "Kalamari", "en": "European squid", "sci": "Loligo vulgaris", "kind": "cephalopod", "rarity": 2, "len": [0.2, 0.6], "kg": [0.1, 1.5],
		"price": 15, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "open", "fight": 0.35, "lamp": true,
		"desc": "The European squid: a long mantle with two side fins forming a diamond at its end, eight arms and two long tentacles, translucent pink skin spotted red-brown. Caught at night under a lamp from the quays."},
	"thrapsalo": {"name": "Thrapsalo", "en": "Broadtail shortfin squid", "sci": "Illex coindetii", "kind": "cephalopod", "rarity": 2, "len": [0.15, 0.4], "kg": [0.05, 0.45],
		"price": 9, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "night", "spot": "open", "fight": 0.3, "lamp": true,
		"desc": "The broadtail shortfin squid: a slimmer squid with short fins at the end of its mantle, red-brown spots on pale skin. It rises at night towards the light."},
	# --- the crabs and lobsters
	"kavouras": {"name": "Kavouras", "en": "Mediterranean green crab", "sci": "Carcinus aestuarii", "kind": "crustacean", "rarity": 1, "len": [0.04, 0.08], "kg": [0.03, 0.15],
		"price": 10, "waters": ["sea", "estuary", "canal"], "climate": ["temperate", "warm"], "time": "any", "spot": "bottom", "fight": 0.1,
		"desc": "The Mediterranean green crab: a dark green carapace with five teeth on each side behind its eyes. In the lagoons, the harbours and the shallows. (Its size: the carapace's width.)"},
	"galazios_kavouras": {"name": "Galazios kavouras", "en": "Atlantic blue crab", "sci": "Callinectes sapidus", "kind": "crustacean", "rarity": 2, "len": [0.1, 0.23], "kg": [0.1, 0.5],
		"price": 12, "waters": ["sea", "estuary", "river"], "climate": ["temperate", "warm"], "time": "any", "spot": "bottom", "fight": 0.2,
		"desc": "The Atlantic blue crab: an olive carapace drawn out into a long spine at each side, sky-blue claws tipped red, paddle-shaped hind legs. Come from across the ocean, now common in the Greek lagoons and river mouths. (Its size: the carapace's width.)"},
	"kavouromana": {"name": "Kavouromana", "en": "Spiny spider crab", "sci": "Maja squinado", "kind": "crustacean", "rarity": 3, "len": [0.1, 0.22], "kg": [0.3, 2.5],
		"price": 14, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "rock", "fight": 0.2,
		"desc": "The spiny spider crab: a pear-shaped spiny reddish carapace, long legs, small claws. It masks itself with weed among the rocks. (Its size: the carapace's length.)"},
	"petrokavouras": {"name": "Petrokavouras", "en": "Marbled rock crab", "sci": "Pachygrapsus marmoratus", "kind": "crustacean", "rarity": 1, "len": [0.02, 0.045], "kg": [0.01, 0.05],
		"price": 5, "waters": ["sea"], "climate": ["temperate", "warm"], "time": "any", "spot": "rock", "fight": 0.05,
		"desc": "The marbled rock crab: a square dark carapace marbled with pale lines, quick on the splash zone of every rocky shore. (Its size: the carapace's width.)"},
	"astakos": {"name": "Astakos", "en": "European lobster", "sci": "Homarus gammarus", "kind": "crustacean", "rarity": 4, "len": [0.25, 0.6], "kg": [0.4, 5.0],
		"price": 40, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "rock", "fight": 0.4, "rocks": true,
		"desc": "The European lobster: dark blue spotted with yellow-white, two great unequal claws - one for crushing, one for cutting. In the rocky crevices; astakomakaronada."},
	"karavida": {"name": "Karavida", "en": "Norway lobster", "sci": "Nephrops norvegicus", "kind": "crustacean", "rarity": 3, "len": [0.1, 0.24], "kg": [0.03, 0.3],
		"price": 36, "waters": ["sea"], "climate": ["cold", "temperate", "warm"], "time": "night", "spot": "deep", "fight": 0.15,
		"desc": "The Norway lobster (langoustine): slender, pale orange-pink, long narrow ridged claws. It digs its burrows in the mud of the deep."},
}


# --- the data -----------------------------------------------------------------------------------------------------

static func ids() -> Array:
	return SPECIES.keys()


static func is_catch(id: String) -> bool:
	return id.begins_with(PREFIX) and SPECIES.has(id.trim_prefix(PREFIX))


static func item_of(sp: String) -> String:
	return PREFIX + sp


static func species_of(item: String) -> String:
	return item.trim_prefix(PREFIX)


## A catch's sale value (dr): its price a kilo at its middle weight (the geometric mean of its range).
static func value_of(sp: String) -> int:
	var s: Dictionary = SPECIES.get(sp, {})
	if s.is_empty():
		return 0
	var kg := sqrt(float(s["kg"][0]) * float(s["kg"][1]))
	return maxi(3, roundi(float(s["price"]) * kg))


static func rarity_word(sp: String) -> String:
	return str(RARITY[int(SPECIES[sp]["rarity"])][0])


## Items' entry for a catch or the rod ({} for anything else).
static func info(id: String) -> Dictionary:
	if id == ROD:
		return {"name": "Fishing Rod", "kind": "kit", "value": ROD_PRICE / 3, "price": ROD_PRICE,
			"desc": "A three-metre rod of carbon fibre and cork, its reel loaded with line, a float and a hook. Stand at the water's edge - a shore, a quay, a pier, a ship's deck - aim at the water and click to cast."}
	if not is_catch(id):
		return {}
	var sp := species_of(id)
	var s: Dictionary = SPECIES[sp]
	return {"name": str(s["name"]), "kind": "cargo", "value": value_of(sp),
		"desc": "%s (%s). %s" % [str(s["en"]), str(s["sci"]), str(s["desc"])]}


static func is_item(id: String) -> bool:
	return id == ROD or is_catch(id)


# --- where it bites -----------------------------------------------------------------------------------------------

## The climate at planet-local unit direction `d` (by its latitude): cold / temperate / warm.
static func climate_at(d: Vector3) -> String:
	var lat := absf(d.y)
	return "warm" if lat < 0.38 else ("cold" if lat > 0.72 else "temperate")


## How well species `sp` bites in water `w` {kind, depth, shore (m to dry land), climate, night, dusk, lamp}: a weight
## (0: never there).
static func weight_in(sp: String, w: Dictionary) -> float:
	var s: Dictionary = SPECIES[sp]
	if not (s["waters"] as Array).has(str(w.get("kind", "sea"))):
		return 0.0
	if not (s["climate"] as Array).has(str(w.get("climate", "temperate"))):
		return 0.0
	var depth := float(w.get("depth", 3.0))
	var shore := float(w.get("shore", 0.0))
	var k := float(RARITY[int(s["rarity"])][1]) * float(s.get("rare_x", 1.0))
	match str(s["spot"]):
		"deep":
			if depth < DEEP:
				return 0.0   # (the sharks', the tuna's: only off a pier's end, a quay, a deck - deep water)
		"rock":
			if shore > SHORE:
				k *= 0.15    # (among the rocks: by the shore)
		"bottom":
			if depth > 25.0:
				k *= 0.4
		"open":
			if depth < 2.0:
				k *= 0.3
	var night := bool(w.get("night", false))
	var dusk := bool(w.get("dusk", false))
	match str(s["time"]):
		"night":
			k *= 2.5 if night else (1.2 if dusk else 0.3)
		"day":
			k *= 0.35 if night else 1.0
		"dusk":
			k *= 2.0 if dusk else (1.0 if night else 0.7)
	if bool(s.get("lamp", false)) and night:
		k *= 2.0 if bool(w.get("lamp", false)) else 1.0   # (squid rise to a lamp at night)
	return k


## What bites in water `w`: a species id (by weight - better gear and a higher level turn up the rarer ones a little
## more), or "" if nothing lives there.
static func pick(w: Dictionary, rng: RandomNumberGenerator, lvl := 0) -> String:
	var tot := 0.0
	var ws := {}
	for sp in SPECIES:
		var k := weight_in(sp, w)
		if k <= 0.0:
			continue
		k *= 1.0 + 0.04 * lvl * (int(SPECIES[sp]["rarity"]) - 1)
		ws[sp] = k
		tot += k
	if tot <= 0.0:
		return ""
	var r := rng.randf() * tot
	for sp in ws:
		r -= float(ws[sp])
		if r <= 0.0:
			return sp
	return ws.keys().back()


## A caught one's size: [length m, weight kg] - most near the small end, the big ones rare; its weight by its length
## (the cube, between the range's ends) with a little spread.
static func roll_size(sp: String, rng: RandomNumberGenerator) -> Array:
	var s: Dictionary = SPECIES[sp]
	var t := pow(rng.randf(), 1.8)
	var L := lerpf(float(s["len"][0]), float(s["len"][1]), t)
	var kg0 := float(s["kg"][0])
	var kg1 := float(s["kg"][1])
	var c := clampf(pow(t, 3.0) * 0.75 + t * 0.25 + rng.randf_range(-0.04, 0.04), 0.0, 1.0)
	return [snappedf(L, 0.01), snappedf(lerpf(kg0, kg1, c), 0.01 if kg1 < 10.0 else 0.1)]


## The fight for species `sp` of weight `kg` at fishing level `lvl`: {time (s of reeling to land it), pull (how hard
## the surges are, 0-1), zone (the tension band's width, 0-1), snap (s at full tension before the line breaks),
## rocks (it pulls back into the rocks)}.
static func fight_of(sp: String, kg: float, lvl := 0) -> Dictionary:
	var s: Dictionary = SPECIES[sp]
	var f := float(s["fight"])
	var heavy := clampf(log(1.0 + kg) / log(1.0 + 1500.0), 0.0, 1.0)   # (0 a sardine .. 1 a great white)
	return {"time": lerpf(3.0, 26.0, heavy) * lerpf(0.8, 1.25, f),
		"pull": clampf(f * 0.8 + heavy * 0.4, 0.05, 1.0),
		"zone": clampf(0.42 - 0.2 * f - 0.12 * heavy + 0.012 * lvl, 0.1, 0.5),
		"snap": lerpf(1.4, 0.55, heavy) + 0.03 * lvl,
		"rocks": bool(s.get("rocks", false))}


# --- the log and the level (PlayerData's meta "fishing") ----------------------------------------------------------

## A saved fishing record made safe: {"log": {species: {n, len, kg}}, "xp": int} (an older save: empty).
static func clean(d: Variant) -> Dictionary:
	var out := {"log": {}, "xp": 0}
	if not d is Dictionary:
		return out
	out["xp"] = maxi(0, int((d as Dictionary).get("xp", 0)))
	var lg = (d as Dictionary).get("log", {})
	if lg is Dictionary:
		for sp in lg:
			if SPECIES.has(str(sp)) and lg[sp] is Dictionary:
				out["log"][str(sp)] = {"n": maxi(1, int(lg[sp].get("n", 1))), "len": float(lg[sp].get("len", 0.0)), "kg": float(lg[sp].get("kg", 0.0))}
	return out


static func record_of(data: Object) -> Dictionary:
	if data == null:
		return clean(null)
	if not data.has_meta("fishing"):
		data.set_meta("fishing", clean(null))
	return data.get_meta("fishing")


static func level_of(xp: int) -> int:
	return mini(MAX_LEVEL, int(floor(sqrt(xp / 8.0))))


static func level(data: Object) -> int:
	return level_of(int(record_of(data)["xp"]))


## A catch noted: the log (how many, the biggest), the experience. {new (first of its kind), best (its biggest yet),
## level_up}.
static func note_catch(data: Object, sp: String, L: float, kg: float) -> Dictionary:
	var rec := record_of(data)
	var lg: Dictionary = rec["log"]
	var first := not lg.has(sp)
	var e: Dictionary = lg.get(sp, {"n": 0, "len": 0.0, "kg": 0.0})
	var best := kg > float(e["kg"])
	e["n"] = int(e["n"]) + 1
	if best:
		e["len"] = L
		e["kg"] = kg
	lg[sp] = e
	var before := level_of(int(rec["xp"]))
	rec["xp"] = int(rec["xp"]) + int(SPECIES[sp]["rarity"]) * int(SPECIES[sp]["rarity"]) + (5 if first else 0)
	data.set_meta("fishing", rec)
	return {"new": first, "best": best and not first, "level_up": level_of(int(rec["xp"])) > before}


# --- words --------------------------------------------------------------------------------------------------------

static func size_text(sp: String, L: float, kg: float) -> String:
	var ls := ("%.2f m" % L) if L >= 1.0 else ("%d cm" % roundi(L * 100.0))
	var ks := ("%d kg" % roundi(kg)) if kg >= 100.0 else (("%.1f kg" % kg) if kg >= 1.0 else ("%d g" % roundi(kg * 1000.0)))
	return "%s  ·  %s" % [ls, ks] if sp != "" else ""


## The encyclopedia's "Fishing log" category: every species, the ones caught with what's known of them (how many,
## the biggest), the rest as "? ? ?".
static func encyclopedia(tree: SceneTree) -> Dictionary:
	var data: Object = CosmosGame.data if tree != null and is_instance_valid(CosmosGame.data) else null
	var rec := record_of(data)
	var lg: Dictionary = rec["log"]
	var entries: Array = []
	for sp in SPECIES:
		var s: Dictionary = SPECIES[sp]
		if not lg.has(sp):
			continue
		var e: Dictionary = lg[sp]
		var where: Array = []
		for w in s["waters"]:
			where.append({"sea": "the sea", "estuary": "river mouths", "river": "rivers", "lake": "lakes", "canal": "town canals"}[w])
		entries.append({"id": "fish:" + sp, "title": str(s["name"]), "kind": "lore", "unlocked": true,
			"text": "[b]%s[/b] - [i]%s[/i]\n\n%s\n\n[b]Caught[/b] %d   [b]Biggest[/b] %s\n[b]Rarity[/b] %s   [b]Found in[/b] %s\n[b]Sells for[/b] %d drachmas" % [
				str(s["en"]), str(s["sci"]), str(s["desc"]), int(e["n"]), size_text(sp, float(e["len"]), float(e["kg"])),
				rarity_word(sp), ", ".join(where), value_of(sp)]})
	return {"title": "Fishing Log", "hint": "Nothing caught yet: buy a fishing rod from a town's market traders and cast from the water's edge. (Fishing level %d, %d of %d species.)" % [level_of(int(rec["xp"])), lg.size(), SPECIES.size()],
		"entries": entries}


# --- the market traders -------------------------------------------------------------------------------------------

## A town's market trader's choices: a rod for sale, your catch bought. `say`: Callable(words) - his answer.
static func trader_choices(cosmos: Node, say: Callable) -> Array:
	var data: Object = CosmosGame.data
	var out: Array = []
	if data == null:
		return out
	if data.count(ROD) <= 0:
		out.append(["Buy a fishing rod (%d dr)" % ROD_PRICE, func():
			if not data.spend(ROD_PRICE):
				say.call("That's %d drachmas. Come back with them." % ROD_PRICE)
				return
			data.add_item(ROD, 1)
			say.call("Carbon and cork - it'll take a fish or two. Mind the line on the rocks.")])
	var total := 0
	for id in data.items:
		if is_catch(str(id)):
			total += value_of(species_of(str(id))) * int(data.items[id])
	if total > 0:
		out.append(["Sell your catch (%d dr)" % total, func():
			var n := 0
			for id in data.items.keys():
				if is_catch(str(id)):
					n += int(data.items[id])
					data.remove_item(str(id), int(data.items[id]))
			data.add_credits(total)
			GameLog.post("Sold %d of your catch for %d dr" % [n, total], "loot")
			say.call("Fresh from the water - good. %d drachmas." % total)])
	var rm: Array = load("res://scripts/world/life/sea_wrecks.gd").rumour(cosmos, say)   # (where the nets snag on an old wreck)
	if not rm.is_empty():
		out.append(rm)
	return out


# --- the icon -----------------------------------------------------------------------------------------------------

## Its inventory icon: the species' silhouette in its colours (FishLook's), or the rod.
static func draw_icon(ci: CanvasItem, id: String, rect: Rect2, dim := false) -> void:
	var c := rect.get_center()
	var s := minf(rect.size.x, rect.size.y) / 2.0
	var a := 0.35 if dim else 1.0
	if id == ROD:
		ci.draw_line(c + Vector2(-0.75, 0.75) * s, c + Vector2(0.8, -0.8) * s, Color(0.2, 0.2, 0.24, a), s * 0.07, true)
		ci.draw_line(c + Vector2(-0.75, 0.75) * s, c + Vector2(-0.35, 0.35) * s, Color(0.78, 0.6, 0.4, a), s * 0.13, true)
		ci.draw_circle(c + Vector2(-0.38, 0.52) * s, s * 0.15, Color(0.55, 0.56, 0.6, a))
		ci.draw_line(c + Vector2(0.8, -0.8) * s, c + Vector2(0.55, 0.55) * s, Color(0.9, 0.9, 0.9, 0.7 * a), 1.0, true)
		ci.draw_circle(c + Vector2(0.55, 0.6) * s, s * 0.08, Color(0.9, 0.2, 0.15, a))
		return
	var sp := species_of(id)
	var L: Dictionary = load("res://scripts/world/looks/fish_look.gd").look_of(sp)
	var back: Color = L.get("back", Color(0.5, 0.55, 0.6))
	var belly: Color = L.get("belly", Color(0.85, 0.85, 0.85))
	back.a = a
	belly.a = a
	match str(SPECIES.get(sp, {}).get("kind", "fish")):
		"crustacean":
			ci.draw_circle(c + Vector2(0, 0.1) * s, s * 0.42, back)
			for sd in [-1.0, 1.0]:
				for i in 4:
					var p := c + Vector2(sd * 0.36, 0.0 + i * 0.13) * s
					ci.draw_line(p, p + Vector2(sd * 0.42, 0.12 + i * 0.05) * s, back, s * 0.06, true)
				ci.draw_line(c + Vector2(sd * 0.25, -0.2) * s, c + Vector2(sd * 0.5, -0.62) * s, back, s * 0.09, true)
				ci.draw_circle(c + Vector2(sd * 0.52, -0.68) * s, s * 0.15, back)
		"cephalopod":
			ci.draw_circle(c + Vector2(0, -0.4) * s, s * 0.34, back)
			for i in 8:
				var x := -0.42 + i * 0.12
				ci.draw_line(c + Vector2(x * 0.5, -0.15) * s, c + Vector2(x * 1.6, 0.75 + 0.12 * sin(i * 1.7)) * s, back, s * 0.07, true)
		_:
			var long := 2.2 if str(SPECIES.get(sp, {}).get("kind", "")) == "eel" else 1.0
			var pts := PackedVector2Array()
			for i in 17:
				var t := float(i) / 16.0
				var x := lerpf(-0.75, 0.55, t)
				pts.append(c + Vector2(x, -sin(PI * pow(t, 0.7)) * 0.32 / long) * s)
			for i in 17:
				var t := 1.0 - float(i) / 16.0
				var x := lerpf(-0.75, 0.55, t)
				pts.append(c + Vector2(x, sin(PI * pow(t, 0.7)) * 0.26 / long) * s)
			ci.draw_colored_polygon(pts, back)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.5, 0) * s, c + Vector2(0.85, -0.3) * s, c + Vector2(0.85, 0.3) * s]), back)
			ci.draw_line(c + Vector2(-0.6, 0.05) * s, c + Vector2(0.45, 0.05) * s, belly, s * 0.08, true)
			ci.draw_circle(c + Vector2(-0.55, -0.06) * s, s * 0.05, Color(0.05, 0.05, 0.05, a))
