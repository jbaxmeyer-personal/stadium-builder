extends VBoxContainer
## The league: the table, every result round by round, your fixtures, and the
## squad budget (what you spend on players each match, which sets how strong
## your team is next to the rest of the division).

const C_TEXT := Color(0.93, 0.94, 0.96)
const C_MUTED := Color(0.62, 0.66, 0.72)
const C_ACCENT := Color(1.0, 0.78, 0.25)
const C_GOOD := Color(0.45, 0.88, 0.5)
const C_BAD := Color(1.0, 0.5, 0.42)
const C_ROW := Color(1, 1, 1, 0.035)
const C_US := Color(1.0, 0.78, 0.25, 0.16)
const C_UP := Color(0.45, 0.88, 0.5, 0.10)
const C_DOWN := Color(1.0, 0.5, 0.42, 0.12)

var m: Node
var tab := "table"
var _body: VBoxContainer
var _tabs := {}


func _init(p_main: Node, p_tab := "table") -> void:
	m = p_main
	tab = p_tab
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	if tab == "meeting":
		# between seasons: the board sets the year's squad budget and targets
		var g: Season = m.game
		add_child(_lbl("Season %d in the %s. The board sets the players' budget from the club's money; you can nudge it. It stays fixed all season." % [g.season_number, m.config.division(g.club.division)["name"]], 13, C_TEXT))
		add_child(_squad_box())
		add_child(_board_box())
		var spb := VBoxContainer.new()
		m.ui.sponsors_section(spb, func():
			m.ui._toggle_window("board")
			m.ui._toggle_window("board"))
		add_child(spb)
		var go := Button.new()
		go.text = "  Agreed: start the season  "
		go.custom_minimum_size = Vector2(0, 36)
		go.pressed.connect(func(): m.ui._toggle_window("board"))
		add_child(go)
		return
	add_child(_squad_box())
	add_child(_board_box())
	var row := HBoxContainer.new()
	for t in [["table", "Table"], ["results", "Results"], ["fixtures", "Your fixtures"]]:
		var b := Button.new()
		b.text = t[1]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(120, 30)
		var id: String = t[0]
		b.pressed.connect(func(): _show(id))
		row.add_child(b)
		_tabs[id] = b
	add_child(row)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(720, 400)
	add_child(scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 4)
	scroll.add_child(_body)
	_show(tab)


func _show(id: String) -> void:
	tab = id
	for k in _tabs:
		(_tabs[k] as Button).button_pressed = k == id
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match id:
		"table": _table()
		"results": _results()
		"fixtures": _fixtures()


# --- squad budget --------------------------------------------------------------------

func _squad_box() -> Control:
	var g: Season = m.game
	var box := VBoxContainer.new()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(_lbl("SQUAD BUDGET", 11, C_MUTED))
	var wage: float = g.club.wage(m.config)
	var meeting := tab == "meeting" and g.budget_open()
	var amount := _lbl("%s per match" % Season.money(wage), 16, C_ACCENT)
	h.add_child(amount)
	if not meeting:
		h.add_child(_lbl("· set by the board for the season", 11, C_MUTED))
	var strength := _lbl("", 14, C_TEXT)
	h.add_child(strength)
	box.add_child(h)
	_strength(strength, wage)
	var norm: float = g.division_wage(g.club.division)
	if meeting:
		var b: Dictionary = g.board_budget()
		var sl := HSlider.new()
		sl.min_value = float(b["low"])
		sl.max_value = float(b["high"])
		sl.step = m.config.num("board/wage_step")
		sl.value = clampf(wage, sl.min_value, sl.max_value)
		sl.custom_minimum_size = Vector2(420, 24)
		sl.value_changed.connect(func(v: float):
			amount.text = "%s per match" % Season.money(v)
			_strength(strength, v)
			g.set_squad_budget(v))
		sl.drag_ended.connect(func(_changed: bool): m._refresh())
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 8)
		sr.add_child(_lbl(Season.money(float(b["low"])), 11, C_MUTED))
		sr.add_child(sl)
		sr.add_child(_lbl(Season.money(float(b["high"])), 11, C_MUTED))
		var reset := Button.new()
		reset.text = "Board's figure"
		reset.pressed.connect(func(): sl.value = float(b["suggested"]); m._report_err(g.set_squad_budget(sl.value)); m._refresh())
		sr.add_child(reset)
		box.add_child(sr)
		var why := ""
		if g.history.is_empty():
			why = "No accounts yet. The board wants an average home crowd of %s this season and budgets from what that would bring in: about %s a match, less %s of running costs." % [
				Season.number(g.first_crowd_target()), Season.money(float(b["income"])), Season.money(float(b["costs"]))]
		else:
			why = "What the club can sustain: about %s a match coming in, less %s of running costs (for this division)%s. You can go up to %d%% either way." % [
				Season.money(float(b["income"])), Season.money(float(b["costs"])),
				", plus a little from your savings" if m.real_cash() > m.config.num("board/wage_reserve") else "",
				roundi(m.config.num("board/wage_range") * 100.0)]
		box.add_child(_wrap(why + " Wages are paid every match, home and away. More spend means a stronger team, but luck still plays a part.", 11, C_MUTED))
	else:
		box.add_child(_wrap("Wages are paid every match, home and away. A typical %s side spends %s. Overheads are %s a match, plus stewards for every fan at home." % [
			m.config.division(g.club.division)["name"], Season.money(norm), Season.money(float(m.config.division(g.club.division).get("overheads_per_match", 0.0)))], 11, C_MUTED))
	if g.club.administration:
		box.add_child(_lbl("⚠ IN ADMINISTRATION: %d points deducted, wages capped at %s a match until the club is back in the black." % [
			m.config.integer("economy/administration_points"), Season.money(g.wage_cap())], 12, C_BAD))
	elif m.real_cash() < 0.0:
		var limit: float = m.config.num("economy/administration_debt_wages") * norm
		box.add_child(_lbl("⚠ In debt: interest is charged every match. Below -%s at the end of a season the club goes into administration." % Season.money(limit).substr(1), 12, C_BAD))
	return box


## A rough read on the squad, not a ranking: five bands whose edges shift a
## little each season, so you have to judge it.
func _strength(l: Label, wage: float) -> void:
	var g: Season = m.game
	var rank: int = g.league.strength_rank(League.rating_for_wage(maxf(wage, float(m.config.division(g.club.division)["squad_wage"]) * m.config.num("league/talent_floor"))) + g.club.season_luck)
	var n: int = g.league.teams.size()
	var fuzz := (absi(hash([g.seed, g.season_number, "strength"])) % 5) - 2
	var f := clampf(float(rank - 1 + fuzz) / float(maxi(1, n - 1)), 0.0, 1.0)
	var bands := [["Strong", C_GOOD], ["Above average", C_GOOD], ["Average", C_TEXT], ["Below average", C_BAD], ["Well below average", C_BAD]]
	var bd: Array = bands[mini(4, int(f * 5.0))]
	l.text = "   Squad: %s" % bd[0]
	l.add_theme_color_override("font_color", bd[1])


func _wrap(t: String, size: int, c: Color) -> Label:
	var l := _lbl(t, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	return l


## The board's targets for this season, ticked off as they're met, and what
## the ground needs before the club can go up.
func _board_box() -> Control:
	var g: Season = m.game
	var box := VBoxContainer.new()
	box.add_child(_lbl("THE BOARD WANTS", 11, C_MUTED))
	for o in g.board_objectives():
		var ok: bool = g.objective_met(o)
		box.add_child(_lbl("%s  %s  ·  %s bonus" % ["✓" if ok else "○", String(o["text"]), Season.money(float(o["reward"]))], 13, C_GOOD if ok else C_TEXT))
	var up: Array[Dictionary] = g.grading(g.club.division + 1)
	if not up.is_empty():
		box.add_child(_lbl("TO GO UP, THE %s NEEDS" % String(m.config.division(g.club.division + 1)["name"]).to_upper(), 11, C_MUTED))
		var parts := PackedStringArray()
		for it in up:
			parts.append("%s %s" % ["✓" if bool(it["met"]) else "✗", String(it["text"])])
		box.add_child(_wrap("  ·  ".join(parts), 12, C_GOOD if g.grading_ok(g.club.division + 1) else C_ACCENT))
	return box


# --- tables --------------------------------------------------------------------------

func _table() -> void:
	var g: Season = m.game
	var t := g.league.table()
	var up: int = g.promoted_places()
	var down: int = g.relegated_places()
	_body.add_child(_row(["#", "CLUB", "P", "W", "D", "L", "GF", "GA", "GD", "PTS", "FORM"], true, Color(0, 0, 0, 0)))
	for i in t.size():
		var r: Dictionary = t[i]
		var form := ""
		for f in (r["form"] as Array).slice(-5):
			form += f
		var bg := C_US if r["team"] == 0 else (C_UP if i < up else (C_DOWN if i >= t.size() - down else (C_ROW if i % 2 == 0 else Color(0, 0, 0, 0))))
		var gd: int = r["gf"] - r["ga"]
		_body.add_child(_row([str(i + 1), r["name"], str(r["p"]), str(r["w"]), str(r["d"]), str(r["l"]), str(r["gf"]), str(r["ga"]),
			("+" if gd > 0 else "") + str(gd), str(r["pts"]), form], false, bg, r["team"] == 0))
	if up > 0:
		_body.add_child(_lbl("Top %d are promoted to the %s." % [up, m.config.division(g.club.division + 1)["name"]], 11, C_GOOD))
	else:
		_body.add_child(_lbl("Top division: win the league!", 11, C_ACCENT))
	if down > 0:
		_body.add_child(_lbl("Bottom %d are relegated to the %s." % [down, m.config.division(g.club.division - 1)["name"]], 11, C_BAD))


func _results() -> void:
	var g: Season = m.game
	var lg: League = g.league
	if lg.played() == 0:
		_body.add_child(_lbl("No games played yet this season.", 13, C_MUTED))
		return
	for ri in range(lg.results.size() - 1, -1, -1):
		var games: Array = lg.results[ri]
		if games.is_empty():
			continue
		_body.add_child(_lbl("MATCHDAY %d" % (ri + 1), 11, C_MUTED))
		for gm in games:
			var ours: bool = gm[0] == 0 or gm[1] == 0
			var line := "%s  %d – %d  %s" % [lg.teams[gm[0]]["name"], gm[2], gm[3], lg.teams[gm[1]]["name"]]
			var l := _lbl(line, 13, C_ACCENT if ours else C_TEXT)
			_body.add_child(l)


func _fixtures() -> void:
	var g: Season = m.game
	for i in g.fixtures.size():
		var fx: Fixture = g.fixtures[i]
		var where := "NEUTRAL" if fx.neutral else ("HOME" if fx.home else "away")
		var txt := "%2d.  %s  vs %s" % [fx.round + 1, where, fx.opponent]
		if not fx.is_league():
			txt = "  ★  %s %s · %s vs %s" % [fx.comp_name, fx.stage, where, fx.opponent]
		var col := C_TEXT
		if i < g.reports.size():
			var r: MatchdayReport = g.reports[i]
			txt += "   %d – %d  %s%s" % [r.home_goals, r.away_goals, r.result, "" if r.penalties == "" else " (pens %s)" % r.penalties]
			col = { "W": C_GOOD, "D": C_TEXT, "L": C_BAD }[r.result]
		elif i == g.reports.size():
			txt += "   ← next"
			col = C_ACCENT
		else:
			col = C_MUTED
		if fx.big:
			txt += "   (big match)"
		_body.add_child(_lbl(txt, 13, col))


func _row(cells: Array, head: bool, bg: Color, bold := false) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	p.add_child(h)
	var widths := [30, 220, 34, 34, 34, 34, 40, 40, 44, 46, 80]
	for i in cells.size():
		var l := _lbl(str(cells[i]), 10 if head else 13, C_MUTED if head else (C_ACCENT if bold else C_TEXT))
		l.custom_minimum_size.x = widths[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 1 or i == 10 else HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(l)
	return p


func _lbl(text: String, size := 13, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


static func _ord(n: int) -> String:
	var suf := "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, suf]
