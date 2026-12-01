extends GutTest
## The lower-league kit (grass banks were dropped; old ones load as terraces),
## tea bars feed fans at halftime from outside; a new ground has no floodlights.

var config: SimConfig


func before_each() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	var s := Season.create(config, Layout.create(config, "ll"), 5)
	s.club.cash = 1e8
	s.club.peak_fanbase = 1e9
	return s


func test_an_old_grass_bank_loads_as_a_terrace() -> void:
	var d := Stand.make("N", "terrace", 0, 10, 3).to_dict()
	d["type"] = "bank"
	var st := Stand.from_dict(d)
	assert_eq(st.type_id, "terrace")
	assert_false(config.stand_types.has("bank"), "no grass banks any more")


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


func test_roof_lights_are_bought_per_stand() -> void:
	var s := _season()
	var p := s.layout.pitch
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, p.size.x, 3)), "")
	assert_eq(s.build_stand(Stand.make("S", "seated", 0, p.size.x, 3)), "")
	assert_ne(s.set_roof_lights(0, true), "", "no roof, no roof lights")
	assert_eq(s.restyle_stand(0, "cantilever", ""), "")
	assert_eq(s.restyle_stand(1, "cantilever", ""), "")
	var cash := s.club.cash
	assert_eq(s.set_roof_lights(0, true), "")
	assert_lt(s.club.cash, cash, "they cost money")
	assert_false(s.layout.has_lights(config), "one lit roof isn't enough")
	assert_eq(s.set_roof_lights(1, true), "")
	assert_true(s.layout.has_lights(config), "two lit roofs light the pitch")
	assert_true(Stand.from_dict(s.layout.stands[1].to_dict()).roof_lights, "kept in a save")
