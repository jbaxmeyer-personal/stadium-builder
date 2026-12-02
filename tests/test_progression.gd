extends GutTest
## Milestones and unlocks, executive boxes, buildings around the ground, naming rights.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	var l := Layout.create(config, "p")
	l.stands.append(Stand.make("N", "seated", 0, 30, 4))
	var s := Season.create(config, l, 1)
	s.club.cash = 1e8
	return s


func test_basics_are_open_from_the_start() -> void:
	var s := _season()
	for id in ["kiosk", "bar", "restroom", "merch", "car_park", "bus_stop", "first_aid", "fan_zone"]:
		assert_true(s.is_unlocked(id), id)
	for id in ["video_board", "tier2", "subway", "hotel", "exec_boxes"]:
		assert_false(s.is_unlocked(id), id)


func test_locked_items_say_when_they_unlock() -> void:
	var s := _season()
	var err := s.build_facility(Facility.make("video_board", Vector2i(20, 8)))
	assert_string_contains(err, "8,000 fans")
	assert_string_contains(s.set_tiers(0, 2), "12,000 fans")


func test_milestones_unlock_and_pay_out_once() -> void:
	var s := _season()
	var cash := s.club.cash
	s.club.peak_fanbase = 8500.0
	var got := s.check_milestones()
	assert_eq(got.size(), 2, "5,000 and 8,000")
	assert_almost_eq(s.club.cash, cash + 100000.0 + 150000.0, 0.01)
	assert_true(s.is_unlocked("video_board"))
	assert_eq(s.check_milestones().size(), 0, "paid once")
	assert_eq(s.build_facility(Facility.make("video_board", Vector2i(20, 8))), "")


func test_growing_past_a_milestone_during_play_is_reported() -> void:
	var s := _season()
	s.club.fanbase = 4999.0
	s.club.peak_fanbase = 4999.0
	var hit := false
	for i in 12:
		var r := s.play_next()
		if not r.milestones.is_empty():
			hit = true
			assert_eq(r.milestones[0]["name"], "Local favourites")
	assert_true(hit)


func test_executive_boxes_need_two_tiers_and_earn() -> void:
	var s := _season()
	s.club.peak_fanbase = 1e9
	assert_ne(s.build_facility(Facility.make("exec_boxes", Vector2i(20, 8))), "", "single tier: no")
	assert_eq(s.set_tiers(0, 2), "")
	assert_eq(s.build_facility(Facility.make("exec_boxes", Vector2i(20, 8))), "")
	var r := s.play_next()
	assert_gt(r.revenue["boxes"], 0.0)
	assert_eq(MatchdaySim.box_count(s.layout.stands[0]), 15)


func test_venue_income_and_train_station() -> void:
	var s := _season()
	s.club.peak_fanbase = 1e9
	var cap0 := s.layout.transport_capacity(config)
	assert_eq(s.build_facility(Facility.make("hotel", Vector2i(1, 1))), "")
	assert_eq(s.build_facility(Facility.make("train_station", Vector2i(0, 34))), "", "on the plot edge: straight onto the street")
	assert_eq(s.build_facility(Facility.make("statue", Vector2i(10, 2))), "")
	assert_gt(s.layout.transport_capacity(config), cap0)
	var r := s.play_next()
	assert_almost_eq(r.revenue["venue"], 35000.0, 0.01)
	assert_gt(r.mood_change["care"], 0.0, "the statue cheers fans up")


func test_progress_survives_save_and_load() -> void:
	var s := _season()
	s.club.peak_fanbase = 11000.0
	s.check_milestones()
	s.club.stadium_name = "The Fortress"
	assert_eq(s.sign_naming(0), "")
	var named := s.club.sponsor
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save(), "", true, true)))
	assert_eq(t.club.milestones.size(), 3)
	assert_eq(t.club.sponsor, named)
	assert_eq(t.club.deals.size(), s.club.deals.size(), "the deals come back too")
	assert_eq(t.club.stadium_name, "The Fortress")
	assert_true(t.is_unlocked("video_board"))


func test_promotion_goes_to_the_top_two() -> void:
	var s := _season()
	s.play_all()
	var pos := s.position()
	var expect_up := pos <= s.promoted_places()
	assert_eq(s.promotion_earned(), expect_up)
	s.start_next_season()
	assert_eq(s.club.division, 1 if expect_up else 0)
	assert_eq(s.history[0].promoted, expect_up)
	assert_eq(s.history[0].position, pos)


func test_a_big_squad_budget_wins_the_league_more_often() -> void:
	var tops := { "cheap": 0, "rich": 0 }
	for seed in range(1, 9):
		for kind in tops:
			var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), seed)
			s.club.cash = 1e9
			s.club.squad_budget = 2000.0 if kind == "cheap" else 40000.0   # the strength model, not the board
			s.play_all()
			if s.position() <= 2:
				tops[kind] += 1
	assert_gt(tops["rich"], tops["cheap"])


func test_higher_divisions_pay_tv_money_and_are_tougher() -> void:
	var s := _season()
	s.club.division = 2
	s._make_fixtures()
	var r := s.play_next()
	assert_almost_eq(r.revenue["tv"], float(config.division(2)["tv_per_match"]), 0.01)
	var hi_rating := 0.0
	var lo_rating := 0.0
	for t in s.league.teams.slice(1):
		hi_rating += float(t["rating"])
	var low := _season()
	for t in low.league.teams.slice(1):
		lo_rating += float(t["rating"])
	assert_gt(hi_rating, lo_rating + 5.0, "tougher opponents")


func test_top_division_has_no_promotion() -> void:
	var s := _season()
	s.club.division = config.divisions.size() - 1
	s._make_fixtures()
	s.play_all()
	assert_false(s.promotion_earned())


func test_league_is_a_full_double_round_robin() -> void:
	var s := _season()
	var n := config.integer("league/teams")
	assert_eq(s.league.round_count(), 2 * (n - 1))
	assert_eq(s.league_fixtures().size(), 2 * (n - 1))
	var homes := 0
	var met := {}
	for fx in s.league_fixtures():
		homes += 1 if fx.home else 0
		met[fx.opponent_team] = int(met.get(fx.opponent_team, 0)) + 1
	assert_eq(homes, n - 1, "half the games at home")
	assert_eq(met.size(), n - 1)
	for k in met:
		assert_eq(met[k], 2, "everyone twice")
	s.play_all()
	var t := s.league.table()
	var games := 0
	var pts := 0
	for row in t:
		assert_eq(row["p"], 2 * (n - 1))
		games += row["w"] + row["d"] + row["l"]
		pts += row["pts"]
	assert_eq(t[0]["pts"] >= t[1]["pts"], true)
	assert_eq(s.summary().points, t[s.position() - 1]["pts"], "the summary agrees with the table")


func test_away_games_earn_no_gate_but_cost_wages() -> void:
	var s := _season()
	for fx in s.fixtures:
		var r := s.play_next()
		if not fx.home:
			assert_eq(r.attendance, 0)
			assert_almost_eq(float(r.revenue["tickets"]), 0.0, 0.01)
			assert_gt(float(r.costs["wages"]), 0.0)
			return


func test_rain_and_snow_empty_open_stands_but_not_roofed_ones() -> void:
	var l := Layout.create(config, "w")
	var covered := Stand.make("N", "seated", 0, 30, 4)
	covered.roof = "cantilever"
	var open := Stand.make("S", "seated", 0, 30, 4)
	open.roof = "open"
	l.stands.append(covered)
	l.stands.append(open)
	var c := ClubState.create(config)
	c.fanbase = 50000.0
	var results := {}
	for w in ["clear", "rain", "snow"]:
		var fx := Fixture.make("X")
		fx.weather = w
		results[w] = MatchdaySim.run(config, l, c, fx, 3)
	# (no transport here, so the travel cap trims both stands: allow its rounding)
	assert_almost_eq(int(results["rain"].stands[0]["attendance"]), int(results["clear"].stands[0]["attendance"]), 3, "roof keeps them coming")
	assert_lt(results["rain"].stands[1]["attendance"], results["clear"].stands[1]["attendance"])
	assert_lt(results["snow"].stands[1]["attendance"], results["rain"].stands[1]["attendance"])


func test_snow_only_in_winter() -> void:
	for seed in range(1, 30):
		var s := Season.create(config, Layout.create(config, "w"), seed)
		var lf := s.league_fixtures()
		for i in lf.size():
			if lf[i].weather == "snow":
				var n := lf.size()
				assert_true(i >= n / 3 and i < 2 * n / 3, "snow mid-season (winter)")


func test_bottom_three_go_down() -> void:
	var downs := 0
	for seed in range(1, 6):
		var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), seed)
		s.club.division = 1
		s._make_fixtures()
		s.club.cash = 1e9
		s.set_squad_budget(1000.0)   # a hopeless squad
		s.play_all()
		var pos := s.position()
		assert_eq(s.relegated(), pos > s.league.teams.size() - 3)
		var was := s.club.division
		var down := s.relegated()
		s.start_next_season()
		assert_eq(s.club.division, was - 1 if down else was)
		assert_eq(s.history.back().relegated, down)
		downs += 1 if down else 0
	assert_gt(downs, 0, "a hopeless squad goes down")


func test_no_relegation_from_the_bottom_division() -> void:
	var s := _season()
	s.set_squad_budget(1000.0)
	s.play_all()
	assert_false(s.relegated())


func test_squad_budget_is_set_by_the_board_before_the_season() -> void:
	var s := _season()
	assert_true(s.budget_open(), "open before the first match")
	var b := s.board_budget()
	assert_almost_eq(float(b["suggested"]), (float(b["income"]) - float(b["costs"])) * config.num("board/wage_surplus_share"), 500.0, "no accounts yet: what the crowd target would sustain, less the board's share")
	assert_lt(float(b["suggested"]), float(config.division(0)["squad_wage"]), "a new club starts below a typical side's spend")
	assert_eq(s.club.squad_budget, float(b["suggested"]), "the board's figure to start with")
	assert_ne(s.set_squad_budget(float(b["low"]) - 500.0), "", "not below the board's range")
	assert_ne(s.set_squad_budget(float(b["high"]) + 500.0), "", "not above it")
	assert_eq(s.set_squad_budget(float(b["high"])), "")
	s.play_next()
	assert_false(s.budget_open())
	assert_ne(s.set_squad_budget(float(b["low"])), "", "fixed during the season")
	assert_eq(s.club.squad_budget, float(b["high"]))
	while not s.is_over():
		s.play_next()
	assert_false(s.budget_open(), "closed until the next season starts")
	s.start_next_season()
	assert_true(s.budget_open(), "the board meets before the new season")
	var nb := s.board_budget()
	assert_eq(s.club.squad_budget, float(nb["suggested"]))
	assert_lte(float(nb["high"]), float(nb["suggested"]) * 1.25 + 500.0, "at most about 25% above")
	assert_lte(float(nb["high"]), s.division_wage(s.club.division) * config.num("board/max_vs_typical") + 1.0, "and never far beyond what the division's players cost")


func test_the_board_spends_more_when_the_club_earns_more() -> void:
	var poor := _season()
	var rich := _season()
	poor.club.cash = 0.0
	rich.club.cash = 2e7
	for s in [poor, rich]:
		var ss: Season = s
		ss.play_all()
		ss.start_next_season()
	assert_gt(float(rich.board_budget()["suggested"]), float(poor.board_budget()["suggested"]), "savings fund a bigger squad")


func test_a_stand_can_be_shortened_for_a_refund() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	var st: Stand = s.layout.stands[0]
	var t := config.stand_type(st.type_id)
	var cap := st.capacity(t)
	var cash := s.club.cash
	var was_len := st.length
	assert_eq(s.resize_stand(0, st.offset + 2, st.length - 2, st.depth), "")
	assert_eq(s.layout.stands[0].length, was_len - 2)
	assert_lt(s.layout.stands[0].capacity(t), cap)
	assert_gt(s.club.cash, cash, "a partial refund")


func test_the_forecast_changes_nothing() -> void:
	var s := _season()
	var before := JSON.stringify(s.to_save())
	var f := s.forecast()
	assert_not_null(f)
	assert_true(f.home)
	assert_eq(JSON.stringify(s.to_save()), before)


func test_a_row_is_one_row_of_seats() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	s.club.cash = 1e9
	var st: Stand = s.layout.stands[0]
	var t := config.stand_type(st.type_id)
	var tiles := st.depth
	var cap := st.capacity(t)
	assert_eq(st.rows(), tiles * Stand.ROWS_PER_TILE, "whole tiles hold three rows each")
	assert_eq(s.set_rows(0, st.rows() + 1), "")
	st = s.layout.stands[0]
	assert_eq(st.depth, tiles + 1, "the first extra row takes a new tile of ground")
	assert_eq(st.rows(), tiles * Stand.ROWS_PER_TILE + 1)
	var one_row := st.capacity(t) - cap
	assert_gt(one_row, 0)
	assert_eq(s.set_rows(0, st.rows() + 2), "")
	st = s.layout.stands[0]
	assert_eq(st.depth, tiles + 1, "three rows to a tile")
	assert_almost_eq(float(st.capacity(t) - cap), float(one_row * 3), 3.0, "a full tile of rows holds what a tile always held")
	var back := Stand.from_dict(st.to_dict())
	assert_eq(back.rows(), st.rows(), "rows survive a save")
	assert_eq(s.set_rows(0, 0), "a stand needs at least one row")


func test_each_tier_has_its_own_seating() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	assert_eq(s.set_tiers(0, 2), "")
	var st: Stand = s.layout.stands[0]
	var t0 := config.stand_type(st.type_id)
	var was := st.capacity(t0)
	assert_false(st.mixed())
	var cash := s.club.cash
	assert_eq(s.set_seating(0, 1, "premium"), "")
	st = s.layout.stands[0]
	assert_true(st.mixed())
	assert_eq(st.tier_type(0), "seated")
	assert_eq(st.tier_type(1), "premium")
	assert_lt(st.capacity(config.stand_type(st.type_id)), was, "premium seats take more room")
	assert_lt(s.club.cash, cash, "new seats cost money")
	# tier 1 to terrace leaves tier 2 alone
	assert_eq(s.set_seating(0, 0, "terrace"), "")
	st = s.layout.stands[0]
	assert_eq(st.tier_type(0), "terrace")
	assert_eq(st.tier_type(1), "premium")
	var back := Stand.from_dict(st.to_dict())
	assert_eq(back.tier_type(1), "premium", "seating survives a save")
	assert_ne(s.set_seating(0, 1, "lawn"), "", "unknown seating")
	# a match sells both kinds of ticket
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	var mixed_entry: Dictionary = r.stands[0]
	assert_true(mixed_entry.has("mix"))
	assert_gt(float(r.revenue.get("premium", 0.0)), 0.0, "hospitality from the premium tier")


func test_the_needs_map_records_who_went_without() -> void:
	var s := _season()   # one stand, no kiosks or toilets at all
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	assert_false(r.needs_map.is_empty(), "a row per stand section")
	var wanted := 0
	var unmet := 0
	for sec in r.needs_map:
		wanted += int(sec["kinds"]["food"][0])
		unmet += int(sec["kinds"]["food"][1])
	assert_eq(wanted, int(r.halftime["food"]["wanting"]))
	assert_eq(unmet, wanted, "nothing to eat anywhere: everyone went without")
	var back := MatchdayReport.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_eq(back.needs_map.size(), r.needs_map.size(), "saved and loaded")


func test_the_board_ignores_the_planning_float() -> void:
	var s := _season()
	s.play_all()
	s.start_next_season()
	var real := s.board_budget()
	s.club.cash += 1e12
	s.cash_float = 1e12
	assert_eq(s.board_budget(), real, "Build mode's planning money is not the club's")


func test_fans_level_off_at_the_divisions_ceiling() -> void:
	var r := MatchdayReport.new()
	r.result = "W"
	r.mood_after = 80.0
	r.atmosphere = 60.0
	r.division = 0
	var ceiling := float(config.division(0)["fans_ceiling"])
	r.fanbase_before = ceiling * 0.2
	var low := float(MatchdaySim.compute_fanbase_growth(config, r)["total"])
	r.fanbase_before = ceiling * 0.9
	var near := float(MatchdaySim.compute_fanbase_growth(config, r)["total"])
	r.fanbase_before = ceiling * 1.3
	var over := float(MatchdaySim.compute_fanbase_growth(config, r)["total"])
	assert_gt(low, near, "growth slows near the ceiling")
	assert_lt(over, 0.0, "above it, fans drift away even after a win")
	r.division = 1
	assert_gt(float(MatchdaySim.compute_fanbase_growth(config, r)["total"]), 0.0, "a higher division has room for them")


## A ground good enough for any division: big, lit, roofed and seated.
func _graded(s: Season) -> void:
	s.layout.floodlights = "slim"
	for st in s.layout.stands:
		st.roof = "cantilever"
	for side in ["S", "E", "W"]:
		var n := Stand.side_length(side, s.layout.pitch)
		var ns := Stand.make(side, "seated", 0, n, 12)
		ns.roof = "cantilever"
		s.layout.stands.append(ns)
	while s.layout.capacity_total(config) < 30000:
		for st in s.layout.stands:
			st.tiers = mini(3, st.tiers + 1)
			st.roof = "cantilever"


func test_promotion_needs_the_ground_graded() -> void:
	var up := _season()
	up.play_all()
	up.league.deductions[0] = -1000
	assert_true(up.promotion_earned())
	up.layout.floodlights = "none"
	assert_false(up.grading_ok(1), "no floodlights")
	assert_true(up.promotion_on_hold(), "time to fix it before the new season")
	up.start_next_season()
	assert_eq(up.club.division, 0, "not ready: the club stays down")
	assert_true(up.history[-1].promotion_refused)


func test_rivals_spend_more_every_season_and_luck_varies() -> void:
	var s := _season()
	var w1 := s.division_wage(0)
	s.play_all()
	s.start_next_season()
	assert_almost_eq(s.division_wage(0), w1 * (1.0 + config.num("league/wage_inflation")), 1.0)
	var lucks := {}
	for seed in range(1, 9):
		var t := Season.create(config, Layout.create(config, "l"), seed)
		lucks[snappedf(t.club.season_luck, 0.001)] = true
	assert_gt(lucks.size(), 4, "every season brings its own luck")


func test_promotion_brings_fans_and_relegation_loses_some() -> void:
	var up := _season()
	_graded(up)
	up.play_all()
	up.league.deductions[0] = -1000   # top of the table, whatever happened
	assert_true(up.promotion_earned())
	var fans := up.club.fanbase
	var mood := up.club.mood
	up.start_next_season()
	assert_almost_eq(up.club.fanbase, fans * (1.0 + config.num("fans/promotion_bump")), 1.0)
	assert_gt(up.club.mood, mood)
	var down := _season()
	_graded(down)
	down.club.division = 1
	down._make_fixtures()
	down.play_all()
	down.league.deductions[0] = 1000
	assert_true(down.relegated())
	var f2 := down.club.fanbase
	down.start_next_season()
	assert_almost_eq(down.club.fanbase, f2 * (1.0 - config.num("fans/relegation_drop")), 1.0)
