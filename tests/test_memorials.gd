extends GutTest
## Memorials and named gates: outside pieces with the player's own wording.

var config: SimConfig


func before_each() -> void:
	config = SimConfig.load_default()


func _place(s: Season, type_id: String) -> int:
	for y in range(s.layout.plot.position.y, s.layout.plot.end.y):
		for x in range(s.layout.plot.position.x, s.layout.plot.end.x):
			if s.build_facility(Facility.make(type_id, Vector2i(x, y))) == "":
				return s.layout.facilities.size() - 1
	return -1


func test_free_text_wording_saves_and_is_limited() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e8
	s.club.peak_fanbase = 1e9
	for type_id in ["memorial", "club_gates"]:
		var i := _place(s, type_id)
		assert_gt(i, -1, type_id + " fits on open ground")
		assert_eq(s.set_facility_option(i, "text", "YOU'LL NEVER FORGET"), "")
		assert_ne(s.set_facility_option(i, "text", "X".repeat(41)), "", "40 letters at most")
		assert_ne(s.set_facility_option(i, "colour", "red"), "", "no such option")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	var f: Facility = back.facilities[back.facilities.size() - 1]
	assert_eq(f.opt(config.facility_type(f.type_id), "text"), "YOU'LL NEVER FORGET")


func test_enumerated_options_still_checked() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e8
	var i := _place(s, "memorial")
	assert_ne(s.restyle_facility(i, "volcano"), "")
	assert_eq(s.restyle_facility(i, "flame"), "")


func test_copy_stand_look() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, p.size.x, 4)), "")
	assert_eq(s.build_stand(Stand.make("S", "terrace", 0, p.size.x, 4)), "")
	assert_eq(s.restyle_stand(0, "cantilever", "1f3a5f"), "")
	assert_eq(s.set_stand_extra(0, "paint", { "wall": "8a3b2a", "wall_mat": "brick" }), "")
	assert_eq(s.set_stand_extra(1, "name", { "text": "THE KOP", "on": true }), "")
	assert_eq(s.set_stand_extra(0, "name", { "text": "MAIN", "font": "narrow" }), "")
	var cash := s.club.cash
	assert_eq(s.copy_stand_look(0, 1), "")
	var b := s.layout.stands[1]
	assert_eq(b.roof, "cantilever")
	assert_eq(b.seat_color, "1f3a5f")
	assert_eq(String(b.extra("paint")["wall_mat"]), "brick")
	assert_eq(String(b.extra("name")["text"]), "THE KOP", "keeps its own words")
	assert_eq(String(b.extra("name")["font"]), "narrow", "takes the styling")
	assert_lt(s.club.cash, cash, "a roof still costs money")
	assert_ne(s.copy_stand_look(1, 1), "")


func test_floodlight_options_validate_and_save() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_floodlight_opts({ "per_side": 4, "height": 1.3, "color": "f5cf0a" }), "")
	assert_ne(s.set_floodlight_opts({ "per_side": 9 }), "")
	assert_ne(s.set_floodlight_opts({ "height": 3.0 }), "")
	assert_ne(s.set_floodlight_opts({ "colour": "red" }), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_eq(int(back.flood["per_side"]), 4)
	assert_almost_eq(float(back.flood["height"]), 1.3, 0.001)
	assert_eq(String(back.flood["color"]), "f5cf0a")
	var old := Layout.from_dict({ "plot": [60, 50], "stands": [], "facilities": [] }, config)
	assert_eq(int(old.flood["per_side"]), 0, "old saves get the defaults")


func test_giant_flag_settings() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	assert_eq(s.build_stand(Stand.make("N", "terrace", 0, s.layout.pitch.size.x, 6)), "")
	assert_eq(s.set_stand_extra(0, "display", { "giant": "on", "flag": "crest", "spread": 1.0 }), "")
	assert_ne(s.set_stand_extra(0, "display", { "giant": "sometimes" }), "")
	assert_ne(s.set_stand_extra(0, "display", { "flag": "tartan" }), "")
	assert_ne(s.set_stand_extra(0, "display", { "spread": 2.0 }), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_eq(String(back.stands[0].extra("display")["flag"]), "crest")


func test_corner_stands_take_every_tier_and_deep_rows() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e10
	s.club.peak_fanbase = 1e9
	for side in ["N", "S", "E", "W"]:
		for k in 3:
			s.buy_land(side)
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, Stand.side_length("N", p), 10)), "")
	assert_eq(s.build_stand(Stand.make("W", "seated", 0, Stand.side_length("W", p), 10)), "")
	assert_eq(s.set_tiers(0, 3), "")
	assert_eq(s.set_tiers(1, 3), "")
	assert_eq(s.build_stand(Stand.make_corner("NW", "seated", 10)), "")
	assert_eq(s.set_tiers(2, config.integer("layout/max_tiers")), "", "a corner can be as tall as the sides")
	assert_eq(s.set_overhang(2, 2), "")
	assert_eq(s.resize_stand(2, 0, 12, 12), "", "and as deep")
	assert_gt(s.layout.stands[2].capacity(config.stand_type("seated")), 1000)


func test_corner_roundness() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e10
	s.club.peak_fanbase = 1e9
	for side in ["N", "W"]:
		for k in 3:
			s.buy_land(side)
	assert_eq(s.build_stand(Stand.make_corner("NW", "seated", 10)), "")
	var st := s.layout.stands[0]
	var t := config.stand_type("seated")
	var square := st.capacity(t)
	assert_eq(s.set_corner_shape(0, "rounded"), "")
	var circle := st.capacity(t)
	assert_eq(s.set_corner_roundness(0, 0.3), "")
	var tight := st.capacity(t)
	assert_lt(circle, tight, "a squarer corner holds more than a quarter circle")
	assert_lt(tight, square + 1, "but no more than a square one")
	assert_ne(s.set_corner_roundness(0, 0.05), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_almost_eq(back.stands[0].roundness, 0.3, 0.001)
	assert_eq(back.stands[0].capacity(t), tight)


func test_rotate_a_placed_piece() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e8
	s.club.peak_fanbase = 1e9
	var i := _place(s, "club_gates")   # 3 x 1
	assert_gt(i, -1)
	var f: Facility = s.layout.facilities[i]
	var ft := config.facility_type("club_gates")
	assert_eq(f.size(ft), Vector2i(3, 1))
	var e := s.rotate_facility(i)
	if e == "":
		assert_eq(f.size(ft), Vector2i(1, 3), "a quarter turn swaps the footprint")
		var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
		assert_eq(back.facilities[i].rot, 1)
	else:
		assert_eq(f.rot, 0, "a turn that doesn't fit is undone")
	for k in 3:
		s.rotate_facility(i)
	assert_true(f.rot >= 0 and f.rot < 4)


func test_move_a_placed_piece() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e8
	s.club.peak_fanbase = 1e9
	var i := _place(s, "memorial")
	var f: Facility = s.layout.facilities[i]
	var start := f.pos
	var cash := s.club.cash
	var moved := false
	for dy in range(-3, 4):
		for dx in range(1, 6):
			if not moved and s.move_facility(i, start + Vector2i(dx, dy)) == "":
				moved = true
	assert_true(moved, "it fits somewhere nearby")
	assert_ne(f.pos, start)
	assert_eq(s.club.cash, cash, "moving is free")
	var before := f.pos
	assert_ne(s.move_facility(i, Vector2i(-50, -50)), "", "not off the plot")
	assert_eq(f.pos, before, "a bad move is undone")


func test_player_written_adverts() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_ad_texts(["Joe's Cafe", " Riverside Motors ", ""]), "")
	assert_eq(s.layout.ad_texts, ["JOE'S CAFE", "RIVERSIDE MOTORS"])
	assert_ne(s.set_ad_texts(["X".repeat(30)]), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_eq(back.ad_texts.size(), 2)


func test_bank_loan_pays_out_and_is_paid_back() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 100000.0
	assert_ne(s.take_loan(s.loan_limit() + 1.0), "", "not beyond the limit")
	assert_eq(s.take_loan(200000.0), "")
	assert_almost_eq(s.club.cash, 300000.0, 0.01)
	assert_almost_eq(s.club.loan, 200000.0, 0.01)
	assert_gt(s.club.loan_payment, 0.0)
	assert_eq(s.build_stand(Stand.make("N", "terrace", 0, 10, 2)), "")
	var before := s.club.loan
	var r := s.play_next()
	assert_gt(float(r.costs["loan"]), 0.0)
	assert_lt(s.club.loan, before, "a slice of the loan is paid off every match")
	var back := ClubState.from_dict(JSON.parse_string(JSON.stringify(s.club.to_dict())), config)
	assert_almost_eq(back.loan, s.club.loan, 0.01)
	s.club.cash = 1e7
	assert_eq(s.repay_loan(s.club.loan), "")
	assert_eq(s.club.loan, 0.0)
	assert_ne(s.repay_loan(10.0), "")


func test_stand_price_trades_fans_for_money() -> void:
	var l := Layout.create(config, "in")
	var a := Stand.make("N", "seated", 0, 10, 6)
	var b := Stand.make("S", "seated", 0, 10, 6)
	l.stands.append(a)
	l.stands.append(b)
	var demand := { "seated": 100000 }
	b.price_adj = 0.0
	var even := MatchdaySim.compute_attendance(config, l, { "seated": 900 })
	b.price_adj = 0.4
	var dear := MatchdaySim.compute_attendance(config, l, { "seated": 900 })
	assert_lt(int(dear[1]["attendance"]), int(even[1]["attendance"]), "a dearer stand sells fewer tickets")
	assert_almost_eq(float(dear[1]["price_mult"]), 1.4, 0.001)
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, 10, 4)), "")
	assert_eq(s.set_stand_price(0, 0.25), "")
	assert_ne(s.set_stand_price(0, 0.9), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_almost_eq(back.stands[0].price_adj, 0.25, 0.001)


func test_season_tickets_bigger_crowd_cheaper_head() -> void:
	var c := ClubState.create(config)
	c.fanbase = 20000.0
	var mult := { "form": 1.0, "opponent": 1.0, "mood": 1.0, "noise": 1.0 }
	var d0 := MatchdaySim.compute_demand(config, c, mult)
	c.season_tickets = 0.5
	var d1 := MatchdaySim.compute_demand(config, c, mult)
	assert_gt(int(d1["seated"]), int(d0["seated"]))
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_season_tickets(0.4), "")
	assert_ne(s.set_season_tickets(0.95), "")
	var back := ClubState.from_dict(JSON.parse_string(JSON.stringify(s.club.to_dict())), config)
	assert_almost_eq(back.season_tickets, 0.4, 0.001)


func test_pillars_cost_a_little_view() -> void:
	var s := Stand.make("N", "terrace", 0, 10, 6)
	s.roof = "cantilever"
	var clear := MatchdaySim.view_quality(config, s)
	s.roof = "shed"
	assert_lt(MatchdaySim.view_quality(config, s), clear)


func test_plant_room_cuts_the_power_bill() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, 10, 6)), "")
	var before := float(s.layout.utilities(config)["power"])
	var placed := false
	for y in range(s.layout.plot.position.y, s.layout.plot.end.y):
		if placed:
			break
		for x in range(s.layout.plot.position.x, s.layout.plot.end.x):
			if s.build_facility(Facility.make("plant_room", Vector2i(x, y))) == "":
				placed = true
				break
	assert_true(placed)
	assert_lt(float(s.layout.utilities(config)["power"]), before)
	assert_gte(float(s.layout.utilities(config)["power"]), 0.0)


func test_kiosk_prices_trade_mood_for_money() -> void:
	var layout := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var cheap := ClubState.create(config)
	cheap.fanbase = 30000.0
	var dear := ClubState.create(config)
	dear.fanbase = 30000.0
	dear.prices = { "food": 1.5, "drink": 1.5, "merch": 1.5 }
	var a := MatchdaySim.run(config, layout, cheap, Fixture.make("Rovers"), 5)
	var b := MatchdaySim.run(config, layout, dear, Fixture.make("Rovers"), 5)
	assert_lt(int(b.halftime["food"]["wanting"]), int(a.halftime["food"]["wanting"]), "dearer pies, fewer buyers")
	assert_gt(float(b.revenue["food"]) + float(b.revenue["drinks"]), float(a.revenue["food"]) + float(a.revenue["drinks"]))
	assert_lt(float(b.mood_change["prices"]), 0.0)
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_price_level("food", 1.3), "")
	assert_ne(s.set_price_level("food", 5.0), "")
	assert_ne(s.set_price_level("tickets", 1.0), "")
	var back := ClubState.from_dict(JSON.parse_string(JSON.stringify(s.club.to_dict())), config)
	assert_almost_eq(back.price_level("food"), 1.3, 0.001)


func test_big_matches_cost_policing() -> void:
	var layout := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var c := ClubState.create(config)
	c.fanbase = 30000.0
	var plain := MatchdaySim.run(config, layout, c, Fixture.make("Rovers"), 5)
	var big := MatchdaySim.run(config, layout, c, Fixture.make("Rovers", true), 5)
	assert_gt(float(big.costs["matchday"]) / maxf(1.0, big.attendance), float(plain.costs["matchday"]) / maxf(1.0, plain.attendance))


func test_away_end_fills_empty_places() -> void:
	var layout := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var c := ClubState.create(config)
	c.fanbase = 2000.0
	var a := MatchdaySim.run(config, layout, c, Fixture.make("Rovers"), 5)
	assert_eq(a.away_fans(), 0)
	layout.stands[0].away = true
	var b := MatchdaySim.run(config, layout, c, Fixture.make("Rovers"), 5)
	assert_gt(b.away_fans(), 0)
	assert_gt(b.attendance, a.attendance)
	assert_gt(float(b.revenue["tickets"]), float(a.revenue["tickets"]))
	var big := MatchdaySim.run(config, layout, c, Fixture.make("Rovers", true), 5)
	assert_gte(big.away_fans(), b.away_fans())
	var back := Stand.from_dict(JSON.parse_string(JSON.stringify(layout.stands[0].to_dict())))
	assert_true(back.away)
	var rb := MatchdayReport.from_dict(JSON.parse_string(JSON.stringify(b.to_dict())))
	assert_eq(rb.away_fans(), b.away_fans())


func test_board_objectives_pay_out() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	var objs := s.board_objectives()
	assert_eq(objs.size(), 2, "first season: a league target and a crowd target")
	assert_eq(String(objs[0]["kind"]), "position")
	assert_eq(int(objs[1]["target"]), s.first_crowd_target(), "the crowd to build for")
	s.play_all()
	var met := s.objective_met(objs[0]) or s.objective_met(objs[1])
	var cash := s.club.cash
	s.start_next_season()
	var sr: SeasonReport = s.history[-1]
	assert_eq(sr.board_bonus > 0.0, met)
	assert_almost_eq(s.club.cash, cash + sr.board_bonus, 0.01)
	var objs2 := s.board_objectives()
	assert_eq(objs2.size(), 2, "every season has a crowd target")
	assert_gt(int(objs2[1]["target"]), 0)
	var back := SeasonReport.from_dict(JSON.parse_string(JSON.stringify(sr.to_dict())))
	assert_almost_eq(back.board_bonus, sr.board_bonus, 0.01)


func test_more_staff_cost_more_and_move_faster() -> void:
	var layout := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var lo := ClubState.create(config)
	lo.fanbase = 60000.0
	lo.staff = { "stewards": 0.5, "catering": 0.5 }
	var hi := ClubState.create(config)
	hi.fanbase = 60000.0
	hi.staff = { "stewards": 2.0, "catering": 2.0 }
	var a := MatchdaySim.run(config, layout, lo, Fixture.make("Rovers"), 5)
	var b := MatchdaySim.run(config, layout, hi, Fixture.make("Rovers"), 5)
	assert_gt(float(b.costs["matchday"]), float(a.costs["matchday"]))
	assert_gte(int(a.ingress["late"]), int(b.ingress["late"]))
	assert_gte(int(b.halftime["food"]["served"]), int(a.halftime["food"]["served"]))
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_staff_level("catering", 1.5), "")
	assert_ne(s.set_staff_level("catering", 9.0), "")
	assert_ne(s.set_staff_level("chefs", 1.0), "")
	var back := ClubState.from_dict(JSON.parse_string(JSON.stringify(s.club.to_dict())), config)
	assert_almost_eq(back.staff_level("catering"), 1.5, 0.001)


func test_pitch_care_and_heating() -> void:
	var layout := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var bare := MatchdaySim.pitch_quality(config, layout, "clear")
	var frozen := MatchdaySim.pitch_quality(config, layout, "snow")
	assert_lt(frozen, bare, "snow freezes an unheated pitch")
	layout.heating = true
	assert_almost_eq(MatchdaySim.pitch_quality(config, layout, "snow"), bare, 0.001)
	layout.pitch_care = "lights"
	assert_gt(MatchdaySim.pitch_quality(config, layout, "clear"), bare)
	var c := ClubState.create(config)
	var r := MatchdaySim.run(config, layout, c, Fixture.make("Rovers"), 5)
	assert_gt(float(r.costs["pitch"]), 0.0)
	var s := Season.create(config, Layout.create(config, "in"), 1)
	assert_eq(s.set_pitch_care("covers", true), "")
	assert_ne(s.set_pitch_care("astroturf", false), "")


func test_stands_wear_and_can_be_refurbished() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	s.club.cash = 1e9
	var fresh := float(s.layout.upkeep(config)["stands"])
	assert_ne(s.refurbish_stand(0), "", "nothing to refurbish yet")
	s.play_all()
	s.start_next_season()
	assert_eq(s.layout.stands[0].wear, 1)
	assert_gt(float(s.layout.upkeep(config)["stands"]), fresh)
	var cash := s.club.cash
	var cost := s.refurbish_cost(0)
	assert_gt(cost, 0.0)
	assert_eq(s.refurbish_stand(0), "")
	assert_eq(s.layout.stands[0].wear, 0)
	assert_almost_eq(s.club.cash, cash - cost, 0.01)
	var back := Stand.from_dict(JSON.parse_string(JSON.stringify(s.layout.stands[1].to_dict())))
	assert_eq(back.wear, 1)


func test_concerts_pay_but_cut_up_the_pitch() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	if s.layout.capacity_total(config) < config.integer("events/concert_min_capacity"):
		assert_ne(s.host_concert(), "", "too small a ground")
		s.layout.stands[0].depth += 30
	var cap := s.layout.capacity_total(config)
	if cap < config.integer("events/concert_min_capacity"):
		pending("sample ground too small for a concert")
		return
	var cash := s.club.cash
	assert_eq(s.host_concert(), "")
	assert_gt(s.club.cash, cash)
	assert_gt(s.pitch_damage, 0.0)
	var back := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save())))
	assert_almost_eq(back.pitch_damage, s.pitch_damage, 0.0001)
	for i in config.integer("events/max_per_season"):
		s.host_concert()
	assert_ne(s.host_concert(), "", "only so many a season")
	while not s.is_over() and not s.next_fixture().home:
		s.play_next()
	var r := s.play_next()
	assert_lt(r.pitch_quality, MatchdaySim.pitch_quality(config, s.layout, r.weather))
	assert_eq(s.pitch_damage, 0.0)
	var start := s.start_cash
	s.play_all()
	assert_almost_eq(s.summary().profit(), s.club.cash - start, 1.0)


## An old save (written before the newer options existed) still loads and plays.
func test_old_saves_without_new_fields_load() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 3)
	s.play_next()
	s.play_next()
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_save()))
	for k in ["event_income", "events_held", "pitch_damage"]:
		d.erase(k)
	var club: Dictionary = d["club"]
	for k in ["prices", "staff", "season_tickets", "loan", "loan_payment"]:
		club.erase(k)
	var lay: Dictionary = d["layout"]
	for k in ["net_depth", "net_sag", "heating", "pitch_care", "roof_lid", "video_ring", "ring_reach", "flood", "mow_stripes", "mow_contrast", "ad_texts"]:
		lay.erase(k)
	for st in lay["stands"]:
		for k in ["away", "wear", "price_adj", "sponsor", "roundness"]:
			(st as Dictionary).erase(k)
	for f in lay["facilities"]:
		(f as Dictionary).erase("rot")
	for r in d["reports"]:
		(r as Dictionary).erase("pitch_quality")
		for st in (r as Dictionary)["stands"]:
			(st as Dictionary).erase("away")
	var back := Season.from_save(config, d)
	assert_not_null(back)
	assert_eq(back.layout.stands[0].wear, 0)
	assert_false(back.layout.stands[0].away)
	assert_almost_eq(back.club.price_level("food"), 1.0, 0.0001)
	assert_almost_eq(back.club.staff_level("stewards"), 1.0, 0.0001)
	assert_eq(back.layout.pitch_care, "none")
	back.play_next()
	assert_eq(back.reports.size(), 3)


func test_stands_and_corners_can_stand_back_from_the_pitch() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e10
	s.club.peak_fanbase = 1e9
	if not s.layout.pitch_placed:
		s.place_pitch(s.layout.pitch.position)
	for side in ["N", "S", "E", "W"]:
		for k in 3:
			s.buy_land(side)
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, Stand.side_length("N", p), 8)), "")
	var cs := Stand.make_corner("NE", "seated", 8)
	cs.shape = "rounded"
	assert_eq(s.build_stand(cs), "")
	assert_eq(s.set_setback(0, 5), "")
	assert_eq(s.set_setback(1, 5), "")
	# the corner's front row is a quarter circle 5 tiles out from the pitch corner
	for t in s.layout.stands[1].row_tiles(p, 0):
		var d := Vector2(t - Vector2i(p.end.x, p.position.y - 1)).length()
		assert_true(d >= 4.0 and d <= 7.0)
	assert_ne(s.set_setback(0, 99), "")
	assert_true(s.layout.validate(config).is_empty())


func test_any_building_takes_a_colour() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	var p := s.layout.plot.position
	assert_eq(s.build_facility(Facility.make("car_park", p + Vector2i(1, 1))), "")
	assert_eq(s.set_facility_colour(0, "2f5fd0"), "")
	assert_eq(String(s.layout.facilities[0].opts["colour"]), "2f5fd0")
	assert_ne(s.set_facility_colour(0, "not a colour"), "")
	var back := Facility.from_dict(JSON.parse_string(JSON.stringify(s.layout.facilities[0].to_dict())))
	assert_eq(String(back.opts["colour"]), "2f5fd0")
	assert_eq(s.set_facility_colour(0, ""), "")
	assert_false(s.layout.facilities[0].opts.has("colour"))


func test_side_stands_can_bow() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e10
	s.club.peak_fanbase = 1e9
	if not s.layout.pitch_placed:
		s.place_pitch(s.layout.pitch.position)
	for side in ["N", "S", "E", "W"]:
		for k in 3:
			s.buy_land(side)
	var p := s.layout.pitch
	var L := Stand.side_length("N", p)
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, L, 8)), "")
	var cap: int = s.layout.stands[0].capacity(config.stand_type("seated"))
	assert_eq(s.set_bow(0, 4), "")
	var st := s.layout.stands[0]
	assert_eq(st.bow_shift(L / 2), 4, "the middle bows back")
	assert_eq(st.bow_shift(0), 0, "the ends stay put")
	assert_eq(st.capacity(config.stand_type("seated")), cap, "same rows, same places")
	# the middle column's front row is 4 rows further back than the ends'
	assert_true(st.tiles(p).has(Stand.local_to_grid("N", p, 0, 0)))
	assert_false(st.tiles(p).has(Stand.local_to_grid("N", p, L / 2, 0)))
	assert_true(st.tiles(p).has(Stand.local_to_grid("N", p, L / 2, 4)))
	var cs := Stand.make_corner("NE", "seated", 8)
	assert_eq(s.build_stand(cs), "")
	assert_ne(s.set_bow(1, 2), "", "corners don't bow")
	assert_ne(s.set_bow(0, 99), "")
	var back := Stand.from_dict(JSON.parse_string(JSON.stringify(st.to_dict())))
	assert_eq(back.bow, 4)
	assert_true(s.layout.validate(config).is_empty())


func test_oval_bowl_puts_every_stand_on_one_curve() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e12
	s.club.peak_fanbase = 1e9
	if not s.layout.pitch_placed:
		s.place_pitch(s.layout.pitch.position)
	for side in ["N", "S", "E", "W"]:
		for k in 4:
			s.buy_land(side)
	var p := s.layout.pitch
	for side in ["N", "S", "E", "W"]:
		assert_eq(s.build_stand(Stand.make(side, "seated", 0, Stand.side_length(side, p), 6)), "")
	for c in Stand.CORNERS:
		assert_eq(s.build_stand(Stand.make_corner(c, "seated", 6)), "")
	assert_ne(s.set_oval(true, 0, 0, 2.0), "", "an oval hugging the pitch would cut its corners")
	assert_eq(s.set_oval(true, 9, 6, 2.6), "")
	assert_true(s.layout.validate(config).is_empty())
	# every stand's front row is the same curve: r is 0 there, wherever you are
	var ax := s.layout.stands[0].oval_axes(p)
	var c := Vector2(p.position) + Vector2(p.size) / 2.0
	for st in s.layout.stands:
		assert_gt(st.row_tiles(p, 0).size(), 0, st.label())
		for t in st.row_tiles(p, 0):
			var q := (Vector2(t) + Vector2(0.5, 0.5) - c).abs()
			assert_eq(floori(Stand.oval_r(q.x, q.y, ax, 2.6)), 0)
	# no overlaps, and places follow the real tiles
	var seen := {}
	for st in s.layout.stands:
		for t in st.tiles(p):
			assert_false(seen.has(t))
			seen[t] = true
		assert_eq(st.tier_capacity(config.stand_type("seated")), st.lower_tiles(p).size() * config.stand_type("seated").capacity_per_tile)
	assert_ne(s.set_setback(0, 2), "", "the oval decides")
	var back := Layout.from_dict(JSON.parse_string(s.layout.to_json()), config)
	assert_true(bool(back.oval["on"]))
	assert_true(back.stands[4].is_oval())
	assert_eq(s.set_oval(false, 9, 6, 2.6), "")
	assert_false(s.layout.stands[0].is_oval())


func test_growing_a_stand_moves_buildings_out_of_the_way() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e10
	s.club.peak_fanbase = 1e9
	if not s.layout.pitch_placed:
		s.place_pitch(s.layout.pitch.position)
	for k in 3:
		s.buy_land("N")
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, 10, 3)), "")
	# a car park right behind the stand's concourse
	var sz: Vector2i = config.facility_type("car_park").size
	var spot := Stand.local_to_grid("N", p, 2, 3 + config.integer("layout/concourse_depth") + sz.y)
	assert_eq(s.build_facility(Facility.make("car_park", spot)), "")
	var n := s.layout.facilities.size()
	# grow the stand into it
	for i in 4:
		s.resize_stand(0, 0, 10, s.layout.stands[0].depth + 1)
	assert_eq(s.layout.facilities.size(), n, "moved, not deleted")
	assert_true(s.layout.validate(config).is_empty())


func test_sandbox_never_runs_out_and_unlocks_everything() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 0.0
	assert_false(s.is_unlocked("tier3"))
	s.set_sandbox(true)
	assert_true(s.is_unlocked("tier3"))
	assert_gt(s.club.cash, 1e9)
	var back := ClubState.from_dict(JSON.parse_string(JSON.stringify(s.club.to_dict())), config)
	assert_true(back.sandbox)


func test_copy_look_to_all_carries_seats_and_lights_but_not_words() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	var p := s.layout.pitch
	for side in ["N", "S", "E", "W"]:
		assert_eq(s.build_stand(Stand.make(side, "seated", 0, Stand.side_length(side, p), 4)), "")
	assert_eq(s.set_stand_extra(0, "seats", { "pattern": "text", "text": "HOME", "color2": "ffffff" }), "")
	assert_eq(s.set_stand_extra(0, "uplight", { "on": true, "color": "ff0000" }), "")
	assert_eq(s.set_stand_extra(2, "seats", { "text": "AWAY" }), "")
	assert_eq(s.copy_look_to_all(0), "")
	assert_true(bool(s.layout.stands[3].extra("uplight")["on"]))
	assert_eq(String(s.layout.stands[2].extra("seats")["text"]), "AWAY", "keeps its own words")
	assert_eq(String(s.layout.stands[1].extra("seats")["pattern"]), "plain", "no words of its own to spell")
	assert_eq(String(s.layout.stands[1].extra("seats")["color2"]), "ffffff")


func test_seat_lettering_position_tier_and_size_validate() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, s.layout.pitch.size.x, 8)), "")
	assert_eq(s.set_stand_extra(0, "seats", { "pattern": "text", "text": "HOME", "u": 0.25, "tier": -1, "scale": 1.5 }), "")
	assert_ne(s.set_stand_extra(0, "seats", { "u": 1.5 }), "")
	assert_ne(s.set_stand_extra(0, "seats", { "tier": 3 }), "")
	assert_ne(s.set_stand_extra(0, "seats", { "scale": 3.0 }), "")
