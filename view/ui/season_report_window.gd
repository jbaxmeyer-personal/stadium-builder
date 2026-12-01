class_name SeasonReportWindow
extends VBoxContainer
## The end-of-season report: how the team did, the crowds, the money, the fans
## and what they wanted, the board's verdict and what to build next. Shows the
## season being played (or just finished); once a new season has started with no
## match yet, the last finished season from its summary.

const C_TEXT := Color(0.93, 0.94, 0.96)
const C_MUTED := Color(0.62, 0.66, 0.72)
const C_ACCENT := Color(1.0, 0.78, 0.25)
const C_GOOD := Color(0.45, 0.88, 0.5)
const C_BAD := Color(1.0, 0.5, 0.42)
const C_US := Color(1.0, 0.78, 0.25, 0.16)
const C_UP := Color(0.45, 0.88, 0.5, 0.10)
const C_DOWN := Color(1.0, 0.5, 0.42, 0.12)
const W := 680.0

const LeagueWindow := preload("res://view/ui/league_window.gd")
const HistoryWindow := preload("res://view/ui/history_window.gd")

var m: Node


func _init(p_main: Node) -> void:
	m = p_main
	add_theme_constant_override("separation", 8)
	custom_minimum_size = Vector2(W, 0)


func _ready() -> void:
	var g: Season = m.game
	var cfg: SimConfig = m.config
	var live := not g.reports.is_empty()
	if not live and g.history.is_empty():
		add_child(_lbl("No season played yet.", 13, C_MUTED))
		return
	var sr: SeasonReport = g.summary() if live else g.history[-1]
	var reps: Array[MatchdayReport] = g.reports if live else []
	var over := g.is_over() or not live
	# --- headline -----------------------------------------------------------------
	var pos := g.position() if live else sr.position
	add_child(_lbl("SEASON %d · %s%s" % [sr.season_number, sr.division_name.to_upper(), "" if over else " · SO FAR"], 12, C_MUTED))
	add_child(_lbl("%s %s of %d  ·  %d pts" % ["Finished" if over else "Lying", LeagueWindow._ord(pos), maxi(sr.teams, 20), sr.points], 22, C_TEXT))
	add_child(_lbl("Won %d  Drawn %d  Lost %d   ·   Goals %d–%d" % [sr.wins, sr.draws, sr.losses, sr.goals_for, sr.goals_against], 13, C_MUTED))
	var verdict := ""
	var vcol := C_TEXT
	if live and over:
		if g.promotion_earned():
			verdict = "★ PROMOTED to the %s!" % cfg.division(g.club.division + 1)["name"]
			vcol = C_ACCENT
		elif g.relegated():
			verdict = "Relegated to the %s." % cfg.division(g.club.division - 1)["name"]
			vcol = C_BAD
	elif not live:
		verdict = "★ Promoted" if sr.promoted else ("Relegated" if sr.relegated else "")
		vcol = C_ACCENT if sr.promoted else C_BAD
	if verdict != "":
		add_child(_lbl(verdict, 16, vcol))
	if not sr.cup_runs.is_empty():
		var cups := PackedStringArray()
		for c in sr.cup_runs:
			cups.append("%s: %s" % [c, sr.cup_runs[c]])
		add_child(_lbl("Cups: " + ", ".join(cups), 12, C_MUTED))
	# --- the board ----------------------------------------------------------------
	_head("THE BOARD'S VERDICT")
	if live:
		for o in g.board_objectives():
			var ok: bool = g.objective_met(o)
			add_child(_lbl("%s %s  ·  %s" % ["✓" if ok else "✗", String(o["text"]), ("+" + Season.money(float(o["reward"]))) if ok else "no bonus"], 13, C_GOOD if ok else C_BAD))
	else:
		add_child(_lbl("Targets met: %s  ·  bonus %s" % [", ".join(PackedStringArray(sr.board_met)) if not sr.board_met.is_empty() else "none", Season.money(sr.board_bonus)], 13, C_TEXT))
	# --- results ------------------------------------------------------------------
	if not reps.is_empty():
		_head("RESULTS")
		var strip := HFlowContainer.new()
		strip.add_theme_constant_override("h_separation", 2)
		strip.add_theme_constant_override("v_separation", 2)
		for r in reps:
			var c := ColorRect.new()
			c.color = { "W": C_GOOD, "D": Color(0.7, 0.72, 0.76), "L": C_BAD }.get(r.result, C_MUTED)
			c.custom_minimum_size = Vector2(14, 14)
			c.tooltip_text = "%s %s %d–%d %s" % ["H" if r.home else "A", r.opponent, r.home_goals, r.away_goals, r.comp_name if r.competition != "league" else ""]
			strip.add_child(c)
		strip.custom_minimum_size = Vector2(W, 0)
		add_child(strip)
		var pts: Array[float] = []
		var total := 0.0
		for r in reps:
			if r.competition != "league":
				continue
			total += { "W": 3.0, "D": 1.0 }.get(r.result, 0.0)
			pts.append(total)
		add_child(_lbl("Points through the season", 11, C_MUTED))
		add_child(Chart.new(pts, [], Color(1.0, 0.78, 0.25), true, W, 80.0))
	_table(g, live)
	# --- crowds ------------------------------------------------------------------
	_head("CROWDS")
	add_child(_lbl("Average %s  ·  best %s  ·  %d%% full  ·  atmosphere %d" % [_n(sr.attendance_avg), _n(sr.best_attendance), roundi(sr.fill_avg * 100.0), roundi(sr.atmosphere_avg)], 13, C_TEXT))
	var att: Array[float] = []
	var cap: Array[float] = []
	for r in reps:
		if r.home:
			att.append(float(r.attendance))
			cap.append(float(r.capacity))
	if not att.is_empty():
		add_child(_lbl("Each home crowd (bars) against the ground's capacity (line)", 11, C_MUTED))
		add_child(Chart.new(att, cap, Color(0.45, 0.7, 1.0), false, W, 90.0))
	# --- money -------------------------------------------------------------------
	_head("MONEY")
	var prof := sr.profit()
	add_child(_lbl("Cash %s → %s  ·  season %s %s" % [Season.money(sr.cash_start), Season.money(sr.cash_end), "profit" if prof >= 0.0 else "loss", Season.money(absf(prof))], 14, C_GOOD if prof >= 0.0 else C_BAD))
	if not reps.is_empty():
		var nets: Array[float] = []
		for r in reps:
			nets.append(r.net)
		add_child(_lbl("Profit or loss each match (home games earn far more)", 11, C_MUTED))
		add_child(Chart.new(nets, [], C_GOOD, false, W, 80.0))
	var money := GridContainer.new()
	money.columns = 4
	money.add_theme_constant_override("h_separation", 18)
	var inc := _ledger(sr.revenue, HistoryWindow.INCOME)
	var out := _ledger(sr.costs, HistoryWindow.COSTS)
	for i in maxi(inc.size(), out.size()):
		for side in [inc, out]:
			var a: Array = side
			if i < a.size():
				money.add_child(_lbl(String(a[i][0]), 12, C_MUTED))
				money.add_child(_lbl(Season.money(float(a[i][1])), 12, C_TEXT))
			else:
				money.add_child(Control.new())
				money.add_child(Control.new())
	money.add_child(_lbl("Income", 12, C_GOOD))
	money.add_child(_lbl(Season.money(float(sr.revenue.get("total", 0.0))), 12, C_GOOD))
	money.add_child(_lbl("Running costs", 12, C_BAD))
	money.add_child(_lbl(Season.money(float(sr.costs.get("total", 0.0))), 12, C_BAD))
	add_child(money)
	add_child(_lbl("Building %s  ·  land %s  ·  refunds %s  ·  milestones %s  ·  events %s" % [Season.money(sr.build_spend), Season.money(sr.land_spend),
		Season.money(sr.demolish_refunds), Season.money(sr.milestone_rewards), Season.money(sr.event_income)], 11, C_MUTED))
	# --- fans ---------------------------------------------------------------------
	_head("THE FANS")
	add_child(_lbl("Supporters %s → %s (%+d%%)  ·  mood %d → %d" % [_n(sr.fanbase_start), _n(sr.fanbase_end),
		roundi(100.0 * (sr.fanbase_end - sr.fanbase_start) / maxf(1.0, sr.fanbase_start)), roundi(sr.mood_start), roundi(sr.mood_end)], 13, C_TEXT))
	# --- what they wanted, over the season -------------------------------------
	if not att.is_empty():
		_head("WHAT THE FANS WANTED (ALL HOME GAMES)")
		var sums := {}
		var order: Array[String] = []
		for r in reps:
			for n in Advice.needs(r):
				var id := String(n["id"])
				if not sums.has(id):
					sums[id] = { "name": n["name"], "wanted": 0, "met": 0, "queue": 0, "none": 0 }
					order.append(id)
				for k in ["wanted", "met", "queue", "none"]:
					sums[id][k] = int(sums[id][k]) + int(n[k])
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 10)
		for id in order:
			var n: Dictionary = sums[id]
			var wanted := int(n["wanted"])
			var pct := 100.0 * float(n["met"]) / maxf(1.0, float(wanted))
			grid.add_child(_lbl(String(n["name"]), 12, C_TEXT))
			grid.add_child(NeedBar.new(int(n["met"]), int(n["queue"]), int(n["none"]), 260.0))
			grid.add_child(_lbl("%s of %s got it (%d%%)" % [_n(float(n["met"])), _n(float(wanted)), roundi(pct)], 11, C_GOOD if pct >= 97.0 else (C_ACCENT if pct >= 80.0 else C_BAD)))
		add_child(grid)
	# --- next ----------------------------------------------------------------------
	var tips: Array[Dictionary] = Advice.all_tips(g, cfg, m.real_cash(), m.last_home_report())
	if not tips.is_empty():
		_head("FOR NEXT SEASON")
		for t in tips.slice(0, 5):
			add_child(_wrap("→ " + String(t["text"]), 12, C_ACCENT))


func _table(g: Season, live: bool) -> void:
	if not live:
		return
	_head("FINAL TABLE" if g.is_over() else "TABLE")
	var t := g.league.table()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	var half := ceili(t.size() / 2.0)
	var down := g.league.teams.size() - g.relegated_places()
	for i in half:
		for j in [i, i + half]:
			if j >= t.size():
				grid.add_child(Control.new())
				continue
			var row: Dictionary = t[j]
			var p := PanelContainer.new()
			var sb := StyleBoxFlat.new()
			sb.bg_color = C_US if int(row["team"]) == 0 else (C_UP if j < g.promoted_places() else (C_DOWN if j >= down else Color(1, 1, 1, 0.03)))
			sb.content_margin_left = 6
			sb.content_margin_right = 6
			p.add_theme_stylebox_override("panel", sb)
			var h := HBoxContainer.new()
			var nm := _lbl("%d. %s" % [j + 1, row["name"]], 12, C_ACCENT if int(row["team"]) == 0 else C_TEXT)
			nm.custom_minimum_size = Vector2(230, 0)
			nm.clip_text = true
			h.add_child(nm)
			h.add_child(_lbl("%d pts" % int(row["pts"]), 12, C_TEXT))
			p.add_child(h)
			grid.add_child(p)
	add_child(grid)


func _ledger(d: Dictionary, keys: Array) -> Array:
	var out := []
	for k in keys:
		var v := float(d.get(k[0], 0.0))
		if absf(v) >= 1.0:
			out.append([k[1], v])
	return out


func _head(t: String) -> void:
	add_child(HSeparator.new())
	add_child(_lbl(t, 12, C_MUTED))


func _lbl(text: String, size := 13, col := C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _wrap(t: String, size: int, c: Color) -> Label:
	var l := _lbl(t, size, c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(W, 0)
	return l


static func _n(v: float) -> String:
	return Advice._n(roundi(v))


## A tiny chart: bars (or a line) for the values, an optional dashed reference
## line (e.g. capacity). Negative bars go down in red.
class Chart extends Control:
	var vals: Array[float]
	var ref: Array[float]
	var col: Color
	var as_line: bool

	func _init(p_vals: Array[float], p_ref: Array[float], p_col: Color, p_line: bool, w: float, h: float) -> void:
		vals = p_vals
		ref = p_ref
		col = p_col
		as_line = p_line
		custom_minimum_size = Vector2(w, h)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.04))
		if vals.is_empty():
			return
		var hi := 0.0
		var lo := 0.0
		for v in vals:
			hi = maxf(hi, v)
			lo = minf(lo, v)
		for v in ref:
			hi = maxf(hi, v)
		if hi - lo <= 0.0:
			return
		var base := size.y * hi / (hi - lo)
		var n := vals.size()
		var bw := size.x / n
		var y_of := func(v: float) -> float: return base - v / (hi - lo) * size.y
		if as_line:
			var pts := PackedVector2Array()
			for i in n:
				pts.append(Vector2((i + 0.5) * bw, float(y_of.call(vals[i]))))
			if pts.size() >= 2:
				draw_polyline(pts, col, 2.0, true)
		else:
			for i in n:
				var y := float(y_of.call(vals[i]))
				var c := col if vals[i] >= 0.0 else Color(1.0, 0.5, 0.42)
				draw_rect(Rect2(i * bw + 1.0, minf(y, base), maxf(1.0, bw - 2.0), absf(base - y)), c)
		if lo < 0.0:
			draw_line(Vector2(0, base), Vector2(size.x, base), Color(1, 1, 1, 0.3), 1.0)
		if not ref.is_empty():
			var rp := PackedVector2Array()
			for i in ref.size():
				rp.append(Vector2((i + 0.5) * bw, float(y_of.call(ref[i]))))
			if rp.size() >= 2:
				draw_polyline(rp, Color(1, 1, 1, 0.7), 1.5)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(4, 12), Season.money(hi).trim_prefix("£") if not as_line else str(roundi(hi)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.5))
