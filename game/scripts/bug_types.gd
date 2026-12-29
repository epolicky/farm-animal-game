class_name BugTypes
## move: crawl, hop, fly or slither. from/to: active hours (may wrap midnight).

const LIST := {
	"grasshopper": {"name": "Grasshopper", "food": 9, "move": "hop", "speed": 1.6, "span": 0.055, "color": "#7fae3c", "from": 7, "to": 19, "weight": 10},
	"cricket": {"name": "Cricket", "food": 8, "move": "hop", "speed": 1.4, "span": 0.045, "color": "#3b2a1d", "from": 15, "to": 8, "weight": 10},
	"june_beetle": {"name": "June Beetle", "food": 8, "move": "crawl", "speed": 0.35, "span": 0.045, "color": "#6a3a1c", "from": 16, "to": 8, "weight": 7},
	"japanese_beetle": {"name": "Japanese Beetle", "food": 6, "move": "crawl", "speed": 0.3, "span": 0.035, "color": "#2f7a4a", "from": 7, "to": 18, "weight": 7},
	"ladybug": {"name": "Ladybug", "food": 3, "move": "crawl", "speed": 0.3, "span": 0.028, "color": "#d23322", "from": 7, "to": 19, "weight": 8},
	"ant": {"name": "Ant", "food": 2, "move": "crawl", "speed": 0.6, "span": 0.024, "color": "#2a1712", "from": 6, "to": 20, "weight": 12},
	"earthworm": {"name": "Earthworm", "food": 11, "move": "slither", "speed": 0.12, "span": 0.05, "color": "#c0786c", "from": 5, "to": 10, "weight": 9},
	"caterpillar": {"name": "Caterpillar", "food": 9, "move": "slither", "speed": 0.15, "span": 0.05, "color": "#8dbb3e", "from": 7, "to": 19, "weight": 8},
	"butterfly": {"name": "Monarch Butterfly", "food": 5, "move": "fly", "speed": 1.1, "span": 0.05, "color": "#e6801f", "from": 8, "to": 18, "weight": 6},
	"moth": {"name": "Moth", "food": 5, "move": "fly", "speed": 1.0, "span": 0.045, "color": "#b9a888", "from": 17, "to": 7, "weight": 6},
	"dragonfly": {"name": "Dragonfly", "food": 7, "move": "fly", "speed": 2.4, "span": 0.05, "color": "#2d8fb5", "from": 8, "to": 19, "weight": 5},
	"housefly": {"name": "Housefly", "food": 2, "move": "fly", "speed": 1.8, "span": 0.022, "color": "#30343a", "from": 6, "to": 20, "weight": 7},
	"firefly": {"name": "Firefly", "food": 4, "move": "fly", "speed": 0.6, "span": 0.028, "color": "#3a2c1c", "from": 18, "to": 2, "weight": 14},
	"spider": {"name": "Garden Spider", "food": 6, "move": "crawl", "speed": 0.7, "span": 0.035, "color": "#c9b13a", "from": 5, "to": 21, "weight": 6},
	"snail": {"name": "Snail", "food": 10, "move": "slither", "speed": 0.05, "span": 0.045, "color": "#a87f52", "from": 4, "to": 11, "weight": 5},
	"pill_bug": {"name": "Pill Bug", "food": 4, "move": "crawl", "speed": 0.2, "span": 0.03, "color": "#5b6068", "from": 5, "to": 20, "weight": 7},
	"stink_bug": {"name": "Stink Bug", "food": 3, "move": "crawl", "speed": 0.25, "span": 0.035, "color": "#6f6a48", "from": 8, "to": 19, "weight": 5},
	"tick": {"name": "Tick", "food": 1, "move": "crawl", "speed": 0.1, "span": 0.018, "color": "#5a2a1e", "from": 6, "to": 20, "weight": 5},
}


static func active(id: String, hour: float) -> bool:
	var t: Dictionary = LIST[id]
	if t.from < t.to:
		return hour >= t.from and hour < t.to
	return hour >= t.from or hour < t.to


static func pick(hour: float, rain: bool) -> String:
	var pool := {}
	var total := 0.0
	for id in LIST:
		var wet: bool = rain and id in ["earthworm", "snail"]
		if active(id, hour) or wet:
			var w: float = LIST[id].weight * (4.0 if wet else 1.0)
			pool[id] = w
			total += w
	var roll := randf() * total
	for id in pool:
		roll -= pool[id]
		if roll <= 0.0:
			return id
	return "ant"
