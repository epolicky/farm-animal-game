extends Node
## Animal calls are recordings of real animals (see Sound credits in README.md).
## The other sounds are synthesised at start-up.

const RATE := 22050
const CALLS := ["cluck", "cluck2", "cackle", "squawk", "peep", "purr", "tidbit", "quack", "quack2", "gobble", "turkey", "guinea", "guinea2", "bleat"]

var sounds := {}
var _day := AudioStreamPlayer.new()
var _night := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _ui := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(7)
	# Recorded animal calls, in game/sounds.
	for id in ChickenModel.CROWS.keys() + CALLS:
		sounds[id] = load("res://sounds/%s.wav" % id)
	# Pitch points are [time, frequency, loudness].
	sounds.coin = _voice(0.35, [[0.0, 1320, 0.0], [0.01, 1320, 0.7], [0.08, 1320, 0.5], [0.085, 1760, 0.7], [0.35, 1760, 0.0]], [1.0, 0.25, 0.1], 0.0)
	sounds.pop = _voice(0.09, [[0.0, 300, 0.0], [0.01, 420, 0.9], [0.09, 800, 0.0]], [1.0, 0.2], 0.0)
	sounds.hatch = _voice(0.7, [[0.0, 520, 0.0], [0.02, 520, 0.6], [0.16, 520, 0.2], [0.17, 660, 0.6], [0.32, 660, 0.2], [0.33, 880, 0.7], [0.7, 880, 0.0]], [1.0, 0.3, 0.12], 0.0)
	sounds.yelp = _voice(0.5, [[0.0, 700, 0.0], [0.03, 1250, 1.0], [0.16, 700, 0.2], [0.2, 700, 0.0], [0.25, 1150, 0.9], [0.5, 520, 0.0]], [1.0, 0.7, 0.45, 0.25], 0.12)
	sounds.growl = _voice(1.0, [[0.0, 85, 0.0], [0.15, 105, 0.9], [0.7, 95, 0.8], [1.0, 75, 0.0]], [0.6, 1.0, 0.9, 0.8, 0.6, 0.5, 0.4, 0.3], 0.5, 27.0)
	sounds.step = _noise(0.1, 0.25, 0.25)
	sounds.pour = _noise(0.7, 0.4, 0.5)
	sounds.scatter = _noise(0.3, 0.4, 0.95)
	sounds.flap = _noise(0.16, 0.45, 0.2)
	randomize()
	for p in [_day, _night, _rain, _ui]:
		add_child(p)
	_day.stream = _birds()
	_night.stream = _crickets()
	_rain.stream = _noise(3.0, 0.25, 0.7, true)
	for p in [_day, _night, _rain]:
		p.volume_db = -80.0
		p.play()


func _exit_tree() -> void:
	for p in [_day, _night, _rain, _ui]:
		p.stop()


func _voice(length: float, points: Array, harmonics: Array, breath: float, rattle := 0.0) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var phase := 0.0
	var k := 0
	for i in n:
		var t := float(i) / RATE
		while k < points.size() - 2 and t > points[k + 1][0]:
			k += 1
		var w := clampf((t - points[k][0]) / maxf(points[k + 1][0] - points[k][0], 0.0001), 0.0, 1.0)
		var freq := lerpf(points[k][1], points[k + 1][1], w)
		var amp := lerpf(points[k][2], points[k + 1][2], w)
		phase += TAU * freq / RATE
		var s := 0.0
		for h in harmonics.size():
			s += sin(phase * (h + 1)) * harmonics[h]
		s += randf_range(-1.0, 1.0) * breath
		if rattle > 0.0:
			s *= 0.5 + 0.5 * sin(TAU * rattle * t)
		data[i] = s * amp * 0.3
	return _wav(data, false)


func _noise(length: float, loud: float, bright: float, loop := false) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedFloat32Array()
	data.resize(n)
	var low := 0.0
	for i in n:
		low = lerpf(low, randf_range(-1.0, 1.0), bright)
		data[i] = low * loud * (1.0 if loop else sin(PI * pow(float(i) / n, 0.6)))
	return _wav(data, loop)


func _birds() -> AudioStreamWAV:
	var data := PackedFloat32Array()
	data.resize(RATE * 9)
	for b in 9:
		var start := randi_range(0, RATE * 8)
		var f := randf_range(2200, 4200)
		for note in randi_range(2, 5):
			var phase := 0.0
			var n := int(RATE * randf_range(0.05, 0.12))
			var slide := randf_range(-900, 900)
			for i in n:
				var at := start + note * int(RATE * 0.14) + i
				if at < data.size():
					phase += TAU * (f + slide * i / n) / RATE
					data[at] += sin(phase) * sin(PI * i / n) * 0.09
	return _wav(data, true)


func _crickets() -> AudioStreamWAV:
	var data := PackedFloat32Array()
	data.resize(RATE * 4)
	for i in data.size():
		var t := float(i) / RATE
		var chirp := maxf(0.0, sin(TAU * 1.5 * t)) * maxf(0.0, sin(TAU * 32.0 * t))
		var chirp2 := maxf(0.0, sin(TAU * 1.25 * t + 1.5)) * maxf(0.0, sin(TAU * 27.0 * t))
		data[i] = sin(TAU * 4200.0 * t) * chirp * 0.07 + sin(TAU * 3650.0 * t) * chirp2 * 0.05
	return _wav(data, true)


func _wav(data: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = data.size()
	return w


func ambience(daylight: float, rain: bool, delta: float) -> void:
	_day.volume_db = move_toward(_day.volume_db, lerpf(-60.0, -14.0, daylight) - (12.0 if rain else 0.0), delta * 30.0)
	_night.volume_db = move_toward(_night.volume_db, lerpf(-12.0, -60.0, daylight), delta * 30.0)
	_rain.volume_db = move_toward(_rain.volume_db, -16.0 if rain else -80.0, delta * 30.0)


func play(id: String, pitch := 1.0, db := -6.0) -> void:
	_ui.stream = sounds[id]
	_ui.pitch_scale = pitch
	_ui.volume_db = db
	_ui.play()


func play_at(id: String, where: Vector3, pitch := 1.0, db := 0.0, reach := 30.0) -> void:
	var scene := get_tree().current_scene
	if scene == null or not sounds.has(id):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[id]
	p.pitch_scale = pitch
	p.volume_db = db
	p.max_distance = reach
	p.unit_size = reach * 0.25
	scene.add_child(p)
	p.global_position = where
	p.play()
	p.finished.connect(p.queue_free)
