class_name GoatBreeds
## Goat breeds and genetics.

const GENES := ["size", "hardy", "twins"]
const GENE_NAMES := {"size": "Size", "hardy": "Hardiness", "twins": "Twinning"}

## Weights are in pounds. Each coat is [name, body, face and neck, legs].
const LIST := {
	"nigerian_dwarf": {"name": "Nigerian Dwarf", "price": 120, "doe": 70.0, "buck": 80.0, "ears": "up",
		"about": "A small, friendly goat that is easy to handle and often has twins.", "twins": 1.2,
		"coats": [["Black and white", "#26221f", "#f0ebe0", "#26221f"], ["Gold", "#c08a4a", "#d8b07a", "#f0e6d2"], ["Chocolate", "#5a3825", "#5a3825", "#2a1c14"]]},
	"alpine": {"name": "Alpine", "price": 180, "doe": 135.0, "buck": 170.0, "ears": "up",
		"about": "A hardy, sure-footed mountain breed with upright ears.", "twins": 1.0,
		"coats": [["Cou blanc", "#3a322c", "#efe8da", "#2a2420"], ["Chamoisee", "#8a5630", "#6a3f24", "#201814"], ["Sundgau", "#23201e", "#23201e", "#e8dfd0"]]},
	"nubian": {"name": "Nubian", "price": 220, "doe": 140.0, "buck": 180.0, "ears": "long",
		"about": "A tall, vocal goat with long hanging ears.", "twins": 1.05,
		"coats": [["Red", "#8a4426", "#7a3a20", "#5a2a18"], ["Black", "#211d1b", "#5a3a26", "#5a3a26"], ["Fawn", "#c79a68", "#b58452", "#e6d6bc"]]},
	"boer": {"name": "Boer", "price": 260, "doe": 200.0, "buck": 260.0, "ears": "long",
		"about": "A big, heavy goat from South Africa, white with a red head.", "twins": 1.0,
		"coats": [["Traditional", "#f2ece0", "#8a3f22", "#f2ece0"], ["Solid red", "#8a3f22", "#7a3620", "#8a3f22"]]},
}


static func make(id: String, coat := 0) -> Dictionary:
	var b: Dictionary = LIST[id]
	var genes := {}
	for g in GENES:
		genes[g] = clampf(randfn(b.twins if g == "twins" else 1.0, 0.07), 0.8, 1.25)
	return {"species": "goat", "breed": id, "mix": {id: 1.0}, "coat": b.coats[coat], "ears": b.ears, "doe": b.doe, "buck": b.buck, "price": b.price, "genes": genes}


static func cross(mother: Dictionary, father: Dictionary) -> Dictionary:
	## Kids take after one parent's coat and ears, and average the rest.
	var kid := {"species": "goat", "mix": {}, "genes": {}}
	kid.breed = mother.breed if mother.breed == father.breed else "mix"
	for parent in [mother, father]:
		for id in parent.mix:
			kid.mix[id] = kid.mix.get(id, 0.0) + parent.mix[id] * 0.5
	for key in ["coat", "ears"]:
		kid[key] = [mother, father].pick_random()[key]
	for key in ["doe", "buck", "price"]:
		kid[key] = (mother[key] + father[key]) * 0.5
	for g in GENES:
		kid.genes[g] = clampf(lerpf(mother.genes[g], father.genes[g], randf()) + randfn(0.015, 0.05), 0.5, 2.0)
	return kid


static func title(dna: Dictionary) -> String:
	if dna.breed != "mix":
		return LIST[dna.breed].name
	var ids: Array = dna.mix.keys()
	if ids.size() == 1:
		return LIST[ids[0]].name
	ids.sort_custom(func(x, y): return dna.mix[x] > dna.mix[y])
	return "%s x %s" % [LIST[ids[0]].name, LIST[ids[1]].name]


static func score(dna: Dictionary) -> float:
	var total := 0.0
	for g in GENES:
		total += dna.genes[g]
	return total / GENES.size()
