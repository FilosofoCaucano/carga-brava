class_name Screens
extends Control
## Menu, map, workshop, pause and result screens. They only read the game and call its actions.

var game: Node                 ## The Game node.
var map := MapView.new()

var _current := ""


func setup(owner_game: Node) -> void:
	game = owner_game
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func current() -> String:
	return _current


func close() -> void:
	_current = ""
	for c in get_children():
		if c == map:
			continue
		c.queue_free()
	if map.get_parent():
		map.get_parent().remove_child(map)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(map) and map.get_parent() == null:
		map.free()


func _shade(alpha := 0.55) -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.05, 0.06, alpha)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)


func _card(width: float) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.INK_SOLID, 20, 26))
	center.add_child(panel)
	var col := UiKit.column(14)
	panel.add_child(col)
	return col


func _focus_first(root: Node) -> void:
	var b := root.find_children("*", "Button", true, false)
	if b and not DisplayServer.is_touchscreen_available():
		(b[0] as Button).grab_focus.call_deferred()


func show_loading() -> ProgressBar:
	close()
	_current = "loading"
	var back := ColorRect.new()
	back.color = UiKit.INK_SOLID
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var col := UiKit.column(18)
	center.add_child(col)
	var title := UiKit.label("Carga Brava", 72, 900, UiKit.YELLOW)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var bar := UiKit.bar(0.0, 14)
	bar.custom_minimum_size.x = 420
	col.add_child(bar)
	var note := UiKit.label(tr("loading"), 22, 500, UiKit.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(note)
	return bar


func show_home() -> void:
	close()
	_current = "home"
	var side := UiKit.column(16)
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.offset_left = 70
	side.offset_right = 500
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(side)
	var title := UiKit.label("Carga\nBrava", 104, 900)
	title.add_theme_constant_override("line_spacing", -34)
	title.add_theme_constant_override("outline_size", 14)
	title.add_theme_color_override("font_outline_color", UiKit.INK_SOLID)
	side.add_child(title)
	var sub := UiKit.label(tr("subtitle"), 23, 700)
	sub.add_theme_constant_override("outline_size", 8)
	sub.add_theme_color_override("font_outline_color", UiKit.INK_SOLID)
	side.add_child(sub)
	var go := UiKit.button(tr("continue" if game.has_progress() else "drive"), game.play, true)
	go.custom_minimum_size = Vector2(300, 76)
	go.add_theme_font_size_override("font_size", 32)
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	side.add_child(go)
	var languages := UiKit.row()
	for code: String in ["es", "en", "pt"]:
		languages.add_child(UiKit.button({"es": "Español", "en": "English", "pt": "Português"}[code],
			game.set_language.bind(code), false))
	side.add_child(languages)
	_focus_first(side)


func _option_row(col: VBoxContainer, title: String, options: Array, chosen: Variant, action: Callable) -> void:
	var r := UiKit.row()
	var name_label := UiKit.label(title, 21, 600, UiKit.MUTED)
	name_label.custom_minimum_size.x = 130
	r.add_child(name_label)
	for o: Array in options:
		var b := UiKit.button(o[1], action.bind(o[0]), o[0] == chosen)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 52
		r.add_child(b)
	col.add_child(r)


func show_pause() -> void:
	close()
	_current = "pause"
	_shade()
	var col := _card(640)
	col.add_child(UiKit.label(tr("paused"), 36, 800))
	var save: SaveGame = game.save
	var ways := [["slide", tr("slide")], ["arrows", tr("arrows")]]
	if TiltSteering.available():
		ways.append(["tilt", tr("tilt")])
	_option_row(col, tr("steering"), ways, save.steering, game.set_steering)
	_option_row(col, tr("camera"), [[0, tr("cam_0")], [1, tr("cam_1")], [2, tr("cam_2")]], save.camera, game.set_camera)
	_option_row(col, tr("sound"), [[true, tr("on")], [false, tr("off")]], save.sound, game.set_sound)
	var stations := [[0, tr("off")]]
	for i in Radio.STATIONS.size():
		stations.append([i + 1, tr(Radio.STATIONS[i].genre)])
	_option_row(col, tr("radio"), stations, save.radio, game.set_radio)
	_option_row(col, tr("language"), [["es", "Español"], ["en", "English"], ["pt", "Português"]], save.language, game.set_language)
	col.add_child(UiKit.paragraph(tr("keys_help"), 18))
	var r := UiKit.row()
	for b: Button in [UiKit.button(tr("back_on_road"), game.return_to_road), UiKit.button(tr("back_to_game"), game.play, true)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(b)
	col.add_child(r)
	_focus_first(r)


## rows: [[text, amount], ...] shown as a receipt. actions: [[text, callable], ...]; the first is the main one.
func show_dialog(title: String, body: String, rows: Array, actions: Array, note := "") -> void:
	close()
	_current = "dialog"
	_shade()
	var col := _card(520)
	col.add_child(UiKit.label(title, 36, 800))
	if body != "":
		col.add_child(UiKit.paragraph(body, 22))
	for item: Array in rows:
		var r := UiKit.row()
		var last: bool = item == rows[-1]
		var what := UiKit.label(item[0], 22, 700 if last else 500, UiKit.WHITE if last else UiKit.MUTED)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(what)
		r.add_child(UiKit.label(SaveGame.pesos(item[1]), 26 if last else 22, 800, UiKit.YELLOW if last else UiKit.WHITE))
		col.add_child(r)
	if note != "":
		col.add_child(UiKit.paragraph(note, 20))
	var buttons := UiKit.row()
	for i in actions.size():
		var b := UiKit.button(actions[i][0], actions[i][1], i == 0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(b)
	col.add_child(buttons)
	_focus_first(buttons)


func _side_panel(width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.INK_SOLID, 0, 20))
	panel.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	panel.offset_left = -width
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 14
	panel.add_child(scroll)
	var col := UiKit.column(12)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(col)
	return col


func _header(col: VBoxContainer, title: String) -> void:
	var r := UiKit.row()
	var t := UiKit.label(title, 28, 800)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(t)
	r.add_child(UiKit.button(tr("close"), game.play))
	col.add_child(r)


func show_map(picked: Site = null) -> void:
	close()
	_current = "map"
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.offset_right = -400
	add_child(map)
	map.fit()
	var modes := UiKit.row(6)
	modes.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	modes.offset_left = 18
	modes.offset_top = -74
	for m: String in ["short", "gentle"]:
		modes.add_child(UiKit.button(tr(m), game.set_gps_mode.bind(m), game.save.gps == m))
	add_child(modes)
	var legend := UiKit.column(2)
	legend.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	legend.offset_left = 20
	legend.offset_top = 16
	var level: int = RoadData.REGIONS[RoadData.region].LEVEL
	legend.add_child(UiKit.label("%s, %s" % [tr("region_" + RoadData.region), tr("zone_%d" % level)], 22, 800, World.LEVEL_COLORS[level - 1].lightened(0.25)))
	for kind: String in ["depot", "fuel", "shop", "gate"]:
		legend.add_child(UiKit.label("●  " + tr(kind), 18, 700, MapView.DOTS[kind]))
	add_child(legend)

	var col := _side_panel(400)
	_header(col, SaveGame.pesos(game.save.money))
	if picked:
		var c := _boxed(col)
		c.add_child(UiKit.label(picked.title, 23, 800))
		c.add_child(UiKit.button(tr("go_here"), game.go_to.bind(picked), true))
	elif game.save.job.is_empty() and game.navigator.target:
		col.add_child(UiKit.button(tr("clear_target"), game.go_to.bind(null)))
	if game.save.job.is_empty():
		col.add_child(UiKit.paragraph(tr("map_help"), 19))
		for o: Dictionary in game.offers:
			_job_card(col, o, false)
	else:
		_job_card(col, game.save.job, true)
	_focus_first(col)


func _boxed(col: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiKit.box(UiKit.PANEL, 14, 14))
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(panel)
	var inner := UiKit.column(6)
	panel.add_child(inner)
	return inner


func _job_card(col: VBoxContainer, job: Dictionary, active: bool) -> void:
	var c := _boxed(col)
	var net: RoadNetwork = game.world.net
	var top := UiKit.row()
	var what := UiKit.label("%s, %d t" % [tr("cargo_" + job.cargo), roundi(job.tons)], 22, 800)
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(what)
	top.add_child(UiKit.label(SaveGame.pesos(int(job.pay)), 22, 800, UiKit.YELLOW))
	c.add_child(top)
	c.add_child(UiKit.paragraph("%s → %s" % [net.site(job.from).title, net.site(job.to).title], 18, UiKit.WHITE))
	var facts := ("%.1f km" % (job.distance / 1000.0)).replace(".", ",")
	if JobBoard.CARGO[job.cargo].get("fragile", false):
		facts += ", " + tr("fragile")
	if JobBoard.CARGO[job.cargo].get("urgent", false):
		facts += ", " + tr("urgent")
	c.add_child(UiKit.label(facts, 18, 500, UiKit.MUTED))
	if active:
		c.add_child(UiKit.button(tr("drop_job"), game.drop_job))
	else:
		c.add_child(UiKit.button(tr("accept"), game.accept_job.bind(job), true))


func _difficulty(spec: TruckSpec) -> Label:
	return UiKit.label("●  " + tr("level_%d" % spec.level), 18, 700, World.LEVEL_COLORS[spec.level - 1].lightened(0.2))


## Buys the truck, or shows how much is missing.
func _price(card: VBoxContainer, spec: TruckSpec) -> void:
	var money: int = game.save.money
	if money >= spec.price:
		card.add_child(UiKit.button("%s  %s" % [tr("buy"), SaveGame.pesos(spec.price)], game.buy_truck.bind(spec.id), true))
		return
	var r := UiKit.row()
	var price := UiKit.label(SaveGame.pesos(spec.price), 21, 800)
	price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(price)
	r.add_child(UiKit.label(tr("missing") % SaveGame.pesos(spec.price - money), 18, 500, UiKit.MUTED))
	card.add_child(r)
	card.add_child(UiKit.bar(clampf(float(money) / spec.price, 0.0, 1.0)))


func show_shop() -> void:
	close()
	_current = "shop"
	var col := _side_panel(430)
	_header(col, SaveGame.pesos(game.save.money))
	_my_truck(_boxed(col))
	for id: String in TruckSpec.IDS:
		if id == game.save.truck:
			continue
		var spec := TruckSpec.of(id)
		var c := _boxed(col)
		c.add_child(UiKit.label("%s  ·  %d t" % [spec.title, roundi(spec.capacity)], 23, 800))
		c.add_child(_difficulty(spec))
		c.add_child(UiKit.paragraph("%s. %s" % [tr("family_" + id), tr("about_" + id)], 18))
		if id not in game.save.owned:
			_price(c, spec)
			continue
		c.add_child(UiKit.button(tr("drive"), game.choose_truck.bind(id)))
		if game.save.job:
			c.add_child(UiKit.paragraph(tr("leaves_job"), 17))
	_focus_first(col)


## The truck in use: repair, colour and chiva drawings.
func _my_truck(card: VBoxContainer) -> void:
	var save: SaveGame = game.save
	var spec := TruckSpec.of(save.truck)
	var health: float = save.condition[save.truck]
	card.add_theme_constant_override("separation", 12)
	var top := UiKit.row()
	var title := UiKit.label("%s  ·  %d t" % [spec.title, roundi(spec.capacity)], 23, 800, UiKit.YELLOW)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	card.add_child(top)
	card.add_child(_difficulty(spec))
	if health > 99.0:
		top.add_child(UiKit.label(tr("like_new"), 18, 600, UiKit.GREEN))
	else:
		card.add_child(UiKit.button("%s (%d %%)  %s" % [tr("fix"), roundi(health), SaveGame.pesos(game.repair_cost())], game.repair, true))
	var colors := UiKit.row(8)
	for i in TruckSpec.PAINTS.size():
		var b := UiKit.button("", game.choose_paint.bind(i))
		b.custom_minimum_size = Vector2(52, 52)
		for state: String in ["normal", "hover", "pressed"]:
			var s := UiKit.box(MathX.rgb(TruckSpec.PAINTS[i]), 26, 0)
			s.border_color = UiKit.WHITE
			s.set_border_width_all(4 if i == int(save.paint[save.truck]) else 0)
			b.add_theme_stylebox_override(state, s)
		colors.add_child(b)
	card.add_child(colors)
	var chiva := int(save.chiva[save.truck])
	var art := UiKit.button(tr("chiva_off") if chiva == 1 else tr("chiva"), game.toggle_chiva)
	if chiva == 0:
		art.text += "  " + SaveGame.pesos(TruckSpec.CHIVA_PRICE)
		art.disabled = save.money < TruckSpec.CHIVA_PRICE
	card.add_child(art)
