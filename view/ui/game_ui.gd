extends Control
## The game's HUD, SimCity-style: a slim top bar of stats, a left rail for
## views and camera, a bottom build dock (pick a category, then click or drag
## a tile onto the ground), a floating card for whatever is selected, a big
## play button, and pop-up windows for the club and settings.
## Reads game state from `m` (view/main.gd) and calls its commands.

const Icon := preload("res://view/ui/icons.gd")
const HistoryWindow := preload("res://view/ui/history_window.gd")
const LeagueWindow := preload("res://view/ui/league_window.gd")
const Badge := preload("res://view/ui/badge.gd")
const ClubSetup := preload("res://view/ui/club_setup.gd")
const Menu := preload("res://view/ui/menu.gd")
const StadiumRendererRef := preload("res://view/stadium_renderer.gd")

const C_PANEL := Color(0.07, 0.09, 0.12, 0.88)
const C_PANEL_2 := Color(0.12, 0.15, 0.19, 0.95)
const C_LINE := Color(1, 1, 1, 0.08)
const C_TEXT := Color(0.93, 0.94, 0.96)
const C_MUTED := Color(0.62, 0.66, 0.72)
const C_ACCENT := Color(1.0, 0.78, 0.25)
const C_GOOD := Color(0.45, 0.88, 0.5)
const C_BAD := Color(1.0, 0.5, 0.42)

## Build categories per layer: [id, label, icon, [item ids]]
const DOCK := {
	"stadium": [
		["stands", "Stands", "stands_cat", ["pitch", "stand", "vomitory", "tunnel", "gate", "floodlight"]],
		["bowl", "In the bowl", "bowl_cat", ["video_board", "ribbon_board", "scoreboard", "sound_system", "exec_boxes", "press_box", "directors_box", "access_platform"]],
		["transport", "Transport", "transport_cat", ["car_park", "multi_storey", "bus_stop", "taxi_rank", "train_station", "entrance"]],
		["site", "Roads & paths", "road_cat", ["road", "path_poured", "path_concrete", "path_brick", "path_cobble", "path_gravel", "path_setts", "path_tarmac", "path_resin", "path_timber", "path_herringbone", "path_stretcher", "path_basket"]],
		["green", "Landscaping", "green_cat", ["tree_oak", "tree_birch", "tree_pine", "tree_plane", "tree_poplar", "tree_fir", "tree_bush", "hedge", "hedge_tall", "hedge_wild", "flowers", "flowers_club", "bench", "bench_stone", "bin", "lamp", "lamp_heritage", "lamp_banner", "flagpole", "flagpole_stripes", "fence", "fence_palisade", "wall_brick", "lawn_stripes", "bank", "bank_high", "bike_rack", "bollards", "planter", "signpost"]],
		["around", "Around", "around_cat", ["clubhouse", "tea_bar", "statue", "memorial", "club_gates", "ground_sign", "footbridge", "atrium", "fountain", "fan_park", "training_pitch", "score_tower", "megastore", "offices", "academy", "ticket_office", "museum", "hotel"]],
		["land", "Land", "land_cat", ["land_N", "land_S", "land_E", "land_W"]],
		["looks", "Looks", "looks_cat", []],
	],
	"concourse": [
		["food", "Food & drink", "food_cat", ["kiosk", "bar"]],
		["services", "Services", "services_cat", ["restroom", "first_aid"]],
		["access", "Stairs & lifts", "access_cat", ["stairs", "spiral_ramp", "escalator", "lift"]],
		["shops", "Shops & fans", "shops_cat", ["merch", "fan_zone"]],
	],
	"underground": [
		["under", "Underground", "transport_cat", ["garage", "subway", "plant_room", "player_parking"]],
	],
}
const SURROUND_NAMES := { "town": "Town", "riverside": "Riverside", "lakeside": "Lakeside", "mountains": "Mountains",
	"city_edge": "City edge", "suburban": "Suburbs", "city": "City", "fields": "Fields", "forest": "Forest" }
const ROOF_NAMES := { "cantilever": "Modern", "gable": "Classic", "shed": "Shed", "membrane": "Membrane", "translucent": "Clear", "solar": "Solar", "sawtooth": "Sawtooth", "barrel": "Barrel", "truss": "Truss", "mast": "Masts", "open": "None" }
const FACADE_COLORS := { "concrete": Color(0.75, 0.75, 0.73), "brick": Color(0.62, 0.3, 0.22), "glass": Color(0.55, 0.72, 0.85),
	"steel": Color(0.6, 0.63, 0.68), "club": Color(1, 1, 1), "fins": Color(0.5, 0.38, 0.26), "panels": Color(0.66, 0.38, 0.26), "arcade": Color(0.88, 0.87, 0.84), "painted": Color(0.9, 0.75, 0.2), "heritage": Color(0.55, 0.25, 0.18), "stacked": Color(0.86, 0.83, 0.76), "ribs": Color(0.8, 0.79, 0.75) }
const FACADE_NAMES := { "concrete": "Concrete", "brick": "Brick", "glass": "Glass", "steel": "Steel", "club": "Club colour", "fins": "Fins", "panels": "Metal panels", "arcade": "Colonnade", "painted": "Painted", "heritage": "Heritage brick", "stacked": "Open tiers", "ribs": "Concrete ribs" }
const SEAT_PATTERN_NAMES := { "plain": "Plain", "stripes": "Rows", "blocks": "Blocks", "checks": "Checks", "mosaic": "Mosaic", "text": "Word", "crest": "Crest" }
const SEAT_PATTERN_TIPS := { "plain": "One colour", "stripes": "Alternate rows", "blocks": "Blocks along the stand", "checks": "A chequerboard",
	"mosaic": "Mixed shades, like an old stand", "text": "Spell a word in seats", "crest": "A shield outline in seats" }
const GEAR_OPTION_NAMES := { "size": "Size", "frame": "Frame", "content": "Shows", "digits": "Digits", "color": "Colour" }
const NET_COLORS := ["ffffff", "ffd700", "d93030", "2f5fd0", "1f1f1f", "2f9e4f"]
const EXTRA_NAMES := { "flags": ["Flags", "Flagpoles along the roof"], "lights": ["LED strip", "A light strip along the roof edge"],
	"clock": ["Clock", "A clock on the roof"], "banners": ["Banners", "Fan banners along the front"] }

var m: Node            # view/main.gd
var show_details := false
var category := ""

var top_bar: PanelContainer
var crest: Control
var new_game_screen: Control
var club_label: Label
var stat := {}          # name -> Label
var mood_icon: Icon
var mood_bar: ProgressBar
var league_bar: ProgressBar
var rail: VBoxContainer
var layer_btns := {}
var level_box: VBoxContainer
var dock: PanelContainer
var dock_row: GridContainer
var tray: PanelContainer
var tray_title: Label
var tray_flow: HFlowContainer
var tiles := {}          # id -> tile Control
var card: PanelContainer
var card_body: VBoxContainer
var card_scroll: ScrollContainer
var _card_root: VBoxContainer
var looks_tab := "world"
var card_tab := "build"            # stand card tab: build / look / signs / gear
var _tab_boxes := {}
var play_panel: PanelContainer
var play_btn: Button
var sim_btn: Button
var play_sub: Label
var play_tags: HBoxContainer
var result_card: PanelContainer
var result_body: VBoxContainer
var toast_panel: PanelContainer
var toast_label: Label
var toast_tween: Tween
var hover_label: Label
var windows := {}
var drag_id := ""
var drag_icon: Icon
var md_panel: PanelContainer
var md_title: Label
var md_score: Label
var md_tick_panel: PanelContainer
var md_tick: Label
var md_tick_score: Label
var md_info: Label
var md_noise: ProgressBar
var md_milestone: Label


func _init(main: Node) -> void:
	m = main
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	# menus scroll with the mouse wheel; no slider ever changes under it
	get_tree().node_added.connect(func(n: Node):
		if n is Slider:
			(n as Slider).scrollable = false)
	theme = _make_theme()
	_build_top_bar()
	get_viewport().size_changed.connect(func(): _fit_top_bar.call_deferred())
	_build_rail()
	_build_dock()
	_build_card()
	_build_play()
	_build_result_card()
	_build_toast()
	_build_matchday()
	hover_label = Label.new()
	hover_label.add_theme_font_size_override("font_size", 13)
	hover_label.add_theme_stylebox_override("normal", _box(Color(0.07, 0.09, 0.12, 0.85), 8, Color(1, 1, 1, 0.08), 1, 8))
	hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hover_label)
	_build_side()
	_build_tools()
	_build_plan_bar()
	_build_guide()
	drag_icon = Icon.new()
	drag_icon.size = Vector2(56, 56)
	drag_icon.visible = false
	drag_icon.modulate = Color(1, 1, 1, 0.85)
	add_child(drag_icon)


# --- theme -------------------------------------------------------------------

func _box(bg: Color, radius := 10, border := Color(0, 0, 0, 0), bw := 0, pad := 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_content_margin_all(pad)
	sb.anti_aliasing = true
	return sb


func _panel_box() -> StyleBoxFlat:
	var sb := _box(C_PANEL, 14, C_LINE, 1, 10)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 10
	return sb


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	t.set_color("font_color", "Label", C_TEXT)
	t.set_stylebox("panel", "PanelContainer", _panel_box())
	t.set_stylebox("normal", "Button", _box(Color(1, 1, 1, 0.06), 9, Color(1, 1, 1, 0.06), 1, 6))
	t.set_stylebox("hover", "Button", _box(Color(1, 1, 1, 0.14), 9, Color(1, 1, 1, 0.12), 1, 6))
	t.set_stylebox("pressed", "Button", _box(Color(C_ACCENT, 0.3), 9, C_ACCENT, 2, 6))
	t.set_stylebox("hover_pressed", "Button", _box(Color(C_ACCENT, 0.36), 9, C_ACCENT, 2, 6))
	t.set_stylebox("disabled", "Button", _box(Color(1, 1, 1, 0.03), 9, Color(0, 0, 0, 0), 0, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", C_TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", C_ACCENT)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_stylebox("normal", "LineEdit", _box(Color(1, 1, 1, 0.07), 8, Color(1, 1, 1, 0.1), 1, 7))
	t.set_stylebox("focus", "LineEdit", _box(Color(1, 1, 1, 0.1), 8, C_ACCENT, 1, 7))
	t.set_stylebox("background", "ProgressBar", _box(Color(1, 1, 1, 0.1), 4, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("fill", "ProgressBar", _box(C_ACCENT, 4, Color(0, 0, 0, 0), 0, 0))
	t.set_stylebox("panel", "TooltipPanel", _box(Color(0.05, 0.06, 0.08, 0.96), 8, C_LINE, 1, 8))
	t.set_color("font_color", "TooltipLabel", C_TEXT)
	t.set_stylebox("panel", "PopupMenu", _box(C_PANEL_2, 8, C_LINE, 1, 6))
	return t


func _icon_button(id: String, tip: String, sz := 40, cb: Callable = Callable(), toggle := false) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(sz, sz)
	b.tooltip_text = tip
	b.toggle_mode = toggle
	var ic := Icon.new(id)
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	ic.offset_left = 6
	ic.offset_top = 6
	ic.offset_right = -6
	ic.offset_bottom = -6
	b.add_child(ic)
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


func _label(text: String, size := 14, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


# --- top bar -----------------------------------------------------------------

func _build_top_bar() -> void:
	top_bar = PanelContainer.new()
	var sb := _panel_box()
	sb.set_corner_radius_all(0)
	sb.corner_radius_bottom_left = 16
	sb.corner_radius_bottom_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	top_bar.add_theme_stylebox_override("panel", sb)
	top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_bar.offset_left = 12
	top_bar.offset_right = -12
	add_child(top_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	top_bar.add_child(row)
	top_row = row
	# the two modes
	var mg := ButtonGroup.new()
	for md in [["build", "BUILD", "Build and change the ground"], ["match", "MATCHDAY", "Play the season: the next match, results, the table"]]:
		var mb := Button.new()
		mb.text = md[1]
		mb.tooltip_text = md[2]
		mb.toggle_mode = true
		mb.button_group = mg
		mb.custom_minimum_size = Vector2(110, 34)
		mb.add_theme_font_size_override("font_size", 13)
		mb.add_theme_stylebox_override("pressed", _box(Color(C_ACCENT, 0.9), 8, C_ACCENT, 1, 4))
		mb.add_theme_color_override("font_pressed_color", Color(0.08, 0.08, 0.1))
		mb.button_pressed = md[0] == "build"
		var mid: String = md[0]
		mb.pressed.connect(func(): set_mode(mid))
		mode_btns[mid] = mb
		row.add_child(mb)
	row.add_child(VSeparator.new())
	crest = Badge.new(m.game.club)
	crest.custom_minimum_size = Vector2(34, 34)
	row.add_child(crest)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	club_label = _label("", 15)
	club_label.clip_text = true
	club_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	club_label.custom_minimum_size = Vector2(120, 0)
	names.add_child(club_label)
	stat["ground"] = _label("", 11, C_MUTED)
	names.add_child(stat["ground"])
	row.add_child(names)
	row.add_child(VSeparator.new())
	_stat(row, "coin", "cash", "Cash")
	_stat(row, "fans", "fans", "Fanbase: everyone who wants to come")
	_stat(row, "capacity", "cap", "Stadium capacity")
	var mood := HBoxContainer.new()
	mood.tooltip_text = "Fan mood"
	mood.mouse_filter = Control.MOUSE_FILTER_PASS
	mood_icon = Icon.new("mood_good")
	mood_icon.custom_minimum_size = Vector2(22, 22)
	mood.add_child(mood_icon)
	mood_bar = ProgressBar.new()
	mood_bar.custom_minimum_size = Vector2(56, 8)
	mood_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mood_bar.show_percentage = false
	mood.add_child(mood_bar)
	row.add_child(mood)
	row.add_child(VSeparator.new())
	var league := HBoxContainer.new()
	league.add_theme_constant_override("separation", 6)
	league.mouse_filter = Control.MOUSE_FILTER_PASS
	var trophy := Icon.new("trophy", C_ACCENT)
	trophy.custom_minimum_size = Vector2(22, 22)
	league.add_child(trophy)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	stat["league"] = _label("", 12)
	lv.add_child(stat["league"])
	league_bar = ProgressBar.new()
	league_bar.custom_minimum_size = Vector2(100, 6)
	league_bar.show_percentage = false
	lv.add_child(league_bar)
	league.add_child(lv)
	stat["league_box"] = league
	league.mouse_filter = Control.MOUSE_FILTER_STOP
	league.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	league.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			open_league("table"))
	row.add_child(league)
	# the board's targets for the season, always in view
	var board := Button.new()
	board.flat = true
	board.add_theme_font_size_override("font_size", 12)
	board.pressed.connect(func(): open_league("table"))
	stat["board"] = board
	row.add_child(board)
	# the advisor: short tips on what to build and where (never builds anything)
	var adv := Button.new()
	adv.flat = true
	adv.add_theme_font_size_override("font_size", 12)
	adv.tooltip_text = "Advisor: what to build next, and where"
	adv.pressed.connect(func(): _toggle_window("advisor"))
	stat["advisor"] = adv
	row.add_child(adv)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	stat["season"] = _label("", 13, C_MUTED)
	row.add_child(stat["season"])
	row.add_child(_icon_button("shirt", "Club: name, colours, badge", 34, func(): _toggle_window("club")))
	row.add_child(_icon_button("coin", "Finances: money in and out, and the levers", 34, func(): _toggle_window("finances")))
	stat["league_btn"] = _icon_button("trophy", "League table and results", 34, func(): open_league("table"))
	row.add_child(stat["league_btn"])
	row.add_child(_icon_button("history", "History: seasons, money, charts", 34, func(): _toggle_window("history")))
	row.add_child(_icon_button("gear", "Menu: save, load, settings (Esc)", 34, func(): open_menu(true)))


var top_row: HBoxContainer


## The top bar never runs off the screen: on a narrow window the less
## important bits (the ground's name, the mood bar, the crest) step aside.
func _fit_top_bar() -> void:
	if top_row == null:
		return
	var spare: Array[Control] = [stat["ground"], mood_bar, crest, stat["season"]]
	for c in spare:
		c.visible = mode == "match" if c == stat["season"] else true
	var avail := get_viewport_rect().size.x - 48.0
	for c in spare:
		if top_row.get_combined_minimum_size().x <= avail:
			break
		c.visible = false


func _stat(row: HBoxContainer, icon: String, key: String, tip: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.tooltip_text = tip
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	var ic := Icon.new(icon)
	ic.custom_minimum_size = Vector2(22, 22)
	h.add_child(ic)
	stat[key] = _label("", 15)
	h.add_child(stat[key])
	row.add_child(h)


# --- left rail: views and camera -----------------------------------------------

func _build_rail() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(12, 70)
	add_child(p)
	rail = VBoxContainer.new()
	rail.add_theme_constant_override("separation", 6)
	p.add_child(rail)
	var cb := _icon_button("shirt", "Club: name, colours, badge, tickets, sponsor", 48, func(): _toggle_window("club"))
	rail.add_child(cb)
	rail.add_child(HSeparator.new())
	var g := ButtonGroup.new()
	for l in [["stadium", "layer_stadium", "Stadium view"], ["concourse", "layer_concourse", "Concourse view: stands go see-through"],
			["underground", "layer_underground", "Underground view"]]:
		var lid: String = l[0]
		var b := _icon_button(l[1], l[2], 48, func(): m._set_layer(lid), true)
		b.button_group = g
		b.button_pressed = lid == "stadium"
		layer_btns[lid] = b
		rail.add_child(b)
	level_box = VBoxContainer.new()
	level_box.add_theme_constant_override("separation", 4)
	rail.add_child(level_box)
	rail.add_child(HSeparator.new())
	for c in [["zoomIn", "Zoom in (mouse wheel)", func(): m.camera.zoom(0.8)], ["zoomOut", "Zoom out", func(): m.camera.zoom(1.25)],
			["rotate_l", "Rotate left (Q, or right-drag)", func(): m.camera.spin(-0.35)], ["rotate", "Rotate right (E)", func(): m.camera.spin(0.35)],
			["home", "Reset the view", func(): m._reset_camera()]]:
		rail.add_child(_icon_button(c[0], c[1], 48, c[2]))
	rail.add_child(_icon_button("fans", "Info view: how far fans walk to the stands (green close, red far)", 48, func(): m.toggle_walk_info()))
	rail.add_child(HSeparator.new())
	var ur := HBoxContainer.new()
	ur.add_theme_constant_override("separation", 2)
	var ub := Button.new()
	ub.text = "↶"
	ub.add_theme_font_size_override("font_size", 18)
	ub.custom_minimum_size = Vector2(23, 36)
	ub.tooltip_text = "Undo the last change (Ctrl+Z)"
	ub.pressed.connect(func(): m.undo())
	ur.add_child(ub)
	var rb := Button.new()
	rb.text = "↷"
	rb.add_theme_font_size_override("font_size", 18)
	rb.custom_minimum_size = Vector2(23, 36)
	rb.tooltip_text = "Redo (Ctrl+Y)"
	rb.pressed.connect(func(): m.redo())
	ur.add_child(rb)
	rail.add_child(ur)


func set_layer_button(id: String) -> void:
	for k in layer_btns:
		layer_btns[k].set_pressed_no_signal(k == id)


func refresh_levels(n: int, current: int, visible_now: bool) -> void:
	for c in level_box.get_children():
		level_box.remove_child(c)
		c.queue_free()
	if not visible_now or n < 2:
		return
	var g := ButtonGroup.new()
	for lv in n:
		var b := Button.new()
		b.text = "G" if lv == 0 else "L%d" % lv
		b.tooltip_text = "Ground concourse" if lv == 0 else "Level %d concourse" % lv
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = lv == current
		b.custom_minimum_size = Vector2(48, 32)
		var l := lv
		b.pressed.connect(func(): m._set_level(l))
		level_box.add_child(b)


# --- bottom dock and trays -----------------------------------------------------

func _build_dock() -> void:
	tray = PanelContainer.new()
	tray.visible = false
	tray.resized.connect(func(): _place_dock())
	add_child(tray)
	tray.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var tsc := ScrollContainer.new()
	tsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tray.add_child(tsc)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 8)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tsc.add_child(tv)
	tray_title = _label("", 13, C_MUTED)
	tray_title.visible = false   # the panel's breadcrumb says where you are
	tv.add_child(tray_title)
	tray_flow = HFlowContainer.new()
	tray_flow.add_theme_constant_override("h_separation", 8)
	tray_flow.add_theme_constant_override("v_separation", 8)
	tv.add_child(tray_flow)
	dock = PanelContainer.new()
	dock.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	add_child(dock)
	dock_row = GridContainer.new()
	dock_row.columns = 3
	dock_row.add_theme_constant_override("h_separation", 8)
	dock_row.add_theme_constant_override("v_separation", 8)
	dock.add_child(dock_row)
	rebuild_dock()


func rebuild_dock() -> void:
	for c in dock_row.get_children():
		dock_row.remove_child(c)
		c.queue_free()
	category = ""
	tray.visible = false
	var g := ButtonGroup.new()
	g.allow_unpress = true
	for cat in DOCK[m.layer]:
		var b := _dock_button(cat[2], cat[1])
		b.button_group = g
		var cid: String = cat[0]
		b.set_meta("cat", cid)
		b.toggled.connect(func(on: bool): _open_category(cid if on else ""))
		dock_row.add_child(b)
	var sel := _dock_button("select", "Select")
	sel.pressed.connect(func():
		_close_tray()
		m._set_tool("select"))
	dock_row.add_child(sel)
	var dem := _dock_button("demolish", "Bulldoze")
	dem.pressed.connect(func():
		_close_tray()
		m._set_tool("demolish"))
	dock_row.add_child(dem)
	_place_dock.call_deferred()


func _dock_button(icon: String, label: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(118, 84)
	b.tooltip_text = label
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Icon.new(icon)
	ic.custom_minimum_size = Vector2(44, 44)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var l := _label(label, 12, C_TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.add_child(v)
	return b


func _place_dock() -> void:
	if dock == null or tray == null:
		return
	if side != null:
		_sync_side()
		return
	var vp := get_viewport_rect().size
	dock.reset_size()
	dock.position = Vector2((vp.x - dock.size.x) / 2.0, vp.y - dock.size.y - 12)
	if tray.visible:
		tray.reset_size()
		var right := vp.x - 12.0
		if card and card.visible:
			right = card.position.x - 10.0   # slide left of the selection card, never under it
		tray.position = Vector2(clampf((vp.x - tray.size.x) / 2.0, 90.0, maxf(90.0, right - tray.size.x)), dock.position.y - tray.size.y - 10)


## The tool was put down (right-click / Esc): back to plain selecting.
func tool_dropped() -> void:
	refresh()
	if tray.visible and category != "looks":
		for k in tiles:
			if is_instance_valid(tiles[k]):
				tiles[k].queue_redraw()


func _close_tray() -> void:
	m.renderer.show_offers = false
	for b in dock_row.get_children():
		if b is Button:
			b.set_pressed_no_signal(false)
	category = ""
	tray.visible = false


func _open_category(cid: String) -> void:
	category = cid
	m.renderer.show_offers = cid == "land"
	tiles.clear()
	for c in tray_flow.get_children():
		tray_flow.remove_child(c)
		c.queue_free()
	if cid == "":
		tray.visible = false
		return
	var cat: Array = []
	for c in DOCK[m.layer]:
		if c[0] == cid:
			cat = c
	if cat.is_empty():
		tray.visible = false
		return
	tray_title.text = String(cat[1]).to_upper()
	var n: int = maxi(1, (cat[3] as Array).size())
	tray_flow.custom_minimum_size = Vector2(SIDE_W - 30.0, 0)
	if side == null:
		tray.size = Vector2.ZERO
	else:
		side_root.queue_sort()   # inside the side panel its container sizes it
	if cid == "looks":
		_looks_tray()
	else:
		for id in cat[3]:
			var t := _tile(id)
			tray_flow.add_child(t)
			tiles[id] = t
		if cid == "stands":
			# the seating new stands get (each tier can be changed later)
			var names := {}
			for sid in SEATINGS:
				var nm: String = m.config.stand_type(sid).display_name
				names[sid] = nm if m.game.is_unlocked(sid) else "%s (🔒 %s fans)" % [nm, _n(m.config.unlock_fans(sid))]
			var row := _chips("New stands", SEATINGS, names, stand_seating, func(v: String):
				if not m.game.is_unlocked(v):
					toast("%s unlocks at %s fans" % [m.config.stand_type(v).display_name, _n(m.config.unlock_fans(v))])
					return
				stand_seating = v
				if m.tool in SEATINGS:
					m._set_tool(v)
				refresh())
			row.custom_minimum_size = Vector2(SIDE_W - 40.0, 0)
			tray_flow.add_child(row)
	tray.visible = true
	result_card.visible = false
	refresh()
	_place_dock.call_deferred()


## A build tile: icon, name and price. Click to pick the tool, or drag it onto the ground.
func _tile(id: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(114, 118)   # three to a row in the side panel
	p.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.05), 10, Color(1, 1, 1, 0.06), 1, 6))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_child(_info_button(func() -> String: return String(p.get_meta("info", ""))))
	v.add_child(top)
	var ic := Icon.new(id)
	ic.custom_minimum_size = Vector2(80, 64)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var name := _label(_item_name(id), 11)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	name.max_lines_visible = 2
	name.custom_minimum_size = Vector2(100, 0)
	v.add_child(name)
	var price := _label("", 11, C_ACCENT)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(price)
	p.set_meta("icon", ic)
	p.set_meta("price", price)
	p.set_meta("id", id)
	p.gui_input.connect(func(e: InputEvent): _tile_input(p, id, e))
	return p


## The seating a new stand gets (each tier's seating is changed on its card).
var stand_seating := "terrace"
const SEATINGS := ["terrace", "safe_standing", "seated", "family", "premium"]


func _item_name(id: String) -> String:
	if id == "stand":
		return "Stand"
	if m.config.stand_types.has(id):
		return m.config.stand_type(id).display_name
	if m.config.facility_types.has(id):
		return m.config.facility_type(id).display_name
	if m.config.site_items.has(id):
		return String(m.config.site_items[id]["name"])
	return { "land_N": "Buy north", "land_S": "Buy south", "land_E": "Buy east", "land_W": "Buy west" }.get(id, id.capitalize())


func _tile_input(p: Control, id: String, e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if not _tile_enabled(id):
				return
			if id.begins_with("land_"):
				m._buy_land(id.substr(5))
				return
			var tool_id := stand_seating if id == "stand" else id
			m._set_tool(tool_id)
			drag_id = tool_id
			drag_icon.set_id("seated" if id == "stand" else id)
		elif drag_id != "":
			var pos := get_global_mouse_position()
			drag_icon.visible = false
			if not _over_ui(pos):
				m._click(m._mouse_tile(pos))
			drag_id = ""
	elif e is InputEventMouseMotion and drag_id != "":
		var pos := get_global_mouse_position()
		drag_icon.visible = not _over_ui(pos)
		drag_icon.position = pos - drag_icon.size / 2.0 + Vector2(0, -34)
		if not _over_ui(pos):
			m._hover_at(pos)


func _tile_enabled(id: String) -> bool:
	if id == "pitch":
		return true
	if id == "stand":
		return m.game.layout.pitch_placed and m.game.is_unlocked(stand_seating)
	if m.config.site_items.has(id):
		return true
	if m.config.stand_types.has(id) and not m.game.layout.pitch_placed:
		return false
	if id.begins_with("land_"):
		return m.game.land_cost(id.substr(5)) >= 0.0
	return m.game.is_unlocked(id)


## The "Looks" tray: instant style choices for the whole ground.
## Every paving (path) item, for the concourse surface choice.
func paving_ids() -> Array:
	var out: Array = []
	for id in m.config.site_items:
		if String(m.config.site_items[id]["group"]) == "path":
			out.append(id)
	return out


func paving_names() -> Dictionary:
	var out := {}
	for id in paving_ids():
		out[id] = String(m.config.site_items[id]["name"]).replace(" paving", "").replace(" path", "")
	return out


func _looks_tray() -> void:
	var groups := [["SKY", Layout.SKIES, func(v: String):
			m.game.set_sky(v)
			m._set_night(false), m.game.layout.sky, { "sunny": "Sunny", "cloudy": "Cloudy", "overcast": "Overcast", "golden": "Golden hour", "dusk": "Dusk (lights on)" }],
		["SURROUNDINGS", Layout.SURROUNDINGS, func(v: String): m.game.set_surroundings(v), m.game.layout.surroundings, SURROUND_NAMES],
		["CONCOURSE PAVING", paving_ids(), func(v: String): m.game.layout.concourse_paving = v, m.game.layout.concourse_paving, paving_names()],
		["BOWL SHAPE", ["square", "oval"], func(v: String):
				var ov: Dictionary = m.game.layout.oval
				var fit: Dictionary = m.game.oval_fit(int(ov["ends"]), int(ov["sides"]), float(ov["n"])) if v == "oval" else ov
				m._report_err(m.game.set_oval(v == "oval", int(fit["ends"]), int(fit["sides"]), float(fit["n"]))), "oval" if bool(m.game.layout.oval["on"]) else "square",
			{ "square": "Sides and corners", "oval": "One oval" }, "bowl_"],
		["ROOF LINE", ["separate", "ring", "shell"], func(v: String):
				m.game.layout.roof_ring = v != "separate"
				m.game.layout.roof_shell = v == "shell", "shell" if m.game.layout.roof_shell else ("ring" if m.game.layout.roof_ring else "separate"),
			{ "separate": "Each its own", "ring": "One ring", "shell": "One smooth shell" }, "roofline_"],
		["TIFO", ["auto", "bands", "stripes", "sash", "band", "checks", "crest", "mosaic_crest", "mosaic_badge", "mosaic_words", "waves"], func(v: String): m.game.layout.tifo = v, m.game.layout.tifo, { "auto": "Fans choose", "bands": "Bands", "stripes": "Stripes", "sash": "Sash", "band": "One band", "checks": "Checks", "crest": "Big disc", "mosaic_crest": "Crest mosaic", "mosaic_badge": "Our badge", "mosaic_words": "Words", "waves": "Waves" }, "tifo_"],
		["CROWD", Layout.CROWD_CULTURES, func(v: String): m.game.set_crowd_culture(v), m.game.layout.crowd_culture,
			{ "british": "British", "ultras": "Ultras", "latin": "South American", "german": "German", "asian": "Japanese / Korean" }, "crowd_"],
		["PITCH", Layout.PITCH_PATTERNS, func(v: String): m.game.set_pitch_pattern(v), m.game.layout.pitch_pattern,
			{ "stripes": "Stripes", "wide_stripes": "Wide stripes", "checks": "Checks", "diagonal": "Diagonal", "diamonds": "Diamonds", "circles": "Circles", "plain": "Plain" }],
		["GRASS", Layout.GRASS_TYPES, func(v: String): m.game.set_pitch_grass(v), m.game.layout.pitch_grass,
			{ "classic": "Classic", "lush": "Lush", "emerald": "Emerald", "summer": "Summer", "hybrid": "Hybrid dark" }, "grass_"],
		["GOALS", Layout.GOAL_STYLES, func(v: String): m.game.set_goals(v, m.game.layout.net_color, m.game.layout.net_pattern), m.game.layout.goal_style,
			{ "classic": "Classic", "box": "Box", "stanchion": "Stanchion" }, "goal_"],
		["NETS", NET_COLORS + Layout.NET_PATTERNS, func(v: String):
			if v in Layout.NET_PATTERNS:
				m.game.set_goals(m.game.layout.goal_style, m.game.layout.net_color, v)
			else:
				m.game.set_goals(m.game.layout.goal_style, v, m.game.layout.net_pattern), m.game.layout.net_color + "|" + m.game.layout.net_pattern,
			{ "ffffff": "White", "ffd700": "Gold", "d93030": "Red", "2f5fd0": "Blue", "1f1f1f": "Black", "2f9e4f": "Green",
				"none": "No nets", "square": "Square mesh", "hexagon": "Hexagon mesh", "striped": "Striped" }, "net_"],
		["CORNER FLAGS", ["none"] + Layout.FLAG_PATTERNS, func(v: String):
			if v == "none":
				m.game.set_corner_flags({ "on": false })
			else:
				m.game.set_corner_flags({ "on": true, "pattern": v }), "none" if not bool(m.game.layout.corner_flags["on"]) else String(m.game.layout.corner_flags["pattern"]),
			{ "none": "None", "plain": "Plain", "halves": "Halves", "quarters": "Quarters", "stripes": "Stripes", "diagonal": "Diagonal", "badge": "Badge" }, "flag_"],
		["AD BOARDS", Layout.AD_BOARDS, func(v: String): m.game.set_pitchside("ad_boards", v), m.game.layout.ad_boards,
			{ "none": "None", "rainbow": "Mixed ads", "club": "Club colours", "sponsor": "One sponsor", "dark": "Dark", "led": "LED (moving)" }, "ads_"],
		["DUGOUTS", Layout.DUGOUTS, func(v: String): m.game.set_pitchside("dugout", v), m.game.layout.dugout,
			{ "none": "None", "perspex": "Perspex", "brick": "Brick", "stadium": "Modern", "sunken": "Sunken" }, "dug_"],
		["DUGOUT SIDE", ["S", "N"], func(v: String): m.game.layout.dugout_side = v, m.game.layout.dugout_side, { "S": "Near side", "N": "Far side" }, "dugside_"],
		["PITCH CARE", ["none", "sprinklers", "lights", "covers"], func(v: String): m._report_err(m.game.set_pitch_care(v, m.game.layout.heating)), m.game.layout.pitch_care, { "none": "Nothing", "sprinklers": "Sprinklers", "lights": "Grow lights", "covers": "Frost covers" }, "care_"],
		["PITCH HEATING", ["off", "on"], func(v: String): m._report_err(m.game.set_pitch_care(m.game.layout.pitch_care, v == "on")), "on" if m.game.layout.heating else "off", { "off": "None", "on": "Undersoil heating" }, "heat_"],
		["CENTRE CIRCLE", ["off", "on"], func(v: String): m.game.layout.centre_crest = v == "on", "on" if m.game.layout.centre_crest else "off", { "off": "Plain", "on": "Club crest" }, "centrec_"],
		["SCOREBOARD", ["off", "on"], func(v: String): m.game.layout.post_scoreboard = v == "on", "on" if m.game.layout.post_scoreboard else "off", { "off": "None", "on": "On posts" }, "postsb_"],
		["BARRIER", Layout.BARRIERS, func(v: String): m.game.set_pitchside("barrier", v), m.game.layout.barrier,
			{ "none": "None", "rail": "Rail", "wall": "Low wall", "fence": "Tall fence", "moat": "Moat & fence", "moat_water": "Water moat" }, "bar_"],
		["SUNKEN PITCH", ["0", "1", "2", "3"], func(v: String):
				m.game.layout.sunken = float(v)
				m._world_sig = 0
				m._refresh(), str(int(m.game.layout.sunken)), { "0": "Level", "1": "1 m down", "2": "2 m down", "3": "3 m down" }, ""],
		["SURROUND", Layout.SURROUNDS, func(v: String): m.game.set_pitchside("surround", v), m.game.layout.surround,
			{ "grass": "Grass", "artificial": "Artificial", "track": "Running track", "gravel": "Gravel", "hardstanding": "Hard standing" }, "sur_"]]
	# two tabs so the tray never outgrows the screen
	var pitch_groups := ["PITCH", "GRASS", "SUNKEN PITCH", "PITCH HEATING", "PITCH CARE", "CENTRE CIRCLE", "GOALS", "NETS", "CORNER FLAGS", "AD BOARDS", "DUGOUTS", "DUGOUT SIDE", "SCOREBOARD", "BARRIER", "SURROUND"]
	var bar := HBoxContainer.new()
	for tdef in [["world", "Sky & surroundings"], ["pitch", "Pitch & pitchside"]]:
		var tid: String = tdef[0]
		var tb := Button.new()
		tb.text = tdef[1]
		tb.toggle_mode = true
		tb.button_pressed = looks_tab == tid
		tb.pressed.connect(func():
			looks_tab = tid
			(func(): _open_category("looks")).call_deferred())
		bar.add_child(tb)
	tray_flow.add_child(bar)
	for gr in groups:
		if (gr[0] in pitch_groups) != (looks_tab == "pitch"):
			continue
		var col := VBoxContainer.new()
		col.add_child(_label(gr[0], 11, C_MUTED))
		var flow := HFlowContainer.new()
		flow.custom_minimum_size = Vector2(minf(gr[1].size(), 5) * 66, 0)
		for v in gr[1]:
			var val: String = v
			var b := Button.new()
			b.toggle_mode = true
			b.button_pressed = val == gr[3] or val in String(gr[3]).split("|")
			b.custom_minimum_size = Vector2(62, 60)
			b.tooltip_text = gr[4][val]
			var vv := VBoxContainer.new()
			vv.set_anchors_preset(Control.PRESET_FULL_RECT)
			vv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vv.alignment = BoxContainer.ALIGNMENT_CENTER
			var ic := Icon.new((gr[5] if gr.size() > 5 else "") + val)
			ic.custom_minimum_size = Vector2(30, 30)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			vv.add_child(ic)
			var l := _label(gr[4][val], 10, C_MUTED)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			vv.add_child(l)
			b.add_child(vv)
			var setter: Callable = gr[2]
			b.pressed.connect(func():
				setter.call(val)
				m._refresh()
				_open_category.call_deferred("looks"))
			flow.add_child(b)
		# full colour pickers next to the swatches
		var lay: Layout = m.game.layout
		if gr[0] == "PITCH":
			var mw := VBoxContainer.new()
			mw.add_child(_slider("Stripes", 4, 30, 1, lay.mow_stripes, func(v: float):
				lay.mow_stripes = int(v)
				m._world_sig = 0
				m._refresh()))
			mw.add_child(_slider("Lines", 0.5, 2.0, 0.1, lay.line_width, func(v: float):
				lay.line_width = v
				m._refresh()))
			mw.add_child(_slider("Contrast", 0.0, 2.0, 0.05, lay.mow_contrast, func(v: float):
				lay.mow_contrast = v
				m._world_sig = 0
				m._refresh()))
			flow.add_child(mw)
			flow.add_child(_picker("Line colour", Color.html(lay.line_color), func(c: Color):
				m.game.set_line_color(c.to_html(false))
				m._refresh()))
		if gr[0] == "GOALS":
			var gw := VBoxContainer.new()
			gw.add_child(_slider("Net depth", 0.5, 2.0, 0.05, lay.net_depth, func(v: float):
				lay.net_depth = v
				m._refresh()))
			gw.add_child(_slider("Slack", 0.0, 1.0, 0.05, lay.net_sag, func(v: float):
				lay.net_sag = v
				m._refresh()))
			flow.add_child(gw)
		if gr[0] == "BOWL SHAPE" and bool(lay.oval["on"]):
			# the oval's size and shape: every stand moves with it
			var ob := VBoxContainer.new()
			var ov: Dictionary = lay.oval
			var set_ov := func(e: int, sd: int, n: float) -> void:
				# an oval that would cut the pitch's corners is nudged to the nearest one that fits
				var fit: Dictionary = m.game.oval_fit(e, sd, n)
				m._report_err(m.game.set_oval(true, int(fit["ends"]), int(fit["sides"]), float(fit["n"])))
				if bool(fit["changed"]):
					m._say("Adjusted the oval so it clears the pitch's corners (%d rows at the ends, %d at the sides, squareness %.1f)." % [int(fit["ends"]), int(fit["sides"]), float(fit["n"])])
				m._refresh()
			var mx: int = m.config.integer("layout/max_setback") + m.config.integer("layout/max_bow")
			ob.add_child(_slider("At the ends", 0, mx, 1, int(ov["ends"]), func(v: float): set_ov.call(int(v), int(lay.oval["sides"]), float(lay.oval["n"]))))
			ob.add_child(_slider("At the sides", 0, mx, 1, int(ov["sides"]), func(v: float): set_ov.call(int(lay.oval["ends"]), int(v), float(lay.oval["n"]))))
			ob.add_child(_slider("Squareness", 1.6, 6.0, 0.1, float(ov["n"]), func(v: float): set_ov.call(int(lay.oval["ends"]), int(lay.oval["sides"]), v)))
			var oh := _label("Rows from the goal lines and touchlines to the oval's front. 2 is a true ellipse; higher is squarer.", 11, C_MUTED)
			oh.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			oh.custom_minimum_size = Vector2(300, 0)
			ob.add_child(oh)
			flow.add_child(ob)
		if gr[0] == "BOWL SHAPE" and not bool(lay.oval["on"]):
			var jb := Button.new()
			jb.text = "Join up the bowl"
			jb.tooltip_text = "Round every corner you've built, match it to the stands beside it and join the roofs into one ring, so the bowl runs round without steps"
			jb.pressed.connect(func():
				var r: Dictionary = m.game.join_bowl()
				m._report_err(String(r["error"]))
				if String(r["error"]) == "":
					var miss: Array = r["missing"]
					m._say("Joined %d corner%s.%s" % [int(r["corners"]), "" if int(r["corners"]) == 1 else "s",
						(" Build the %s corner%s to close the bowl." % [", ".join(miss), "" if miss.size() == 1 else "s"]) if not miss.is_empty() else ""])
				m._world_sig = 0
				m._refresh())
			flow.add_child(jb)
		if gr[0] == "SKY":
			var btt := _chips("Building takes time", ["off", "on"], { "off": "Instant", "on": "A few home matches" }, "on" if lay.build_time else "off", func(v: String):
				lay.build_time = v == "on"
				m._refresh())
			btt.tooltip_text = "New stands go up behind scaffolding and open after a few home matches (about one per 1,000 places)"
			flow.add_child(btt)
		if gr[0] == "AD BOARDS" and lay.ad_boards != "none":
			var ab := VBoxContainer.new()
			ab.add_child(_chips("Where", ["all", "touchlines", "goals"], { "all": "All round", "touchlines": "Touchlines", "goals": "Behind the goals" }, lay.ad_runs, func(v: String):
				lay.ad_runs = v
				m._world_sig = 0
				m._refresh()))
			ab.add_child(_slider("Height", 0.6, 2.5, 0.1, lay.ad_height, func(v: float):
				lay.ad_height = v
				m._world_sig = 0
				m._refresh()))
			flow.add_child(ab)
		if gr[0] == "TIFO" and lay.tifo != "auto":
			var tb := VBoxContainer.new()
			var sides := [""]
			var snames := { "": "Biggest end" }
			for st in lay.stands:
				if not st.is_corner() and not sides.has(st.side):
					sides.append(st.side)
					snames[st.side] = { "N": "North", "S": "South", "E": "East", "W": "West" }[st.side]
			tb.add_child(_chips("Which stand", sides, snames, lay.tifo_side, func(v: String):
				lay.tifo_side = v
				m._world_sig = 0
				m._refresh()))
			tb.add_child(_chips("Who joins in", ["end", "ground"], { "end": "The home end", "ground": "The whole ground" }, "ground" if lay.tifo_ground else "end", func(v: String):
				lay.tifo_ground = v == "ground"
				m._world_sig = 0
				m._refresh()))
			if lay.tifo in ["mosaic_words", "mosaic_crest"]:
				var te := LineEdit.new()
				te.text = lay.tifo_text
				te.placeholder_text = "(the club's name)"
				te.max_length = 16
				te.tooltip_text = "The words in cards (a crest mosaic uses their first letters)"
				te.text_submitted.connect(func(t: String):
					lay.tifo_text = t.strip_edges()
					m._world_sig = 0
					m._refresh())
				tb.add_child(te)
			flow.add_child(tb)
		if gr[0] == "ROOF LINE" and lay.roof_shell:
			# the shell's own shape and look
			var sb := VBoxContainer.new()
			var set_sh := func(k: String, v: Variant) -> void:
				lay.shell[k] = v
				m._world_sig = 0
				m._refresh()
			sb.add_child(_slider("Squareness", 2.0, 6.0, 0.1, float(lay.shell["square"]), func(v: float): set_sh.call("square", v)))
			var wv := _slider("Wave", 0.0, 12.0, 0.5, float(lay.shell["wave"]), func(v: float): set_sh.call("wave", v))
			wv.tooltip_text = "How much higher the shell rises over the sides than behind the goals"
			sb.add_child(wv)
			var hm := _slider("Hem height", 0.15, 0.8, 0.01, float(lay.shell["hem"]), func(v: float): set_sh.call("hem", v))
			hm.tooltip_text = "How far down the outside the skin comes (it follows the roof's wave)"
			sb.add_child(hm)
			sb.add_child(_slider("Cushion size", 0.6, 4.0, 0.1, float(lay.shell["cushion"]), func(v: float): set_sh.call("cushion", v)))
			var scol: Color = Color.html(lay.shell["color"]) if String(lay.shell["color"]) != "" else Color.WHITE
			sb.add_child(_picker("Shell colour", scol, func(c: Color): set_sh.call("color", c.to_html(false)), Vector2(40, 26)))
			sb.add_child(_chips("Steel underneath", ["on", "off"], { "on": "Arches", "off": "Plain" }, "on" if bool(lay.shell["arches"]) else "off", func(v: String): set_sh.call("arches", v == "on")))
			sb.add_child(_chips("Name outside", ["off", "on"], { "off": "None", "on": "Big letters" }, "on" if bool(lay.shell["name_on"]) else "off", func(v: String): set_sh.call("name_on", v == "on")))
			if bool(lay.shell["name_on"]):
				var ne := LineEdit.new()
				ne.text = String(lay.shell["name"])
				ne.placeholder_text = "(the ground's name)"
				ne.max_length = 32
				ne.text_submitted.connect(func(t: String): set_sh.call("name", t.strip_edges()))
				sb.add_child(ne)
				var ncol: Color = Color.html(lay.shell["name_color"]) if String(lay.shell["name_color"]) != "" else Color(0.32, 0.34, 0.37)
				sb.add_child(_picker("Letter colour", ncol, func(c: Color): set_sh.call("name_color", c.to_html(false)), Vector2(40, 26)))
			flow.add_child(sb)
		if gr[0] == "ROOF LINE" and lay.roof_ring:
			flow.add_child(_chips("Over the pitch", ["open", "closed"], { "open": "Open", "closed": "Closed lid" }, lay.roof_lid, func(v: String):
				lay.roof_lid = v
				m._world_sig = 0
				m._refresh()))
			flow.add_child(_chips("360° screen", ["off", "on"], { "off": "None", "on": "Hanging ring" }, "on" if lay.video_ring else "off", func(v: String):
				lay.video_ring = v == "on"
				m._world_sig = 0
				m._refresh()))
			# the size of the opening over the pitch: every roof reaches in the same
			var rr := lay.ring_reach if lay.ring_reach > 0.0 else 1.0
			flow.add_child(_slider("Roof reach", 0.4, 1.5, 0.05, rr, func(v: float):
				m.game.set_ring_reach(v)
				m._refresh()))
		if gr[0] == "AD BOARDS" and lay.ad_boards != "none":
			# the player's own sponsors on the boards
			var ae := LineEdit.new()
			ae.custom_minimum_size = Vector2(300, 28)
			ae.placeholder_text = "Your adverts, separated by commas"
			ae.text = ", ".join(PackedStringArray(lay.ad_texts))
			var apply_ads := func(t: String) -> void:
				m._report_err(m.game.set_ad_texts(Array(t.split(",", false))))
				m._refresh()
			ae.text_submitted.connect(apply_ads)
			ae.focus_exited.connect(func():
				if ae.text != ", ".join(PackedStringArray(lay.ad_texts)):
					apply_ads.call(ae.text))
			flow.add_child(ae)
		if gr[0] == "BARRIER" and lay.barrier != "none":
			var brc: Color = Color.html(lay.barrier_color) if lay.barrier_color != "" else Color(0.82, 0.82, 0.8)
			flow.add_child(_picker("Barrier colour", brc, func(c: Color):
				lay.barrier_color = c.to_html(false)
				m._refresh()))
		if gr[0] == "SURROUND":
			var pvc: Color = Color.html(lay.paving_tint) if lay.paving_tint != "" else Color(0.7, 0.72, 0.75)
			flow.add_child(_picker("Paving colour (concrete paths)", pvc, func(c: Color):
				lay.paving_tint = c.to_html(false)
				m._refresh()))
			flow.add_child(_chips("Kerbs", ["concrete", "granite", "painted", "timber", "none"], { "concrete": "Concrete", "granite": "Granite", "painted": "Club colours", "timber": "Timber", "none": "None" }, lay.kerb_style, func(v: String):
				lay.kerb_style = v
				m._refresh()))
			var srf: Color = Color.html(lay.surround_color) if lay.surround_color != "" else Color(0.72, 0.26, 0.2)
			flow.add_child(_picker("Surround colour", srf, func(c: Color):
				lay.surround_color = c.to_html(false)
				m._refresh()))
		if gr[0] == "DUGOUTS" and lay.dugout != "none":
			var dc: Color = Color.html(lay.dugout_color) if lay.dugout_color != "" else m.game.club.primary_color
			flow.add_child(_picker("Dugout colour", dc, func(c: Color):
				lay.dugout_color = c.to_html(false)
				m._refresh()))
		if gr[0] == "CROWD":
			var pyc: Color = Color.html(lay.pyro_color) if lay.pyro_color != "" else m.game.club.primary_color
			flow.add_child(_picker("Flare colour", pyc, func(c: Color):
				lay.pyro_color = c.to_html(false)
				m._refresh()))
		if gr[0] == "GOALS":
			flow.add_child(_picker("Goal frame colour", Color.html(lay.goal_color), func(c: Color):
				m.game.set_goal_color(c.to_html(false))
				m._refresh()))
		if gr[0] == "NETS":
			flow.add_child(_picker("Any net colour", Color.html(lay.net_color), func(c: Color):
				m.game.set_goals(lay.goal_style, c.to_html(false), lay.net_pattern)))
		if gr[0] == "CORNER FLAGS" and bool(lay.corner_flags["on"]):
			var cf := lay.corner_flags
			var club: ClubState = m.game.club
			for k in [["pole", "Pole colour", Color(0.95, 0.85, 0.2)], ["flag", "Flag colour", club.primary_color], ["flag2", "Second flag colour", club.secondary_color]]:
				var key: String = k[0]
				var cur: Color = Color.html(cf[key]) if String(cf[key]) != "" else k[2]
				flow.add_child(_picker(k[1], cur, func(c: Color): m.game.set_corner_flags({ key: c.to_html(false) })))
		col.add_child(flow)
		tray_flow.add_child(col)


# --- selection card ----------------------------------------------------------------

func _build_card() -> void:
	card = PanelContainer.new()
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.visible = false
	add_child(card)
	card_scroll = ScrollContainer.new()
	card_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(card_scroll)
	card_body = VBoxContainer.new()
	card_body.add_theme_constant_override("separation", 8)
	card_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_scroll.add_child(card_body)
	_card_root = card_body


func _card_header(icon: String, title: String, sub: String) -> void:
	var h := HBoxContainer.new()
	var ic := Icon.new(icon)
	ic.custom_minimum_size = Vector2(40, 40)
	h.add_child(ic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(_label(title, 16))
	var s := _label(sub, 12, C_MUTED)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.custom_minimum_size = Vector2(200, 0)
	v.add_child(s)
	h.add_child(v)
	h.add_child(_icon_button("cross", "Close (Esc)", 28, func(): m._deselect()))
	card_body.add_child(h)


func _action(label: String, cost: String, cb: Callable, enabled := true, tip := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(66, 62)
	b.disabled = not enabled
	b.tooltip_text = tip if tip != "" else "%s %s" % [label, cost]
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	var top := _label(label, 13)
	top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(top)
	var bottom := _label(cost, 10, C_ACCENT if enabled else C_MUTED)
	bottom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(bottom)
	b.add_child(v)
	b.pressed.connect(cb)
	return b


func _upcoming_comp(g: Season, comp: String, stage: String) -> bool:
	for k in range(g.reports.size(), g.fixtures.size()):
		var f: Fixture = g.fixtures[k]
		if f.comp_name == comp and f.stage == stage:
			return true
	return false


## The current layout with only this stand's stand index in front (for a
## quick ingress estimate that counts its own stairs and escalators).
func _one_stand_layout(s: Stand) -> Layout:
	var g: Season = m.game
	var l := Layout.from_dict(g.layout.to_dict(), m.config)
	var idx := g.layout.stands.find(s)
	var keep: Array[Stand] = [l.stands[idx]]
	var conc := l.concourse_tile_map(m.config)
	var facs: Array[Facility] = []
	var st := l.stand_tile_map()
	for f in l.facilities:
		if conc.has(f.pos) and conc[f.pos] == idx:
			facs.append(f)
		elif m.config.facility_type(f.type_id).kind == "gate" and l.gate_stand(f, m.config, st) == idx:
			facs.append(f)   # its gates
	l.stands = keep
	l.facilities = facs
	return l


var sign_open := -1   # which wall sign's editor is open on the card


## Signs on the stand's walls: add any number, then place and style each one.
func _wall_signs_section(i: int, s: Stand) -> void:
	var SignsRef = preload("res://view/signs.gd")
	card_body.add_child(_label("WALL SIGNS & BANNERS", 11, C_MUTED))
	var add := HFlowContainer.new()
	var kinds := { "text": "+ Lettering", "crest": "+ Crest", "banner": "+ Banners", "player": "+ Player banners", "mural": "+ Mural" }
	for k in kinds:
		var kk: String = k
		var b := Button.new()
		b.text = kinds[k]
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(func():
			var d := { "kind": kk, "surface": "back", "seed": randi() % 1000, "count": 3 if kk in ["banner", "player"] else 1 }
			m._report_err(m.game.add_stand_sign(i, d))
			sign_open = s.signs().size() - 1
			m._refresh())
		add.add_child(b)
	card_body.add_child(add)
	var list := s.signs()
	var surf_names := { "back": "Back wall", "end_left": "Left end", "end_right": "Right end", "inner_left": "Inside left", "inner_right": "Inside right", "front": "Front wall", "tier": "Tier front" }
	for k in list.size():
		var o: Dictionary = list[k]
		var kk: int = k
		var set_s := func(d: Dictionary) -> void:
			m._report_err(m.game.set_stand_sign(i, kk, d))
			m._refresh()
		var head := HBoxContainer.new()
		var title := Button.new()
		title.text = "%s %s · %s" % ["▾" if sign_open == k else "▸", String(o["kind"]).capitalize(), surf_names.get(o["surface"], o["surface"])]
		title.alignment = HORIZONTAL_ALIGNMENT_LEFT
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.add_theme_font_size_override("font_size", 12)
		title.pressed.connect(func():
			sign_open = -1 if sign_open == kk else kk
			refresh_card())
		head.add_child(title)
		head.add_child(_icon_button("trashcan", "Remove this sign", 26, func():
			m._report_err(m.game.remove_stand_sign(i, kk))
			sign_open = -1
			m._refresh()))
		card_body.add_child(head)
		if sign_open != k:
			continue
		var wheres := ["back", "end_left", "end_right", "inner_left", "inner_right", "front"]
		if s.tiers > 1:
			wheres.append("tier")
		card_body.add_child(_chips("Wall", wheres, surf_names, String(o["surface"]), func(v: String): set_s.call({ "surface": v })))
		card_body.add_child(_slider("Along", 0.0, 1.0, 0.01, float(o["u"]), func(v: float): set_s.call({ "u": v })))
		if not String(o["surface"]) in ["front", "tier"]:
			card_body.add_child(_slider("Height", 0.0, 1.0, 0.01, float(o["v"]), func(v: float): set_s.call({ "v": v })))
		card_body.add_child(_slider("Size", 0.2, 5.0, 0.05, float(o["scale"]), func(v: float): set_s.call({ "scale": v })))
		if String(o["kind"]) in ["text", "banner", "player", "mural"]:
			var te := LineEdit.new()
			te.text = o["text"]
			te.placeholder_text = "text" if String(o["kind"]) == "text" else "caption (optional)"
			te.max_length = 40
			te.custom_minimum_size = Vector2(200, 28)
			te.text_submitted.connect(func(t: String): set_s.call({ "text": t.strip_edges() }))
			te.focus_exited.connect(func():
				if te.text.strip_edges() != String(o["text"]):
					set_s.call({ "text": te.text.strip_edges() }))
			card_body.add_child(te)
			card_body.add_child(_chips("Font", SignsRef.FONTS, SignsRef.FONT_NAMES, String(o["font"]), func(v: String): set_s.call({ "font": v })))
		if String(o["kind"]) == "text":
			card_body.add_child(_chips("Made as", SignsRef.MOUNTS, SignsRef.MOUNT_NAMES, String(o["mount"]), func(v: String): set_s.call({ "mount": v })))
		if String(o["kind"]) in ["text", "crest"]:
			card_body.add_child(_slider("Depth", 0.0, 0.6, 0.005, float(o["depth"]), func(v: float): set_s.call({ "depth": v })))
		if String(o["kind"]) in ["banner", "player"]:
			card_body.add_child(_slider("How many", 1, 12, 1, int(o["count"]), func(v: float): set_s.call({ "count": int(v) })))
		if String(o["kind"]) in ["banner", "mural"]:
			var pats: Array = Stand.BANNER_PATTERNS if String(o["kind"]) == "mural" else ["stripes", "halves", "hoops", "crest", "plain"]
			card_body.add_child(_chips("Pattern", pats, { "stripes": "Stripes", "halves": "Halves", "hoops": "Hoops", "crest": "Crest", "plain": "Plain", "fans": "Fans", "waves": "Waves", "sunburst": "Sunburst" }, String(o["pattern"]), func(v: String): set_s.call({ "pattern": v })))
		if String(o["kind"]) == "mural":
			card_body.add_child(_chips("Size", ["panel", "wall"], { "panel": "A panel", "wall": "The whole wall" }, "wall" if bool(o.get("fill", false)) else "panel", func(v: String): set_s.call({ "fill": v == "wall" })))
		if String(o["kind"]) == "player":
			var rb := Button.new()
			rb.text = "New faces"
			rb.add_theme_font_size_override("font_size", 11)
			rb.pressed.connect(func(): set_s.call({ "seed": randi() % 1000 }))
			card_body.add_child(rb)
		var lights := ["none", "flood", "halo", "inside", "neon"] if String(o["kind"]) == "text" else (["none", "flood", "halo", "inside"] if String(o["kind"]) == "crest" else ["none", "flood"])
		card_body.add_child(_chips("At night", lights, SignsRef.LIGHT_NAMES, String(o["light"]), func(v: String): set_s.call({ "light": v })))
		var cr := HBoxContainer.new()
		cr.add_theme_constant_override("separation", 6)
		cr.add_child(_label("Colour", 11, C_MUTED))
		var cc: Color = Color.html(o["color"]) if String(o["color"]) != "" else m.game.club.secondary_color
		cr.add_child(_picker("Letter colour", cc, func(col: Color): set_s.call({ "color": col.to_html(false) }), Vector2(40, 26)))
		if String(o["kind"]) == "text" and String(o["mount"]) in ["panel", "box"]:
			cr.add_child(_label("Panel", 11, C_MUTED))
			var pc: Color = Color.html(o["panel"]) if String(o["panel"]) != "" else m.game.club.primary_color
			cr.add_child(_picker("Panel colour", pc, func(col: Color): set_s.call({ "panel": col.to_html(false) }), Vector2(40, 26)))
		if String(o["light"]) in ["flood", "halo", "neon"]:
			cr.add_child(_label("Light", 11, C_MUTED))
			var lc: Color = Color.html(o["light_color"]) if String(o["light_color"]) != "" else Color(1.0, 0.95, 0.85)
			cr.add_child(_picker("Light colour", lc, func(col: Color): set_s.call({ "light_color": col.to_html(false) }), Vector2(40, 26)))
		card_body.add_child(cr)


## A labelled row of choice buttons; the current one is highlighted.
var _thumb_small := {}


## A small preview picture for a dropdown entry (assets/thumbs), or null.
func _small_thumb(id: String) -> Texture2D:
	if _thumb_small.has(id):
		return _thumb_small[id]
	var t := Icon.thumb(id)
	var out: Texture2D = null
	if t != null:
		var img := t.get_image()
		img.resize(40, 40, Image.INTERPOLATE_LANCZOS)
		out = ImageTexture.create_from_image(img)
	_thumb_small[id] = out
	return out


func _chips(label: String, options: Array, names: Dictionary, current: String, cb: Callable, thumbs := "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := _label(label, 11, C_MUTED)
	l.custom_minimum_size = Vector2(ROW_LABEL_W, 0)
	row.add_child(l)
	_help_on(row, label)
	if options.size() > 4:
		# long lists are a dropdown, not a wall of buttons
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 28)
		ob.add_theme_font_size_override("font_size", 12)
		ob.fit_to_longest_item = false
		for k in options.size():
			var v: String = options[k]
			var tex: Texture2D = _small_thumb(thumbs + v) if thumbs != "-" else null
			if tex != null:
				ob.add_icon_item(tex, String(names.get(v, v.capitalize())), k)
			else:
				ob.add_item(String(names.get(v, v.capitalize())), k)
			if v == current:
				ob.select(k)
		ob.item_selected.connect(func(k: int): cb.call(String(options[k])))
		row.add_child(ob)
		return row
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in options:
		var v: String = o
		var on := v == current
		var b := _swatch(Color(C_ACCENT, 0.9) if on else Color(0.25, 0.28, 0.33), String(names.get(v, v.capitalize())), on, func(): cb.call(v), String(names.get(v, v.capitalize())))
		b.custom_minimum_size = Vector2(0, 28)
		flow.add_child(b)
	row.add_child(flow)
	return row


## Every row is label | control | value, the label this wide.
const ROW_LABEL_W := 92.0

## One plain line for each setting, shown in the status line while the mouse is on it.
const HELP := {
	"Base height": "How tall the base course along the bottom of the outer wall is (0 = none). Its colour and finish are under Materials > Base",
	"End walls": "The walls at each end of the stand: low and angled with the rake (with a rail), or full height",
	"360° screen": "A ring of screens hung under the roof all the way round, showing the score",
	"Align": "Line the words up left, centre or right",
	"Along": "Where along the wall it sits",
	"At night": "How it looks once the lights come on",
	"Back": "What closes the gap between the back wall and the roof: open, clad, glazed, a curved skin or the roof draped down",
	"Back curve": "Fewer rows towards the ends: the back curves round and the ends sit lower, the seats stay square to the pitch",
	"Backs": "How tall the seat backs are",
	"Box height": "How many rows up the private boxes sit",
	"Building takes time": "New stands open after a few home matches, behind scaffolding",
	"Clear edge": "A see-through strip along the front of the roof to let light onto the pitch",
	"Columns": "What holds the roof up: columns, or a cantilever with nothing in the way",
	"Concourse paving": "The surface of the walkways round the stands",
	"Contrast": "How strongly the mowing stripes show",
	"Cushion size": "How big the shell's inflated cushions are",
	"Depth": "How far it stands out from the wall",
	"Edge": "The shape of the roof's front edge",
	"Ends": "How the ends of the roof are finished: open, closed, glazed or folded down",
	"Entrances": "How the turnstile entrances look",
	"Fascia": "How deep the band along the roof's front edge is",
	"Font": "The lettering style",
	"Front": "What faces the pitch in front of the first row",
	"Front edge": "The barrier in front of the first row: a low wall, glass or a rail",
	"Hem height": "How far down the outside the shell's skin comes",
	"How many": "How many of them",
	"Kerbs": "The kerbs where paths and roads meet the grass",
	"Lettering on": "Which tier spells the word: one, or every tier",
	"Lettering position": "Where along the stand the word sits (keep it clear of the tunnel)",
	"Lettering size": "How big the letters are",
	"Lines": "How wide the pitch markings are",
	"Lower skin": "A different finish on the lower part of the wall",
	"Made as": "How it's built: painted, separate letters, a panel, a lightbox or a frame",
	"Name outside": "The ground's name in big letters on the outside of the shell",
	"Net depth": "How far back the net runs behind the goal",
	"On top": "Steelwork on top of the roof: none, girders front to back, one long girder, or a space frame",
	"Over the pitch": "Leave the middle open to the sky or close it with a lid",
	"Pattern": "The pattern it's painted in",
	"Pipes & vents": "Pipes, vents and plant on the back wall: the working side of a big stand",
	"Pylons": "Structure outside the stand that carries the roof",
	"Roof": "The roof's style",
	"Roof height": "Keep this roof up with the ring, or down at the stand's own height",
	"Seats": "The kind of seats",
	"Show": "Turn it on or off",
	"Size": "How big it is",
	"Slack": "How much the net hangs",
	"Spacing": "How far apart they are",
	"Steel underneath": "The steel lattice under the shell, seen from the seats",
	"Stripes": "How the pitch is mown",
	"Truss depth": "How deep the steelwork on the roof is",
	"Uplights": "Lights shining up the outside wall at night",
	"Vomitories": "Tunnels from the concourse up into the seats, spread evenly: about one per 3,500 places",
	"Wall": "The finish of the back wall",
	"Wall style": "The design of the outside wall",
	"Wave": "How much higher the shell rises over the sides than behind the goals",
	"Where": "Where they go",
	"Which stand": "The stand that holds up the tifo",
	"Who joins in": "Just the home end, or the whole ground",
	"Windows": "The windows in the back wall",
	"Rake °": "Rake: how steep the seating is. Steeper = better view and louder; too steep scares some fans",
	"Front ht": "Front height: how high the first row sits above the pitch. Higher = better view over the front, further from the action",
	"Concourse": "Concourse: extra room behind the stand for kiosks, bars and toilets",
	"From pitch": "From the pitch: how far the stand is set back. More room for sweeping corners; a little less atmosphere",
	"Gates": "Gates: turnstile entrances. More gates = shorter queues to get in",
	"Overhang": "Overhang: how far each upper tier reaches out over the one below",
	"Price ±": "Ticket price for this stand only, against its seating type's price",
	"Curve": "Curve: how far the middle of the stand bows back from the pitch",
	"At the ends": "Oval: how far the bowl's front sits from the goal lines",
	"At the sides": "Oval: how far the bowl's front sits from the touchlines",
	"Roundness": "How round the corner is: a full quarter circle, or squarer",
	"Squareness": "How square the oval is: lower = a true ellipse, higher = a rounded rectangle",
	"Roof reach": "How far the roof reaches over the seats",
	"Reach": "How far the roof reaches over the seats",
	"Tilt": "How steeply the roof slopes",
	"Height": "How high it stands",
	"Age": "How weathered it looks (looks only)",
	"Aisles": "Gangways up through the seats (looks only)",
	"Tunnels": "Vomitories: tunnels from the concourse into the seats (looks only)",
	"New stands": "The seating a new stand gets. Each tier's seating can be changed on the stand's card",
	"Seating": "What this tier holds: terrace (cheap, loud), safe standing, seats, family seats or premium (pricey, quiet)",
	"Share": "Season tickets: the share of places sold for the whole season. Cheaper per head, but those fans always come",
	"Masts": "How many floodlight masts",
	"Mast height": "How tall the floodlight masts are",
}


## Show the setting's one-line explanation in the status line while the mouse is on it.
func _help_on(c: Control, label: String) -> void:
	var help: String = HELP.get(label, "")
	if help == "":
		return
	# an ⓘ at the end of the row (added once the row's own controls are in)
	var b := _info_button(func() -> String: return help)
	c.add_child.call_deferred(b)


## A small round ⓘ: click it for a pop-up explaining the thing next to it.
func _info_button(text: Callable) -> Button:
	var b := Button.new()
	b.text = "i"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(22, 22)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_size_override("font_size", 12)
	var sb := _box(Color(1, 1, 1, 0.10), 11, Color(1, 1, 1, 0.35), 1, 0)
	var hv := _box(Color(C_ACCENT, 0.35), 11, C_ACCENT, 1, 0)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.pressed.connect(func(): show_info(String(text.call()), b.get_global_rect()))
	return b


var _info_pop: PopupPanel
var _info_label: Label


## The info pop-up: the text wrapped to a small panel beside `at`.
func show_info(text: String, at: Rect2) -> void:
	if text == "":
		return
	if _info_pop == null:
		_info_pop = PopupPanel.new()
		_info_pop.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.15, 0.97), 8, Color(1, 1, 1, 0.18), 1, 10))
		add_child(_info_pop)
		_info_label = Label.new()
		_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_info_label.custom_minimum_size = Vector2(260, 0)
		_info_label.add_theme_font_size_override("font_size", 13)
		_info_label.add_theme_color_override("font_color", C_TEXT)
		_info_pop.add_child(_info_label)
	_info_label.text = text.replace("\n", "\n")
	_info_pop.reset_size()
	var sz := _info_pop.get_contents_minimum_size() + Vector2(20, 20)
	var vp := get_viewport_rect().size
	var pos := Vector2(at.end.x + 6, at.position.y)
	if pos.x + sz.x > vp.x - 8:
		pos.x = at.position.x - sz.x - 6
	pos.y = clampf(pos.y, 8, vp.y - sz.y - 8)
	_info_pop.popup(Rect2i(Vector2i(pos), Vector2i(sz)))


## A labelled slider that applies when released.
func _slider(label: String, lo: float, hi: float, step: float, value: float, cb: Callable, live := Callable()) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var l := _label(label, 11, C_MUTED)
	l.custom_minimum_size = Vector2(ROW_LABEL_W, 0)
	row.add_child(l)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = value
	sl.custom_minimum_size = Vector2(170, 24)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fmt := "%d" if step >= 1.0 else ("%.1f" if step >= 0.1 else "%.2f")
	var val := _label(fmt % value, 11)
	val.custom_minimum_size = Vector2(40, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sl.value_changed.connect(func(v: float): val.text = fmt % v)
	_help_on(row, label)
	sl.drag_ended.connect(func(changed: bool):
		if changed:
			cb.call(sl.value))
	if live.is_valid():
		# show the change on the ground while dragging (a moment after the
		# mouse stops), the full refresh when it's let go
		var tm := Timer.new()
		tm.one_shot = true
		tm.wait_time = 0.12
		row.add_child(tm)
		tm.timeout.connect(func(): live.call(sl.value))
		sl.value_changed.connect(func(_v: float): tm.start())
	row.add_child(sl)
	row.add_child(val)
	return row


## A colour button that opens the full picker (hue wheel, saturation, value,
## hex). Applies when the picker closes.
## A colour button: shows the colour; clicking it opens the colour dialog
## (OK / Cancel). The callback runs only on OK, after the dialog has closed.
func _picker(tip: String, col: Color, cb: Callable, sz := Vector2(62, 60)) -> Button:
	var b := Button.new()
	b.custom_minimum_size = sz
	b.tooltip_text = tip + " (any colour)"
	var sb := _box(col, 6, Color(1, 1, 1, 0.35), 1, 2)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func(): pick_colour(tip, col, func(c: Color):
		cb.call(c)
		m._refresh()
		if category == "looks" and tray.visible:
			_open_category.call_deferred("looks")))
	return b


var _colour_dlg: Control


## The one colour dialog: a wheel, hex entry, OK and Cancel. `cb` gets the
## colour on OK (deferred, once the dialog is gone, so a rebuild can't pull
## the dialog out from under itself).
func pick_colour(title: String, col: Color, cb: Callable) -> void:
	if _colour_dlg and is_instance_valid(_colour_dlg):
		_colour_dlg.queue_free()
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.35)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	_colour_dlg = shade
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.1, 0.12, 0.16, 0.98), 12, C_ACCENT, 1, 12))
	shade.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(_label(title, 14))
	var pk := ColorPicker.new()
	pk.edit_alpha = false
	pk.picker_shape = ColorPicker.SHAPE_HSV_WHEEL
	pk.presets_visible = false
	pk.color = col
	v.add_child(pk)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.custom_minimum_size = Vector2(90, 32)
	cancel.pressed.connect(func(): shade.queue_free())
	row.add_child(cancel)
	var ok := Button.new()
	ok.text = "OK"
	ok.custom_minimum_size = Vector2(90, 32)
	ok.add_theme_stylebox_override("normal", _box(Color(C_ACCENT, 0.85), 8, C_ACCENT, 1, 4))
	ok.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	ok.pressed.connect(func():
		var chosen := pk.color
		shade.queue_free()
		cb.call_deferred(chosen))
	row.add_child(ok)
	v.add_child(row)
	(func():
		panel.reset_size()
		panel.position = (get_viewport_rect().size - panel.size) / 2.0).call_deferred()


func _swatch(col: Color, tip: String, on: bool, cb: Callable, text := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(40, 30)
	b.tooltip_text = tip
	b.text = text
	b.add_theme_font_size_override("font_size", 10)
	var sb := _box(col, 7, C_ACCENT if on else Color(1, 1, 1, 0.15), 2 if on else 1, 2)
	for st in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Color.BLACK if col.get_luminance() > 0.5 else Color.WHITE)
	b.pressed.connect(cb)
	return b


var _card_sel_key := ""


func refresh_card() -> void:
	# never free() here: this often runs from a button inside the card
	var sel_key := "%d|%d" % [m.selected, m.selected_fac]
	if sel_key == _card_sel_key and card.visible:
		_card_keep_scroll = card_scroll.scroll_vertical   # same thing, rebuilt: stay where you were
	_card_sel_key = sel_key
	card_body = _card_root
	for c in card_body.get_children():
		card_body.remove_child(c)
		c.queue_free()
	var g: Season = m.game
	var sel: int = m.selected
	var fsel: int = m.selected_fac
	if sel >= 0 and sel < g.layout.stands.size():
		_stand_card(sel)
	elif fsel >= 0 and fsel < g.layout.facilities.size():
		_facility_card(fsel)
	else:
		card.visible = false
		return
	card.visible = true
	if side == null:
		card.size = Vector2(380, 0)   # the old floating card; in the side panel its container sizes it
	else:
		card.get_parent().queue_sort()
	_place_card.call_deferred()
	_place_dock.call_deferred()


func _place_card() -> void:
	_place_dock()
	# a click that rebuilds the card keeps your place in it
	if _card_keep_scroll >= 0:
		var keep := _card_keep_scroll
		_card_keep_scroll = -1
		(func(): card_scroll.scroll_vertical = keep).call_deferred()


var _card_keep_scroll := -1


func _stand_card(i: int) -> void:
	var g: Season = m.game
	var s: Stand = g.layout.stands[i]
	var t: StandType = m.config.stand_type(s.type_id)
	var where := "%s corner" % s.side if s.is_corner() else "%s side" % { "N": "North", "S": "South", "E": "East", "W": "West" }[s.side]
	var own_name := String(s.extra("name")["text"])
	_card_header(s.type_id, own_name.capitalize() if own_name != "" else "%s stand" % t.display_name, "%s · %s places · %d rows × %d tier%s" % [where, _n(s.capacity(t)), s.rows(), s.tiers, "" if s.tiers == 1 else "s"])
	# tabs, so the card stays short: everything else lives on its own tab
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 4)
	for tdef in [["build", "Build"], ["look", "Look"], ["signs", "Signs & extras"], ["gear", "Gear"]]:
		var tid: String = tdef[0]
		var tb := Button.new()
		tb.text = tdef[1]
		tb.toggle_mode = true
		tb.button_pressed = card_tab == tid
		tb.add_theme_font_size_override("font_size", 12)
		tb.pressed.connect(func():
			card_tab = tid
			refresh_card.call_deferred())
		bar.add_child(tb)
	_card_root.add_child(bar)
	_tab_boxes = {}
	for tid in ["build", "look", "signs", "gear"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 8)
		_tab_boxes[tid] = box
	card_body = _tab_boxes["build"]
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_child(_action("+ Row", _short_money(g.rows_cost(i, s.rows() + 1)), func(): m._stand_action("row"), true, "Add a row of seats (every %d rows take another tile of ground)" % Stand.ROWS_PER_TILE))
	grid.add_child(_action("− Row", "", func(): m._stand_action("unrow"), s.rows() > 1, "Remove the back row (partial refund)"))
	var max_t: int = m.config.integer("layout/max_tiers")
	var tier_open: bool = s.tiers < max_t and g.is_unlocked("tier%d" % (s.tiers + 1))
	var tier_tip := "Add a tier" if tier_open else ("Max tiers" if s.tiers >= max_t else "Unlocks at %s fans" % _n(m.config.unlock_fans("tier%d" % (s.tiers + 1))))
	grid.add_child(_action("+ Tier", _short_money(g.tier_cost(i, s.tiers + 1)) if tier_open else "locked", func(): m._stand_action("tier"), tier_open, tier_tip))
	grid.add_child(_action("− Tier", "", func(): m._stand_action("untier"), s.tiers > 1, "Remove the top tier"))
	if not s.is_corner():
		var side_len := Stand.side_length(s.side, g.layout.pitch)
		var new_off: int = maxi(0, s.offset - m.EXTEND_STEP)
		var new_len: int = mini(side_len - s.offset, s.length + m.EXTEND_STEP)
		grid.add_child(_action("◀ Extend", _short_money(g.resize_cost(i, new_off, s.length + s.offset - new_off, s.depth)), func(): m._stand_action("left"), new_off != s.offset))
		grid.add_child(_action("Extend ▶", _short_money(g.resize_cost(i, s.offset, new_len, s.depth)), func(): m._stand_action("right"), new_len != s.length))
		var cut: int = mini(m.EXTEND_STEP, s.length - 1)
		grid.add_child(_action("▶ Shorten", "", func(): m._stand_action("trim_left"), cut > 0, "Take %d tiles off the left end (partial refund)" % cut))
		grid.add_child(_action("Shorten ◀", "", func(): m._stand_action("trim_right"), cut > 0, "Take %d tiles off the right end (partial refund)" % cut))
	card_body.add_child(grid)
	# what each tier holds
	if true:
		card_body.add_child(_label("SEATING", 11, C_MUTED))
		for k in s.tiers:
			var tier_k: int = k
			var names := {}
			for sid in SEATINGS:
				var nm: String = m.config.stand_type(sid).display_name
				var dc: float = g.seating_cost(i, tier_k, sid) if sid != s.tier_type(tier_k) else 0.0
				names[sid] = nm + ("" if dc == 0.0 else ("  ·  %s%s" % ["+" if dc > 0 else "−", _short_money(absf(dc))])) if g.is_unlocked(sid) else "%s (🔒 %s fans)" % [nm, _n(m.config.unlock_fans(sid))]
			var lab := "Seating" if s.tiers == 1 else "Tier %d" % (k + 1)
			var row := _chips(lab, SEATINGS, names, s.tier_type(k), func(v: String):
				m._report_err(m.game.set_seating(i, tier_k, v))
				m._refresh())
			if s.tiers > 1:
				_help_on(row, "Seating")
			card_body.add_child(row)
	# the seating's shape: angle, front height, concourse room
	card_body.add_child(_label("SHAPE", 11, C_MUTED))
	var set_shape := func(rake: float, plinth: float, cx: int) -> void:
		m._report_err(m.game.set_stand_shape(i, rake, plinth, cx))
		m._refresh()
	var live_shape := func(rake: float, plinth: float) -> void:
		if m.game.set_stand_shape(i, rake, plinth, s.concourse_extra) == "":
			m._sync_world()
	card_body.add_child(_slider("Rake °", m.config.num("layout/rake_min"), m.config.num("layout/rake_max"), 1.0, s.rake, func(v: float): set_shape.call(v, s.plinth, s.concourse_extra),
		func(v: float): live_shape.call(v, s.plinth)))
	card_body.add_child(_slider("Front ht", 0.1, m.config.num("layout/plinth_max"), 0.05, s.plinth, func(v: float): set_shape.call(s.rake, v, s.concourse_extra),
		func(v: float): live_shape.call(s.rake, v)))
	if not s.is_corner():
		card_body.add_child(_slider("Concourse", 0, m.config.integer("layout/concourse_extra_max"), 1, s.concourse_extra, func(v: float): set_shape.call(s.rake, s.plinth, int(v))))
	# how far back from the pitch: set back, the corners sweep round in wide curves
	var sb_row := HBoxContainer.new()
	sb_row.add_child(_slider("From pitch", 0, m.config.integer("layout/max_setback"), 1, s.setback, func(v: float):
		m._report_err(m.game.set_setback(i, int(v)))
		m._refresh()))
	var all_b := Button.new()
	all_b.text = "All stands"
	all_b.tooltip_text = "Set every stand this far from the pitch (one bowl)"
	all_b.add_theme_font_size_override("font_size", 11)
	all_b.pressed.connect(func():
		var want: int = m.game.layout.stands[i].setback
		var errs := PackedStringArray()
		for k in m.game.layout.stands.size():
			var e: String = m.game.set_setback(k, want)
			if e != "":
				errs.append(e)
		m._report_err("" if errs.is_empty() else errs[0])
		m._refresh())
	sb_row.add_child(all_b)
	card_body.add_child(sb_row)
	if not s.is_corner():
		# a side stand can curve: its ends sweep back, for oval grounds
		var bw := _slider("Curve", 0, m.config.integer("layout/max_bow"), 1, s.bow, func(v: float):
			m._report_err(m.game.set_bow(i, int(v)))
			m._refresh())
		bw.tooltip_text = "The middle bows back from the pitch, the ends stay put. With rounded corners at the same From pitch, the bowl becomes an oval."
		card_body.add_child(bw)
		if s.depth >= 4:
			# the back sweeps round, the front stays square to the pitch
			var cv := _slider("Back curve", 0, maxi(0, s.depth - 2), 1, s.curve, func(v: float):
				m._report_err(m.game.set_curve(i, int(v)))
				m._refresh())
			cv.tooltip_text = "Fewer rows towards the ends: the back wall curves round (an oval from outside) and the ends sit lower, while the seats stay square to the pitch."
			card_body.add_child(cv)
	if s.tiers > 1 and s.depth >= 4:
		card_body.add_child(_slider("Overhang", 0, maxi(1, s.depth / 2 - 1), 1, s.overhang, func(v: float):
			m._report_err(m.game.set_overhang(i, int(v)))
			m._refresh()))
	var n_gates: int = g.layout.gate_counts(m.config)[i]
	if g.layout.placed_gates:
		var acc: Dictionary = g.layout.gate_access(m.config)[i]
		var gl := _label(("%d gate%s can reach it; the nearest is %d tiles' walk" % [n_gates, "" if n_gates == 1 else "s", int(acc["dist"])]) if n_gates > 0 else "NO WAY IN: no gate reaches it. Place a Turnstile gate (Stands) against its outside wall, or on paving (a concourse or path) that leads here.", 12, C_TEXT if n_gates > 0 else C_BAD)
		gl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gl.custom_minimum_size = Vector2(260, 0)
		card_body.add_child(gl)
	else:
		card_body.add_child(_slider("Gates", 1, 20, 1, n_gates, func(v: float):
			m._report_err(m.game.set_gates(i, int(v)))
			m._refresh()))
	var cap_now: int = s.capacity(m.config.stand_type(s.type_id))
	var est: Dictionary = MatchdaySim.simulate_ingress(m.config, _one_stand_layout(s), [{ "attendance": cap_now, "capacity": cap_now }] as Array[Dictionary], g.club.staff_level("stewards"))
	if g.layout.placed_gates:
		# gates are shared: every stand full, this stand's share of the queues and its walk
		var full: Array[Dictionary] = []
		for st2 in g.layout.stands:
			var c2: int = st2.capacity(m.config.stand_type(st2.type_id))
			full.append({ "attendance": c2, "capacity": c2 })
		est = (MatchdaySim.simulate_ingress(m.config, g.layout, full, g.club.staff_level("stewards"))["stands"] as Array)[i]
	var it := "Full house: about %d min queueing" % roundi(float(est["wait"]))
	if int(est["late"]) > 0:
		it += ", %s late for kick-off (more gates%s)" % [_n(int(est["late"])), ", stairs or escalators" if s.tiers > 1 else ""]
	var il := _label(it, 11, C_BAD if int(est["late"]) > 0 else C_GOOD)
	il.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	il.custom_minimum_size = Vector2(260, 0)
	card_body.add_child(il)
	# this stand's own ticket price, against its type's
	var base_price: float = g.club.price(s.type_id)
	card_body.add_child(_slider("Price ±", -50, 50, 5, roundi(s.price_adj * 100.0), func(v: float):
		m._report_err(g.set_stand_price(i, v / 100.0))
		m._refresh()))
	card_body.add_child(_label("Tickets here: %s (the %s price is %s)" % [Season.money(base_price * (1.0 + s.price_adj)), m.config.stand_type(s.type_id).display_name.to_lower(), Season.money(base_price)], 11, C_MUTED))
	var aw := CheckButton.new()
	aw.text = "Away end"
	aw.tooltip_text = "Set aside for visiting fans: they fill its empty places and pay at the gate"
	aw.button_pressed = s.away
	aw.add_theme_font_size_override("font_size", 12)
	aw.toggled.connect(func(on: bool):
		m._report_err(g.set_away_end(i, on))
		m._refresh())
	card_body.add_child(aw)
	if s.wear > 0:
		var wr := HBoxContainer.new()
		var wl := _label("Built or refurbished %d season%s ago · upkeep +%d%%" % [s.wear, "" if s.wear == 1 else "s", roundi((Layout.wear_factor(m.config, s) - 1.0) * 100.0)], 11, C_MUTED)
		wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wr.add_child(wl)
		var rf := Button.new()
		rf.text = "Refurbish %s" % _short_money(g.refurbish_cost(i))
		rf.tooltip_text = "As good as new: upkeep back down, the weathering gone"
		rf.pressed.connect(func():
			m._report_err(g.refurbish_stand(i))
			m._refresh())
		wr.add_child(rf)
		card_body.add_child(wr)
	# how this stand did at the last home game
	var lr: MatchdayReport = m.last_report
	if lr != null and lr.home and i < lr.stands.size():
		var sr: Dictionary = lr.stands[i]
		var att := int(sr.get("attendance", 0))
		var takings := att * g.club.price(s.type_id)
		var fill_pct := roundi(float(sr.get("fill", 0.0)) * 100.0)
		var ll := _label("Last home game: %s fans (%d%% full) · %s in tickets" % [_n(att), fill_pct, Season.money(takings)], 11, C_MUTED)
		ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ll.custom_minimum_size = Vector2(260, 0)
		card_body.add_child(ll)
	var vq: float = MatchdaySim.view_quality(m.config, s)
	var stp: float = MatchdaySim.steepness(m.config, s)
	var vtxt := "View from the seats: %d%%" % roundi(vq * 100.0)
	if vq < 0.97:
		vtxt += "  ·  " + ("too shallow, heads in the way" if s.rake < m.config.num("view/good_rake") else "back rows a long way from the pitch")
	if stp > 0.0:
		vtxt += "  ·  very steep: some fans get nervous"
	if s.roof == "shed":
		vtxt += "  ·  pillars in the way"
	var vl := _label(vtxt, 11, C_GOOD if vq >= 0.95 and stp == 0.0 else C_ACCENT)
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size = Vector2(260, 0)
	card_body.add_child(vl)
	card_body = _tab_boxes["look"]
	var pv_names := paving_names()
	pv_names[""] = "As the ground (%s)" % String(pv_names.get(g.layout.concourse_paving, "Concourse"))
	card_body.add_child(_chips("Concourse paving", [""] + paving_ids(), pv_names, s.paving, func(v: String):
		s.paving = v
		m._world_sig = 0
		m._refresh()))
	if g.layout.stands.size() > 1:
		# borrow another stand's whole look (roof, materials, colours, seats)
		var cp := OptionButton.new()
		cp.add_theme_font_size_override("font_size", 12)
		cp.add_item("Copy the look of another stand…", -1)
		var ids: Array[int] = []
		for j in g.layout.stands.size():
			if j == i:
				continue
			var o: Stand = g.layout.stands[j]
			var nm := ("%s corner" % o.side) if o.is_corner() else ("%s %s" % [o.side, m.config.stand_type(o.type_id).display_name.to_lower()])
			cp.add_item(nm, j)
			ids.append(j)
		cp.tooltip_text = "Copy the roof, materials, colours and seats of another stand onto this one"
		cp.item_selected.connect(func(k: int):
			var jj := cp.get_item_id(k)
			if jj >= 0:
				m._report_err(g.copy_stand_look(jj, i))
				m._refresh())
		card_body.add_child(cp)
		var all := Button.new()
		all.text = "Use this look on every stand"
		all.add_theme_font_size_override("font_size", 12)
		all.tooltip_text = "Copy this stand's roof, materials, colours, seats, lights and details onto every other stand and corner (each keeps its own words)"
		all.pressed.connect(func():
			m._report_err(g.copy_look_to_all(i))
			m._refresh())
		card_body.add_child(all)
	var roof_cost: float = s.capacity(m.config.stand_type(s.type_id)) * m.config.num("layout/roof_cost_per_place")
	card_body.add_child(_label("ROOF", 11, C_MUTED))
	if s.roof == "open":
		var hint := _label("A roof costs %s and keeps fans coming in rain and snow." % Season.money(roof_cost), 11, C_ACCENT)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(240, 0)
		card_body.add_child(hint)
	var roof_names := {}
	for r in Stand.ROOF_STYLES:
		roof_names[r] = ROOF_NAMES[r] + ("  ·  %s" % Season.money(roof_cost) if s.roof == "open" and r != "open" else "")
	card_body.add_child(_chips("Roof", Array(Stand.ROOF_STYLES), roof_names, s.roof, func(v: String): m._restyle(v, ""), "roof_"))
	if s.roof != "open" and not s.is_corner():
		var rl := CheckButton.new()
		rl.text = "Floodlights on the roof  ·  %s" % _short_money(s.length * m.config.num("floodlights/roof_lights_per_tile"))
		rl.add_theme_font_size_override("font_size", 12)
		rl.tooltip_text = "Lamps along the front of this roof. Two lit roofs (or a lit roof and a mast) light the pitch for evening games."
		rl.button_pressed = s.roof_lights
		rl.toggled.connect(func(on: bool):
			m._report_err(m.game.set_roof_lights(i, on))
			m._refresh())
		card_body.add_child(rl)
	card_body.add_child(_label("OUTSIDE WALLS & SEATS", 11, C_MUTED))
	# the outside wall's style, each with a picture
	card_body.add_child(_chips("Wall style", Stand.FACADES, FACADE_NAMES, s.facade, func(v: String):
		m._report_err(m.game.set_facade(i, v))
		m._refresh(), "facade_"))
	var seat_row := HBoxContainer.new()
	var sl0 := _label("Seat colour", 11, C_MUTED)
	sl0.custom_minimum_size = Vector2(ROW_LABEL_W, 0)
	seat_row.add_child(sl0)
	seat_row.add_child(_picker("Seat colour", m.renderer.seat_color(s), func(c: Color): m._restyle("", c.to_html(false)), Vector2(40, 26)))
	card_body.add_child(seat_row)
	# seats, aisles and the stand's small parts
	var dt := s.extra("detail")
	var set_dt := func(d: Dictionary) -> void:
		m._report_err(m.game.set_stand_extra(i, "detail", d))
		m._refresh()
	if m.renderer.has_seats(s):
		card_body.add_child(_chips("Seats", Stand.SEAT_STYLES, { "tipup": "Tip-up", "bucket": "Bucket", "padded": "Padded", "bench": "Bench" }, String(dt["seat_style"]), func(v: String): set_dt.call({ "seat_style": v })))
		if String(dt["seat_style"]) != "bench":
			card_body.add_child(_chips("Backs", Stand.SEAT_BACKS, { "low": "Low", "standard": "Standard", "high": "High" }, String(dt["back"]), func(v: String): set_dt.call({ "back": v })))
	if Layout.internal_concourse(s, m.config) and not s.is_corner():
		var ob := _chips("Concourse", ["closed", "open"], { "closed": "Walled in", "open": "Open on columns" }, "open" if bool(dt.get("open_back", false)) else "closed", func(v: String): set_dt.call({ "open_back": v == "open" }))
		ob.tooltip_text = "Stand the back of the stand on columns at ground level, so the concourse under the seats shows"
		card_body.add_child(ob)
	if not s.is_corner():
		card_body.add_child(_chips("End walls", ["angled", "full"], { "angled": "Low, angled", "full": "Full height" }, String(dt.get("end_walls", "angled")), func(v: String): set_dt.call({ "end_walls": v })))
	card_body.add_child(_slider("Base height", 0.0, 4.0, 0.1, float(dt.get("base_h", 1.2)), func(v: float): set_dt.call({ "base_h": v })))
	card_body.add_child(_chips("Front edge", ["wall", "glass", "rail"], { "wall": "Low wall", "glass": "Glass", "rail": "Railing" }, String(dt.get("front_style", "wall")), func(v: String): set_dt.call({ "front_style": v })))
	if s.type_id == "premium":
		var bx: bool = dt["boxes"]
		card_body.add_child(_chips("Front", ["open", "boxes"], { "open": "Open seats", "boxes": "Glazed boxes" }, "boxes" if bx else "open", func(v: String): set_dt.call({ "boxes": v == "boxes" })))
		if bx:
			card_body.add_child(_slider("Box height", 1, 6, 1, int(dt["box_every"]), func(v: float): set_dt.call({ "box_every": int(v) })))
			var bgc: Color = Color.html(dt["box_glass"]) if String(dt.get("box_glass", "")) != "" else Color(0.2, 0.28, 0.34)
			card_body.add_child(_picker("Box glazing tint", bgc, func(c: Color): set_dt.call({ "box_glass": c.to_html(false) }), Vector2(40, 26)))
	if not s.is_corner():
		var L: int = s.length
		var cur_aisles: int = StadiumRendererRef.aisle_count(s, float(L))
		card_body.add_child(_slider("Aisles", 0, 8, 1, cur_aisles, func(v: float): set_dt.call({ "aisles": int(v) })))
		if s.depth >= 8 and not s.is_corner() and not g.layout.placed_voms:
			var cur_v: int = StadiumRendererRef.vom_centres(s, float(L)).size()
			card_body.add_child(_slider("Tunnels", 0, 8, 1, cur_v, func(v: float): set_dt.call({ "voms": int(v) })))
	if g.layout.placed_voms:
		# vomitories spread evenly along the stand in one go
		var vc: Array[int] = g.layout.vom_counts(m.config)
		var vs := _slider("Vomitories", 0, m.config.integer("layout/max_voms_per_stand"), 1, vc[i], func(v: float):
			m._report_err(g.spread_voms(i, int(v)))
			m._refresh())
		vs.tooltip_text = "Tunnels from the concourse up into the seats, spread evenly. About one per 3,500 places."
		card_body.add_child(vs)
	var drow := HFlowContainer.new()
	var parts2 := [["steps", "Steps", Color(0.86, 0.86, 0.84)], ["nosing", "Nosing", Color(0.95, 0.78, 0.12)], ["rail", "Handrails", Color(0.42, 0.44, 0.47)]]
	if s.type_id in ["terrace", "safe_standing"]:
		parts2.append(["barrier", "Barriers", Color(0.85, 0.75, 0.2) if s.type_id == "terrace" else Color(0.25, 0.26, 0.28)])
	for pd in parts2:
		var key: String = pd[0]
		var bx := VBoxContainer.new()
		bx.add_theme_constant_override("separation", 0)
		bx.add_child(_label(pd[1], 10, C_MUTED))
		var cur: Color = Color.html(dt[key]) if String(dt[key]) != "" else pd[2]
		bx.add_child(_picker(String(pd[1]) + " colour", cur, func(col: Color): set_dt.call({ key: col.to_html(false) }), Vector2(44, 26)))
		drow.add_child(bx)
	card_body.add_child(drow)
	# the roof's shape
	if s.roof in ["cantilever", "translucent", "solar", "mast", "gable", "shed", "barrel", "truss", "membrane", "sawtooth"]:
		var rs := s.extra("roof_shape")
		var set_rs := func(d: Dictionary) -> void:
			m._report_err(m.game.set_stand_extra(i, "roof_shape", d))
			m._refresh()
		card_body.add_child(_label("ROOF SHAPE", 11, C_MUTED))
		card_body.add_child(_slider("Reach", 0.4, 1.5, 0.05, float(rs["reach"]), func(v: float): set_rs.call({ "reach": v })))
		if g.layout.roof_ring:
			var own := bool(rs.get("own_height", false))
			var oh := _chips("Roof height", ["ring", "own"], { "ring": "With the ring", "own": "Its own" }, "own" if own else "ring", func(v: String): set_rs.call({ "own_height": v == "own" }))
			oh.tooltip_text = "A low stand under a ring of bigger ones can keep its roof down at its own height instead of up at the ring's"
			card_body.add_child(oh)
		if s.roof in ["cantilever", "translucent", "solar", "mast", "truss"]:
			card_body.add_child(_slider("Tilt", -1.0, 1.5, 0.05, float(rs["tilt"]), func(v: float): set_rs.call({ "tilt": v })))
			card_body.add_child(_slider("Fascia", 0.0, 2.0, 0.05, float(rs["fascia_h"]), func(v: float): set_rs.call({ "fascia_h": v })))
			card_body.add_child(_chips("Columns", Stand.COLUMN_STYLES, { "round": "Round", "ibeam": "I-beam", "lattice": "Lattice", "none": "None" }, String(rs["columns"]), func(v: String): set_rs.call({ "columns": v })))
		if s.roof in ["cantilever", "translucent", "solar", "mast"]:
			card_body.add_child(_chips("Edge", Stand.ROOF_EDGES, { "straight": "Straight", "wave": "Wave", "arch": "Arch", "sawtooth": "Saw" }, String(rs["edge"]), func(v: String): set_rs.call({ "edge": v })))
			card_body.add_child(_slider("Clear edge", 0.0, 0.6, 0.05, float(rs.get("clear_strip", 0.0)), func(v: float): set_rs.call({ "clear_strip": v })))
			card_body.add_child(_chips("Back", ["open", "closed", "glazed", "tyre", "drape"], { "open": "Open", "closed": "Clad", "glazed": "Glazed", "tyre": "Curved skin", "drape": "Draped roof" }, String(rs.get("back", "open")), func(v: String): set_rs.call({ "back": v })))
			card_body.add_child(_chips("Ends", Stand.ROOF_ENDS, { "open": "Open", "closed": "Closed", "glazed": "Glazed", "cranked": "Folded down" }, String(rs.get("ends", "open")), func(v: String): set_rs.call({ "ends": v })))
		card_body.add_child(_chips("On top", Stand.TOP_TRUSSES, { "none": "Nothing", "cross": "Girders", "long": "Long girder", "space_frame": "Space frame" }, String(rs["top_truss"]), func(v: String): set_rs.call({ "top_truss": v })))
		if String(rs["top_truss"]) != "none" or s.roof == "truss":
			card_body.add_child(_slider("Truss depth", 0.3, 3.0, 0.05, float(rs["truss_h"]), func(v: float): set_rs.call({ "truss_h": v })))
		card_body.add_child(_chips("Pylons", Stand.PYLON_STYLES, { "none": "None", "steel_pylon": "Steel pylons", "lattice_tower": "Lattice towers", "concrete_tower": "Concrete towers", "a_frame": "A-frames", "box_girder": "Box girders" }, String(rs["pylons"]), func(v: String): set_rs.call({ "pylons": v })))
		if s.roof == "mast" and String(rs["pylons"]) == "none":
			card_body.add_child(_slider("Masts", 2, 8, 1, int(rs["pylon_count"]), func(v: float): set_rs.call({ "pylon_count": int(v) })))
			card_body.add_child(_slider("Mast height", 0.5, 3.0, 0.05, float(rs["pylon_h"]), func(v: float): set_rs.call({ "pylon_h": v })))
		if String(rs["pylons"]) != "none":
			card_body.add_child(_slider("How many", 1, 8, 1, int(rs["pylon_count"]), func(v: float): set_rs.call({ "pylon_count": int(v) })))
			card_body.add_child(_slider("Height", 0.5, 3.0, 0.05, float(rs["pylon_h"]), func(v: float): set_rs.call({ "pylon_h": v })))
	card_body.add_child(_label("WALLS, WINDOWS & AGE", 11, C_MUTED))
	card_body.add_child(_slider("Age", 0.0, 1.0, 0.05, float(s.extra("age")["years"]), func(v: float):
		m._report_err(g.set_stand_extra(i, "age", { "years": v }))
		m._refresh()))
	card_body.add_child(_chips("Pipes & vents", ["off", "on"], { "off": "Clean wall", "on": "Downpipes, gutter, vents" }, "on" if bool(s.extra("detail").get("services", false)) else "off", func(v: String):
		m._report_err(g.set_stand_extra(i, "detail", { "services": v == "on" }))
		m._refresh()))
	# the turnstile entrances on the back wall
	var en := s.extra("entrances")
	var set_en := func(d: Dictionary) -> void:
		m._report_err(g.set_stand_extra(i, "entrances", d))
		m._refresh()
	var enr := HFlowContainer.new()
	if not g.layout.placed_gates:   # placed gates choose their own look
		enr.add_child(_chips("Entrances", ["auto", "gatehouse", "doors"], { "auto": "By size", "gatehouse": "Gatehouses", "doors": "Plain doors" }, String(en["style"]), func(v: String): set_en.call({ "style": v })))
	var enc: Color = Color.html(en["color"]) if String(en["color"]) != "" else g.club.primary_color
	enr.add_child(_picker("Entrance colour", enc, func(c: Color): set_en.call({ "color": c.to_html(false) }), Vector2(40, 26)))
	card_body.add_child(enr)
	var ene := LineEdit.new()
	ene.text = String(en["text"])
	ene.max_length = 20
	ene.placeholder_text = "TURNSTILES"
	ene.custom_minimum_size = Vector2(200, 26)
	ene.text_submitted.connect(func(t: String): set_en.call({ "text": t.strip_edges() }))
	ene.focus_exited.connect(func():
		if ene.text.strip_edges() != String(en["text"]):
			set_en.call({ "text": ene.text.strip_edges() }))
	card_body.add_child(ene)
	# a second finish on the lower part of the wall
	var spl := s.extra("split")
	card_body.add_child(_slider("Lower skin", 0.0, 0.9, 0.05, float(spl["height"]), func(v: float):
		m._report_err(g.set_stand_extra(i, "split", { "height": v }))
		m._refresh()))
	if float(spl["height"]) > 0.01:
		var sob := OptionButton.new()
		for fi in Stand.FINISHES.size():
			sob.add_item(String(Stand.FINISHES[fi]).capitalize().replace("_", " "), fi)
		sob.selected = maxi(0, Stand.FINISHES.find(String(spl["mat"])))
		sob.item_selected.connect(func(ix: int):
			m._report_err(g.set_stand_extra(i, "split", { "mat": String(Stand.FINISHES[ix]) }))
			m._refresh())
		var srow := HBoxContainer.new()
		srow.add_child(_label("Lower finish", 11, C_MUTED))
		srow.add_child(sob)
		var spc: Color = Color.html(spl["color"]) if String(spl["color"]) != "" else Color(0.45, 0.65, 0.68)
		srow.add_child(_picker("Lower colour", spc, func(c: Color):
			m._report_err(g.set_stand_extra(i, "split", { "color": c.to_html(false) }))
			m._refresh(), Vector2(40, 26)))
		card_body.add_child(srow)
	# windows over any facade
	var wo := s.extra("windows")
	var wr := HFlowContainer.new()
	wr.add_child(_chips("Windows", ["default", "strip", "grid", "tall"], { "default": "As the facade", "strip": "Strip", "grid": "Grid", "tall": "Tall slots" }, String(wo["style"]), func(v: String):
		m._report_err(g.set_stand_extra(i, "windows", { "style": v }))
		m._refresh()))
	if String(wo["style"]) != "default":
		var wf: Color = Color.html(wo["frame"]) if String(wo["frame"]) != "" else Color(0.22, 0.23, 0.25)
		wr.add_child(_picker("Window frames", wf, func(c: Color):
			m._report_err(g.set_stand_extra(i, "windows", { "frame": c.to_html(false) }))
			m._refresh(), Vector2(40, 26)))
	card_body.add_child(wr)
	# every part of the stand: its finish (material) and colour
	card_body.add_child(_label("MATERIALS & COLOURS", 11, C_MUTED))
	var mhelp := _label("Each part of the stand: what it's made of, and its colour.", 11, C_MUTED)
	mhelp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mhelp.custom_minimum_size = Vector2(300, 0)
	card_body.add_child(mhelp)
	var pnt := s.extra("paint")
	var club: ClubState = m.game.club
	var parts := [["wall", "Walls"], ["base", "Base"], ["trim", "Ends & trim"], ["band", "Band"], ["front", "Front wall"]]
	if String(pnt["wall_mat"]).begins_with("etfe") or String(pnt["trim_mat"]).begins_with("etfe"):
		parts.insert(1, ["glow", "Night glow"])   # a skin's colour when lit at night
	if s.roof != "open":
		parts += [["roof", "Roof"], ["fascia", "Fascia"], ["steel", "Steelwork"]]
		if String(s.extra("roof_shape")["pylons"]) != "none":
			parts += [["pylon", "Pylons"]]
	var fin_names := { "": "Default", "concrete": "Concrete", "precast": "Precast panels", "render": "Render", "plaster": "Painted plaster",
		"brick": "Brick", "sandstone": "Sandstone", "granite": "Granite", "wood": "Wood", "cladding": "Cladding", "metal_sheet": "Metal sheet",
		"corrugated": "Corrugated", "steel_plate": "Steel plate", "tiles": "Facade tiles", "rusty": "Weathered steel", "glass": "Glass", "paint": "Smooth paint", "etfe": "ETFE cushions (glow at night)", "etfe_ribs": "ETFE ribs (glow at night)" }
	var presets := [["", "Natural", Color(0.85, 0.85, 0.85)], ["ffffff", "White", Color.WHITE], ["e9e1cf", "Cream", Color(0.91, 0.88, 0.81)],
		["9a9a98", "Grey", Color(0.6, 0.6, 0.6)], ["2b2b2e", "Charcoal", Color(0.17, 0.17, 0.18)], ["8a3b2a", "Brick red", Color(0.54, 0.23, 0.16)],
		["c9a36a", "Sand", Color(0.79, 0.64, 0.42)], ["1f3a5f", "Navy", Color(0.12, 0.23, 0.37)], ["2f5a34", "Green", Color(0.18, 0.35, 0.2)],
		[club.primary_color.to_html(false), "Club colour", club.primary_color], [club.secondary_color.to_html(false), "Club second colour", club.secondary_color]]
	for pd in parts:
		var key: String = pd[0]
		var set_p := func(d: Dictionary) -> void:
			m._report_err(m.game.set_stand_extra(i, "paint", d))
			m._refresh()
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var l := _label(pd[1], 11, C_MUTED)
		l.custom_minimum_size = Vector2(72, 0)
		row.add_child(l)
		if pnt.has(key + "_mat"):
			var ob := OptionButton.new()
			ob.add_theme_font_size_override("font_size", 11)
			var ids: Array = [""] + Stand.FINISHES
			for fid in ids:
				ob.add_item(fin_names.get(fid, String(fid).capitalize()))
			ob.select(maxi(0, ids.find(String(pnt[key + "_mat"]))))
			ob.tooltip_text = "What the %s is made of" % String(pd[1]).to_lower()
			ob.item_selected.connect(func(k: int): set_p.call({ key + "_mat": ids[k] }))
			row.add_child(ob)
		var cur: Color = Color.html(pnt[key]) if String(pnt[key]) != "" else Color(0.85, 0.85, 0.85)
		# a named colour (with a swatch) or your own from the picker
		var cob := OptionButton.new()
		cob.add_theme_font_size_override("font_size", 11)
		cob.fit_to_longest_item = false
		cob.custom_minimum_size = Vector2(96, 0)
		var sel := -1
		for k in presets.size():
			var pr: Array = presets[k]
			cob.add_icon_item(_colour_icon(pr[2]), String(pr[1]), k)
			if String(pnt[key]) == String(pr[0]):
				sel = k
		if sel < 0:
			cob.add_icon_item(_colour_icon(cur), "Your own", presets.size())
			sel = presets.size()
		cob.select(sel)
		cob.tooltip_text = "%s colour" % String(pd[1])
		cob.item_selected.connect(func(k: int):
			if k < presets.size():
				set_p.call({ key: String((presets[k] as Array)[0]) }))
		row.add_child(cob)
		row.add_child(_picker(String(pd[1]) + " colour (any)", cur, func(col: Color): set_p.call({ key: col.to_html(false) }), Vector2(28, 24)))
		card_body.add_child(row)
	card_body = _tab_boxes["signs"]
	_extras_section(i, s)
	if s.tiers > 1:
		# the fronts of the upper tiers, as seen from the pitch
		var tfo := s.extra("tier_front")
		var set_tf := func(d: Dictionary) -> void:
			m._report_err(g.set_stand_extra(i, "tier_front", d))
			m._refresh()
		card_body.add_child(_label("UPPER TIER FRONTS", 11, C_MUTED))
		var tfr := HFlowContainer.new()
		tfr.add_child(_chips("Front", ["paint", "led", "glass"], { "paint": "Painted", "led": "LED ribbon", "glass": "Glass" }, String(tfo["style"]), func(v: String): set_tf.call({ "style": v })))
		var tfc: Color = Color.html(tfo["color"]) if String(tfo["color"]) != "" else g.club.primary_color
		tfr.add_child(_picker("Tier front colour", tfc, func(c: Color): set_tf.call({ "color": c.to_html(false) }), Vector2(40, 26)))
		card_body.add_child(tfr)
		if String(tfo["style"]) != "glass":
			var tfe := LineEdit.new()
			tfe.text = String(tfo["text"])
			tfe.max_length = 32
			tfe.placeholder_text = "Words on the tier front (LED: blank = adverts)"
			tfe.custom_minimum_size = Vector2(240, 28)
			tfe.text_submitted.connect(func(t: String): set_tf.call({ "text": t.strip_edges() }))
			tfe.focus_exited.connect(func():
				if tfe.text.strip_edges() != String(tfo["text"]):
					set_tf.call({ "text": tfe.text.strip_edges() }))
			card_body.add_child(tfe)
	# facade uplighting at night
	var upl := s.extra("uplight")
	var set_u := func(d: Dictionary) -> void:
		m._report_err(g.set_stand_extra(i, "uplight", d))
		m._refresh()
	card_body.add_child(_label("NIGHT LIGHTING", 11, C_MUTED))
	var ur := HFlowContainer.new()
	ur.add_child(_chips("Uplights", ["off", "on"], { "off": "Off", "on": "On" }, "on" if bool(upl["on"]) else "off", func(v: String): set_u.call({ "on": v == "on" })))
	if bool(upl["on"]):
		var uc: Color = Color.html(upl["color"]) if String(upl["color"]) != "" else g.club.primary_color
		ur.add_child(_picker("Uplight colour", uc, func(c: Color): set_u.call({ "color": c.to_html(false) }), Vector2(40, 26)))
	card_body.add_child(ur)
	if bool(upl["on"]):
		card_body.add_child(_slider("Spacing", 2.0, 12.0, 0.5, float(upl["spacing"]), func(v: float): set_u.call({ "spacing": v })))
	if not s.is_corner():
		# the giant flag passed over this stand on big matchdays
		var dsp := s.extra("display")
		var set_d := func(d: Dictionary) -> void:
			m._report_err(g.set_stand_extra(i, "display", d))
			m._refresh()
		card_body.add_child(_label("GIANT FLAG ON MATCHDAYS", 11, C_MUTED))
		card_body.add_child(_chips("Show", ["auto", "on", "off"], { "auto": "Crowd decides", "on": "Always", "off": "Never" }, String(dsp["giant"]), func(v: String): set_d.call({ "giant": v })))
		if String(dsp["giant"]) != "off":
			card_body.add_child(_chips("Pattern", ["stripes", "halves", "hoops", "crest", "plain"], { "stripes": "Stripes", "halves": "Halves", "hoops": "Hoops", "crest": "Crest", "plain": "Plain" }, String(dsp["flag"]), func(v: String): set_d.call({ "flag": v })))
			card_body.add_child(_slider("Size", 0.2, 1.0, 0.05, float(dsp["spread"]), func(v: float): set_d.call({ "spread": v })))
	card_body = _tab_boxes["look"]
	if s.is_corner():
		var shp := HBoxContainer.new()
		for sh in Stand.CORNER_SHAPES:
			var shh: String = sh
			shp.add_child(_swatch(Color(0.25, 0.28, 0.33) if shh != s.shape else Color(C_ACCENT, 0.9), shh.capitalize() + " corner", shh == s.shape, func():
				m._report_err(m.game.set_corner_shape(i, shh))
				m._refresh(), shh.capitalize()))
		card_body.add_child(shp)
		if s.shape == "rounded":
			# from a full quarter circle down to nearly square with a tight radius
			card_body.add_child(_slider("Roundness", 0.15, 1.0, 0.05, s.roundness, func(v: float):
				m._report_err(m.game.set_corner_roundness(i, v))
				m._refresh()))
		var mt := Button.new()
		mt.text = "Match the stands beside it"
		mt.add_theme_font_size_override("font_size", 12)
		mt.tooltip_text = "Give this corner the depth, tiers, overhang, distance from the pitch and look of the stands either side, so the bowl runs round at one height"
		mt.pressed.connect(func():
			m._report_err(m.game.match_corner(i))
			m._refresh())
		card_body.add_child(mt)
	# mounted gear
	var gear := VBoxContainer.new()
	var stand_tiles: Dictionary = g.layout.stand_tile_map()
	for fi in g.layout.facilities.size():
		var f: Facility = g.layout.facilities[fi]
		var ft: FacilityType = m.config.facility_type(f.type_id)
		if ft.layer == "bowl" and stand_tiles.get(f.pos, -1) == i:
			var idx := fi
			var row := HFlowContainer.new()
			var b := _icon_button(ft.id, "Remove the %s" % ft.display_name.to_lower(), 34, func():
				m._report_err(m.game.demolish_facility(idx))
				m._refresh())
			row.add_child(b)
			if ft.styles.size() > 1:
				var cur: String = f.style if f.style != "" else ft.styles[0]
				for stv in ft.styles:
					var sv: String = stv
					row.add_child(_swatch(Color(C_ACCENT, 0.9) if sv == cur else Color(0.25, 0.28, 0.33), "Style", sv == cur, func():
						m._report_err(m.game.restyle_facility(idx, sv))
						m._refresh(), sv.capitalize().replace("_", " ")))
			for key in ft.options:
				var kk: String = key
				row.add_child(_label(GEAR_OPTION_NAMES.get(kk, kk.capitalize()), 10, C_MUTED))
				for v in ft.options[kk]:
					var vv: String = v
					var on: bool = f.opt(ft, kk) == vv
					row.add_child(_swatch(Color(C_ACCENT, 0.9) if on else Color(0.25, 0.28, 0.33), "%s: %s" % [kk, vv], on, func():
						m._report_err(m.game.set_facility_option(idx, kk, vv))
						m._refresh(), vv.capitalize()))
			gear.add_child(row)
	card_body = _tab_boxes["gear"]
	if gear.get_child_count() > 0:
		card_body.add_child(_label("MOUNTED GEAR (click an icon to remove it)", 11, C_MUTED))
		card_body.add_child(gear)
	else:
		card_body.add_child(_label("Nothing mounted yet. Add video boards, scoreboards\nand speakers from \"In the bowl\".", 12, C_MUTED))
	card_body = _tab_boxes["build"]
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_END
	var dem := _icon_button("trashcan", "Demolish this stand (%d%% refund)" % roundi(100 * m.config.num("season/demolish_refund_fraction")), 36, func(): m._stand_action("demolish"))
	dem.get_child(0).tint = C_BAD
	dem.get_child(0).queue_redraw()
	bot.add_child(dem)
	card_body.add_child(bot)
	card_body = _card_root
	for tb in _tab_boxes.values():
		_foldable(tb as VBoxContainer)
	card_body.add_child(_tab_boxes[card_tab])


var folded := {}   # section heading -> true when folded shut (kept while you play)


## Turn every section heading (the small grey capitals) in a card tab into a
## button that folds its section open or shut.
func _foldable(box: VBoxContainer) -> void:
	var kids := box.get_children()
	var i := 0
	while i < kids.size():
		var c: Node = kids[i]
		var is_head := c is Label and (c as Label).text == (c as Label).text.to_upper() and (c as Label).text.length() > 3 \
			and not (c as Label).text.contains("\n")
		if not is_head:
			i += 1
			continue
		var title: String = (c as Label).text
		var members: Array[Control] = []
		var j := i + 1
		while j < kids.size():
			var n: Node = kids[j]
			if n is Label and (n as Label).text == (n as Label).text.to_upper() and (n as Label).text.length() > 3 and not (n as Label).text.contains("\n"):
				break
			if n is Control:
				members.append(n as Control)
			j += 1
		var btn := Button.new()
		btn.flat = true
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.add_theme_font_size_override("font_size", 11)
		btn.add_theme_color_override("font_color", C_MUTED)
		var shut: bool = folded.get(title, false)
		btn.text = ("▸ " if shut else "▾ ") + title
		for mem in members:
			mem.visible = not shut
		btn.pressed.connect(func():
			var now: bool = not folded.get(title, false)
			folded[title] = now
			btn.text = ("▸ " if now else "▾ ") + title
			for mem in members:
				if is_instance_valid(mem):
					mem.visible = not now)
		box.add_child(btn)
		box.move_child(btn, (c as Node).get_index())
		c.queue_free()
		i = j


## The stand's switchable add-ons: its name sign (text, place, size, colour,
## lit at night) and toggles for flags, an LED strip, a clock and banners.
func _extras_section(i: int, s: Stand) -> void:
	var set_extra := func(key: String, settings: Dictionary) -> void:
		m._report_err(m.game.set_stand_extra(i, key, settings))
		m._refresh()
	card_body.add_child(_label("NAME SIGN", 11, C_MUTED))
	var nm := s.extra("name")
	var on: bool = nm["on"]
	var row := HBoxContainer.new()
	row.add_child(_swatch(Color(C_ACCENT, 0.9) if on else Color(0.25, 0.28, 0.33), "Show the name", on, func(): set_extra.call("name", { "on": not on }), "On" if on else "Off"))
	var txt := LineEdit.new()
	txt.custom_minimum_size = Vector2(150, 30)
	txt.text = nm["text"]
	txt.placeholder_text = "(the stand's name)"
	txt.max_length = 32
	txt.tooltip_text = "Leave empty for the stand's own name"
	txt.text_submitted.connect(func(t: String): set_extra.call("name", { "text": t.strip_edges() }))
	txt.focus_exited.connect(func():
		if txt.text.strip_edges() != String(s.extra("name")["text"]):
			set_extra.call("name", { "text": txt.text.strip_edges() }))
	row.add_child(txt)
	card_body.add_child(row)
	if on:
		var club: ClubState = m.game.club
		var SignsRef = preload("res://view/signs.gd")
		var line2 := LineEdit.new()
		line2.custom_minimum_size = Vector2(200, 28)
		line2.text = nm["line2"]
		line2.placeholder_text = "second line (optional)"
		line2.max_length = 40
		line2.text_submitted.connect(func(t: String): set_extra.call("name", { "line2": t.strip_edges() }))
		line2.focus_exited.connect(func():
			if line2.text.strip_edges() != String(s.extra("name")["line2"]):
				set_extra.call("name", { "line2": line2.text.strip_edges() }))
		card_body.add_child(line2)
		var where_names := { "roof": "Roof edge", "roof_top": "On the roof", "wall": "Back wall", "tier": "Upper tier" }
		var wheres: Array = ["roof", "roof_top"] if s.is_corner() else Stand.NAME_WHERE
		card_body.add_child(_chips("Where", wheres, where_names, String(nm["where"]), func(v: String): set_extra.call("name", { "where": v })))
		card_body.add_child(_chips("Made as", SignsRef.MOUNTS, SignsRef.MOUNT_NAMES, String(nm["mount"]), func(v: String): set_extra.call("name", { "mount": v })))
		card_body.add_child(_chips("Font", SignsRef.FONTS, SignsRef.FONT_NAMES, String(nm["font"]), func(v: String): set_extra.call("name", { "font": v })))
		var light_now: String = nm["light"] if String(nm["light"]) != "" else ("inside" if bool(nm["lit"]) else "none")
		card_body.add_child(_chips("At night", SignsRef.LIGHTS, SignsRef.LIGHT_NAMES, light_now, func(v: String): set_extra.call("name", { "light": v })))
		card_body.add_child(_chips("Align", Stand.SIGN_ALIGNS, { "left": "Left", "centre": "Centre", "right": "Right" }, String(nm["align"]), func(v: String): set_extra.call("name", { "align": v })))
		var own: Dictionary = s.extras.get("name", {})
		var cur_scale: float = float(own["scale"]) if own.has("scale") else { "S": 0.6, "M": 1.0, "L": 1.5 }.get(nm["size"], 1.0)
		card_body.add_child(_slider("Size", 0.3, 3.0, 0.05, cur_scale, func(v: float): set_extra.call("name", { "scale": v })))
		if String(nm["mount"]) != "painted":
			card_body.add_child(_slider("Depth", 0.0, 0.6, 0.005, float(nm["depth"]), func(v: float): set_extra.call("name", { "depth": v })))
		var cols := HBoxContainer.new()
		cols.add_theme_constant_override("separation", 6)
		cols.add_child(_label("Letters", 11, C_MUTED))
		var ncur: Color = Color.html(nm["color"]) if String(nm["color"]) != "" else club.secondary_color
		cols.add_child(_picker("Letter colour", ncur, func(col: Color): set_extra.call("name", { "color": col.to_html(false) }), Vector2(40, 28)))
		if String(nm["mount"]) in ["panel", "box"]:
			cols.add_child(_label("Panel", 11, C_MUTED))
			var pcur: Color = Color.html(nm["panel"]) if String(nm["panel"]) != "" else club.primary_color
			cols.add_child(_picker("Panel colour", pcur, func(col: Color): set_extra.call("name", { "panel": col.to_html(false) }), Vector2(40, 28)))
		if light_now in ["flood", "halo", "neon"]:
			cols.add_child(_label("Light", 11, C_MUTED))
			var lcur: Color = Color.html(nm["light_color"]) if String(nm["light_color"]) != "" else (Color(1.0, 0.95, 0.85) if light_now == "flood" else ncur)
			cols.add_child(_picker("Light colour", lcur, func(col: Color): set_extra.call("name", { "light_color": col.to_html(false) }), Vector2(40, 28)))
		card_body.add_child(cols)
	_wall_signs_section(i, s)
	# the club crest on the roof
	var lg := s.extra("logo")
	var lon: bool = lg["on"]
	card_body.add_child(_label("ROOF CREST", 11, C_MUTED))
	var lrow := HBoxContainer.new()
	lrow.add_child(_swatch(Color(C_ACCENT, 0.9) if lon else Color(0.25, 0.28, 0.33), "Show the club crest on the roof", lon, func(): set_extra.call("logo", { "on": not lon }), "On" if lon else "Off"))
	card_body.add_child(lrow)
	if lon:
		var SignsRef = preload("res://view/signs.gd")
		card_body.add_child(_chips("Where", Stand.LOGO_WHERE, { "centre": "Middle", "left": "Left", "right": "Right" }, String(lg["where"]), func(v: String): set_extra.call("logo", { "where": v })))
		card_body.add_child(_chips("Made as", Stand.CREST_MOUNTS, { "flat": "Flat panel", "solid": "Solid 3D" }, String(lg["mount"]), func(v: String): set_extra.call("logo", { "mount": v })))
		var cl: String = lg["light"] if String(lg["light"]) != "" else ("inside" if bool(lg["lit"]) else "none")
		card_body.add_child(_chips("At night", ["none", "flood", "halo", "inside"], SignsRef.LIGHT_NAMES, cl, func(v: String): set_extra.call("logo", { "light": v })))
		var csz: float = float(lg["scale"]) if float(lg["scale"]) > 0.0 else { "S": 0.65, "M": 1.0, "L": 1.45 }.get(lg["size"], 1.0)
		card_body.add_child(_slider("Size", 0.4, 3.0, 0.05, csz, func(v: float): set_extra.call("logo", { "scale": v })))

	# seat patterns (shown on the Look tab)
	var signs_box := card_body
	if _tab_boxes.has("look"):
		card_body = _tab_boxes["look"]
	if m.renderer.has_seats(s):
		var sp := s.extra("seats")
		card_body.add_child(_label("SEAT PATTERN", 11, C_MUTED))
		var prow := HFlowContainer.new()
		for pt in Stand.SEAT_PATTERNS:
			var pp: String = pt
			prow.add_child(_swatch(Color(C_ACCENT, 0.9) if sp["pattern"] == pp else Color(0.25, 0.28, 0.33), SEAT_PATTERN_TIPS[pp], sp["pattern"] == pp,
				func(): set_extra.call("seats", { "pattern": pp }), SEAT_PATTERN_NAMES[pp]))
		card_body.add_child(prow)
		if sp["pattern"] != "plain":
			var crow := HBoxContainer.new()
			var club: ClubState = m.game.club
			for c in [["", Color(0.4, 0.4, 0.42), "Auto (club colours)"], ["ffffff", Color.WHITE, "White"], [club.secondary_color.to_html(false), club.secondary_color, "Club trim"],
					[club.primary_color.to_html(false), club.primary_color, "Club colour"], ["e8c04a", Color(0.91, 0.75, 0.29), "Gold"], ["1c1c1c", Color(0.11, 0.11, 0.11), "Black"]]:
				var hx: String = c[0]
				crow.add_child(_swatch(c[1], "Second colour: " + c[2], String(sp["color2"]) == hx, func(): set_extra.call("seats", { "color2": hx }), "A" if hx == "" else ""))
			var scur: Color = Color.html(sp["color2"]) if String(sp["color2"]) != "" else club.secondary_color
			crow.add_child(_picker("Second seat colour", scur, func(col: Color): set_extra.call("seats", { "color2": col.to_html(false) }), Vector2(40, 30)))
			if sp["pattern"] == "text":
				var st := LineEdit.new()
				st.custom_minimum_size = Vector2(110, 30)
				st.text = sp["text"]
				st.placeholder_text = "(club name)"
				st.max_length = 20
				st.text_submitted.connect(func(t: String): set_extra.call("seats", { "text": t.strip_edges() }))
				crow.add_child(st)
			card_body.add_child(crow)
			if sp["pattern"] == "text":
				# where the word goes: along the stand, on which tier, how big
				card_body.add_child(_slider("Lettering position", 0.0, 1.0, 0.05, float(sp.get("u", 0.5)), func(v: float): set_extra.call("seats", { "u": v })))
				card_body.add_child(_slider("Lettering size", 0.5, 2.0, 0.1, float(sp.get("scale", 1.0)), func(v: float): set_extra.call("seats", { "scale": v })))
				if s.tiers > 1:
					var tiers := ["-1"]
					var tnames := { "-1": "Every tier" }
					for t in s.tiers:
						tiers.append(str(t))
						tnames[str(t)] = ["Lower", "Middle" if s.tiers > 2 else "Upper", "Upper"][t]
					card_body.add_child(_chips("Lettering on", tiers, tnames, str(int(sp.get("tier", 0))), func(v: String): set_extra.call("seats", { "tier": int(v) })))
	card_body = signs_box
	card_body.add_child(_label("EXTRAS", 11, C_MUTED))
	var ex := HBoxContainer.new()
	for k in EXTRA_NAMES:
		var kk: String = k
		if s.is_corner() and kk == "banners":
			continue
		var eon: bool = s.extra(kk)["on"]
		ex.add_child(_swatch(Color(C_ACCENT, 0.9) if eon else Color(0.25, 0.28, 0.33), EXTRA_NAMES[kk][1], eon, func(): set_extra.call(kk, { "on": not eon }), EXTRA_NAMES[kk][0]))
	card_body.add_child(ex)


## Height, lamp heads and paint for every floodlight mast on the ground.
func _flood_opts(reopen: Callable) -> Control:
	var fo: Dictionary = m.game.layout.flood
	var fl := VBoxContainer.new()
	fl.add_child(_slider("Height", 0.6, 1.6, 0.05, float(fo["height"]), func(v: float):
		m.game.set_floodlight_opts({ "height": v })
		m._refresh()))
	var lamps := HBoxContainer.new()
	lamps.add_child(_label("Lamps", 11, C_MUTED))
	for lv in Layout.LAMP_HEADS:
		var lk: String = lv
		var lb := Button.new()
		lb.text = { "round": "Round", "flood": "Floods", "led": "LED" }[lk]
		lb.toggle_mode = true
		lb.button_pressed = String(fo.get("lamp", "round")) == lk
		lb.pressed.connect(func():
			m.game.set_floodlight_opts({ "lamp": lk })
			m._refresh()
			reopen.call())
		lamps.add_child(lb)
	fl.add_child(lamps)
	var fc: Color = Color.html(fo["color"]) if String(fo["color"]) != "" else Color(0.55, 0.57, 0.58)
	fl.add_child(_picker("Mast colour", fc, func(c: Color):
		m.game.set_floodlight_opts({ "color": c.to_html(false) })
		m._refresh()))
	return fl


## How big a crowd this one can handle a match, and how many used it at the
## last home match (red when it was more than it could take).
func _served_lines(i: int, f: Facility, ft: FacilityType) -> void:
	var g: Season = m.game
	var cs := MatchdaySim.crowd_served(m.config, ft, g.club.staff_level("stewards"))
	if int(cs["fans"]) <= 0:
		return
	card_body.add_child(_label("SERVES ~%s %s a match" % [_n(int(cs["fans"])), cs["what"]], 12, C_ACCENT))
	var r: MatchdayReport = m.last_home_report()
	if r == null:
		return
	var used := -1
	var lost := 0
	if ft.kind == "gate" and g.layout.placed_gates:
		used = int((r.ingress.get("gates", {}) as Dictionary).get(str(i), 0))
	else:
		for q in r.facilities:
			if String(q.get("label", "")) == f.label():
				used = int(q.get("arrivals", 0))
				lost = int(q.get("lost", 0))
	if used < 0:
		return
	var over := used > int(cs["fans"]) or lost > 0
	var txt := "Last home match: %s fans used it" % _n(used)
	if lost > 0:
		txt += ", %s gave up queueing" % _n(lost)
	elif ft.kind == "gate" and used > int(cs["fans"]):
		txt += " (more than it can get in on time: add a gate nearby)"
	var l := _label(txt, 11, C_BAD if over else C_MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	card_body.add_child(l)


## A small square of one colour, for colour dropdowns.
func _colour_icon(c: Color) -> Texture2D:
	var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	img.fill(c)
	return ImageTexture.create_from_image(img)


func _facility_card(i: int) -> void:
	var f: Facility = m.game.layout.facilities[i]
	var ft: FacilityType = m.config.facility_type(f.type_id)
	_card_header(ft.id, ft.display_name, m._facility_blurb(ft))
	_served_lines(i, f, ft)
	if ft.styles.size() > 1:
		card_body.add_child(_label("STYLE", 11, C_MUTED))
		var row := HBoxContainer.new()
		var cur: String = f.style if f.style != "" else ft.styles[0]
		for st in ft.styles:
			var sv: String = st
			row.add_child(_swatch(Color(0.25, 0.28, 0.33) if sv != cur else Color(C_ACCENT, 0.9), sv.capitalize(), sv == cur, func():
				m._report_err(m.game.restyle_facility(i, sv))
				m._refresh(), sv.capitalize().left(9)))
		card_body.add_child(row)
	for key in ft.options:
		var kk: String = key
		var allowed: Array = ft.options[kk]
		if allowed == [""]:
			# free text: the dedication on a memorial, the name over the gates
			card_body.add_child(_label("WORDING" if kk == "text" else kk.to_upper(), 11, C_MUTED))
			var le := LineEdit.new()
			le.text = f.opt(ft, kk)
			le.max_length = 40
			le.placeholder_text = m.game.club.club_name.to_upper()
			le.text_submitted.connect(func(v: String):
				m._report_err(m.game.set_facility_option(i, kk, v))
				m._refresh())
			le.focus_exited.connect(func():
				if le.text != f.opt(ft, kk):
					m._report_err(m.game.set_facility_option(i, kk, le.text))
					m._refresh())
			card_body.add_child(le)
		else:
			card_body.add_child(_label(kk.to_upper(), 11, C_MUTED))
			var orow := HBoxContainer.new()
			for v in allowed:
				var vv: String = v
				var on: bool = f.opt(ft, kk) == vv
				orow.add_child(_swatch(Color(C_ACCENT, 0.9) if on else Color(0.25, 0.28, 0.33), vv.capitalize(), on, func():
					m._report_err(m.game.set_facility_option(i, kk, vv))
					m._refresh(), vv.capitalize().left(9)))
			card_body.add_child(orow)
	if ft.kind == "lighting":
		card_body.add_child(_label("ALL MASTS", 11, C_MUTED))
		card_body.add_child(_flood_opts(func(): refresh_card.call_deferred()))
	var bot := HBoxContainer.new()
	bot.alignment = BoxContainer.ALIGNMENT_END
	if ft.layer != "bowl":
		var mb := Button.new()
		mb.text = "✥ Move"
		mb.tooltip_text = "Pick it up and put it down somewhere else (free)"
		mb.pressed.connect(func():
			m.tool = "move"
			m.moving = i
			m._say("Click where the %s should go. Right-click to cancel." % ft.display_name.to_lower()))
		bot.add_child(mb)
	if ft.layer in ["outside", "concourse", "underground"]:
		var rb := Button.new()
		rb.text = "↻ Turn"
		rb.tooltip_text = "Turn it a quarter turn"
		rb.pressed.connect(func():
			m._report_err(m.game.rotate_facility(i))
			m._refresh())
		bot.add_child(rb)
	# the building's colour: its walls and cladding take it
	if ft.layer in ["outside", "concourse", "ground"]:
		var fc := String(f.opts.get("colour", ""))
		bot.add_child(_picker("Building colour", Color.html(fc) if fc != "" else Color(0.85, 0.85, 0.85), func(c: Color):
			m._report_err(m.game.set_facility_colour(i, c.to_html(false)))
			m._refresh(), Vector2(36, 30)))
		if fc != "":
			var rc := Button.new()
			rc.text = "↺"
			rc.tooltip_text = "Back to its own colours"
			rc.pressed.connect(func():
				m._report_err(m.game.set_facility_colour(i, ""))
				m._refresh())
			bot.add_child(rc)
	var dem := _icon_button("trashcan", "Demolish", 36, func():
		m._report_err(m.game.demolish_facility(i))
		m._deselect())
	dem.get_child(0).tint = C_BAD
	dem.get_child(0).queue_redraw()
	bot.add_child(dem)
	card_body.add_child(bot)


# --- play button and match result --------------------------------------------------

func _build_play() -> void:
	play_panel = PanelContainer.new()
	add_child(play_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	play_panel.add_child(h)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	stat["next_label"] = _label("NEXT MATCH", 10, C_MUTED)
	v.add_child(stat["next_label"])
	play_sub = _label("", 15)
	v.add_child(play_sub)
	play_tags = HBoxContainer.new()
	v.add_child(play_tags)
	h.add_child(v)
	play_btn = Button.new()
	play_btn.custom_minimum_size = Vector2(150, 56)
	play_btn.text = "PLAY MATCH ▶"
	play_btn.add_theme_font_size_override("font_size", 16)
	play_btn.add_theme_color_override("font_color", Color(0.1, 0.08, 0.02))
	play_btn.add_theme_color_override("font_hover_color", Color(0.1, 0.08, 0.02))
	play_btn.add_theme_color_override("font_pressed_color", Color(0.1, 0.08, 0.02))
	play_btn.add_theme_stylebox_override("normal", _box(C_ACCENT, 12, Color(1, 1, 1, 0.5), 2, 6))
	play_btn.add_theme_stylebox_override("hover", _box(C_ACCENT.lightened(0.15), 12, Color.WHITE, 2, 6))
	play_btn.add_theme_stylebox_override("pressed", _box(C_ACCENT.darkened(0.15), 12, Color.WHITE, 2, 6))
	play_btn.pressed.connect(func(): m._on_play())
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	pv.add_child(play_btn)
	sim_btn = Button.new()
	sim_btn.text = "Sim rest of season ⏩"
	sim_btn.flat = true
	sim_btn.add_theme_font_size_override("font_size", 11)
	sim_btn.tooltip_text = "Play every match left this season at once, without watching them"
	sim_btn.pressed.connect(func(): m.sim_season())
	pv.add_child(sim_btn)
	h.add_child(pv)


func _build_result_card() -> void:
	result_card = PanelContainer.new()
	result_card.custom_minimum_size = Vector2(280, 0)
	result_card.visible = false
	result_card.resized.connect(func(): _place_corner())
	add_child(result_card)
	result_body = VBoxContainer.new()
	result_body.add_theme_constant_override("separation", 4)
	result_card.add_child(result_body)


func _row(icon: String, text: String, col := C_TEXT, size := 13) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := Icon.new(icon)
	ic.custom_minimum_size = Vector2(18, 18)
	h.add_child(ic)
	var l := _label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func refresh_result() -> void:
	for c in result_body.get_children():
		result_body.remove_child(c)
		c.queue_free()
	var g: Season = m.game
	var r: MatchdayReport = m.last_report
	var lg: League = g.league
	if g.is_over():
		var sr := g.summary()
		var pos := g.position()
		result_body.add_child(_label("SEASON %d COMPLETE" % sr.season_number, 12, C_MUTED))
		result_body.add_child(_label("Finished %s of %d  ·  %d pts" % [LeagueWindow._ord(pos), lg.teams.size(), sr.points], 18))
		result_body.add_child(_label("W%d  D%d  L%d   goals %d–%d" % [sr.wins, sr.draws, sr.losses, sr.goals_for, sr.goals_against], 13, C_MUTED))
		if g.promotion_on_hold():
			result_body.add_child(_row("trophy", "Promotion on hold: the ground isn't up to the %s yet" % m.config.division(g.club.division + 1)["name"], C_BAD, 13))
			for it in g.grading(g.club.division + 1):
				if not bool(it["met"]):
					result_body.add_child(_label("✗ %s" % String(it["text"]), 12, C_BAD))
			var hl := _label("Build it now, before you start the next season. If it isn't ready, you stay down.", 11, C_MUTED)
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.custom_minimum_size = Vector2(260, 0)
			result_body.add_child(hl)
		elif g.promotion_earned():
			result_body.add_child(_row("trophy", "Promoted to the %s!" % m.config.division(g.club.division + 1)["name"], C_ACCENT, 14))
		elif g.relegated():
			result_body.add_child(_row("information", "Relegated to the %s. Build back stronger." % m.config.division(g.club.division - 1)["name"], C_BAD, 14))
		elif g.club.division >= m.config.divisions.size() - 1:
			result_body.add_child(_row("trophy", "CHAMPIONS!" if pos == 1 else "Top division: finish 1st to be champions", C_ACCENT if pos == 1 else C_MUTED, 14))
		else:
			result_body.add_child(_row("information", "Top %d go up. Spend more on the squad next season?" % m.game.promoted_places(), C_MUTED, 12))
		for o in g.board_objectives():
			var ok: bool = g.objective_met(o)
			result_body.add_child(_label("%s %s%s" % ["✓" if ok else "✗", String(o["text"]), ("  +" + Season.money(float(o["reward"]))) if ok else ""], 12, C_GOOD if ok else C_MUTED))
		var t := lg.table()
		for i in mini(3, t.size()):
			result_body.add_child(_label("%d. %s  %d pts" % [i + 1, t[i]["name"], t[i]["pts"]], 12, C_ACCENT if t[i]["team"] == 0 else C_TEXT))
		result_body.add_child(_row("fans", "Fans %s → %s" % [_n(sr.fanbase_start), _n(sr.fanbase_end)]))
		var prof := sr.profit()
		result_body.add_child(_row("coin", "Season profit %s" % Season.money(prof), C_GOOD if prof >= 0.0 else C_BAD))
		var brow := HBoxContainer.new()
		var sb := Button.new()
		sb.text = "Full season report"
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.pressed.connect(func(): _toggle_window("season_report"))
		brow.add_child(sb)
		var bt := Button.new()
		bt.text = "Final table"
		bt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bt.pressed.connect(func(): open_league("table"))
		brow.add_child(bt)
		result_body.add_child(brow)
	elif r != null:
		var fx_home: bool = r.home
		var us: String = g.club.club_name
		var head := HBoxContainer.new()
		var res := _label({ "W": "WIN", "D": "DRAW", "L": "LOSS" }[r.result], 13, { "W": C_GOOD, "D": C_TEXT, "L": C_BAD }[r.result])
		head.add_child(res)
		var line := ("  %s %d – %d %s" % [us, r.home_goals, r.away_goals, r.opponent]) if fx_home else ("  %s %d – %d %s" % [r.opponent, r.away_goals, r.home_goals, us])
		var score := _label(line, 15)
		score.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(score)
		head.add_child(_icon_button("cross", "Hide", 24, func(): result_card.visible = false))
		result_body.add_child(head)
		if r.competition == "league":
			result_body.add_child(_label("Matchday %d · %s" % [r.round + 1, "at home" if fx_home else "away"], 11, C_MUTED))
		else:
			result_body.add_child(_label("%s · %s · %s" % [r.comp_name, r.stage, "at home" if fx_home else "away"], 12, C_ACCENT))
			if r.penalties != "":
				result_body.add_child(_label("Level after extra time: %s on penalties" % ("won" if r.penalties == "won" else "lost"), 12, C_GOOD if r.penalties == "won" else C_BAD))
			if r.group_points >= 0:
				result_body.add_child(_label("Group finished with %d points: %s" % [r.group_points, "through to the knockouts!" if r.group_points >= 9 else "out"], 12, C_GOOD if r.group_points >= 9 else C_BAD))
			if float(r.revenue.get("prize", 0.0)) > 0.0:
				result_body.add_child(_row("coin", "Prize money %s" % Season.money(float(r.revenue["prize"])), C_GOOD, 12))
			# the next draw, if this result made one
			if not g.draws.is_empty():
				var d: Dictionary = g.draws[-1]
				var nxt := g.next_fixture()
				if nxt != null and not nxt.is_league() or _upcoming_comp(g, String(d["comp"]), String(d["stage"])):
					result_body.add_child(_row("trophy", "Draw: %s %s, %s %s" % [d["comp"], d["stage"], "vs" if bool(d["home"]) or bool(d["neutral"]) else "at", d["opponent"]] + (" (neutral)" if bool(d["neutral"]) else (" (home!)" if bool(d["home"]) else " (away)")), C_ACCENT, 12))
		# goals: minute and scorer, ours in the club colour
		var ev: Dictionary = r.events
		for gl in ev.get("goals", []):
			var ours: bool = gl["side"] == "us"
			result_body.add_child(_label("%d'  %s  (%s)" % [gl["min"], gl["name"], us if ours else r.opponent], 12, C_GOOD if ours else C_MUTED))
		if ev.has("shots"):
			result_body.add_child(_label("Shots %d–%d   ·   Possession %d%%–%d%%" % [ev["shots"][0], ev["shots"][1], ev["possession"][0], ev["possession"][1]], 11, C_MUTED))
		# the league after this round
		var pos := g.position()
		var prev := _position_before(g)
		var move := ""
		if prev > 0 and prev != pos:
			move = "  (%s%d)" % ["▲" if pos < prev else "▼", absi(prev - pos)]
		result_body.add_child(_row("trophy", "Now %s of %d%s · %d pts" % [LeagueWindow._ord(pos), lg.teams.size(), move, g.summary().points], C_ACCENT, 13))
		if fx_home:
			result_body.add_child(_row("fans", "%s / %s crowd" % [_n(r.attendance), _n(r.capacity)]))
			if r.weather == "snow" and not m.game.layout.heating:
				result_body.add_child(_row("information", "Frozen pitch: undersoil heating would have kept it playable", C_BAD, 12))
			if r.away_fans() > 0:
				result_body.add_child(_row("fans", "%s away fans in the away end" % _n(r.away_fans()), C_MUTED, 12))
		# money for this match: in, out, profit
		var inc := float(r.revenue["total"])
		var out := float(r.costs["total"])
		result_body.add_child(_row("coin", "In %s  ·  Out %s  ·  %s %s" % [_short_money(inc), _short_money(out), "Profit" if inc >= out else "Loss", _short_money(absf(inc - out))],
			C_GOOD if inc >= out else C_BAD, 12))
		if fx_home and int(r.ingress.get("late", 0)) > 0:
			result_body.add_child(_row("fans", "%s fans missed kick-off queueing to get in (avg wait %d min)" % [_n(int(r.ingress["late"])), roundi(float(r.ingress["wait"]))], C_BAD, 12))
		if g.club.administration:
			result_body.add_child(_row("coin", "In administration: points deducted, wages capped", C_BAD, 12))
		elif m.real_cash() < 0.0:
			result_body.add_child(_row("coin", "In debt: paying %s interest a match" % _short_money(float(r.costs.get("interest", 0.0))), C_BAD, 12))
		# the one thing worth doing next
		if fx_home and r.transport_turned_away > 0:
			result_body.add_child(_row("transport_cat", "%s couldn't get here" % _n(r.transport_turned_away), C_BAD, 12))
		var btns := HBoxContainer.new()
		for bdef in [["Other results", "results"], ["Table", "table"]]:
			var bt := Button.new()
			bt.text = bdef[0]
			bt.add_theme_font_size_override("font_size", 12)
			var tabid: String = bdef[1]
			bt.pressed.connect(func(): open_league(tabid))
			btns.add_child(bt)
		var more := Button.new()
		more.text = "Match report: what worked, what didn't"
		more.add_theme_font_size_override("font_size", 12)
		more.pressed.connect(func(): _toggle_window("report"))
		btns.add_child(more)
		result_body.add_child(btns)
	else:
		result_card.visible = false
		return
	# not before full time, and not over the full-time banner or an open window
	result_card.visible = mode == "match" and not m.md_running and not md_panel.visible and windows.is_empty()
	_place_corner.call_deferred()


## League position before the latest round (0 if none).
func _position_before(g: Season) -> int:
	var lg: League = g.league
	var n := lg.played()
	if n < 2:
		return 0
	var saved: Array = lg.results[n - 1]
	lg.results[n - 1] = []
	var p := lg.position()
	lg.results[n - 1] = saved
	return p


func _place_corner() -> void:
	if play_panel == null or result_card == null:
		return
	var vp := get_viewport_rect().size
	play_panel.reset_size()
	play_panel.position = Vector2(vp.x - play_panel.size.x - 12, vp.y - play_panel.size.y - 12)
	result_card.reset_size()
	result_card.position = Vector2(vp.x - result_card.size.x - 12, play_panel.position.y - result_card.size.y - 10)


# --- the side panel, modes, tools ------------------------------------------------
# One menu area on the left: categories -> items -> the selected thing's
# settings, with a back arrow and a breadcrumb. Two modes: Build (the panel
# and the plan) and Matchday (just the ground, the next match and the results).

const SIDE_W := 400.0
var side: PanelContainer
var side_crumb: Label
var side_back: Button
var side_layers: HBoxContainer
var side_root: VBoxContainer
var tools: PanelContainer
var mode := "build"
var mode_btns := {}
var view_btns := {}


func _build_side() -> void:
	side = PanelContainer.new()
	add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	side.add_child(v)
	# header: back arrow and where you are
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	side_back = Button.new()
	side_back.text = "‹"
	side_back.tooltip_text = "Back"
	side_back.custom_minimum_size = Vector2(34, 32)
	side_back.add_theme_font_size_override("font_size", 20)
	side_back.pressed.connect(func(): side_go_back())
	head.add_child(side_back)
	side_crumb = _label("Build", 15)
	side_crumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_crumb.clip_text = true
	head.add_child(side_crumb)
	var fold := Button.new()
	fold.text = "◀"
	fold.tooltip_text = "Tuck the build menu away (Tab)"
	fold.custom_minimum_size = Vector2(34, 32)
	fold.pressed.connect(func(): set_side_collapsed(true))
	head.add_child(fold)
	# the tab that brings it back
	side_tab = Button.new()
	side_tab.text = "▶  Build"
	side_tab.tooltip_text = "Open the build menu (Tab)"
	side_tab.custom_minimum_size = Vector2(0, 40)
	side_tab.visible = false
	side_tab.pressed.connect(func(): set_side_collapsed(false))
	add_child(side_tab)
	v.add_child(head)
	# where you're building: the three layers, and the concourse levels
	side_layers = HBoxContainer.new()
	side_layers.add_theme_constant_override("separation", 6)
	var g := ButtonGroup.new()
	layer_btns.clear()
	for l in [["stadium", "layer_stadium", "Stadium"], ["concourse", "layer_concourse", "Concourse"], ["underground", "layer_underground", "Underground"]]:
		var lid: String = l[0]
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = g
		b.text = l[2]
		b.icon = null
		b.custom_minimum_size = Vector2((SIDE_W - 40.0) / 3.0, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.button_pressed = lid == "stadium"
		b.pressed.connect(func(): m._set_layer(lid))
		layer_btns[lid] = b
		side_layers.add_child(b)
	v.add_child(side_layers)
	if level_box.get_parent():
		level_box.get_parent().remove_child(level_box)
	level_box.add_theme_constant_override("separation", 4)
	v.add_child(level_box)
	v.add_child(HSeparator.new())
	# the pages: the category grid (the old dock), a category's items (the
	# old tray) and the selected thing's settings (the old card)
	side_root = VBoxContainer.new()
	side_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(side_root)
	for n in [dock, tray, card]:
		n.get_parent().remove_child(n)
		n.size_flags_vertical = Control.SIZE_EXPAND_FILL
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side_root.add_child(n)
	card_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# the old left rail is replaced by the tools cluster
	rail.get_parent().visible = false
	_sync_side.call_deferred()


## Which page shows, the breadcrumb, and the panel's size.
func _sync_side() -> void:
	if side == null:
		return
	var vp := get_viewport_rect().size
	var can := mode == "build" and (new_game_screen == null or not is_instance_valid(new_game_screen))
	var win_open := false
	for k in windows:
		if is_instance_valid(windows[k]):
			win_open = true
	side.visible = can and not side_collapsed and not side_auto_hidden and not win_open
	side_tab.visible = can and side_collapsed
	side_tab.position = Vector2(12, 70)
	side.position = Vector2(12, 70)
	side.custom_minimum_size = Vector2(SIDE_W, vp.y - 70.0 - 70.0)
	side.size = side.custom_minimum_size
	var page := "root"
	if card.visible:
		page = "card"
	elif tray.visible:
		page = "cat"
	dock.visible = page == "root"
	side_layers.visible = page != "card"
	side_back.disabled = page == "root"
	var crumb := "Build"
	if category != "":
		for c in DOCK[m.layer]:
			if c[0] == category:
				crumb += "  ›  " + String(c[1])
	if page == "card":
		crumb += "  ›  " + _selection_name()
	side_crumb.text = crumb
	card_scroll.custom_minimum_size = Vector2(SIDE_W - 30.0, 0)


var side_tab: Button
var side_collapsed := false
var side_auto_hidden := false   # slid away while placing something; back on release


func set_side_collapsed(on: bool) -> void:
	side_collapsed = on
	_sync_side()


## While you drag something out in the world, the build menu slides away; it
## comes back when you let go. Tab tucks it away or brings it back.
func _input(e: InputEvent) -> void:
	if side == null or mode != "build":
		return
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_TAB:
		var fo := get_viewport().gui_get_focus_owner()
		if not (fo is LineEdit or fo is TextEdit):
			set_side_collapsed(not side_collapsed)
			get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			var placing: bool = m.tool != "select" and m.tool != ""
			if placing and side.visible and get_viewport().gui_get_hovered_control() == null:
				side_auto_hidden = true
				_sync_side()
		elif side_auto_hidden:
			side_auto_hidden = false
			_sync_side()


func _selection_name() -> String:
	var g: Season = m.game
	if m.selected >= 0 and m.selected < g.layout.stands.size():
		return g.layout.stands[m.selected].display_name(m.config) if g.layout.stands[m.selected].has_method("display_name") else "%s stand" % g.layout.stands[m.selected].side
	if m.selected_fac >= 0 and m.selected_fac < g.layout.facilities.size():
		return m.config.facility_type(g.layout.facilities[m.selected_fac].type_id).display_name
	return ""


## Back: from a selection to its category (or the grid), from a category to the grid.
func side_go_back() -> void:
	if card.visible:
		m._deselect()
		if category != "":
			tray.visible = true
	elif tray.visible:
		_close_tray()
		m._set_tool("select")
	_sync_side()


## Build or Matchday. Matchday hides everything to do with building.
var _build_layer := ""   # the view you were building in before a match


func set_mode(md: String) -> void:
	if md == mode:
		return
	if md == "match" and m.plan_open():
		toast("Confirm or cancel your building plan first")
		mode_btns["build"].set_pressed_no_signal(true)
		return
	mode = md
	if md == "match":
		m.plan_end()
	else:
		m.plan_begin()
	for k in mode_btns:
		(mode_btns[k] as Button).set_pressed_no_signal(k == md)
	if md == "match":
		_close_tray()
		m._deselect()
		m._set_tool("select")
		m.renderer.clear_overlay()
		# a match is watched from the stands: walls up, the full ground (the
		# bottom bar's own view choices, like Roofs off, stay as you set them)
		_build_layer = m.layer
		if m.layer != "stadium":
			m._set_layer("stadium")
		if m.needs_kind != "":
			m.show_needs_map("")
	elif _build_layer != "" and _build_layer != m.layer:
		m._set_layer(_build_layer)   # back to the view you were building in
	refresh()


func _build_tools() -> void:
	# a small cluster bottom-left: undo/redo, the camera, and view options
	tools = PanelContainer.new()
	add_child(tools)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	tools.add_child(h)
	var small := func(id: String, tip: String, cb: Callable, toggle := false) -> Button:
		var b := _icon_button(id, tip, 34, cb, toggle)
		h.add_child(b)
		return b
	var txt := func(t: String, tip: String, cb: Callable) -> void:
		var b := Button.new()
		b.text = t
		b.tooltip_text = tip
		b.custom_minimum_size = Vector2(30, 34)
		b.add_theme_font_size_override("font_size", 17)
		b.pressed.connect(cb)
		h.add_child(b)
		_build_only.append(b)
	_build_only.clear()
	txt.call("↶", "Undo (Ctrl+Z)", func(): m.undo())
	txt.call("↷", "Redo (Ctrl+Y)", func(): m.redo())
	var sep := VSeparator.new()
	h.add_child(sep)
	_build_only.append(sep)
	small.call("zoomIn", "Zoom in (mouse wheel)", func(): m.camera.zoom(0.8))
	small.call("zoomOut", "Zoom out", func(): m.camera.zoom(1.25))
	small.call("rotate_l", "Rotate left (Q, or right-drag)", func(): m.camera.spin(-0.35))
	small.call("rotate", "Rotate right (E)", func(): m.camera.spin(0.35))
	small.call("home", "Reset the view", func(): m._reset_camera())
	h.add_child(VSeparator.new())
	# views: what's shown, never what's built
	var view := func(key: String, t: String, tip: String, cb: Callable) -> void:
		var b := Button.new()
		b.text = t
		b.toggle_mode = true
		b.tooltip_text = tip
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.toggled.connect(cb)
		view_btns[key] = b
		h.add_child(b)
	view.call("roofs", "Roofs off", "Hide the roofs to see the seats (view only)", func(on: bool): m.renderer.show_roofs = not on)
	view.call("walls", "Walls down", "Take the walls and roofs away to see inside (view only)", func(on: bool): m.renderer.set_cutaway(on))
	view.call("labels", "Labels", "Each stand's name and places (or the crowd after a match) above it", func(on: bool):
		m.renderer.show_stand_labels = on
		m._world_sig = 0
		m._refresh())
	view.call("town", "Hide town", "Hide the town, trees and traffic: focus on the ground (and faster)", func(on: bool): m.renderer.set_surroundings_visible(not on))
	view.call("walk", "Walk routes", "The routes fans walk from car parks, stops, stations and the town to the gates (green short, red long)", func(_on: bool): m.toggle_walk_info())
	var photo := Button.new()
	photo.text = "Photo"
	photo.tooltip_text = "Photo mode: hide the interface, labels and highlights for a clean picture (H or Esc to come back, F12 saves a screenshot)"
	photo.custom_minimum_size = Vector2(0, 34)
	photo.add_theme_font_size_override("font_size", 12)
	photo.pressed.connect(func(): m.set_photo_mode(true))
	h.add_child(photo)
	view.call("needs", "Needs", "Where fans went without food, drinks, toilets or the shop at the last home match (green served, red went without)", func(on: bool):
		if on != (m.needs_kind != ""):
			m.show_needs_map("food" if on else ""))
	_place_tools.call_deferred()


var _build_only: Array[Control] = []   # tools only for building (undo, redo)


func _place_tools() -> void:
	if tools == null:
		return
	for c in _build_only:
		c.visible = mode == "build"
	tools.reset_size()
	var vp := get_viewport_rect().size
	tools.position = Vector2(12, vp.y - tools.size.y - 12)


# --- the building plan (see main.gd) ------------------------------------------------

var plan_bar: PanelContainer
var plan_list: VBoxContainer
var plan_total: Label
var plan_ok: Button


func _build_plan_bar() -> void:
	plan_bar = PanelContainer.new()
	plan_bar.visible = false
	add_child(plan_bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	plan_bar.add_child(v)
	v.add_child(_label("YOUR PLAN", 11, C_MUTED))
	plan_list = VBoxContainer.new()
	plan_list.add_theme_constant_override("separation", 2)
	v.add_child(plan_list)
	plan_total = _label("", 14)
	v.add_child(plan_total)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var cancel := Button.new()
	cancel.text = "Cancel plan"
	cancel.tooltip_text = "Put everything back as it was before this plan"
	cancel.custom_minimum_size = Vector2(120, 36)
	cancel.pressed.connect(func(): confirm("Cancel the plan?", "Everything you changed since the last confirm goes back as it was.", "Cancel plan", func(): m.plan_cancel()))
	h.add_child(cancel)
	plan_ok = Button.new()
	plan_ok.text = "Confirm and build"
	plan_ok.custom_minimum_size = Vector2(170, 36)
	plan_ok.add_theme_stylebox_override("normal", _box(Color(C_ACCENT, 0.85), 8, C_ACCENT, 1, 4))
	plan_ok.add_theme_stylebox_override("hover", _box(C_ACCENT, 8, Color.WHITE, 1, 4))
	plan_ok.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	plan_ok.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.1))
	plan_ok.pressed.connect(func(): m.plan_confirm())
	h.add_child(plan_ok)
	v.add_child(h)


func refresh_plan() -> void:
	if plan_bar == null:
		return
	var lines: Array = m.plan_lines()
	plan_bar.visible = mode == "build" and not lines.is_empty()
	if not plan_bar.visible:
		return
	for c in plan_list.get_children():
		plan_list.remove_child(c)
		c.queue_free()
	for ln in lines.slice(0, 8):
		var row := HBoxContainer.new()
		var a := _label(String(ln[0]), 12)
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a.custom_minimum_size = Vector2(230, 0)
		row.add_child(a)
		var cost: float = ln[1]
		row.add_child(_label(("−" if cost < 0 else "") + Season.money(absf(cost)) if absf(cost) >= 1.0 else "free", 12, C_GOOD if cost < 0 else C_MUTED))
		plan_list.add_child(row)
	if lines.size() > 8:
		plan_list.add_child(_label("… and %d more" % (lines.size() - 8), 11, C_MUTED))
	var total: float = m.plan_cost()
	var have: float = m.plan_cash()
	if total > have:
		plan_total.text = "Total %s · %s over budget: remove something" % [Season.money(total), Season.money(total - have)]
		plan_total.add_theme_color_override("font_color", C_BAD)
		plan_ok.disabled = true
	else:
		plan_total.text = ("Total %s · you have %s" % [Season.money(total), Season.money(have)]) if total >= 0.0 else "Refund %s" % Season.money(-total)
		plan_total.add_theme_color_override("font_color", C_TEXT)
		plan_ok.disabled = false
	plan_bar.reset_size()
	var vp := get_viewport_rect().size
	plan_bar.position = Vector2(vp.x - plan_bar.size.x - 12, vp.y - plan_bar.size.y - 12)


# --- toast and hover tip ----------------------------------------------------------

func _build_toast() -> void:
	toast_panel = PanelContainer.new()
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_panel.modulate.a = 0.0
	add_child(toast_panel)
	toast_label = _label("", 14)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_panel.add_child(toast_label)


func toast(text: String) -> void:
	if text == "":
		return
	toast_label.text = text
	toast_panel.reset_size()
	var vp := get_viewport_rect().size
	toast_panel.position = Vector2((vp.x - toast_panel.size.x) / 2.0, 66)
	if toast_tween:
		toast_tween.kill()
	toast_panel.modulate.a = 1.0
	toast_tween = create_tween()
	toast_tween.tween_interval(3.0)
	toast_tween.tween_property(toast_panel, "modulate:a", 0.0, 0.6)


func hover_tip(text: String) -> void:
	# one fixed line at the bottom of the screen, never over a menu
	hover_label.text = text.replace("\n", "  ·  ")
	hover_label.visible = text != ""
	hover_label.reset_size()
	var vp := get_viewport_rect().size
	var bottom := vp.y - 14.0
	if tools and tools.visible:
		bottom = tools.position.y - 8.0   # above the bottom tool bar, never under it
	hover_label.position = Vector2((vp.x - hover_label.size.x) / 2.0, bottom - hover_label.size.y)


# --- windows -------------------------------------------------------------------------

var league_tab := "table"


## Open (or reopen) the league window on a tab.
func open_league(p_tab := "table") -> void:
	league_tab = p_tab
	if windows.has("league") and is_instance_valid(windows["league"]):
		_toggle_window("league")
	_toggle_window("league")


func _toggle_window(id: String) -> void:
	refresh_result.call_deferred()   # the result card steps aside while a window is open
	_sync_side.call_deferred()       # and the build menu tucks away
	if windows.has(id) and is_instance_valid(windows[id]):
		windows[id].queue_free()
		windows.erase(id)
		return
	for k in windows.keys():
		if is_instance_valid(windows[k]):
			windows[k].queue_free()
	windows.clear()
	var w := PanelContainer.new()
	add_child(w)
	windows[id] = w
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	w.add_child(outer)
	var head := HBoxContainer.new()
	var title := _label({ "club": "CLUB", "settings": "SETTINGS", "report": "MATCH REPORT", "history": "HISTORY", "league": "LEAGUE", "finances": "FINANCES", "board": "BOARD MEETING", "advisor": "ADVISOR", "season_report": "SEASON REPORT" }[id], 16)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_icon_button("cross", "Close", 28, func(): _toggle_window(id)))
	outer.add_child(head)
	# the body scrolls when it's taller than the screen (the title bar stays put)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	match id:
		"club": _club_window(v)
		"finances": _finances_window(v)
		"settings": _settings_window(v)
		"report": _report_window(v)
		"history": v.add_child(HistoryWindow.new(m.game))
		"league": v.add_child(LeagueWindow.new(m, league_tab))
		"board": v.add_child(LeagueWindow.new(m, "meeting"))
		"advisor": _advisor_window(v)
		"season_report": v.add_child(SeasonReportWindow.new(m))
	(func():
		var vp := get_viewport_rect().size
		var want := v.get_combined_minimum_size()
		sc.custom_minimum_size = Vector2(want.x + 12.0, minf(want.y, vp.y - 140.0))
		w.reset_size()
		w.position = (vp - w.size) / 2.0).call()


func _club_window(v: VBoxContainer) -> void:
	v.add_child(ClubSetup.new(self, false))


## Finances: a full ledger of money in and out (last match, the season so far
## and per match on average), and every money lever in one place.
## The last match against the average of the earlier ones played at the same
## kind of ground (home or away): ▲ up, ▼ down, – about the same.
func _trend(reps: Array, last: MatchdayReport, val: Callable, is_cost: bool) -> String:
	if last == null:
		return ""
	var tot := 0.0
	var n := 0
	for r in reps:
		var rr: MatchdayReport = r
		if rr == last or rr.home != last.home:
			continue
		tot += float(val.call(rr))
		n += 1
	if n == 0:
		return "–"
	var avg := tot / n
	var now := float(val.call(last))
	if absf(now - avg) <= maxf(50.0, absf(avg) * 0.05):
		return "–"
	return ("▲ " if now > avg else "▼ ") + _short_money(absf(now - avg))


var _fc_label: Label
var _fc_base: Dictionary = {}


## The next home match as things stand, and how far the levers moved it since
## the window opened ("+£12k a match, −2 mood").
func _update_forecast() -> void:
	if _fc_label == null or not is_instance_valid(_fc_label):
		return
	var f: MatchdayReport = m.game.forecast()
	if f == null:
		_fc_label.text = "No home matches left this season."
		return
	var mood: float = float(f.mood_change.get("total", 0.0))
	var now := { "net": f.net, "crowd": f.attendance, "mood": mood }
	if _fc_base.is_empty():
		_fc_base = now
	var txt := "Next home match, as things stand: %s fans, %s %s, mood %+.1f" % [_n(f.attendance), "profit" if f.net >= 0.0 else "loss", Season.money(absf(f.net)), mood]
	var dn: float = f.net - float(_fc_base["net"])
	var dm: float = mood - float(_fc_base["mood"])
	var dc: int = f.attendance - int(_fc_base["crowd"])
	if absf(dn) >= 1.0 or absf(dm) >= 0.05 or dc != 0:
		txt += "\nYour changes: %s%s a match, %+d fans, %+.1f mood" % ["+" if dn >= 0.0 else "−", Season.money(absf(dn)), dc, dm]
	_fc_label.text = txt


func _finances_window(outer: VBoxContainer) -> void:
	var g: Season = m.game
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	outer.add_child(cols)
	var led := VBoxContainer.new()
	led.add_theme_constant_override("separation", 4)
	led.custom_minimum_size = Vector2(470, 0)
	cols.add_child(led)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(420, 0)
	cols.add_child(v)
	# the ledger
	var reps: Array = []
	for r in g.reports:
		reps.append(r)
	var last: MatchdayReport = m.last_report
	var home_n := 0
	for r in reps:
		if (r as MatchdayReport).home:
			home_n += 1
	led.add_child(_label("MONEY IN AND OUT  ·  season %d, %d matches (%d at home)" % [g.season_number, reps.size(), home_n], 12, C_MUTED))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	led.add_child(grid)
	var cell := func(t: String, col := C_TEXT, bold := false) -> void:
		var l := _label(t, 13 if bold else 12, col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if grid.get_child_count() % 5 != 0 else HORIZONTAL_ALIGNMENT_LEFT
		l.custom_minimum_size = Vector2(170 if grid.get_child_count() % 5 == 0 else 80, 0)
		grid.add_child(l)
	for t in ["", "Last match", "Season", "Per match", "Trend"]:
		cell.call(t, C_MUTED)
	var line := func(key: String, name: String, is_cost: bool) -> float:
		var tot := 0.0
		for r in reps:
			var d: Dictionary = (r as MatchdayReport).costs if is_cost else (r as MatchdayReport).revenue
			tot += float(d.get(key, 0.0))
		var lastv := 0.0
		if last != null:
			lastv = float((last.costs if is_cost else last.revenue).get(key, 0.0))
		if absf(tot) < 0.5 and absf(lastv) < 0.5:
			return 0.0
		var col := C_BAD if is_cost else C_GOOD
		cell.call(name)
		cell.call(_short_money(lastv), col)
		cell.call(_short_money(tot), col)
		cell.call(_short_money(tot / maxf(1.0, float(reps.size()))), col)
		cell.call(_trend(reps, last, func(r: MatchdayReport) -> float: return float((r.costs if is_cost else r.revenue).get(key, 0.0)), is_cost))
		return tot
	cell.call("MONEY IN", C_ACCENT, true)
	for i in 4:
		cell.call("")
	var tin := 0.0
	for it in HistoryWindow.INCOME:
		tin += float(line.call(it[0], it[1], false))
	cell.call("MONEY OUT", C_ACCENT, true)
	for i in 4:
		cell.call("")
	var tout := 0.0
	for it in HistoryWindow.COSTS:
		tout += float(line.call(it[0], it[1], true))
	var net := tin - tout
	cell.call("NET", C_TEXT, true)
	var lastnet := last.net if last != null else 0.0
	cell.call(_short_money(lastnet), C_GOOD if lastnet >= 0 else C_BAD, true)
	cell.call(_short_money(net), C_GOOD if net >= 0 else C_BAD, true)
	cell.call(_short_money(net / maxf(1.0, float(reps.size()))), C_GOOD if net >= 0 else C_BAD, true)
	cell.call(_trend(reps, last, func(r: MatchdayReport) -> float: return r.net, false))
	if reps.is_empty():
		led.add_child(_label("No matches yet: every line fills in as the season is played.", 12, C_MUTED))
	led.add_child(HSeparator.new())
	led.add_child(_label("Building this season: %s  ·  land: %s  ·  cash now %s" % [Season.money(g.build_spend), Season.money(g.land_spend), Season.money(m.real_cash())], 12, C_MUTED))
	if g.club.loan > 0.0:
		led.add_child(_label("Bank loan: %s still owed (%s a match)" % [Season.money(g.club.loan), Season.money(g.club.loan_payment)], 12, C_MUTED))
	# the levers, and what they're doing to the next home match
	v.add_child(_label("THE LEVERS", 12, C_ACCENT))
	_fc_label = _label("", 12, C_TEXT)
	_fc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fc_label.custom_minimum_size = Vector2(400, 0)
	v.add_child(_fc_label)
	_fc_base = {}
	_update_forecast()
	v.add_child(_label("TICKET PRICES", 11, C_MUTED))
	var pg := GridContainer.new()
	pg.columns = 4
	pg.add_theme_constant_override("h_separation", 8)
	for id in m.config.stand_type_ids():
		var tid: String = id
		if m.config.stand_type(tid).demand_pool != tid:
			continue   # priced with the type it shares fans with
		var ic := Icon.new(tid)
		ic.custom_minimum_size = Vector2(26, 26)
		pg.add_child(ic)
		var l := _label("%s  %s" % [m.config.stand_type(tid).display_name, Season.money(g.club.price(tid))], 13)
		l.custom_minimum_size = Vector2(170, 0)
		pg.add_child(l)
		for d in [-1, 1]:
			var dir: int = d
			var b := _icon_button("minus" if d < 0 else "plus", "Cheaper" if d < 0 else "Dearer", 28, func():
				m._change_price(tid, dir)
				_update_forecast()
				l.text = "%s  %s" % [m.config.stand_type(tid).display_name, Season.money(m.game.club.price(tid))])
			pg.add_child(b)
	v.add_child(pg)
	v.add_child(_label("SEASON TICKETS", 11, C_MUTED))
	var mx: float = m.config.num("season_tickets/max_share")
	var stl := _label("", 12, C_MUTED)
	var st_text := func(sh: float) -> String:
		return "%d%% of the gate on season tickets: %d%% cheaper for them, but they always come" % [roundi(sh * 100.0), roundi(m.config.num("season_tickets/discount") * 100.0)]
	stl.text = st_text.call(g.club.season_tickets)
	v.add_child(_slider("Share", 0.0, mx, 0.05, g.club.season_tickets, func(val: float):
		m._report_err(m.game.set_season_tickets(val))
		_update_forecast()
		stl.text = st_text.call(m.game.club.season_tickets)))
	v.add_child(stl)
	v.add_child(_label("KIOSK PRICES", 11, C_MUTED))
	var kl := _label("Dearer: more per sale, fewer buyers, grumpier fans", 12, C_MUTED)
	for kind_name in [["food", "Food"], ["drink", "Drinks"], ["merch", "Merch"]]:
		var kind: String = kind_name[0]
		v.add_child(_slider(String(kind_name[1]), m.config.num("concessions/min_price"), m.config.num("concessions/max_price"), 0.05,
			g.club.price_level(kind), func(val: float):
				m._report_err(m.game.set_price_level(kind, val))
				_update_forecast()
				kl.text = "%s at %d%% of the usual price" % [String(kind_name[1]), roundi(m.game.club.price_level(kind) * 100.0)]))
	v.add_child(kl)
	v.add_child(_label("MATCHDAY STAFF", 11, C_MUTED))
	var sl := _label("More catering staff: shorter queues at the counters, a bigger wage bill", 12, C_MUTED)
	for kind_name in [["catering", "Catering"]]:
		var kind: String = kind_name[0]
		v.add_child(_slider(String(kind_name[1]), m.config.num("staff/min_level"), m.config.num("staff/max_level"), 0.1,
			g.club.staff_level(kind), func(val: float):
				m._report_err(m.game.set_staff_level(kind, val))
				_update_forecast()
				sl.text = "%s at %d%% of the usual numbers" % [String(kind_name[1]), roundi(m.game.club.staff_level(kind) * 100.0)]))
	v.add_child(sl)
	v.add_child(_label("CONCERTS", 11, C_MUTED))
	var ch := HBoxContainer.new()
	var ci: float = g.concert_income()
	var cl := _label("Held %d of %d this season. The stage cuts up the pitch for the next home game (frost covers help)." % [g.events_held, m.config.integer("events/max_per_season")] if ci > 0.0
		else "Promoters want a ground of %s places or more." % _n(m.config.integer("events/concert_min_capacity")), 12, C_MUTED)
	cl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cl.custom_minimum_size = Vector2(260, 0)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(cl)
	if ci > 0.0:
		var cb := Button.new()
		cb.text = "Host a concert +%s" % _short_money(ci)
		cb.disabled = g.events_held >= m.config.integer("events/max_per_season") or g.is_over()
		cb.pressed.connect(func():
			var err: String = m.game.host_concert()
			m._report_err(err)
			if err == "":
				m.plan_income(ci)
				m._say("Concert night! %s in, but the pitch will need some love." % Season.money(ci))
			m._refresh()
			(func():
				_toggle_window("finances")
				_toggle_window("finances")).call_deferred())
		ch.add_child(cb)
	v.add_child(ch)
	sponsors_section(v, func():
		_toggle_window("finances")
		_toggle_window("finances"))


## Every sponsor deal running, and this season's naming-rights offers to pick
## from (shown in Finances and at the board meeting).
func sponsors_section(v: VBoxContainer, reopen: Callable) -> void:
	var g: Season = m.game
	var cfg: SimConfig = m.config
	v.add_child(_label("SPONSORS", 11, C_MUTED))
	var matches := 2.0 * (cfg.integer("league/teams") - 1)
	for d in g.club.deals:
		var dd: Dictionary = d
		var sp: Dictionary = cfg.sponsors.get(String(dd["sponsor"]), { "name": dd["sponsor"], "suffix": "" })
		var who := String(sp["name"]) + ((" " + String(sp["suffix"])) if String(dd["kind"]) == "naming" else "")
		var left := int(dd["left"])
		var cl := Sponsorship.clause_text(String(dd["clause"]), cfg)
		var l := _label("%s · %s · %s a season (%s a match) · %s%s%s" % [Sponsorship.kind_name(cfg, String(dd["kind"])), who,
			Season.money(float(dd["fee"])), Season.money(float(dd["fee"]) / matches), "last season" if left <= 1 else "%d seasons left" % left,
			("  · " + cl) if cl != "" else "", "  · fans grumble about the new name this season" if bool(dd.get("fresh", false)) else ""], 12, C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		v.add_child(l)
	var crowd: float = g.sponsor_crowd()
	var note := _label("Sponsors pay by your division and last season's average home crowd (%s). When a deal ends it is re-signed at what the club is worth then, so promotion and bigger crowds mean bigger deals." % _n(crowd), 11, C_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(520, 0)
	v.add_child(note)
	if not Sponsorship.naming_deal(g.club.deals).is_empty():
		return
	v.add_child(_label("STADIUM NAMING RIGHTS", 11, C_MUTED))
	if not g.is_unlocked("naming_rights"):
		v.add_child(_label("Sponsors start bidding to name the ground at %s fans." % _n(cfg.unlock_fans("naming_rights")), 12, C_MUTED))
		return
	var offers: Array[Dictionary] = g.naming_offers()
	var why := _label("Pick one, or wait: offers come again every season. A deal can't be broken, so a long one locks in today's money even if you go up. The ground takes the sponsor's name; fans grumble in its first season.", 11, C_MUTED)
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size = Vector2(520, 0)
	v.add_child(why)
	for k in offers.size():
		var o: Dictionary = offers[k]
		var sp: Dictionary = cfg.sponsors[String(o["sponsor"])]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var cl := Sponsorship.clause_text(String(o["clause"]), cfg)
		var n := int(o["seasons"])
		var l := _label("%s %s · %s a season for %d season%s (%s in all)%s" % [sp["name"], sp["suffix"], Season.money(float(o["fee"])), n, "" if n == 1 else "s",
			Season.money(float(o["fee"]) * n), ("  · " + cl) if cl != "" else ""], 12, C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(420, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var b := Button.new()
		b.text = "Sign"
		var idx := k
		var title := "%s %s" % [sp["name"], sp["suffix"]]
		b.pressed.connect(func():
			confirm("Rename the ground %s?" % title, "%s a season for %d season%s. It can't be broken early." % [Season.money(float(o["fee"])), n, "" if n == 1 else "s"], "Sign", func():
				m._report_err(m.game.sign_naming(idx))
				m._world_sig = 0
				m._refresh()
				reopen.call_deferred()))
		h.add_child(b)
		v.add_child(h)


func _settings_window(v: VBoxContainer) -> void:
	for o in [["Roofs", true, func(on: bool): m.renderer.show_roofs = on], ["Crowd sound", not m.crowd_audio.muted, func(on: bool): m.crowd_audio.muted = not on]]:
		var cb := CheckButton.new()
		cb.text = o[0]
		cb.button_pressed = o[1]
		cb.toggled.connect(o[2])
		v.add_child(cb)
	v.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for b in [["save", "Save", func(): m._save_slot()], ["import", "Load", func(): m._load_slot()], ["plus", "New game", func(): m._new_game_clicked()]]:
		var btn := Button.new()
		btn.text = "  " + b[1]
		btn.icon = Icon.kenney(b[0])
		btn.expand_icon = false
		btn.add_theme_constant_override("icon_max_width", 20)
		btn.custom_minimum_size = Vector2(110, 38)
		btn.pressed.connect(b[2])
		row.add_child(btn)
	v.add_child(row)
	v.add_child(_label("The game autosaves after every change.", 11, C_MUTED))
	v.add_child(HSeparator.new())
	var help := _label("Wheel: zoom to cursor · Left-drag: move the map · Right-drag or Q/E: rotate · WASD: move · H: photo mode (hide the interface)\nStands: pick a type, then drag out from the touchline (along = length, outward = rows)\nRight-click or Esc: put the tool down", 12, C_MUTED)
	v.add_child(help)


func _report_window(v: VBoxContainer) -> void:
	var r: MatchdayReport = m.last_report
	if r == null:
		v.add_child(_label("No match yet.", 13, C_MUTED))
		return
	var g: Season = m.game
	var lay: Layout = g.layout
	var c: ClubState = g.club
	v.custom_minimum_size = Vector2(640, 0)
	var head := _label("%s %d – %d %s  ·  %s crowd  ·  %s%s" % [c.club_name, r.home_goals, r.away_goals, r.opponent, _n(r.attendance),
		{ "clear": "dry", "rain": "rain", "snow": "snow" }.get(r.weather, r.weather), ", evening" if r.evening else ""], 14, C_TEXT)
	v.add_child(head)
	if not r.home:
		v.add_child(_label("An away game: the ground stood empty. TV money only.", 12, C_MUTED))
	var section := func(title: String, ok: bool) -> VBoxContainer:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 3)
		var h := HBoxContainer.new()
		h.add_child(_label(("✓  " if ok else "⚠  ") + title, 13, C_GOOD if ok else C_ACCENT))
		box.add_child(h)
		v.add_child(HSeparator.new())
		v.add_child(box)
		return box
	# a line naming a place, with a button that flies there
	var line := func(box: VBoxContainer, text: String, col: Color, at: Vector3, stand := -1) -> void:
		var h := HBoxContainer.new()
		var l := _label(text, 12, col)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size = Vector2(480, 0)
		h.add_child(l)
		if at != Vector3.INF:
			var b := Button.new()
			b.text = "Show me"
			b.add_theme_font_size_override("font_size", 11)
			b.tooltip_text = "Fly there and mark the trouble on the ground"
			b.pressed.connect(func(): m.fly_to(at, stand))
			h.add_child(b)
		box.add_child(h)
	if r.home:
		_needs_section(v, r, section)
		# 1. getting in
		var ing: Dictionary = r.ingress
		var late := int(ing.get("late", 0))
		var gi: VBoxContainer = section.call("Getting in", late == 0)
		line.call(gi, "Average wait at the turnstiles %d min. %s" % [roundi(float(ing.get("wait", 0.0))), "Everyone was in for kick-off." if late == 0 else "%s fans missed kick-off." % _n(late)], C_TEXT, Vector3.INF)
		var per: Array = ing.get("stands", [])
		for i in mini(per.size(), lay.stands.size()):
			var sl := int((per[i] as Dictionary).get("late", 0))
			if sl > 0:
				var st: Stand = lay.stands[i]
				line.call(gi, "%s: %s late (more gates, or stairs and lifts for the upper tiers)" % [m._side_name(st.side), _n(sl)], C_BAD, m.stand_centre(i), i)
		# 2. half-time: queues by concourse
		var conc := lay.concourse_tile_map(m.config)
		var by_label := {}
		for q in r.facilities:
			by_label[String(q.get("label", ""))] = q
		var groups := {}
		for f in lay.facilities:
			if not by_label.has(f.label()):
				continue
			var lost := int((by_label[f.label()] as Dictionary).get("lost", 0))
			if lost <= 50:
				continue
			var si := int(conc.get(f.pos, -1))
			var key := "%d|%d" % [si, f.level]
			if not groups.has(key):
				groups[key] = { "stand": si, "level": f.level, "pos": Vector3.ZERO, "n": 0, "kinds": {}, "lost": 0 }
			var gp: Dictionary = groups[key]
			gp["pos"] = (gp["pos"] as Vector3) + Vector3(f.pos.x + 0.5, 0.0, f.pos.y + 0.5)
			gp["n"] = int(gp["n"]) + 1
			var kind := String((by_label[f.label()] as Dictionary).get("kind", ""))
			(gp["kinds"] as Dictionary)[kind] = true
			gp["lost"] = int(gp["lost"]) + lost
		var unreach := 0
		for kind in r.halftime:
			unreach += int((r.halftime[kind] as Dictionary).get("unreachable", 0))
		var ht: VBoxContainer = section.call("Half-time", groups.is_empty() and unreach == 0)
		if groups.is_empty() and unreach == 0:
			line.call(ht, "Food, bars and toilets kept up.", C_TEXT, Vector3.INF)
		var names := { "food": "food", "drink": "bars", "restroom": "toilets", "merch": "shop", "first_aid": "first aid" }
		for key in groups:
			var gp: Dictionary = groups[key]
			var what := PackedStringArray()
			for k in gp["kinds"]:
				what.append(String(names.get(k, k)))
			var where := ("%s concourse" % m._side_name(lay.stands[int(gp["stand"])].side)) if int(gp["stand"]) >= 0 else "Outside"
			if int(gp["level"]) > 0:
				where += " (level %d)" % (int(gp["level"]) + 1)
			line.call(ht, "%s: %s gave up queueing at the %s. Add more, or spread them out." % [where, _n(int(gp["lost"])), ", ".join(what)], C_BAD,
				(gp["pos"] as Vector3) / float(gp["n"]), int(gp["stand"]))
		if unreach > 0:
			line.call(ht, "%s fans had nothing of some kind within reach (put kiosks, bars and toilets behind every stand)." % _n(unreach), C_BAD, Vector3.INF)
		# 3. getting here (and home)
		var tr: VBoxContainer = section.call("Getting here", r.transport_turned_away == 0)
		line.call(tr, "%s couldn't get here." % _n(r.transport_turned_away) if r.transport_turned_away > 0 else "Everyone got here.", C_TEXT if r.transport_turned_away == 0 else C_BAD, Vector3.INF)
		var modes: Dictionary = r.transport.get("modes", {})
		var mname := { "walk": "Walked", "car": "Drove", "bus": "Bus", "rail": "Train / subway" }
		for mo in ["walk", "car", "bus", "rail"]:
			if not modes.has(mo):
				continue
			var md: Dictionary = modes[mo]
			if int(md["want"]) <= 0 and int(md["got"]) <= 0:
				continue
			var short := int(md["want"]) > int(md["cap"])
			if mo == "walk":
				line.call(tr, "Walked: %s" % _n(int(md["got"])), C_MUTED, Vector3.INF)
				continue
			line.call(tr, "%s: %s wanted to, room for %s%s" % [mname[mo], _n(int(md["want"])), _n(int(md["cap"])),
				("  (more %s)" % { "walk": "transport of other kinds", "car": "parking", "bus": "bus stops", "rail": "rail" }[mo]) if short else ""],
				C_BAD if short else C_MUTED, Vector3.INF)
	# 4. money
	var inc := float(r.revenue.get("total", 0.0))
	var out := float(r.costs.get("total", 0.0))
	var mo: VBoxContainer = section.call("Money", inc >= out)
	line.call(mo, "In %s  ·  Out %s  ·  %s %s" % [Season.money(inc), Season.money(out), "Profit" if inc >= out else "Loss", Season.money(absf(inc - out))], C_TEXT, Vector3.INF)
	var biggest := PackedStringArray()
	for it in HistoryWindow.INCOME:
		var val := float(r.revenue.get(it[0], 0.0))
		if val >= 1.0:
			biggest.append("%s %s" % [String(it[1]).to_lower(), _short_money(val)])
	if not biggest.is_empty():
		line.call(mo, "Came from: " + ", ".join(biggest), C_MUTED, Vector3.INF)
	# 5. mood
	var mc: Dictionary = r.mood_change
	var total := float(mc.get("total", 0.0))
	var md: VBoxContainer = section.call("Mood", total >= 0.0)
	var why := PackedStringArray()
	for k in [["result", "the result"], ["atmosphere", "the atmosphere"], ["service", "half-time service"], ["late", "queues to get in"], ["prices", "kiosk prices"], ["steep", "steep stands"], ["care", "the pitch"]]:
		var val := float(mc.get(k[0], 0.0))
		if absf(val) >= 0.05:
			why.append("%s %+.1f" % [k[1], val])
	line.call(md, "Mood %+.1f: %s" % [total, ", ".join(why) if not why.is_empty() else "nothing much moved it"], C_GOOD if total >= 0.0 else C_BAD, Vector3.INF)


var _ticket_types_open := true


## What the fans wanted and whether they got it: a bar per need (met / gave up
## queueing / went without), a Map button for the needs overlay, and tips.
func _needs_section(v: VBoxContainer, r: MatchdayReport, section: Callable) -> void:
	var rows := Advice.needs(r)
	var tips := Advice.tips(r, m.game.layout)
	var box: VBoxContainer = section.call("What the fans wanted", tips.is_empty())
	var key := HBoxContainer.new()
	key.add_theme_constant_override("separation", 12)
	for k in [["got it", NeedBar.C_MET], ["gave up queueing / late", NeedBar.C_QUEUE], ["nothing near / no room", NeedBar.C_NONE]]:
		var sw := ColorRect.new()
		sw.color = k[1]
		sw.custom_minimum_size = Vector2(10, 10)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		key.add_child(sw)
		key.add_child(_label(k[0], 11, C_MUTED))
	box.add_child(key)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 4)
	# the ticket breakdown: per kind of place, who wanted one, who got one, how many places
	var tbox := GridContainer.new()
	tbox.columns = 3
	tbox.add_theme_constant_override("h_separation", 10)
	tbox.visible = _ticket_types_open
	for tt in Advice.ticket_types(r):
		var tshort := int(tt["short"])
		tbox.add_child(_label("  " + String(tt["name"]), 11, C_TEXT))
		tbox.add_child(NeedBar.new(int(tt["sold"]), 0, tshort, 220.0))
		var txt := "%s wanted · %s sold · %s places" % [_n(int(tt["wanted"])), _n(int(tt["sold"])), _n(int(tt["places"]))]
		if tshort > 0:
			txt += ("  ·  %s turned away" if int(tt["sold"]) >= int(tt["places"]) - 50 else "  ·  %s put off (view or price)") % _n(tshort)
		tbox.add_child(_label(txt, 11, C_BAD if tshort > maxi(20, roundi(0.03 * float(tt["wanted"]))) else C_MUTED))
	for n in rows:
		var wanted := int(n["wanted"])
		var short := int(n["queue"]) + int(n["none"])
		grid.add_child(_label(String(n["name"]), 12, C_TEXT))
		grid.add_child(NeedBar.new(int(n["met"]), int(n["queue"]), int(n["none"]), 220.0))
		var pct := 100.0 * float(n["met"]) / maxf(1.0, float(wanted))
		grid.add_child(_label("%s of %s  (%d%%)" % [_n(int(n["met"])), _n(wanted), roundi(pct)], 11, C_GOOD if short <= roundi(0.03 * wanted) else (C_ACCENT if pct >= 80.0 else C_BAD)))
		if String(n["id"]) == "seats" and not Advice.ticket_types(r).is_empty():
			var ib := Button.new()
			ib.text = "Types"
			ib.tooltip_text = "Which kinds of ticket fans wanted: seated, terrace, family, premium..."
			ib.add_theme_font_size_override("font_size", 11)
			ib.toggle_mode = true
			ib.button_pressed = _ticket_types_open
			ib.toggled.connect(func(on: bool):
				_ticket_types_open = on
				tbox.visible = on)
			grid.add_child(ib)
		elif String(n["map"]) != "":
			var b := Button.new()
			b.text = "Map"
			b.add_theme_font_size_override("font_size", 11)
			var kind := String(n["map"])
			b.pressed.connect(func():
				_toggle_window("report")
				m.show_needs_map(kind))
			grid.add_child(b)
		else:
			grid.add_child(Control.new())
	box.add_child(grid)
	box.add_child(tbox)
	for t in tips.slice(0, 4):
		var h := HBoxContainer.new()
		var l := _label("→ " + String(t["text"]), 12, C_ACCENT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(520, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		box.add_child(h)


## The advisor's tips: the ground as it stands, then the last home match.
func _advisor_window(v: VBoxContainer) -> void:
	var tips: Array[Dictionary] = Advice.all_tips(m.game, m.config, m.real_cash(), m.last_home_report())
	v.custom_minimum_size = Vector2(560, 0)
	if tips.is_empty():
		v.add_child(_label("All good: the fans got what they wanted last time. Keep growing!", 13, C_GOOD))
		return
	v.add_child(_label("Suggestions only: you decide what to build.", 11, C_MUTED))
	for t in tips.slice(0, 8):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var l := _label("→ " + String(t["text"]), 13, C_TEXT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(400, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var si := int(t["stand"])
		if si >= 0 and si < m.game.layout.stands.size():
			var b := Button.new()
			b.text = "Show me"
			b.add_theme_font_size_override("font_size", 11)
			b.pressed.connect(func():
				_toggle_window("advisor")
				m.fly_to(m.stand_centre(si), si))
			h.add_child(b)
		var need := String(t["need"])
		if need in ["food", "drink", "restroom", "merch", "gates"] and m.last_home_report() != null:
			var mb := Button.new()
			mb.text = "Map"
			mb.add_theme_font_size_override("font_size", 11)
			mb.pressed.connect(func():
				_toggle_window("advisor")
				m.show_needs_map(need))
			h.add_child(mb)
		v.add_child(h)


var needs_bar: PanelContainer


## The needs map's picker: which need to show, a colour key, and a close button.
func show_needs_bar(kind: String) -> void:
	if view_btns.has("needs"):
		(view_btns["needs"] as Button).set_pressed_no_signal(kind != "")
	if needs_bar and is_instance_valid(needs_bar):
		needs_bar.queue_free()
		needs_bar = null
	if kind == "":
		return
	needs_bar = PanelContainer.new()
	add_child(needs_bar)
	var v := VBoxContainer.new()
	needs_bar.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.add_child(_label("NEEDS MAP", 12, C_MUTED))
	for k in [["food", "Food"], ["drink", "Drinks"], ["restroom", "Toilets"], ["merch", "Shop"], ["gates", "In by kick-off"]]:
		var b := Button.new()
		b.text = k[1]
		b.toggle_mode = true
		b.button_pressed = k[0] == kind
		b.add_theme_font_size_override("font_size", 12)
		var id: String = k[0]
		b.pressed.connect(func(): m.show_needs_map(id))
		h.add_child(b)
	h.add_child(_icon_button("cross", "Close the needs map", 26, func(): m.show_needs_map("")))
	v.add_child(h)
	var r: MatchdayReport = m.last_home_report()
	v.add_child(_label("Last home match vs %s. Green: everyone served. Red: many went without. Build where it's red." % (r.opponent if r else "?"), 11, C_MUTED))
	(func():
		needs_bar.reset_size()
		needs_bar.position = Vector2((get_viewport_rect().size.x - needs_bar.size.x) / 2.0, 70.0)).call_deferred()


# --- matchday banner ---------------------------------------------------------------

func _build_matchday() -> void:
	md_panel = PanelContainer.new()
	md_panel.custom_minimum_size = Vector2(560, 0)
	md_panel.visible = false
	add_child(md_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	md_panel.add_child(v)
	md_title = _label("", 13, C_MUTED)
	md_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(md_title)
	md_score = _label("", 30)
	md_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(md_score)
	md_info = _label("", 14, C_TEXT)
	md_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(md_info)
	var nrow := HBoxContainer.new()
	var ni := Icon.new("audioOn")
	ni.custom_minimum_size = Vector2(22, 22)
	nrow.add_child(ni)
	md_noise = ProgressBar.new()
	md_noise.custom_minimum_size = Vector2(460, 14)
	md_noise.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	md_noise.show_percentage = false
	md_noise.max_value = 100
	nrow.add_child(md_noise)
	v.add_child(nrow)
	md_milestone = _label("", 15, C_ACCENT)
	md_milestone.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	md_milestone.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	md_milestone.custom_minimum_size = Vector2(520, 0)
	v.add_child(md_milestone)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := Button.new()
	back.text = "Back to building"
	back.custom_minimum_size = Vector2(150, 36)
	back.pressed.connect(func():
		m._matchday_end()
		set_mode("build"))
	btns.add_child(back)
	var rep := Button.new()
	rep.text = "Match report"
	rep.custom_minimum_size = Vector2(130, 36)
	rep.pressed.connect(func():
		m._matchday_end()
		_toggle_window("report"))
	btns.add_child(rep)
	var nxt := Button.new()
	nxt.text = "Next match ▶"
	nxt.custom_minimum_size = Vector2(150, 36)
	nxt.pressed.connect(func(): m._on_play())
	btns.add_child(nxt)
	v.add_child(btns)
	# while the match plays: the minute and the score, and a skip button
	md_tick_panel = PanelContainer.new()
	md_tick_panel.visible = false
	add_child(md_tick_panel)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 14)
	md_tick_panel.add_child(th)
	md_tick_score = _label("", 18)
	th.add_child(md_tick_score)
	md_tick = _label("", 15, C_ACCENT)
	md_tick.custom_minimum_size = Vector2(220, 0)
	th.add_child(md_tick)
	var sk := Button.new()
	sk.text = "Skip ▶▶"
	sk.tooltip_text = "Straight to full time (or click anywhere)"
	sk.pressed.connect(func(): m.skip_match())
	th.add_child(sk)


func show_matchday(r: MatchdayReport) -> void:
	var c: ClubState = m.game.club
	var bits := PackedStringArray()
	if r.big_match:
		bits.append("BIG MATCH")
	bits.append("Evening" if r.evening else "Afternoon")
	bits.append({ "clear": "Clear", "rain": "Rain", "snow": "Snow" }.get(r.weather, ""))
	bits.append(m.config.division(r.division)["name"] if r.competition == "league" else "%s %s" % [r.comp_name, r.stage])
	md_title.text = "  ·  ".join(bits)
	md_score.text = "%s  %d – %d  %s" % [c.club_name.to_upper(), r.home_goals, r.away_goals, r.opponent.to_upper()]
	md_score.add_theme_color_override("font_color", { "W": C_GOOD, "D": C_TEXT, "L": C_BAD }[r.result])
	md_info.text = "%s crowd  ·  %s takings  ·  fans %+.1f%%" % [_n(r.attendance), Season.money(r.revenue["total"]), 100.0 * r.fanbase_growth["total"]]
	var ms := PackedStringArray()
	for mm in r.milestones:
		var names := PackedStringArray()
		for id in mm["unlocks"]:
			names.append(_item_name(id) if (m.config.facility_types.has(id) or m.config.stand_types.has(id)) else { "tier2": "Second tiers", "tier3": "Third tiers", "naming_rights": "Naming rights" }.get(id, id))
		ms.append("★ %s  (%s fans)  +%s%s" % [mm["name"], _n(mm["fans"]), Season.money(mm["reward"]), "" if names.is_empty() else "\nUnlocked: " + ", ".join(names)])
	md_milestone.text = "\n".join(ms)
	md_milestone.visible = not ms.is_empty()
	md_noise.value = 0
	md_panel.visible = true
	md_panel.reset_size()
	md_panel.position = Vector2((get_viewport_rect().size.x - md_panel.size.x) / 2.0, 70)
	create_tween().tween_property(md_noise, "value", r.atmosphere, 2.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func hide_matchday() -> void:
	md_panel.visible = false
	md_tick_panel.visible = false
	refresh_result.call_deferred()   # the result card comes back once the banner is gone


## The ticker while a match plays ("" hides it).
func md_ticker(text: String, score: String) -> void:
	if md_tick_panel == null:
		return
	if text != "" and toast_panel:
		toast_panel.modulate.a = 0.0   # the ticker takes the top of the screen
	md_tick_panel.visible = text != "" or score != ""
	md_tick.text = text
	md_tick_score.text = score
	md_tick_score.visible = score != ""
	md_tick_panel.reset_size()
	md_tick_panel.position = Vector2((get_viewport_rect().size.x - md_tick_panel.size.x) / 2.0, 64)


# --- first-time guide ----------------------------------------------------------------
# Three steps with a bobbing arrow: build a stand, edit it, play a match.
# Shown on a fresh game until finished or skipped, once per install.

const GUIDE_FILE := "user://settings.cfg"
const GUIDE := [
	["Open Stands and place your pitch on the plot", "dock"],
	["Pick a stand type, then drag out from the touchline", "dock"],
	["Add rows or a roof in the panel, then Confirm the plan (bottom right) to build it", "stand"],
	["Switch to MATCHDAY (top left) and press Play for your first match", ""],
	["Fans need to get here: put a car park by the street (Transport)", "transport"],
	["Pave a path from the car park to your stand (Roads & paths)", "site"],
	["Concourse view (tabs at the top of the panel): food, bars and toilets go inside the stands", ""],
	["Looks: roofs, pitch, nets and sky. Make the ground yours", "looks"],
	["Out of room? Buy the next strip of land (Land)", "land"],
	["Finances (coin, top bar): prices and staff, and what each change does to the gate", ""],
	["Drag a kiosk, tree or bus stop to lay a row. Ctrl+Z undoes, H hides the interface for photos", ""],
]

var guide_step := -1
var guide_panel: PanelContainer
var guide_label: Label
var guide_count: Label
var guide_arrow: Icon
var _guide_t := 0.0
var _guide_sig := 0
var guide_next: Button


func _build_guide() -> void:
	guide_panel = PanelContainer.new()
	guide_panel.visible = false
	var sb := _box(Color(0.1, 0.12, 0.16, 0.95), 12, C_ACCENT, 2, 12)
	guide_panel.add_theme_stylebox_override("panel", sb)
	add_child(guide_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	guide_panel.add_child(h)
	guide_count = _label("", 12, C_ACCENT)
	h.add_child(guide_count)
	guide_label = _label("", 15)
	h.add_child(guide_label)
	guide_next = Button.new()
	guide_next.text = "Next"
	guide_next.add_theme_font_size_override("font_size", 12)
	guide_next.pressed.connect(func():
		guide_step += 1
		_guide_update())
	h.add_child(guide_next)
	var skip := Button.new()
	skip.text = "Skip tips"
	skip.add_theme_font_size_override("font_size", 12)
	skip.pressed.connect(func(): _guide_finish())
	h.add_child(skip)
	guide_arrow = Icon.new("arrowDown", C_ACCENT)
	guide_arrow.size = Vector2(44, 44)
	guide_arrow.visible = false
	add_child(guide_arrow)
	var cfg := ConfigFile.new()
	var done := cfg.load(GUIDE_FILE) == OK and bool(cfg.get_value("guide", "done", false))
	if not done and m.game.layout.stands.is_empty() and m.game.season_number == 1 and m.game.reports.is_empty():
		guide_step = 0


## Starts the tips again from the top (from the pause menu).
func restart_guide() -> void:
	guide_step = 0 if not m.game.layout.pitch_placed else (1 if m.game.layout.stands.is_empty() else 2)
	_guide_sig = hash(m.game.layout.to_dict())
	_guide_update()


func _guide_finish() -> void:
	guide_step = -1
	guide_panel.visible = false
	guide_arrow.visible = false
	var cfg := ConfigFile.new()
	cfg.load(GUIDE_FILE)
	cfg.set_value("guide", "done", true)
	cfg.save(GUIDE_FILE)


func _guide_update() -> void:
	if guide_step < 0:
		return
	if new_game_screen and is_instance_valid(new_game_screen) and not new_game_screen.is_queued_for_deletion():
		guide_panel.visible = false
		guide_arrow.visible = false
		return
	var g: Season = m.game
	if guide_step == 0 and g.layout.pitch_placed:
		guide_step = 1
	if guide_step == 1 and not g.layout.stands.is_empty():
		guide_step = 2
		_guide_sig = hash(g.layout.to_dict())
	if guide_step == 2 and hash(g.layout.to_dict()) != _guide_sig:
		guide_step = 3
	if guide_step >= GUIDE.size():
		_guide_finish()
		return
	if guide_step == 3 and (not g.reports.is_empty() or g.season_number > 1):
		guide_step = 4
	var has_link := false
	for f in g.layout.facilities:
		var ft: FacilityType = m.config.facility_type(f.type_id)
		if ft.layer == "outside" and ft.capacity > 0.0:
			has_link = true
	if guide_step == 4 and has_link:
		guide_step = 5
	if guide_step == 5:
		for t in g.layout.site:
			if g.layout.site_group(t, m.config) == "path":
				guide_step = 6
				break
	if guide_step >= GUIDE.size():
		_guide_finish()
		toast("Nice! Keep building: bigger crowds, more money, more stadium.")
		return
	guide_label.text = GUIDE[guide_step][0]
	guide_count.text = "%d/%d" % [guide_step + 1, GUIDE.size()]
	guide_next.visible = guide_step == 2 or guide_step >= 6
	guide_panel.visible = true
	guide_panel.reset_size()
	var vp := get_viewport_rect().size
	guide_panel.position = Vector2((vp.x - guide_panel.size.x) / 2.0, 112)


func _guide_target() -> Vector2:
	match GUIDE[guide_step][1]:
		"dock":
			if tray.visible:
				return Vector2(tray.get_global_rect().get_center().x, tray.global_position.y - 4)
			var b: Control = dock_row.get_child(0)
			return Vector2(b.get_global_rect().get_center().x, b.global_position.y - 4)
		"stand":
			var g: Season = m.game
			if g.layout.stands.is_empty():
				return Vector2(-1, -1)
			var r := StadiumRendererRef.tiles_xz(g.layout.stands[0].tiles(g.layout.pitch))
			var p3 := Vector3(r.get_center().x, 2.0, r.get_center().y)
			if m.camera.is_position_behind(p3):
				return Vector2(-1, -1)
			return m.camera.unproject_position(p3) - Vector2(0, 30)
		"play":
			return Vector2(play_btn.get_global_rect().get_center().x, play_btn.global_position.y - 4)
		"transport", "site", "looks", "land":
			if tray.visible:
				return Vector2(tray.get_global_rect().get_center().x, tray.global_position.y - 4)
			for b in dock_row.get_children():
				if b.has_meta("cat") and b.get_meta("cat") == GUIDE[guide_step][1]:
					return Vector2((b as Control).get_global_rect().get_center().x, (b as Control).global_position.y - 4)
	return Vector2(-1, -1)


func _process(delta: float) -> void:
	if guide_step < 0 or not guide_panel.visible:
		return
	_guide_t += delta
	var t := _guide_target()
	guide_arrow.visible = t.x >= 0
	guide_arrow.position = t - Vector2(guide_arrow.size.x / 2.0, guide_arrow.size.y + 6 + absf(sin(_guide_t * 5.0)) * 10.0)


# --- dialogs -------------------------------------------------------------------------

## A small modal: title, text, a cancel button and an action button.
func confirm(title: String, text: String, ok: String, cb: Callable) -> void:
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	var p := PanelContainer.new()
	shade.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label(title, 18))
	var t := _label(text, 13, C_MUTED)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	t.custom_minimum_size = Vector2(380, 0)
	v.add_child(t)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	var no := Button.new()
	no.text = "Cancel"
	no.custom_minimum_size = Vector2(100, 36)
	no.pressed.connect(func(): shade.queue_free())
	row.add_child(no)
	var yes := Button.new()
	yes.text = ok
	yes.custom_minimum_size = Vector2(150, 36)
	yes.add_theme_stylebox_override("normal", _box(Color(C_BAD, 0.35), 9, C_BAD, 1, 6))
	yes.pressed.connect(func():
		shade.queue_free()
		cb.call())
	row.add_child(yes)
	v.add_child(row)
	p.reset_size()
	p.position = (get_viewport_rect().size - p.size) / 2.0


var menu: Control


## The title menu (at launch) or the pause menu (Esc / the cog).
func open_menu(p_pause: bool) -> void:
	if menu and is_instance_valid(menu) and not menu.is_queued_for_deletion():
		menu.queue_free()
		if p_pause:
			return   # Esc again closes it
	# remember what the ground looks like before the menu covers it (save thumbnails)
	m.thumb_img = get_viewport().get_texture().get_image()
	menu = Menu.new(self, p_pause)
	add_child(menu)


## The new-game screen: set up the club (names, colours, badge, surroundings,
## sky) with the world updating live behind, then kick off.
func open_new_game() -> void:
	if new_game_screen and is_instance_valid(new_game_screen):
		new_game_screen.queue_free()
	for k in windows.keys():
		if is_instance_valid(windows[k]):
			windows[k].queue_free()
	windows.clear()
	var shade := Control.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	new_game_screen = shade
	var p := PanelContainer.new()
	p.position = Vector2(24, 24)
	shade.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	v.add_child(_label("NEW CLUB", 22, C_ACCENT))
	v.add_child(_label("Who are you? Everything here can be changed later from the Club button.", 13, C_MUTED))
	v.add_child(ClubSetup.new(self, true))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	var go := Button.new()
	go.text = "  KICK OFF  ▶"
	go.custom_minimum_size = Vector2(200, 46)
	go.add_theme_font_size_override("font_size", 18)
	go.add_theme_stylebox_override("normal", _box(Color(C_ACCENT, 0.85), 10, C_ACCENT, 1, 8))
	go.add_theme_stylebox_override("hover", _box(C_ACCENT, 10, Color.WHITE, 1, 8))
	go.add_theme_color_override("font_color", Color(0.08, 0.08, 0.1))
	go.add_theme_color_override("font_hover_color", Color(0.08, 0.08, 0.1))
	go.pressed.connect(func():
		shade.queue_free()
		new_game_screen = null
		m._kick_off())
	row.add_child(go)
	v.add_child(row)
	p.reset_size()
	var vp := get_viewport_rect().size
	p.position.y = maxf(12.0, (vp.y - p.size.y) / 2.0)


# --- refresh -------------------------------------------------------------------------

func refresh() -> void:
	var g: Season = m.game
	var c := g.club
	crest.club = c
	crest.refresh()
	club_label.text = c.club_name
	stat["ground"].text = c.ground_name(m.config)
	stat["cash"].text = Season.money(m.budget_left())
	stat["cash"].add_theme_color_override("font_color", C_BAD if m.budget_left() < 0 else C_TEXT)
	stat["fans"].text = _n(c.fanbase)
	stat["cap"].text = _n(g.layout.capacity_total(m.config))
	mood_bar.value = c.mood
	mood_icon.set_id("mood_good" if c.mood >= 60 else ("mood_ok" if c.mood >= 35 else "mood_bad"))
	var div: Dictionary = m.config.division(c.division)
	var pts := g.summary().points
	var pos := g.position()
	var nteams := g.league.teams.size()
	stat["league"].text = "%s · %s · %d pts" % [div["name"], LeagueWindow._ord(pos), pts]
	var objs: Array = g.board_objectives()
	var met := 0
	var lines := PackedStringArray()
	for o in objs:
		var ok: bool = g.objective_met(o)
		if ok:
			met += 1
		lines.append("%s %s  (%s bonus)" % ["✓" if ok else "○", String(o["text"]), Season.money(float(o["reward"]))])
	(stat["board"] as Button).text = "★ %d/%d" % [met, objs.size()]
	var ntips := Advice.all_tips(g, m.config, m.real_cash(), m.last_home_report()).size()
	(stat["advisor"] as Button).text = "Tips · %d" % ntips if ntips > 0 else "Tips"
	(stat["advisor"] as Button).add_theme_color_override("font_color", C_ACCENT if ntips > 0 else C_MUTED)
	(stat["board"] as Button).tooltip_text = "Board targets met this season. The board wants:\n" + "\n".join(lines)
	league_bar.max_value = nteams - 1
	league_bar.value = nteams - pos
	stat["league_box"].tooltip_text = "League position: %s of %d.%s%s Click for the table." % [LeagueWindow._ord(pos), nteams,
		(" Top %d go up." % g.promoted_places()) if g.promoted_places() > 0 else "", (" Bottom %d go down." % g.relegated_places()) if g.relegated_places() > 0 else ""]
	var fx := g.next_fixture()
	stat["season"].text = "S%d" % g.season_number
	(stat["season"] as Control).tooltip_text = "Season %d" % g.season_number
	for t in play_tags.get_children():
		t.free()
	if g.is_over():
		stat["next_label"].text = "SEASON OVER · finished %s" % LeagueWindow._ord(pos)
		play_sub.text = "Start season %d" % (g.season_number + 1)
		play_btn.text = "NEXT SEASON ▶"
		play_btn.tooltip_text = "Start the next season"
		sim_btn.text = "Season report"
		sim_btn.tooltip_text = "The full report on the season just finished"
	else:
		if fx.is_league():
			stat["next_label"].text = "MATCHDAY %d OF %d · %s" % [fx.round + 1, g.league_fixtures().size(), "HOME" if fx.home else "AWAY"]
		else:
			stat["next_label"].text = "%s · %s · %s" % [fx.comp_name.to_upper(), fx.stage.to_upper(), "NEUTRAL" if fx.neutral else ("HOME" if fx.home else "AWAY")]
		play_sub.text = ("vs " if fx.home or fx.neutral else "at ") + fx.opponent
		play_btn.text = "PLAY MATCH ▶"
		play_btn.tooltip_text = "Play matchday %d: your game and the rest of the league" % g.next_match_number()
		sim_btn.text = "Sim rest of season ⏩"
		sim_btn.tooltip_text = "Play every match left this season at once, without watching them"
		for tag in [["big", fx.big, "Big match: bigger crowd"], ["night", fx.evening, "Evening kick-off"], ["rain", fx.weather == "rain", "Rain forecast: covered stands help"], ["snow", fx.weather == "snow", "Snow forecast: covered stands help"]]:
			if tag[1]:
				var ic := Icon.new(tag[0])
				ic.custom_minimum_size = Vector2(18, 18)
				ic.tooltip_text = tag[2]
				ic.mouse_filter = Control.MOUSE_FILTER_PASS
				play_tags.add_child(ic)
	# tiles: price, lock, selected
	for id in tiles:
		var t: Control = tiles[id]
		if not is_instance_valid(t):
			continue
		var price: Label = t.get_meta("price")
		var open := _tile_enabled(id)
		t.modulate = Color(1, 1, 1, 1.0 if open else 0.45)
		var held: bool = m.tool == id or (id == "stand" and m.tool in SEATINGS)
		var sb := _box(Color(C_ACCENT, 0.22) if held else Color(1, 1, 1, 0.05), 10, C_ACCENT if held else Color(1, 1, 1, 0.06), 2 if held else 1, 6)
		t.add_theme_stylebox_override("panel", sb)
		if id == "stand":
			var st0: StandType = m.config.stand_type(stand_seating)
			price.text = "%s / tile" % _short_money(st0.capacity_per_tile * st0.build_cost_per_place)
			price.add_theme_color_override("font_color", C_ACCENT)
			t.tooltip_text = "A stand: drag out beside the pitch or into a corner. New stands get %s seating; change any tier's seating on its card." % st0.display_name.to_lower()
		elif id == "pitch":
			price.text = "Move" if g.layout.pitch_placed else _short_money(m.config.num("plot/pitch_cost"))
			price.add_theme_color_override("font_color", C_ACCENT)
			t.tooltip_text = "Move the pitch. Stands move with it; any that wouldn't fit show in red and you're asked first."
		elif m.config.site_items.has(id):
			var si: Dictionary = m.config.site_items[id]
			price.text = "%s / tile" % _short_money(float(si["cost"]))
			price.add_theme_color_override("font_color", C_ACCENT)
			var how := "Drag to draw a line (hold Shift for an area)." if si["group"] != "green" else "Click, or drag to plant a row."
			t.tooltip_text = "%s. %s\n%s Bulldoze to remove." % [si["name"], si.get("tip", "Makes the ground look loved"), how]
		elif id.begins_with("land_"):
			var cost: float = g.land_cost(id.substr(5))
			price.text = "sold out" if cost < 0 else _short_money(cost)
			t.tooltip_text = "Buy a strip of land on this side for %s" % Season.money(cost) if cost >= 0 else "No more land for sale here"
		elif not g.is_unlocked(id):
			price.text = "🔒 %s fans" % _n(m.config.unlock_fans(id))
			price.add_theme_color_override("font_color", C_MUTED)
			t.tooltip_text = "%s unlocks at %s fans" % [_item_name(id), _n(m.config.unlock_fans(id))]
		elif m.config.stand_types.has(id):
			var st: StandType = m.config.stand_type(id)
			price.text = "%s / tile" % _short_money(st.capacity_per_tile * st.build_cost_per_place)
			price.add_theme_color_override("font_color", C_ACCENT)
			t.tooltip_text = "%s: %d places per tile, noise %.1f, tickets ~%s.\nDrag beside the pitch or into a corner. Next to a %s stand, it extends it." % [
				st.display_name, st.capacity_per_tile, st.noise, Season.money(st.reference_price), st.display_name.to_lower()]
		elif m.config.facility_types.has(id):
			var ft: FacilityType = m.config.facility_type(id)
			price.text = _short_money(ft.build_cost)
			price.add_theme_color_override("font_color", C_ACCENT)
			t.tooltip_text = m._facility_blurb(ft)
		# what the item does goes behind its ⓘ, not in a hover tooltip
		t.set_meta("info", t.tooltip_text)
		t.tooltip_text = ""
	refresh_levels(m._max_tiers(), m.level, m.layer == "concourse")
	# build mode: money, fans, seats, mood. Matchday: the league and the board too
	var md := mode == "match"
	for k in ["league_box", "board", "season"]:
		(stat[k] as Control).visible = md
	(stat["league_btn"] as Control).visible = not md   # in Matchday the league position itself opens the table
	_fit_top_bar.call_deferred()
	stat["cash"].text = Season.money(m.budget_left())
	play_panel.visible = md
	_guide_update()
	refresh_card()
	refresh_result()
	refresh_plan()
	_place_corner.call_deferred()
	_place_dock.call_deferred()
	_place_tools.call_deferred()


## True if a screen position is over any HUD panel (so clicks there don't build).
func _over_ui(pos: Vector2) -> bool:
	# whatever control is really under the mouse (panels, dialogs, menus, sliders)
	var hc := get_viewport().gui_get_hovered_control()
	if hc and hc.is_visible_in_tree() and hc.get_global_rect().has_point(pos):
		return true
	for p in [top_bar, side, tools, plan_bar, play_panel, result_card, md_panel] + windows.values():
		if p and is_instance_valid(p) and p.visible and p.get_global_rect().has_point(pos):
			return true
	return false


static func _n(v: float) -> String:
	return Season.number(v)


static func _short_money(v: float) -> String:
	var a := absf(v)
	var s := ""
	if a >= 1e6:
		s = Season.currency + "%.1fM" % (a / 1e6)
	elif a >= 1e3:
		s = Season.currency + "%dk" % roundi(a / 1e3)
	else:
		s = Season.currency + "%d" % roundi(a)
	return ("-" if v < 0 else "") + s
