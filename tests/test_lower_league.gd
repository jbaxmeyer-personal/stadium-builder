extends GutTest
## The lower-league kit: grass banks share the terrace's fans, have no roof or
## tiers; tea bars feed fans at halftime from outside; a new ground has slim masts.

var config: SimConfig


func before_each() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	var s := Season.create(config, Layout.create(config, "ll"), 5)
	s.club.cash = 1e8
	s.club.peak_fanbase = 1e9
	return s


func test_a_bank_shares_the_terrace_crowd() -> void:
	var s := _season()
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "terrace", 0, p.size.x, 3)), "")
	var club := ClubState.create(config)
	club.fanbase = 60000.0
	var alone := MatchdaySim.run(config, s.layout, club, Fixture.make("X"), 1)
	assert_eq(s.build_stand(Stand.make("S", "bank", 0, p.size.x, 3)), "")
	var both := MatchdaySim.run(config, s.layout, club, Fixture.make("X"), 1)
	var demand: int = alone.demand["terrace"]
	assert_false(both.demand.has("bank"), "no demand of its own")
	assert_lte(both.stands[0]["attendance"] + both.stands[1]["attendance"], demand, "the two share one pool")
	assert_gt(both.stands[1]["attendance"], 0)


func test_banks_stay_simple() -> void:
	var s := _season()
	var p := s.layout.pitch
	assert_ne(s.build_stand(Stand.make_corner("NE", "bank", 3)), "", "not in a corner")
	assert_eq(s.build_stand(Stand.make("N", "bank", 0, p.size.x, 3)), "")
	assert_ne(s.restyle_stand(0, "gable", ""), "", "no roof")
	assert_ne(s.set_tiers(0, 2), "", "no tiers")
	assert_lt(Layout.stand_cost(s.layout.stands[0], config), Layout.stand_cost(Stand.make("N", "terrace", 0, p.size.x, 3), config), "cheaper than a terrace")


func test_tea_bar_serves_from_outside() -> void:
	var s := _season()
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("S", "terrace", 0, p.size.x, 3)), "")
	assert_eq(s.build_facility(Facility.make("tea_bar", Vector2i(p.get_center().x, p.end.y + 6))), "")
	assert_eq(s.build_facility(Facility.make("clubhouse", Vector2i(s.layout.plot.position.x + 1, s.layout.plot.position.y + 1))), "")
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	assert_gt(float(r.revenue.get(MatchdaySim.REVENUE_BY_KIND["food"], 0.0)), 0.0, "halftime food sold")


func test_new_ground_defaults() -> void:
	var l := Layout.create(config, "x")
	assert_eq(l.floodlights, "none", "a new ground has no floodlights")
	assert_eq(l.barrier, "none")
	var s := _season()
	assert_eq(s.set_pitchside("barrier", "fence"), "")
	assert_ne(s.set_pitchside("barrier", "lava"), "")
	var back := Layout.from_dict(JSON.parse_string(JSON.stringify(s.layout.to_dict())), config)
	assert_eq(back.barrier, "fence")


func test_floodlights_are_bought_not_given() -> void:
	var l := Layout.create(config, "x")
	assert_false(l.has_lights(config), "no lights on a new ground")
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 5)
	s.layout.floodlights = "none"
	s.club.cash = 1e8
	var cash := s.club.cash
	assert_eq(s.set_floodlights("pylons"), "")
	assert_almost_eq(s.club.cash, cash - config.num("floodlights/set_cost"), 0.01, "a set costs money")
	cash = s.club.cash
	assert_eq(s.set_floodlights("candles"), "")
	assert_eq(s.club.cash, cash, "restyling a set is free")
	assert_eq(s.set_floodlights("none"), "")
	assert_gt(s.club.cash, cash, "taking it down refunds part")


func test_placed_masts_light_the_ground() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 5)
	s.layout.floodlights = "none"
	s.club.cash = 1e8
	assert_false(s.layout.has_lights(config))
	var placed := 0
	var why := ""

	for y in range(s.layout.plot.position.y, s.layout.plot.end.y):
		for x in range(s.layout.plot.position.x, s.layout.plot.end.x):
			if placed < config.integer("floodlights/min_masts"):
				var err := s.build_facility(Facility.make("floodlight", Vector2i(x, y)))
				if err == "":
					placed += 1
				else:
					why = err
	assert_eq(placed, config.integer("floodlights/min_masts"), why)
	assert_true(s.layout.has_lights(config))


func test_no_lights_moves_evening_games_and_costs_fans() -> void:
	var lit := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 9)
	var dark := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 9)
	dark.layout.floodlights = "none"
	for s in [lit, dark]:
		(s as Season).club.fanbase = 200000.0   # more fans than places would hide the drop
	var fx: Fixture = null
	for f in lit.fixtures:
		if f.home and f.evening:
			fx = f
			break
	assert_not_null(fx, "the season has an evening home game")
	var a := MatchdaySim.run(config, lit.layout, lit.club, fx, 77)
	var b := MatchdaySim.run(config, dark.layout, dark.club, fx, 77)
	assert_true(a.evening)
	assert_false(b.evening, "played in the afternoon")
	var da := 0
	var db := 0
	for k in a.demand:
		da += int(a.demand[k])
		db += int(b.demand[k])
	assert_lt(db, da, "fewer fans can come on a weekday afternoon")
