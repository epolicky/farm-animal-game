extends Control
## HUD and every menu, built in code.

const INK := Color("#3d2c1e")
const SOFT := Color("#7b6450")
const PAPER := Color("#f8efdc")
const CARD := Color("#eddfc3")
const BARN := Color("#a5372a")
const LEAF := Color("#55763a")

var current := ""
var subject: Chicken
var goat: Goat
var tab := 0
var _pick := "rhode_island_red"
var _variety := 0
var _goat_pick := "nigerian_dwarf"
var _coat := 0
var _hud := Control.new()
var _info := Label.new()
var _birds := Label.new()
var _prompt := Label.new()
var _toasts := VBoxContainer.new()
var _slots: Array[Label] = []
var _bar := HBoxContainer.new()
var _dot := Panel.new()
var _shade := ColorRect.new()
var _window: PanelContainer
var _frame := CenterContainer.new()
var _dialog: Control
var _black := ColorRect.new()
var _scroll_at := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = _make_theme()
	_build_hud()
	_shade.color = Color(0.08, 0.06, 0.04, 0.45)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)
	_frame.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_frame)
	_black.color = Color(0, 0, 0, 0)
	_black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_black.mouse_filter = MOUSE_FILTER_IGNORE
	_black.z_index = 10
	add_child(_black)
	Game.said.connect(toast)


func busy() -> bool:
	return current != ""


# --- look --------------------------------------------------------------------

func _flat(color: Color, radius := 8, pad := 10, border := 0, border_color := INK) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.set_border_width_all(border)
	s.border_color = border_color
	return s


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", _flat(PAPER, 14, 22, 3, Color("#8a5a36")))
	for entry in [["normal", CARD], ["hover", Color("#e2cc9f")], ["pressed", Color("#d2b680")], ["disabled", Color("#e9e0cd")]]:
		var box := _flat(entry[1], 8, 8)
		box.content_margin_left = 14
		box.content_margin_right = 14
		t.set_stylebox(entry[0], "Button", box)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		t.set_color(c, "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("#a89780"))
	t.set_stylebox("normal", "LineEdit", _flat(Color.WHITE, 6, 8, 2, Color("#c4a67c")))
	t.set_stylebox("focus", "LineEdit", _flat(Color.WHITE, 6, 8, 2, BARN))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("caret_color", "LineEdit", INK)
	t.set_stylebox("background", "ProgressBar", _flat(Color("#dccba9"), 5, 0))
	t.set_stylebox("fill", "ProgressBar", _flat(LEAF, 5, 0))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 10)
	t.set_constant("v_separation", "GridContainer", 8)
	return t


func _label(text: String, font_size := 18, color := INK, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = SIZE_EXPAND_FILL
	return l


func _button(text: String, action: Callable, tint := Color.TRANSPARENT, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = FOCUS_NONE
	b.disabled = not enabled
	if tint.a > 0.0 and enabled:
		for entry in [["normal", tint], ["hover", tint.lightened(0.12)], ["pressed", tint.darkened(0.12)]]:
			var box := _flat(entry[1], 8, 8)
			box.content_margin_left = 14
			box.content_margin_right = 14
			b.add_theme_stylebox_override(entry[0], box)
		for c in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(c, Color("#fff6e4"))
	b.pressed.connect(action)
	return b


func _card() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(CARD, 10, 12))
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	return p


func _meter(name_text: String, amount: float, top: float, shown := "") -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := _label(name_text, 16, SOFT)
	l.custom_minimum_size.x = 105
	row.add_child(l)
	var bar := ProgressBar.new()
	bar.max_value = top
	bar.value = amount
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(120, 12)
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	if amount < top * 0.3 and shown == "":
		bar.add_theme_stylebox_override("fill", _flat(BARN, 5, 0))
	row.add_child(bar)
	var v := _label(shown if shown != "" else str(roundi(amount)), 16)
	v.custom_minimum_size.x = 48
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	return row


func _scroller(width := 0.0) -> Array:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = SIZE_EXPAND_FILL
	if width > 0.0:
		s.custom_minimum_size.x = width
	else:
		s.size_flags_horizontal = SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 14)
	pad.size_flags_horizontal = SIZE_EXPAND_FILL
	pad.add_child(box)
	s.add_child(pad)
	return [s, box]


# --- HUD ---------------------------------------------------------------------

func _hud_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.09, 0.06, 0.62), 10, 12))
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _build_hud() -> void:
	_hud.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_hud.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_hud)
	var cream := Color("#fff3d9")
	var left := _hud_panel()
	left.position = Vector2(20, 20)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	_info.add_theme_font_size_override("font_size", 24)
	_info.add_theme_color_override("font_color", cream)
	_birds.add_theme_color_override("font_color", Color("#e8d8b8"))
	col.add_child(_info)
	col.add_child(_birds)
	left.add_child(col)
	_hud.add_child(left)
	_toasts.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	_toasts.offset_left = -440
	_toasts.offset_right = -20
	_toasts.offset_top = 20
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_dot.add_theme_stylebox_override("panel", _flat(Color(1, 1, 1, 0.75), 4, 0))
	_dot.set_anchors_and_offsets_preset(PRESET_CENTER)
	_dot.offset_left = -3
	_dot.offset_right = 3
	_dot.offset_top = -3
	_dot.offset_bottom = 3
	_dot.mouse_filter = MOUSE_FILTER_IGNORE
	_hud.add_child(_dot)
	_prompt.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -500
	_prompt.offset_right = 500
	_prompt.offset_top = -200
	_prompt.offset_bottom = -110
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_prompt.add_theme_font_size_override("font_size", 21)
	_prompt.add_theme_color_override("font_color", cream)
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04, 0.9))
	_prompt.add_theme_constant_override("outline_size", 8)
	_hud.add_child(_prompt)
	_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_bar.offset_top = -86
	_bar.offset_bottom = -44
	_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	for i in 4:
		var p := _hud_panel()
		p.custom_minimum_size.x = 170
		var l := _label("", 17, cream)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.add_child(l)
		_bar.add_child(p)
		_slots.append(l)
	_hud.add_child(_bar)
	var keys := _label("Tab flock   G eggs   B breed book   V be a chicken   H help   Esc menu", 15, Color("#f0e2c4"))
	keys.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	keys.offset_top = -32
	keys.offset_bottom = -10
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	keys.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04, 0.8))
	keys.add_theme_constant_override("outline_size", 6)
	_hud.add_child(keys)


func _process(_delta: float) -> void:
	_hud.visible = current == ""
	if not _hud.visible or Game.player == null:
		return
	var h := int(Game.hour)
	var clock := "%d:%02d %s" % [(h + 11) % 12 + 1, int(fmod(Game.hour, 1.0) * 6) * 10, "am" if h < 12 else "pm"]
	_info.text = "$%d     Day %d, %s%s" % [Game.money, Game.day, clock, ", rain" if Game.raining else ""]
	var waiting := 0
	for n in Game.nests:
		waiting += n.eggs.size()
	_birds.text = "Birds %d/%d    Basket %d eggs    In nests %d\nFeed %d%%    Water %d%%    Roosters on guard %d/%d" % [Game.chickens.size(), Game.capacity(), Game.eggs.size(), waiting, Game.feeder / Game.store_max() * 100, Game.water / Game.store_max() * 100, Game.roosters().size(), Game.guards_needed()]
	if not Game.goats.is_empty():
		_birds.text += "\nGoats %d/%d    Hay %d%%" % [Game.goats.size(), Game.GOAT_CAP, Game.hay / Game.HAY_MAX * 100]
	_prompt.text = Game.player.prompt()
	_bar.visible = Game.player.avatar == null
	_dot.visible = _bar.visible
	for i in 4:
		var key: String = Player.STOCK[i]
		_slots[i].text = "%d  %s%s" % [i + 1, Player.TOOLS[i], "" if key == "" else "  x%d" % Game.stock[key]]
		_slots[i].get_parent().self_modulate = Color("#ffcf70") if i == Game.player.tool else Color.WHITE
		_slots[i].add_theme_color_override("font_color", Color("#ffd98a") if i == Game.player.tool else Color("#e8dcc4"))


func toast(text: String) -> void:
	var p := _hud_panel()
	p.add_theme_stylebox_override("panel", _flat(Color(0.12, 0.09, 0.06, 0.8), 8, 10))
	var l := _label(text, 17, Color("#fff3d9"), true)
	p.add_child(l)
	_toasts.add_child(p)
	if _toasts.get_child_count() > 6:
		_toasts.get_child(0).free()
	var tw := p.create_tween()
	tw.tween_interval(4.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


func fade(dark: bool) -> void:
	var tw := create_tween()
	tw.tween_property(_black, "color:a", 1.0 if dark else 0.0, 0.7)
	await tw.finished


# --- windows -----------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		if event.keycode == KEY_ESCAPE:
			get_viewport().gui_get_focus_owner().release_focus()
			get_viewport().set_input_as_handled()
		return
	if current == "title":
		return
	if event.keycode == KEY_ESCAPE:
		if _dialog:
			_dialog.queue_free()
			_dialog = null
		elif current != "":
			close()
		else:
			open("pause")
		get_viewport().set_input_as_handled()
		return
	for entry in [["flock", "flock"], ["eggs", "eggs"], ["book", "book"], ["help", "help"]]:
		if event.is_action_pressed(entry[0]):
			if current == entry[1]:
				close()
			elif current == "":
				open(entry[1])
			get_viewport().set_input_as_handled()


func open(id: String, animal: Node3D = null) -> void:
	if current != id:
		tab = 0
	current = id
	_scroll_at = 0
	if animal is Goat:
		goat = animal
		tab = 1
	elif animal:
		subject = animal
		tab = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = id == "pause"
	refresh()


func close() -> void:
	current = ""
	get_tree().paused = false
	if _window:
		_window.queue_free()
		_window = null
	if _dialog:
		_dialog.queue_free()
		_dialog = null
	_shade.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func refresh() -> void:
	if _window:
		_window.hide() # so the old window doesn't share the frame until it is freed
		_window.queue_free()
	_shade.visible = current != "title"
	_window = PanelContainer.new()
	_frame.add_child(_window)
	var big := Vector2(1180, 720)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	_window.add_child(body)
	match current:
		"title":
			big = Vector2(520, 0)
			_title(body)
		"pause":
			big = Vector2(420, 0)
			_pause(body)
		"help": _help(body)
		"market": _market(body)
		"flock": _flock(body)
		"eggs": _eggs(body)
		"book": _book(body)
	_window.custom_minimum_size = big


func _header(body: Control, title_text: String, tabs: Array = []) -> void:
	var row := HBoxContainer.new()
	var t := _label(title_text, 32, BARN)
	row.add_child(t)
	var space := Control.new()
	space.custom_minimum_size.x = 20
	row.add_child(space)
	for i in tabs.size():
		row.add_child(_button(tabs[i], func():
			tab = i
			_scroll_at = 0
			refresh(), LEAF if tab == i else Color.TRANSPARENT))
	var fill := Control.new()
	fill.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(fill)
	row.add_child(_label("$%d" % Game.money, 26, LEAF))
	row.add_child(_button("Close", close))
	body.add_child(row)


func _ask(text: String, yes: String, action: Callable) -> void:
	_dialog = ColorRect.new()
	_dialog.color = Color(0, 0, 0, 0.5)
	_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_dialog)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dialog.add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 480
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	p.add_child(col)
	col.add_child(_label(text, 20, INK, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	var shut := func():
		_dialog.queue_free()
		_dialog = null
	row.add_child(_button("Cancel", shut))
	row.add_child(_button(yes, func():
		shut.call()
		action.call(), BARN))


func _title(body: Control) -> void:
	var t := _label("Game Farm", 64, BARN)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(t)
	var s := _label("Raise, breed and be a chicken", 20, SOFT)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(s)
	var data := Game.read_save()
	if not data.is_empty():
		body.add_child(_button("Continue: day %d, %d birds, $%d" % [data.day, data.flock.size(), data.money], func():
			Game.main.load_farm(data)
			Game.main.start()
			close(), LEAF))
	var fresh := func(as_bird: bool):
		Game.main.new_farm()
		Game.main.start()
		close()
		if as_bird:
			Game.player.be(Game.chickens[0])
		else:
			open("help")
	var begin := func(as_bird: bool):
		if data.is_empty():
			fresh.call(as_bird)
		else:
			_ask("Start a new farm? Your saved farm will be replaced the next time the game saves.", "Start over", fresh.bind(as_bird))
	body.add_child(_button("New farm as the farmer", begin.bind(false), BARN))
	body.add_child(_button("New farm as a chicken", begin.bind(true), BARN))
	body.add_child(_button("Quit", get_tree().quit))


func _pause(body: Control) -> void:
	body.add_child(_label("Paused", 32, BARN))
	body.add_child(_button("Back to the farm", close, LEAF))
	body.add_child(_button("Save", func():
		Game.save_game()
		Game.say("Farm saved")))
	body.add_child(_button("How to play", open.bind("help")))
	for entry in [["Volume", db_to_linear(AudioServer.get_bus_volume_db(0)), 0.0, 1.0, func(v): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.0001)))],
			["Mouse speed", Game.player.look_speed, 0.0008, 0.006, func(v): Game.player.look_speed = v]]:
		var row := HBoxContainer.new()
		var l := _label(entry[0])
		l.custom_minimum_size.x = 130
		row.add_child(l)
		var s := HSlider.new()
		s.min_value = entry[2]
		s.max_value = entry[3]
		s.step = 0.0001
		s.value = entry[1]
		s.size_flags_horizontal = SIZE_EXPAND_FILL
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		s.value_changed.connect(entry[4])
		row.add_child(s)
		body.add_child(row)
	body.add_child(_button("Full screen", func():
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)))
	body.add_child(_button("Save and quit", func():
		Game.save_game()
		get_tree().quit(), BARN))


func _help(body: Control) -> void:
	_header(body, "How to play")
	var s := _scroller()
	body.add_child(s[0])
	for part in [
		["Moving", "WASD to walk, mouse to look, Shift to run, Space to jump, C to crouch down to chicken level."],
		["Tools", "Keys 1 to 4 or the mouse wheel. Hand pets birds, scratch grain brings the flock running, mealworms earn trust, and the ball is for play. Left click uses the tool."],
		["Chickens", "Look at a bird and press E for its details. There you can name it, choose a mate, sell it or butcher it. Q picks it up."],
		["Daily chores", "Keep the feeder and waterer topped up. Fill your can at the red pump. Birds also forage for bugs all over the property, which saves on feed."],
		["Eggs", "Hens lay in the nest boxes on the right wall of the coop. Press E on a nest to gather. Sell eggs at the market stand, or hatch fertile ones."],
		["Breeding", "A hen lays fertile eggs for four days after courting with a rooster. Put a fertile egg in the incubator, or press Q on a nest so a hen sits on it. Eggs hatch in two days and chicks are grown at four."],
		["Better birds", "Chicks inherit traits from both parents with small changes, so breed your best. Some crosses create other breeds."],
		["Property", "The market sells more land, bigger coops and extra coops. You can also build at any signposted coop site. Every coop has its own roosts, nest boxes, feeder and waterer, and one refill tops up them all."],
		["Predators", "Foxes, raccoons, coyotes and bobcats prowl late at night. One grown rooster for every ten birds always drives them off. With fewer, you may lose a bird. You can also chase a predator away yourself by running at it."],
		["Pecking order", "Roosters spar to settle who is boss. Bigger, healthier, hardier birds usually win. Lower birds give way and leave the hens near a better rooster alone, unless you pick them as a mate."],
		["Rooster and hens", "A rooster keeps close to the hens of his coop and herds back any hen that strays. When he finds a bug he clucks \"tuk-tuk-tuk\" and holds it down for a hen to eat."],
		["Other poultry", "The market also sells ducks, guineas and turkeys. Each breeds with its own kind. Ducks swim in the pond, guineas roam in a gang and shriek at predators, and toms strut and gobble. Only roosters fight predators."],
		["Chicks", "Chicks stay in a brood beside their hen. Chicks from the incubator adopt a nearby hen."],
		["Goats", "Buy does and bucks at the market. They live in the open shed west of the house, with room for %d. Keep the rack filled with hay; they share the birds' water supply. You can also hand-feed them scratch grain: pick it with 2 and click a goat." % Game.GOAT_CAP],
		["Breeding goats", "A grown buck courts any grown doe that is well fed. Kids arrive three days later, sometimes as twins, and are grown at five days. The doe rests for two days before breeding again. Open a doe's details to choose her buck, or to keep her from breeding."],
		["Night", "Every bird goes home to roost at dusk. Press E at the house door to sleep until morning."],
		["Be a chicken", "Press V to become the nearest bird, or the one you're looking at. WASD to run, Space to flutter, E to peck, eat, drink, lay or roost, Q to cluck or crow. V again to be the farmer."],
	]:
		var c := _card()
		var col := VBoxContainer.new()
		col.add_child(_label(part[0], 20, BARN))
		col.add_child(_label(part[1], 17, INK, true))
		c.add_child(col)
		s[1].add_child(c)


# --- market ------------------------------------------------------------------

func _market(body: Control) -> void:
	_header(body, "Farm Market", ["Buy birds", "Buy goats", "Supplies", "Property", "Sell"])
	match tab:
		0: _market_birds(body)
		1: _market_goats(body)
		2: _market_supplies(body)
		3: _market_property(body)
		4: _market_sell(body)


## Refreshing rebuilds the window, so put the new list back where the old one was.
## Layout takes a few passes, and until the last one the list can look too short,
## which would push the position up. Some passes come a frame or two later (the
## details beside the list), so set it again after every pass for a moment.
## If the list really did get shorter (an animal was sold), it ends at the bottom.
func _keep_scroll(s: ScrollContainer) -> void:
	var bar := s.get_v_scroll_bar()
	var target := _scroll_at
	var state := {"restoring": target > 0}
	bar.value_changed.connect(func(v):
		if not state.restoring:
			_scroll_at = int(v))
	if not state.restoring:
		return
	var done := func():
		if state.restoring and is_instance_valid(bar):
			state.restoring = false
			_scroll_at = int(bar.value)
	bar.changed.connect(func():
		if state.restoring and bar.page > 0.0:
			bar.value = target) # clamped to the bottom if the list is shorter
	get_tree().create_timer(0.25).timeout.connect(done)
	# Clicking or scrolling before the list is ready takes over.
	for c: Control in [s, bar]:
		c.gui_input.connect(func(e):
			if e is InputEventMouseButton:
				state.restoring = false)


func _market_birds(body: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	var s := _scroller(330)
	row.add_child(s[0])
	_keep_scroll(s[0])
	var group := ""
	for id in Breeds.LIST:
		var species: String = Breeds.LIST[id].get("species", "chicken")
		if species != group:
			group = species
			s[1].add_child(_label(Breeds.SPECIES_NAMES[species], 20, BARN))
		var b := _button("%s   $%d" % [Breeds.LIST[id].name, Breeds.LIST[id].price], func():
			_pick = id
			_variety = 0
			refresh(), LEAF if id == _pick else Color.TRANSPARENT)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		s[1].add_child(b)
	var info: Dictionary = Breeds.LIST[_pick]
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var birds := HBoxContainer.new()
	birds.alignment = BoxContainer.ALIGNMENT_CENTER
	var dna := Breeds.make(_pick, _variety)
	birds.add_child(BirdPreview.new(dna, true, "adult", Vector2(330, 270)))
	birds.add_child(BirdPreview.new(dna, false, "adult", Vector2(330, 270)))
	col.add_child(birds)
	col.add_child(_label(info.name, 28, BARN))
	col.add_child(_label(info.about, 18, INK, true))
	col.add_child(_label("%s eggs, about %d a year.   Female %.1f lb, male %.1f lb.%s%s" % [Breeds.EGG_NAMES[info.egg], info.eggs, info.hen, info.roo, "" if info.comb == "none" else "   %s comb." % str(info.comb).capitalize(), "   US cross." if info.get("cross", false) else ""], 17, SOFT, true))
	var kinds := HFlowContainer.new()
	kinds.add_theme_constant_override("h_separation", 8)
	for i in info.v.size():
		kinds.add_child(_button(info.v[i][0], func():
			_variety = i
			refresh(), LEAF if i == _variety else Color.TRANSPARENT))
	col.add_child(kinds)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(_label("Coop %d/%d" % [Game.chickens.size(), Game.capacity()], 17, SOFT))
	var buy := HBoxContainer.new()
	var words: Array = Breeds.WORDS[info.get("species", "chicken")]
	for option in [[words[0], true, false], [words[1], false, false], ["Female %s" % words[2].to_lower(), true, true], ["Male %s" % words[2].to_lower(), false, true]]:
		var cost := Game.buy_price(_pick, option[2])
		buy.add_child(_button("%s  $%d" % [option[0], cost], func():
			Game.buy_chicken(_pick, _variety, option[1], option[2])
			refresh(), BARN, Game.money >= cost and Game.has_room()))
	col.add_child(buy)


func _market_goats(body: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	var list := VBoxContainer.new()
	list.custom_minimum_size.x = 330
	row.add_child(list)
	for id in GoatBreeds.LIST:
		var b := _button("%s   $%d" % [GoatBreeds.LIST[id].name, GoatBreeds.LIST[id].price], func():
			_goat_pick = id
			_coat = 0
			refresh(), LEAF if id == _goat_pick else Color.TRANSPARENT)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		list.add_child(b)
	var info: Dictionary = GoatBreeds.LIST[_goat_pick]
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var pair := HBoxContainer.new()
	pair.alignment = BoxContainer.ALIGNMENT_CENTER
	var dna := GoatBreeds.make(_goat_pick, _coat)
	pair.add_child(BirdPreview.new(dna, true, "adult", Vector2(330, 270)))
	pair.add_child(BirdPreview.new(dna, false, "adult", Vector2(330, 270)))
	col.add_child(pair)
	col.add_child(_label(info.name, 28, BARN))
	col.add_child(_label(info.about, 18, INK, true))
	col.add_child(_label("Doe %d lb, buck %d lb." % [info.doe, info.buck], 17, SOFT))
	var coats := HFlowContainer.new()
	coats.add_theme_constant_override("h_separation", 8)
	for i in info.coats.size():
		coats.add_child(_button(info.coats[i][0], func():
			_coat = i
			refresh(), LEAF if i == _coat else Color.TRANSPARENT))
	col.add_child(coats)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	col.add_child(_label("Goat shed %d/%d.   Goats eat hay, sold under Supplies." % [Game.goats.size(), Game.GOAT_CAP], 17, SOFT))
	var buy := HBoxContainer.new()
	for option in [["Doe", true, false], ["Buck", false, false], ["Doe kid", true, true], ["Buck kid", false, true]]:
		var cost := Game.goat_price(_goat_pick, option[2])
		buy.add_child(_button("%s  $%d" % [option[0], cost], func():
			Game.buy_goat(_goat_pick, _coat, option[1], option[2])
			refresh(), BARN, Game.money >= cost and Game.goats.size() < Game.GOAT_CAP))
	col.add_child(buy)


func _offer(box: Control, name_text: String, about: String, button_text: String, action: Callable, enabled := true) -> void:
	var c := _card()
	var row := HBoxContainer.new()
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	col.add_child(_label(name_text, 20))
	col.add_child(_label(about, 16, SOFT))
	row.add_child(col)
	var b := _button(button_text, func():
		action.call()
		refresh(), BARN, enabled)
	b.custom_minimum_size.x = 150
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(b)
	c.add_child(row)
	box.add_child(c)


func _market_supplies(body: Control) -> void:
	var s := _scroller()
	body.add_child(s[0])
	_keep_scroll(s[0])
	for id in Game.SUPPLIES:
		var item: Dictionary = Game.SUPPLIES[id]
		_offer(s[1], item.name, "%s. You have %d." % [item.about, Game.stock["feed" if id == "bulk" else id]], "$%d" % item.cost, Game.buy_supply.bind(id), Game.money >= item.cost)
	if Game.incubator_level + 1 < Game.INCUBATORS.size():
		var c: Dictionary = Game.INCUBATORS[Game.incubator_level + 1]
		_offer(s[1], "Bigger incubator", "Holds %d eggs" % c.cap, "$%d" % c.cost, Game.upgrade_incubator, Game.money >= c.cost)
	else:
		_offer(s[1], "Bigger incubator", "You have the largest incubator", "Owned", refresh, false)


func _market_property(body: Control) -> void:
	var s := _scroller()
	body.add_child(s[0])
	_keep_scroll(s[0])
	if Game.land + 1 < Game.LAND.size():
		var next: Dictionary = Game.LAND[Game.land + 1]
		_offer(s[1], "More land", "Moves the fence out: %d by %d metres, up from %d by %d" % [next.half * 2, next.half * 2, Game.LAND[Game.land].half * 2, Game.LAND[Game.land].half * 2], "$%d" % next.cost, Game.buy_land, Game.money >= next.cost)
	else:
		_offer(s[1], "More land", "You own the whole valley", "Owned", refresh, false)
	for i in Game.coops.size():
		var level := int(Game.coops[i].level)
		var where: String = World.SITES[int(Game.coops[i].site)].name
		if level + 1 < Game.COOPS.size():
			var c: Dictionary = Game.COOPS[level + 1]
			_offer(s[1], "Upgrade coop %d (%s)" % [i + 1, where], "%d birds and %d nest boxes, up from %d and %d" % [c.cap, c.nests, Game.COOPS[level].cap, Game.COOPS[level].nests], "$%d" % c.cost, Game.upgrade_coop.bind(i), Game.money >= c.cost)
		else:
			_offer(s[1], "Coop %d (%s)" % [i + 1, where], "Fully upgraded: %d birds" % Game.COOPS[level].cap, "Owned", refresh, false)
	for i in range(1, World.SITES.size()):
		if not Game.coops.any(func(c): return int(c.site) == i):
			var site: Dictionary = World.SITES[i]
			var ready: bool = i in Game.open_sites()
			_offer(s[1], "Build a coop: %s" % site.name, "Room for %d more birds, with %d nest boxes" % [Game.COOPS[0].cap, Game.COOPS[0].nests] if ready else "Needs more land first", "$%d" % site.cost, Game.build_coop.bind(i), ready and Game.money >= site.cost)


func _market_sell(body: Control) -> void:
	var s := _scroller()
	body.add_child(s[0])
	_keep_scroll(s[0])
	var total := 0.0
	var plain := 0.0
	var fertile := 0
	for e in Game.eggs:
		total += Game.egg_price(e)
		if e.fertile:
			fertile += 1
		else:
			plain += Game.egg_price(e)
	_offer(s[1], "All eggs in your basket", "%d eggs, %d of them fertile" % [Game.eggs.size(), fertile], "Sell $%d" % roundi(total), Game.sell_eggs.bind(false), not Game.eggs.is_empty())
	_offer(s[1], "Eating eggs only", "Keeps your fertile eggs for hatching", "Sell $%d" % roundi(plain), Game.sell_eggs.bind(true), plain > 0.0)
	_offer(s[1], "Chicken meat", "%.1f lb at $%d a pound" % [Game.meat, Game.MEAT_PRICE], "Sell $%d" % roundi(Game.meat * Game.MEAT_PRICE), Game.sell_meat, Game.meat > 0.0)
	for c in Game.chickens:
		_offer(s[1], c.title, "%s %s, %s" % [Breeds.title(c.dna), c.kind_name().to_lower(), Breeds.stars(c.dna)], "Sell $%d" % roundi(c.value()), Game.sell_chicken.bind(c))
	for g in Game.goats:
		_offer(s[1], g.title, "%s goat, %s%s" % [GoatBreeds.title(g.dna), g.kind_name().to_lower(), ", expecting" if g.pregnant() else ""], "Sell $%d" % roundi(g.value()), Game.sell_goat.bind(g))


# --- flock -------------------------------------------------------------------

func _flock(body: Control) -> void:
	if tab == 1:
		_herd(body)
		return
	_header(body, "Your Flock  %d/%d" % [Game.chickens.size(), Game.capacity()], ["Birds", "Goats"])
	if subject == null or not is_instance_valid(subject) or subject not in Game.chickens:
		subject = Game.chickens[0] if not Game.chickens.is_empty() else null
	if subject == null:
		body.add_child(_label("No birds yet. Visit the market stand to buy some.", 20))
		return
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	var s := _scroller(320)
	row.add_child(s[0])
	_keep_scroll(s[0])
	for c in Game.chickens:
		var b := _button("%s\n%s %s" % [c.title, Breeds.title(c.dna), c.kind_name().to_lower()], func():
			subject = c
			refresh(), LEAF if c == subject else Color.TRANSPARENT)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.y = 62
		s[1].add_child(b)
	_bird_details(row, subject)


func _name_box(who: Control, animal: Node3D) -> void:
	who.add_child(_label("Name (click to change)", 15, SOFT))
	var name_row := HBoxContainer.new()
	var edit := LineEdit.new()
	edit.text = animal.title
	edit.max_length = 24
	edit.size_flags_horizontal = SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 24)
	var rename := func(_text := ""):
		var fresh := edit.text.strip_edges()
		if fresh != "" and fresh != animal.title:
			animal.title = fresh
			Game.say("Say hello to %s" % fresh)
		refresh()
	edit.text_submitted.connect(rename)
	name_row.add_child(edit)
	name_row.add_child(_button("Save name", rename, LEAF))
	who.add_child(name_row)


func _herd(body: Control) -> void:
	_header(body, "Your Goats  %d/%d" % [Game.goats.size(), Game.GOAT_CAP], ["Birds", "Goats"])
	if not is_instance_valid(goat) or goat not in Game.goats:
		goat = Game.goats[0] if not Game.goats.is_empty() else null
	if goat == null:
		body.add_child(_label("No goats yet. Visit the market stand to buy some.", 20))
		return
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	var s := _scroller(320)
	row.add_child(s[0])
	_keep_scroll(s[0])
	for g in Game.goats:
		var b := _button("%s\n%s %s" % [g.title, GoatBreeds.title(g.dna), g.kind_name().to_lower()], func():
			goat = g
			refresh(), LEAF if g == goat else Color.TRANSPARENT)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size.y = 62
		s[1].add_child(b)
	_goat_details(row, goat)


func _goat_details(row: Control, g: Goat) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	col.add_child(top)
	top.add_child(BirdPreview.new(g.dna, g.female, g.stage(), Vector2(290, 260)))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(who)
	_name_box(who, g)
	who.add_child(_label("%s, %s" % [GoatBreeds.title(g.dna), str(g.dna.coat[0]).to_lower()], 20, BARN, true))
	who.add_child(_label("%s, %.1f days old, %d lb. Now %s." % [g.kind_name(), g.age, roundi(g.weight()), g.DOING[g.state]], 17, INK, true))
	var status := "Grown at %d days." % Goat.ADULT_DAYS
	if g.pregnant():
		status = "Expecting kids in %.1f days." % (g.due / 24.0) if g.due > 0.0 else "Ready to give birth, but the goat shed is full."
	elif g.stage() == "adult":
		status = "Courts does that are ready to breed."
		if g.female:
			if g.mate == Goat.NO_BUCK:
				status = "Kept from breeding."
			elif g.rest > 0.0:
				status = "Resting for %.1f more days before she can breed." % g.rest
			elif g.food <= 30.0 or g.health <= 40.0:
				status = "Too hungry or weak to breed. Feed her first."
			elif Game.goats.size() >= Game.GOAT_CAP:
				status = "Ready to breed, but the goat shed is full."
			else:
				status = "Ready to breed." if Game.goats.any(func(o): return o.can_court(g)) else "Ready to breed: needs a grown buck."
	who.add_child(_label(status, 17, SOFT, true))
	who.add_child(_label("Market value $%d" % roundi(g.value()), 17, LEAF))

	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 26)
	col.add_child(both)
	var needs := VBoxContainer.new()
	needs.size_flags_horizontal = SIZE_EXPAND_FILL
	both.add_child(needs)
	for n in [["Food", g.food], ["Water", g.water], ["Happiness", g.happy], ["Health", g.health], ["Trust", g.bond]]:
		needs.add_child(_meter(n[0], n[1], 100.0))
	var genes := VBoxContainer.new()
	genes.size_flags_horizontal = SIZE_EXPAND_FILL
	both.add_child(genes)
	for k in GoatBreeds.GENES:
		genes.add_child(_meter(GoatBreeds.GENE_NAMES[k], g.dna.genes[k] - 0.5, 1.5, "%d" % roundi(g.dna.genes[k] * 100)))

	if g.female and g.stage() == "adult":
		col.add_child(_label("Breed with", 17, SOFT))
		var bucks := HFlowContainer.new()
		bucks.add_theme_constant_override("h_separation", 8)
		bucks.add_theme_constant_override("v_separation", 6)
		var options := [["Any buck", Goat.ANY_BUCK], ["None", Goat.NO_BUCK]]
		for o in Game.goats:
			if not o.female and o.stage() == "adult":
				options.append([o.title, o.id])
		for option in options:
			bucks.add_child(_button(option[0], func():
				g.mate = option[1]
				refresh(), LEAF if g.mate == option[1] else Color.TRANSPARENT))
		col.add_child(bucks)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	var acts := HBoxContainer.new()
	acts.add_child(_button("Sell $%d" % roundi(g.value()), func():
		_ask("Sell %s for $%d?" % [g.title, roundi(g.value())], "Sell", func():
			Game.sell_goat(g)
			refresh())))
	col.add_child(acts)


func _bird_details(row: Control, c: Chicken) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	col.add_child(top)
	top.add_child(BirdPreview.new(c.dna, c.female, c.stage(), Vector2(290, 260)))
	var who := VBoxContainer.new()
	who.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(who)
	_name_box(who, c)
	who.add_child(_label("%s, %s" % [Breeds.title(c.dna), c.dna.variety], 20, BARN, true))
	who.add_child(_label("%s, %.1f days old, %.1f lb. Now %s." % [c.kind_name(), c.age, c.weight(), c.DOING[c.state]], 17, INK, true))
	var status := "Lays %s eggs." % str(Breeds.EGG_NAMES[c.dna.egg]).to_lower()
	if c.female and c.stage() == "adult":
		status += " Next egg %d%%. " % mini(roundi(c.lay * 100), 100)
		status += "Fertile for %.1f more days." % c.sire_days if c.sire_days > 0 else "Not fertile: needs a %s." % str(Breeds.WORDS[c.species()][1]).to_lower()
	elif not c.female:
		status = "Carries the gene for %s eggs." % str(Breeds.EGG_NAMES[c.dna.egg]).to_lower()
	who.add_child(_label(status, 17, SOFT, true))
	if c.is_rooster():
		var order := Game.pecking_order()
		var beaten := order.filter(func(o): return o != c and Game.outranks(c, o)).map(func(o): return o.title)
		who.add_child(_label("Pecking order: %d of %d%s" % [order.find(c) + 1, order.size(), ". Beat %s." % ", ".join(beaten.slice(0, 3)) if not beaten.is_empty() else ""], 17, INK, true))
	var chicks := c.my_chicks()
	if not chicks.is_empty():
		who.add_child(_label("Raising %d chick%s" % [chicks.size(), "" if chicks.size() == 1 else "s"], 17, INK))
	who.add_child(_label("Market value $%d" % roundi(c.value()), 17, LEAF))

	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 26)
	col.add_child(both)
	var needs := VBoxContainer.new()
	needs.size_flags_horizontal = SIZE_EXPAND_FILL
	both.add_child(needs)
	for n in [["Food", c.food], ["Water", c.water], ["Happiness", c.happy], ["Health", c.health], ["Trust", c.bond]]:
		needs.add_child(_meter(n[0], n[1], 100.0))
	var genes := VBoxContainer.new()
	genes.size_flags_horizontal = SIZE_EXPAND_FILL
	both.add_child(genes)
	for g in Breeds.GENES:
		genes.add_child(_meter(Breeds.GENE_NAMES[g], c.dna.genes[g] - 0.5, 1.5, "%d" % roundi(c.dna.genes[g] * 100)))

	if c.stage() == "adult":
		col.add_child(_label("Mate", 17, SOFT))
		var mates := HFlowContainer.new()
		mates.add_theme_constant_override("h_separation", 8)
		mates.add_theme_constant_override("v_separation", 6)
		mates.add_child(_button("Any", _set_mate.bind(c, null), LEAF if c.mate == 0 else Color.TRANSPARENT))
		var shown := 0
		for o in Game.chickens:
			if o.female != c.female and o.species() == c.species() and o.stage() == "adult" and shown < 8:
				shown += 1
				mates.add_child(_button(o.title, _set_mate.bind(c, o), LEAF if c.mate == o.id else Color.TRANSPARENT))
		col.add_child(mates)
	var fill := Control.new()
	fill.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(fill)
	var acts := HBoxContainer.new()
	acts.add_child(_button("Play as %s" % c.title, func():
		close()
		Game.player.be(c), LEAF))
	acts.add_child(_button("Sell $%d" % roundi(c.value()), func():
		_ask("Sell %s for $%d?" % [c.title, roundi(c.value())], "Sell", func():
			Game.sell_chicken(c)
			refresh())))
	var pounds := c.meat_yield()
	acts.add_child(_button("Butcher", func():
		_ask("Butcher %s? You'll get about %.1f lb of meat, worth $%d. This can't be undone." % [c.title, pounds, roundi(pounds * Game.MEAT_PRICE)], "Butcher", func():
			Game.butcher(c)
			refresh()), BARN, pounds > 0.0))
	col.add_child(acts)


func _set_mate(c: Chicken, other: Chicken) -> void:
	for o in Game.chickens:
		if o.mate == c.id:
			o.mate = 0
	if other:
		for o in Game.chickens:
			if o.mate == other.id:
				o.mate = 0
		other.mate = c.id
		c.mate = other.id
		var hen := c if c.female else other
		hen.sire_days = 0.0 # start fresh with the chosen partner
		Game.say("%s and %s are now a pair" % [c.title, other.title])
	else:
		c.mate = 0
	refresh()


# --- eggs and book -----------------------------------------------------------

func _eggs(body: Control) -> void:
	_header(body, "Eggs and Incubator")
	var at_bench: bool = Game.player.position.distance_to(Game.world.incubator_pos) < 5.0
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 22)
	body.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(left)
	left.add_child(_label("Basket: %d eggs" % Game.eggs.size(), 22, BARN))
	if not at_bench:
		left.add_child(_label("Take fertile eggs to the incubator beside the house to hatch them.", 16, SOFT, true))
	var s := _scroller()
	left.add_child(s[0])
	_keep_scroll(s[0])
	var sorted := Game.eggs.duplicate()
	sorted.sort_custom(func(a, b): return a.fertile and not b.fertile)
	for e in sorted:
		var about := "Fertile: %s %s" % [Breeds.title(e.dna), str(Breeds.WORDS[Breeds.species_of(e.dna)][2]).to_lower()] if e.fertile else "Eating egg"
		_offer(s[1], "%s egg from %s" % [Breeds.EGG_NAMES[e.shell], e.mother], "%s, worth $%.1f" % [about, Game.egg_price(e)], "Incubate" if e.fertile else "Not fertile", Game.incubate_egg.bind(e), e.fertile and at_bench)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(right)
	right.add_child(_label("Incubator: %d/%d" % [Game.incubator.size(), Game.INCUBATORS[Game.incubator_level].cap], 22, BARN))
	if not Game.has_room():
		right.add_child(_label("The coop is full, so eggs will wait to hatch.", 16, BARN, true))
	var s2 := _scroller()
	right.add_child(s2[0])
	for e in Game.incubator:
		var c := _card()
		var col := VBoxContainer.new()
		col.add_child(_label("%s %s" % [Breeds.title(e.dna), str(Breeds.WORDS[Breeds.species_of(e.dna)][2]).to_lower()]))
		var left_hours := maxf(Game.HATCH_HOURS - e.progress, 0.0)
		col.add_child(_meter("%d hours left" % ceili(left_hours), e.progress, Game.HATCH_HOURS, "%d%%" % mini(roundi(e.progress / Game.HATCH_HOURS * 100), 100)))
		c.add_child(col)
		s2[1].add_child(c)


func _book(body: Control) -> void:
	_header(body, "Farm Book", ["Breeds %d/%d" % [Game.owned.size(), Breeds.LIST.size()], "Bugs %d/%d" % [Game.bugs_eaten.size(), BugTypes.LIST.size()], "Records"])
	var s := _scroller()
	body.add_child(s[0])
	_keep_scroll(s[0])
	if tab == 2:
		for line in ["Eggs laid: %d" % Game.stats.laid, "Chicks hatched: %d" % Game.stats.hatched, "Goat kids born: %d" % Game.stats.get("kids", 0), "Birds sold: %d" % Game.stats.sold, "Birds butchered: %d" % Game.stats.butchered, "Predators driven off: %d" % Game.stats.get("defended", 0), "Birds lost to predators: %d" % Game.stats.get("lost", 0), "Total earned: $%d" % Game.stats.earned]:
			s[1].add_child(_label(line, 22))
		return
	var grid := GridContainer.new()
	grid.columns = 2 if tab == 0 else 3
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	s[1].add_child(grid)
	if tab == 0:
		for id in Breeds.LIST:
			var b: Dictionary = Breeds.LIST[id]
			var c := _card()
			var col := VBoxContainer.new()
			col.add_child(_label("%s%s" % [b.name, "   (raised)" if Game.owned.has(id) else ""], 20, LEAF if Game.owned.has(id) else INK))
			var note: String = b.about
			for r in Breeds.RECIPES:
				if r[2] == id:
					note += " Cross %s with %s." % [Breeds.LIST[r[0]].name, Breeds.LIST[r[1]].name]
			if id == "easter_egger":
				note += " Cross an Ameraucana with another breed."
			col.add_child(_label(note, 16, SOFT, true))
			c.add_child(col)
			grid.add_child(c)
	else:
		for id in BugTypes.LIST:
			var b: Dictionary = BugTypes.LIST[id]
			var n := int(Game.bugs_eaten.get(id, 0))
			var c := _card()
			var col := VBoxContainer.new()
			col.add_child(_label(b.name, 20, LEAF if n > 0 else INK))
			col.add_child(_label("Eaten %d   Food %d\nOut from %d:00 to %d:00" % [n, b.food, b.from, b.to], 16, SOFT))
			c.add_child(col)
			grid.add_child(c)
