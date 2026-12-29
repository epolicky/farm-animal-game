class_name Breeds
## Breed catalogue and genetics. A bird is described by a "dna" dictionary
## made only of JSON-friendly values so it can be saved directly.

enum { SOLID, BARRED, LACED, MOTTLED, PENCILED, DUCKWING, DOTTED }

const GENES := ["size", "lay", "quality", "hardy", "charm"]
const GENE_NAMES := {"size": "Size", "lay": "Laying", "quality": "Egg quality", "hardy": "Hardiness", "charm": "Charm"}

const YELLOW := "#e0a83a"
const SLATE := "#6d7a86"
const DARK := "#3a3a3a"
const PINK := "#d9a58c"

const BROWN_EGG := "#b87a50"
const TINTED_EGG := "#ead6b8"
const WHITE_EGG := "#f7f4ec"
const BLUE_EGG := "#9fcfd0"
const GREEN_EGG := "#a9bd8b"
const DUCK_EGG := "#dfe6d8"
const TURKEY_EGG := "#ead9bd"
const GUINEA_EGG := "#cfae88"
const EGG_NAMES := {BROWN_EGG: "Brown", TINTED_EGG: "Cream", WHITE_EGG: "White", BLUE_EGG: "Blue", GREEN_EGG: "Green", DUCK_EGG: "Duck", TURKEY_EGG: "Turkey", GUINEA_EGG: "Guinea"}
const EGG_PRICES := {BROWN_EGG: 5.0, TINTED_EGG: 5.0, WHITE_EGG: 4.0, BLUE_EGG: 9.0, GREEN_EGG: 8.0, DUCK_EGG: 7.0, TURKEY_EGG: 10.0, GUINEA_EGG: 6.0}

## [adult female, adult male, baby, young female, young male]
const WORDS := {
	"chicken": ["Hen", "Rooster", "Chick", "Pullet", "Cockerel"],
	"duck": ["Duck hen", "Drake", "Duckling", "Young duck", "Young drake"],
	"guinea": ["Guinea hen", "Guinea cock", "Keet", "Young guinea hen", "Young guinea cock"],
	"turkey": ["Turkey hen", "Tom", "Poult", "Jenny", "Jake"],
}
const SPECIES_NAMES := {"chicken": "Chickens", "duck": "Ducks", "guinea": "Guineas", "turkey": "Turkeys"}

## v = varieties: [name, pattern, base, second, hackle, tail]
## hen/roo = weight in pounds. eggs = eggs per year.
const LIST := {
	"ameraucana": {"name": "Ameraucana", "price": 95, "hen": 5.5, "roo": 6.5, "eggs": 200, "egg": BLUE_EGG, "comb": "pea", "shank": SLATE, "muff": true,
		"about": "Bearded and muffed, developed in the 1970s. Lays blue eggs.",
		"v": [["Black", SOLID, "#1d2024", "#1d2024", "#1a2a2a", "#141a1c"], ["Blue", LACED, "#79838f", "#4b5460", "#4d5663", "#5c6672"], ["Wheaten", SOLID, "#dfb98a", "#c99762", "#b8652c", "#2b2622"], ["White", SOLID, "#f3f0e8", "#e5e0d5", "#f5f2ea", "#f3f0e8"]]},
	"american_game": {"name": "American Game", "price": 110, "hen": 4.5, "roo": 6.0, "eggs": 110, "egg": TINTED_EGG, "comb": "single", "shank": SLATE, "slim": true,
		"about": "Lean, alert and athletic. A superb forager.",
		"v": [["Black Breasted Red", DUCKWING, "#8a4a22", "#1c1a1a", "#d07a26", "#172320"], ["Brown Red", DUCKWING, "#2c2422", "#1c1a1a", "#c98a3a", "#15191a"]]},
	"buckeye": {"name": "Buckeye", "price": 85, "hen": 6.5, "roo": 9.0, "eggs": 180, "egg": BROWN_EGG, "comb": "pea", "shank": YELLOW,
		"about": "From Ohio, bred by Nettie Metcalf in the 1890s. Mahogany and pea-combed.",
		"v": [["Mahogany", SOLID, "#6e2a17", "#4f1c10", "#7d3119", "#1d1715"]]},
	"blue_hen": {"name": "Blue Hen of Delaware", "price": 150, "hen": 4.5, "roo": 6.0, "eggs": 120, "egg": TINTED_EGG, "comb": "single", "shank": SLATE, "slim": true,
		"about": "Delaware's state bird, famed from the Revolutionary War.",
		"v": [["Steel Blue", LACED, "#6f7f94", "#475366", "#4a586e", "#3f4a5c"]]},
	"brahma": {"name": "Brahma", "price": 130, "hen": 9.5, "roo": 12.0, "eggs": 150, "egg": BROWN_EGG, "comb": "pea", "shank": YELLOW, "feathered": true,
		"about": "Gentle giant with feathered feet, developed in the US from Shanghai birds.",
		"v": [["Light", SOLID, "#f3efe5", "#ded8ca", "#2a2a2c", "#18191b"], ["Dark", PENCILED, "#b9b8b4", "#38383a", "#d8d6d0", "#1a1b1d"], ["Buff", SOLID, "#d79a4a", "#bd7d33", "#2c241e", "#1b1816"]]},
	"california_gray": {"name": "California Gray", "price": 80, "hen": 4.5, "roo": 5.5, "eggs": 260, "egg": WHITE_EGG, "comb": "single", "shank": YELLOW, "lobe": true,
		"about": "Barred white-egg layer created by James Dryden in the 1930s.",
		"v": [["Gray Barred", BARRED, "#c9c9c6", "#4c4e52", "#d2d2cf", "#b0b0ae"]]},
	"delaware": {"name": "Delaware", "price": 90, "hen": 6.5, "roo": 8.5, "eggs": 220, "egg": BROWN_EGG, "comb": "single", "shank": YELLOW, "barred_trim": true,
		"about": "Developed in Delaware in 1940. White with barred hackle and tail.",
		"v": [["White and Barred", SOLID, "#f4f1e8", "#e2ddd0", "#8d8d8c", "#77787a"]]},
	"dominique": {"name": "Dominique", "price": 85, "hen": 5.0, "roo": 7.0, "eggs": 230, "egg": BROWN_EGG, "comb": "rose", "shank": YELLOW,
		"about": "Often called America's oldest breed. Rose comb and hawk barring.",
		"v": [["Cuckoo", BARRED, "#aeb0b1", "#3d4045", "#bcbebe", "#9b9d9f"]]},
	"holland": {"name": "Holland", "price": 180, "hen": 6.5, "roo": 8.5, "eggs": 180, "egg": WHITE_EGG, "comb": "single", "shank": YELLOW,
		"about": "Critically rare. A heavy bird that lays white eggs.",
		"v": [["Barred", BARRED, "#bcbdbb", "#45484d", "#c6c7c5", "#a7a8a8"], ["White", SOLID, "#f5f2ea", "#e4dfd2", "#f5f2ea", "#f1ede3"]]},
	"iowa_blue": {"name": "Iowa Blue", "price": 120, "hen": 6.0, "roo": 7.0, "eggs": 200, "egg": BROWN_EGG, "comb": "single", "shank": SLATE,
		"about": "From Decorah, Iowa. Silver head over a penciled gray body.",
		"v": [["Silver Penciled", PENCILED, "#77797d", "#25272b", "#e4e3de", "#26292d"]]},
	"java": {"name": "Java", "price": 140, "hen": 7.5, "roo": 9.5, "eggs": 160, "egg": BROWN_EGG, "comb": "single", "shank": DARK,
		"about": "One of the oldest American breeds and an ancestor of many others.",
		"v": [["Black", SOLID, "#17191c", "#17191c", "#15231f", "#111a18"], ["Mottled", MOTTLED, "#1c1e21", "#efece4", "#1a2421", "#151b1a"]]},
	"jersey_giant": {"name": "Jersey Giant", "price": 125, "hen": 10.0, "roo": 13.0, "eggs": 170, "egg": BROWN_EGG, "comb": "single", "shank": DARK,
		"about": "The largest American breed, from New Jersey in the 1870s.",
		"v": [["Black", SOLID, "#15171a", "#15171a", "#12221e", "#0f1816"], ["White", SOLID, "#f2efe6", "#e0dbce", "#f3f0e7", "#efebe1"], ["Blue", LACED, "#717c89", "#444d59", "#48515d", "#525c68"]]},
	"lamona": {"name": "Lamona", "price": 190, "hen": 6.5, "roo": 8.0, "eggs": 200, "egg": WHITE_EGG, "comb": "single", "shank": YELLOW,
		"about": "Bred by Harry Lamon for the USDA. Extremely rare.",
		"v": [["White", SOLID, "#f7f4ec", "#e6e1d5", "#f7f4ec", "#f3efe5"]]},
	"leghorn": {"name": "Leghorn", "price": 45, "hen": 4.5, "roo": 6.0, "eggs": 290, "egg": WHITE_EGG, "comb": "single", "big_comb": true, "shank": YELLOW, "slim": true, "lobe": true,
		"about": "Italian roots, but the modern egg-laying type was built in America.",
		"v": [["White", SOLID, "#f8f6ef", "#e8e4d9", "#f8f6ef", "#f5f2e9"], ["Light Brown", DUCKWING, "#9c6b40", "#3a2b22", "#d8963e", "#1c211f"], ["Buff", SOLID, "#d99b4c", "#bf8038", "#dfa353", "#c98a40"]]},
	"new_hampshire": {"name": "New Hampshire", "price": 60, "hen": 6.5, "roo": 8.5, "eggs": 230, "egg": BROWN_EGG, "comb": "single", "shank": YELLOW,
		"about": "Selected from Rhode Island Reds for fast growth. Bright chestnut.",
		"v": [["Chestnut Red", SOLID, "#a9511f", "#873c15", "#c46a29", "#2a1d18"]]},
	"plymouth_rock": {"name": "Plymouth Rock", "price": 60, "hen": 7.5, "roo": 9.5, "eggs": 220, "egg": BROWN_EGG, "comb": "single", "shank": YELLOW,
		"about": "A Massachusetts classic. The Barred Rock is a farmyard icon.",
		"v": [["Barred", BARRED, "#c2c3c2", "#2f3237", "#cbcccb", "#afb0b0"], ["White", SOLID, "#f4f1e8", "#e2ddd0", "#f4f1e8", "#f0ece2"], ["Buff", SOLID, "#d6974a", "#bb7a34", "#dc9f50", "#c08239"], ["Partridge", PENCILED, "#9a5529", "#2c1a12", "#c27a33", "#1d1a18"]]},
	"pyncheon": {"name": "Pyncheon", "price": 200, "hen": 1.6, "roo": 1.9, "eggs": 100, "egg": TINTED_EGG, "comb": "single", "shank": SLATE, "tassel": true,
		"about": "A very old New England bantam with a small tassel behind the comb.",
		"v": [["Mille Fleur", MOTTLED, "#b9692f", "#f3ead8", "#c97b36", "#2a2220"]]},
	"rhode_island_red": {"name": "Rhode Island Red", "price": 50, "hen": 6.5, "roo": 8.5, "eggs": 260, "egg": BROWN_EGG, "comb": "single", "shank": YELLOW,
		"about": "Rhode Island's state bird and a hardy, dependable layer.",
		"v": [["Dark Red", SOLID, "#7b2e18", "#5b1f10", "#8e3a1c", "#1e1a19"]]},
	"rhode_island_white": {"name": "Rhode Island White", "price": 100, "hen": 6.5, "roo": 8.5, "eggs": 240, "egg": BROWN_EGG, "comb": "rose", "shank": YELLOW,
		"about": "A separate breed from the Red, with a rose comb and white plumage.",
		"v": [["White", SOLID, "#f6f3eb", "#e4dfd3", "#f6f3eb", "#f2eee4"]]},
	"wyandotte": {"name": "Wyandotte", "price": 90, "hen": 6.5, "roo": 8.5, "eggs": 200, "egg": BROWN_EGG, "comb": "rose", "shank": YELLOW,
		"about": "Round, rose-combed and famous for its laced feathers.",
		"v": [["Silver Laced", LACED, "#eeebe3", "#1b1c1f", "#d9d6ce", "#17191b"], ["Golden Laced", LACED, "#c07a32", "#1d1916", "#b56d2a", "#191715"], ["Blue Laced Red", LACED, "#a5512a", "#76808c", "#97461f", "#6a7480"], ["Columbian", SOLID, "#f3efe6", "#dfd9cc", "#2b2b2d", "#191a1c"]]},
	"easter_egger": {"name": "Easter Egger", "price": 65, "hen": 5.0, "roo": 6.5, "eggs": 230, "egg": GREEN_EGG, "comb": "pea", "shank": SLATE, "muff": true, "cross": true,
		"about": "American cross carrying the blue-egg gene. No two look quite alike.",
		"v": [["Red Partridge", DUCKWING, "#a5683a", "#3b2a20", "#cf8a3e", "#2a2422"], ["Silver", PENCILED, "#c4c0b6", "#55524c", "#e6e2d8", "#3a3a3a"], ["Splash", MOTTLED, "#dcdfe2", "#7d8996", "#ced3d8", "#aab3bd"]]},
	"austra_white": {"name": "Austra White", "price": 55, "hen": 5.5, "roo": 7.0, "eggs": 270, "egg": TINTED_EGG, "comb": "single", "shank": DARK, "cross": true,
		"about": "Kansas-era cross of Australorp and Leghorn. White with black flecks.",
		"v": [["Flecked White", MOTTLED, "#f4f1e8", "#3a3b3e", "#f4f1e8", "#ece8de"]]},
	"golden_comet": {"name": "Golden Comet", "price": 50, "hen": 6.0, "roo": 8.0, "eggs": 300, "egg": BROWN_EGG, "comb": "single", "shank": YELLOW, "cross": true,
		"about": "Commercial New Hampshire and White Rock cross. Lays like a machine.",
		"v": [["Golden", MOTTLED, "#c4763a", "#f0dfc4", "#cf8646", "#e3c9a2"]]},
	"showgirl": {"name": "Showgirl", "price": 170, "hen": 2.4, "roo": 3.2, "eggs": 110, "egg": TINTED_EGG, "comb": "walnut", "shank": DARK, "crest": true, "naked": true, "feathered": true, "cross": true,
		"about": "American show cross of Silkie and Naked Neck. Big hair, bare neck.",
		"v": [["White", SOLID, "#f8f6f1", "#ebe7de", "#f8f6f1", "#f5f2ec"], ["Black", SOLID, "#222326", "#1a1b1d", "#25272a", "#1c1d20"]]},
	# Other poultry. For ducks, "hackle" is the drake's head colour.
	"pekin": {"species": "duck", "name": "Pekin Duck", "price": 45, "hen": 8.0, "roo": 9.0, "eggs": 180, "egg": DUCK_EGG, "comb": "none", "shank": "#e8892b",
		"about": "The big white farm duck, brought to Long Island in the 1870s.",
		"v": [["White", SOLID, "#f7f4e9", "#e8e3d2", "#f7f4e9", "#f5f1e4"]]},
	"cayuga": {"species": "duck", "name": "Cayuga Duck", "price": 80, "hen": 6.0, "roo": 7.0, "eggs": 130, "egg": DUCK_EGG, "comb": "none", "shank": "#4a4038",
		"about": "A New York breed with black feathers that shine beetle green.",
		"v": [["Black", SOLID, "#14231d", "#0f1a16", "#123324", "#11201a"]]},
	"rouen": {"species": "duck", "name": "Rouen Duck", "price": 65, "hen": 7.5, "roo": 8.5, "eggs": 140, "egg": DUCK_EGG, "comb": "none", "shank": "#d9822b",
		"about": "Looks like a mallard, but far heavier. Drakes have green heads.",
		"v": [["Gray", PENCILED, "#8d6a45", "#3d2a1c", "#14563a", "#3a2f28"]]},
	"guinea": {"species": "guinea", "name": "Guinea Fowl", "price": 40, "hen": 3.0, "roo": 3.4, "eggs": 110, "egg": GUINEA_EGG, "comb": "none", "shank": "#4d4a48",
		"about": "Noisy, spotted bug hunters. They sound the alarm when a predator is near.",
		"v": [["Pearl Gray", DOTTED, "#4a4c54", "#f0efea", "#5b5668", "#43454d"], ["Lavender", DOTTED, "#9b9fb0", "#f6f5f1", "#a3a4b8", "#9296a8"], ["White", SOLID, "#f5f3ec", "#e8e4da", "#f5f3ec", "#f1eee6"]]},
	"bronze_turkey": {"species": "turkey", "name": "Bronze Turkey", "price": 120, "hen": 14.0, "roo": 25.0, "eggs": 70, "egg": TURKEY_EGG, "comb": "none", "shank": "#b8877a",
		"about": "The classic American turkey, with a coppery sheen and banded tail.",
		"v": [["Bronze", LACED, "#3f2c1c", "#120e0c", "#4a3220", "#5a3b22"]]},
	"bourbon_red": {"species": "turkey", "name": "Bourbon Red Turkey", "price": 140, "hen": 12.0, "roo": 23.0, "eggs": 75, "egg": TURKEY_EGG, "comb": "none", "shank": "#c08a7c",
		"about": "A Kentucky heritage bird, chestnut red with a white tail.",
		"v": [["Bourbon Red", LACED, "#7a2f17", "#48190c", "#84351a", "#efe6d6"]]},
	"narragansett": {"species": "turkey", "name": "Narragansett Turkey", "price": 150, "hen": 14.0, "roo": 23.0, "eggs": 75, "egg": TURKEY_EGG, "comb": "none", "shank": "#b8877a",
		"about": "Rhode Island's own turkey, steel gray and black. Calm and hardy.",
		"v": [["Narragansett", LACED, "#a5a49e", "#1b1a1a", "#4a4744", "#8d8980"]]},
	"royal_palm": {"species": "turkey", "name": "Royal Palm Turkey", "price": 160, "hen": 10.0, "roo": 16.0, "eggs": 80, "egg": TURKEY_EGG, "comb": "none", "shank": "#c9998c",
		"about": "A striking white turkey edged in black, first seen in Florida.",
		"v": [["Royal Palm", LACED, "#f4f1e8", "#191919", "#ece8dd", "#f1ede2"]]},
}

## Historically inspired crosses the player can discover: [parent, parent, result]
const RECIPES := [
	["plymouth_rock", "new_hampshire", "delaware"],
	["plymouth_rock", "leghorn", "california_gray"],
	["java", "brahma", "jersey_giant"],
	["java", "dominique", "plymouth_rock"],
	["rhode_island_red", "leghorn", "golden_comet"],
	["holland", "leghorn", "lamona"],
]


static func make(id: String, variety := -1) -> Dictionary:
	var b: Dictionary = LIST[id]
	var vars: Array = b.v
	var v: Array = vars[variety if variety >= 0 else randi() % vars.size()]
	var genes := {}
	for g in GENES:
		genes[g] = clampf(randfn(1.0, 0.07), 0.8, 1.25)
	return {
		"breed": id, "species": b.get("species", "chicken"), "variety": v[0], "mix": {id: 1.0}, "genes": genes,
		"egg": b.egg, "hen": b.hen, "roo": b.roo, "eggs": b.eggs, "price": b.price,
		"look": {
			"pattern": v[1], "base": v[2], "second": v[3], "hackle": v[4], "tail": v[5],
			"comb": b.comb, "shank": b.shank, "big_comb": b.get("big_comb", false), "muff": b.get("muff", false),
			"crest": b.get("crest", false), "tassel": b.get("tassel", false), "naked": b.get("naked", false),
			"feathered": b.get("feathered", false), "slim": b.get("slim", false), "lobe": b.get("lobe", false),
			"barred_trim": b.get("barred_trim", false),
		},
	}


static func cross(mother: Dictionary, father: Dictionary) -> Dictionary:
	var child := {}
	var a: String = mother.breed
	var b: String = father.breed
	var result := a if a == b and a != "mix" else ""
	if result == "" and a != "mix" and b != "mix":
		for r in RECIPES:
			if (r[0] == a and r[1] == b) or (r[0] == b and r[1] == a):
				result = r[2]
		if result == "" and (a == "ameraucana" or b == "ameraucana"):
			result = "easter_egger"

	var mix := {}
	for parent in [mother, father]:
		for id in parent.mix:
			mix[id] = mix.get(id, 0.0) + parent.mix[id] * 0.5
	if result == "":
		for id in mix:
			if mix[id] > 0.85: # bred back to a pure line
				result = id

	if result != "":
		child = make(result)
		if a == b:
			var side: Dictionary = mother if randf() < 0.5 else father
			child.look = side.look.duplicate()
			child.variety = side.variety
	else:
		child = {"breed": "mix", "species": species_of(mother), "variety": "Barnyard Mix", "mix": mix, "look": {}}
		for key in mother.look:
			child.look[key] = (mother if randf() < 0.5 else father).look[key]
		for key in ["base", "hackle", "tail"]:
			var blend := Color(str(mother.look[key])).lerp(Color(str(father.look[key])), randf_range(0.1, 0.9))
			child.look[key] = "#" + blend.to_html(false)
		for key in ["hen", "roo", "eggs", "price"]:
			child[key] = (float(mother[key]) + float(father[key])) * 0.5
		child.price *= 0.8
		var shells := [mother.egg, father.egg]
		if BLUE_EGG in shells or GREEN_EGG in shells:
			child.egg = GREEN_EGG if randf() < 0.75 else BLUE_EGG
		else:
			child.egg = shells.pick_random()

	child.genes = {}
	for g in GENES:
		var v := lerpf(mother.genes[g], father.genes[g], randf())
		child.genes[g] = clampf(v + randfn(0.015, 0.06), 0.5, 2.0)
	return child


static func species_of(dna: Dictionary) -> String:
	return dna.get("species", "chicken")


static func title(dna: Dictionary) -> String:
	if dna.breed != "mix":
		return LIST[dna.breed].name
	var ids: Array = dna.mix.keys()
	ids.sort_custom(func(x, y): return dna.mix[x] > dna.mix[y])
	return "%s x %s" % [LIST[ids[0]].name, LIST[ids[1]].name]


static func score(dna: Dictionary) -> float:
	var total := 0.0
	for g in GENES:
		total += dna.genes[g]
	return total / GENES.size()


static func stars(dna: Dictionary) -> String:
	return "%d/5 stars" % clampi(roundi((score(dna) - 0.6) * 5.0), 1, 5)
