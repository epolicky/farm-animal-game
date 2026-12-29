extends Node
## The crows are recordings of real roosters. Everything else is synthesised at start-up.

const RATE := 22050

var sounds := {}
var _day := AudioStreamPlayer.new()
var _night := AudioStreamPlayer.new()
var _rain := AudioStreamPlayer.new()
var _ui := AudioStreamPlayer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	seed(7)
	for id in ChickenModel.CROWS:
		sounds[id] = load("res://sounds/%s.wav" % id)
	# Pitch points are [time, frequency, loudness].
	sounds.cluck = _voice(0.13, [[0.0, 420, 0.0], [0.015, 560, 1.0], [0.06, 430, 0.6], [0.13, 300, 0.0]], [0.7, 1.0, 0.6, 0.35, 0.2], 0.2)
	sounds.cluck2 = _voice(0.32, [[0.0, 380, 0.0], [0.02, 480, 0.8], [0.08, 420, 0.1], [0.16, 430, 0.1], [0.18, 540, 1.0], [0.26, 460, 0.6], [0.32, 380, 0.0]], [0.7, 1.0, 0.6, 0.35, 0.2], 0.2)
	sounds.cackle = _voice(1.5, [[0.0, 480, 0.0], [0.02, 520, 0.8], [0.1, 430, 0.0], [0.2, 480, 0.0], [0.22, 530, 0.8], [0.3, 430, 0.0], [0.42, 490, 0.0], [0.44, 540, 0.85], [0.52, 440, 0.0], [0.66, 560, 0.0], [0.7, 780, 1.0], [1.15, 860, 1.0], [1.4, 640, 0.5], [1.5, 480, 0.0]], [0.5, 1.0, 0.8, 0.45, 0.25], 0.15)
	sounds.squawk = _voice(0.4, [[0.0, 600, 0.0], [0.03, 950, 1.0], [0.25, 880, 0.8], [0.4, 600, 0.0]], [0.5, 1.0, 0.9, 0.6, 0.4], 0.3)
	sounds.peep = _voice(0.14, [[0.0, 3100, 0.0], [0.02, 3700, 0.6], [0.09, 3300, 0.5], [0.14, 2700, 0.0]], [1.0, 0.15], 0.0)
	sounds.purr = _voice(0.7, [[0.0, 260, 0.0], [0.1, 280, 0.6], [0.55, 250, 0.5], [0.7, 220, 0.0]], [0.8, 0.7, 0.3], 0.05, 24.0)
	sounds.coin = _voice(0.35, [[0.0, 1320, 0.0], [0.01, 1320, 0.7], [0.08, 1320, 0.5], [0.085, 1760, 0.7], [0.35, 1760, 0.0]], [1.0, 0.25, 0.1], 0.0)
	sounds.pop = _voice(0.09, [[0.0, 300, 0.0], [0.01, 420, 0.9], [0.09, 800, 0.0]], [1.0, 0.2], 0.0)
	sounds.hatch = _voice(0.7, [[0.0, 520, 0.0], [0.02, 520, 0.6], [0.16, 520, 0.2], [0.17, 660, 0.6], [0.32, 660, 0.2], [0.33, 880, 0.7], [0.7, 880, 0.0]], [1.0, 0.3, 0.12], 0.0)
	sounds.yelp = _voice(0.5, [[0.0, 700, 0.0], [0.03, 1250, 1.0], [0.16, 700, 0.2], [0.2, 700, 0.0], [0.25, 1150, 0.9], [0.5, 520, 0.0]], [1.0, 0.7, 0.45, 0.25], 0.12)
	sounds.growl = _voice(1.0, [[0.0, 85, 0.0], [0.15, 105, 0.9], [0.7, 95, 0.8], [1.0, 75, 0.0]], [0.6, 1.0, 0.9, 0.8, 0.6, 0.5, 0.4, 0.3], 0.5, 27.0)
	var nasal := [0.25, 0.45, 0.7, 0.9, 1.0, 0.9, 0.7, 0.55, 0.4, 0.25]
	sounds.quack = _voice(0.95, [[0.0, 250, 0.0], [0.02, 300, 1.0], [0.16, 250, 0.8], [0.22, 210, 0.0], [0.3, 240, 0.0], [0.32, 285, 0.85], [0.44, 240, 0.65], [0.5, 200, 0.0], [0.58, 230, 0.0], [0.6, 270, 0.6], [0.7, 230, 0.45], [0.95, 190, 0.0]], nasal, 0.35)
	sounds.quack2 = _voice(0.24, [[0.0, 240, 0.0], [0.02, 290, 0.9], [0.14, 245, 0.7], [0.24, 200, 0.0]], nasal, 0.35)
	sounds.gobble = _voice(1.25, [[0.0, 520, 0.0], [0.05, 880, 0.9], [0.35, 1010, 1.0], [0.8, 760, 0.8], [1.1, 560, 0.4], [1.25, 430, 0.0]], [0.6, 1.0, 0.75, 0.5, 0.3], 0.25, 13.0)
	sounds.turkey = _voice(0.3, [[0.0, 520, 0.0], [0.03, 760, 0.8], [0.12, 640, 0.6], [0.3, 380, 0.0]], [0.7, 1.0, 0.6, 0.35], 0.3)
	var buckwheat := []
	for i in 3: # "buck-WHEAT, buck-WHEAT"
		for p in [[0.0, 900, 0.0], [0.02, 1000, 0.7], [0.1, 950, 0.4], [0.12, 1050, 0.1], [0.16, 1250, 0.9], [0.32, 1850, 1.0], [0.38, 1700, 0.0]]:
			buckwheat.append([p[0] + i * 0.42, p[1], p[2]])
	sounds.guinea = _voice(1.25, buckwheat, [0.7, 1.0, 0.5, 0.25], 0.22)
	sounds.guinea2 = _voice(0.2, [[0.0, 900, 0.0], [0.02, 1150, 0.8], [0.12, 950, 0.5], [0.2, 800, 0.0]], [0.7, 1.0, 0.5, 0.25], 0.25)
	sounds.bleat = _voice(0.8, [[0.0, 330, 0.0], [0.05, 430, 0.9], [0.5, 410, 0.8], [0.8, 330, 0.0]], [0.5, 0.9, 1.0, 0.8, 0.6, 0.4, 0.25], 0.12, 8.0)
	var tuk := []
	for i in 5: # a rooster's quick "tuk-tuk-tuk" over food
		for p in [[0.0, 330, 0.0], [0.012, 440, 1.0], [0.05, 350, 0.5], [0.08, 280, 0.0]]:
			tuk.append([p[0] + i * 0.11, p[1], p[2]])
	sounds.tidbit = _voice(0.55, tuk, [0.7, 1.0, 0.6, 0.35, 0.2], 0.2)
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
