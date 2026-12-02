extends GutTest
## Getting in: turnstiles and stairs limit how fast fans reach their seats;
## upper tiers need climbing capacity; late fans cost mood.

var config: SimConfig


func before_each() -> void:
	config = SimConfig.load_default()


func _stands(att: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{ "attendance": att, "capacity": att }]
	return out


func test_too_few_gates_makes_fans_late() -> void:
	var l := Layout.create(config, "in")
	var s := Stand.make("S", "seated", 0, l.pitch.size.x, 10)
	l.stands.append(s)
	s.gates = 1
	var few := MatchdaySim.simulate_ingress(config, l, _stands(7000))
	s.gates = 8
	var many := MatchdaySim.simulate_ingress(config, l, _stands(7000))
	assert_gt(int(few["late"]), 0, "one gate can't take a big crowd")
	assert_lt(int(many["late"]), int(few["late"]))
	assert_lt(float(many["wait"]), float(few["wait"]))


func test_upper_tiers_need_stairs() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	var p := s.layout.pitch
	for k in 3:
		s.buy_land("S")
	assert_eq(s.build_stand(Stand.make("S", "seated", 0, 12, 8)), "")
	assert_eq(s.set_tiers(0, 2), "")
	s.layout.stands[0].gates = 40
	var before := MatchdaySim.simulate_ingress(config, s.layout, _stands(12000))
	var conc := s.layout.stand_concourse(s.layout.stands[0], config)
	var placed := 0
	for t in conc:
		if placed < 3 and s.build_facility(Facility.make("escalator", t)) == "":
			placed += 1
	assert_gt(placed, 0, "escalators fit on the concourse")
	var after := MatchdaySim.simulate_ingress(config, s.layout, _stands(12000))
	assert_gt(float(after["stands"][0]["climb_rate"]), float(before["stands"][0]["climb_rate"]))
	assert_lt(int(after["late"]), int(before["late"]), "escalators get people up faster")


func test_late_fans_cost_mood_and_save() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 2)
	s.club.cash = 1e8
	s.club.fanbase = 40000.0
	assert_eq(s.build_stand(Stand.make("S", "terrace", 0, s.layout.pitch.size.x, 10)), "")
	s.layout.stands[0].gates = 1
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	assert_gt(int(r.ingress["late"]), 0)
	assert_lt(float(r.mood_change["late"]), 0.0)
	var back := MatchdayReport.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	assert_eq(int(back.ingress["late"]), int(r.ingress["late"]))


func test_ramp_tower_against_the_outside_of_a_stand_counts() -> void:
	var s := Season.create(config, Layout.create(config, "in"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	for k in 4:
		s.buy_land("S")
	assert_eq(s.build_stand(Stand.make("S", "seated", 0, 12, 8)), "")
	assert_eq(s.set_tiers(0, 2), "")
	var before := MatchdaySim.simulate_ingress(config, s.layout, _stands(9000))
	var conc := s.layout.concourse_tile_map(config)
	var stand_tiles := s.layout.stand_tile_map()
	var placed := false
	for t in stand_tiles:
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var tile: Vector2i = t + d
			if placed or conc.has(tile) or stand_tiles.has(tile):
				continue
			if s.build_facility(Facility.make("spiral_ramp", tile)) == "":
				placed = true
	assert_true(placed, "a ramp tower fits against the stand")
	var f: Facility = s.layout.facilities[s.layout.facilities.size() - 1]
	assert_eq(s.layout.circulation_stand(f, config), 0)
	var after := MatchdaySim.simulate_ingress(config, s.layout, _stands(9000))
	assert_gt(float(after["stands"][0]["climb_rate"]), float(before["stands"][0]["climb_rate"]))
	# but not out in the open
	assert_ne(s.build_facility(Facility.make("spiral_ramp", s.layout.plot.position)), "")


func test_placed_gates_let_the_fans_in() -> void:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), 21)
	s.club.cash = 1e9
	s.layout.placed_gates = true
	s.layout.facilities = s.layout.facilities.filter(func(f: Facility) -> bool: return config.facility_type(f.type_id).kind != "gate")
	assert_eq(s.layout.gate_counts(config)[0], 0, "no gates placed yet")
	var fx := Fixture.make("X")
	var none := MatchdaySim.run(config, s.layout, s.club, fx, 3)
	assert_eq(int(none.stands[0]["attendance"]), 0, "no gates, nobody gets in")
	assert_true(none.stands[0].get("no_gates", false))
	# a gate against the stand's outside wall
	var st: Stand = s.layout.stands[0]
	var tiles := s.layout.stand_tile_map()
	var placed := false
	for t in st.tiles(s.layout.pitch):
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var at: Vector2i = t + d
			if placed or tiles.has(at) or s.layout.pitch.has_point(at):
				continue
			if s.build_facility(Facility.make("gate", at)) == "":
				placed = true
	assert_true(placed, "a gate fits against the stand")
	assert_eq(s.layout.gate_counts(config)[0], 1)
	var some := MatchdaySim.run(config, s.layout, s.club, fx, 3)
	assert_gt(int(some.stands[0]["attendance"]), 0, "fans come in through it")
	# not in the middle of nowhere
	var far := Vector2i(s.layout.plot.position.x + 1, s.layout.plot.position.y + 1)
	assert_ne(s.build_facility(Facility.make("gate", far)), "", "not on bare grass away from the stands")
	var back := Layout.from_dict(s.layout.to_dict(), config)
	assert_true(back.placed_gates, "kept in a save")


func test_old_grounds_keep_automatic_gates() -> void:
	var l := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	assert_false(l.placed_gates)
	assert_gt(l.gate_counts(config)[0], 0)


func _gateless(seed := 21) -> Season:
	var s := Season.create(config, Layout.load_json("res://data/layouts/seated_bowl.json", config), seed)
	s.club.cash = 1e9
	s.layout.placed_gates = true
	s.layout.facilities = s.layout.facilities.filter(func(f: Facility) -> bool: return config.facility_type(f.type_id).kind != "gate")
	return s


## A gate against stand i's outside wall; returns its tile or (-1,-1).
func _gate_on(s: Season, i: int) -> Vector2i:
	var tiles := s.layout.stand_tile_map()
	for t in s.layout.stands[i].tiles(s.layout.pitch):
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var at: Vector2i = t + d
			if tiles.has(at) or s.layout.pitch.has_point(at):
				continue
			if s.build_facility(Facility.make("gate", at)) == "":
				return at
	return Vector2i(-1, -1)


func test_one_gate_serves_every_stand_its_paving_reaches() -> void:
	var s := _gateless()
	assert_ne(_gate_on(s, 0), Vector2i(-1, -1))
	var acc := s.layout.gate_access(config)
	var reached := 0
	for i in s.layout.stands.size():
		if int(acc[i]["nearest"]) >= 0:
			reached += 1
	assert_gt(reached, 1, "fans walk round the concourses to the other stands")
	var r := MatchdaySim.run(config, s.layout, s.club, Fixture.make("X"), 3)
	for i in s.layout.stands.size():
		if int(acc[i]["nearest"]) >= 0:
			assert_gt(int(r.stands[i]["attendance"]), 0, "stand %d fills through the shared gate" % i)


func test_a_gate_on_the_concourse_paving_counts() -> void:
	var s := _gateless()
	var conc := s.layout.concourse_tile_map(config)
	var st := s.layout.stand_tile_map()
	var ok := false
	for t in conc:
		var tt: Vector2i = t
		if st.has(tt) or s.layout.gate_stand(Facility.make("gate", tt), config, st) >= 0:
			continue   # not against a wall: out on the paving
		if s.build_facility(Facility.make("gate", tt)) == "":
			ok = true
			break
	assert_true(ok, "a turnstile block can stand on the paving")
	assert_gt(s.layout.gate_counts(config).max(), 0)


func test_one_shared_gate_makes_more_fans_late_than_one_each() -> void:
	var one := _gateless()
	_gate_on(one, 0)
	var each := _gateless()
	for i in each.layout.stands.size():
		_gate_on(each, i)
	var full := func(l: Layout) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for st in l.stands:
			var c: int = st.capacity(config.stand_type(st.type_id))
			out.append({ "attendance": c, "capacity": c })
		return out
	var a: Dictionary = MatchdaySim.simulate_ingress(config, one.layout, full.call(one.layout))
	var b: Dictionary = MatchdaySim.simulate_ingress(config, each.layout, full.call(each.layout))
	assert_gt(int(a["late"]), int(b["late"]))


func test_each_thing_says_how_many_fans_it_serves() -> void:
	var gate := MatchdaySim.crowd_served(config, config.facility_type("gate"))
	assert_almost_eq(float(gate["fans"]), config.num("ingress/fans_per_gate_per_min") * config.num("ingress/late_window_min") / config.num("ingress/late_share"), 1.0)
	assert_gt(int(MatchdaySim.crowd_served(config, config.facility_type("kiosk"))["fans"]), 0)
	assert_gt(int(MatchdaySim.crowd_served(config, config.facility_type("car_park"))["fans"]), 0)
	var more := MatchdaySim.crowd_served(config, config.facility_type("gate"), 1.5)
	assert_eq(int(more["fans"]), int(gate["fans"]), "stewards don't change a gate's speed: more gates do")


func test_a_gate_on_a_path_keeps_its_path_and_the_ground_can_still_grow() -> void:
	var s := _gateless()
	var st := s.layout.stand_tile_map()
	var solid := s.layout.solid_tiles(config)
	var spot := Vector2i(-1, -1)
	for t in s.layout.concourse_tile_map(config):
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var a: Vector2i = t + d
			var b: Vector2i = a + Vector2i.RIGHT
			if spot.x < 0 and s.layout.in_plot(b) and not solid.has(a) and not solid.has(b):
				spot = a
	assert_gt(spot.x, -1)
	assert_eq(s.paint_site([spot, spot + Vector2i.RIGHT, spot + Vector2i(2, 0)], "path_concrete"), "")
	assert_eq(s.build_facility(Facility.make("gate", spot)), "", "a gate on a path")
	assert_eq(s.layout.validate(config).size(), 0)
	assert_eq(s.build_facility(Facility.make("car_park", s.layout.plot.position)), "", "later building isn't blocked by it")
	assert_eq(s.layout.site.get(spot, ""), "path_concrete", "the path under the gate is kept")


func test_fans_spread_over_every_gate_they_can_reach() -> void:
	var s := _gateless()
	for i in s.layout.stands.size():
		_gate_on(s, i)
		_gate_on(s, i)
	var n := 0
	for f in s.layout.facilities:
		if f.type_id == "gate":
			n += 1
	var cap := s.layout.capacity_total(config)
	var full: Array[Dictionary] = []
	for st in s.layout.stands:
		var c: int = st.capacity(config.stand_type(st.type_id))
		full.append({ "attendance": c, "capacity": c })
	var r := MatchdaySim.simulate_ingress(config, s.layout, full)
	var used := 0
	for g in r["gates"]:
		if int(r["gates"][g]) > 0:
			used += 1
	assert_eq(used, n, "every gate takes some of the crowd")
	if n * MatchdaySim.crowd_served(config, config.facility_type("gate"))["fans"] > cap * 1.5:
		assert_lt(int(r["late"]), roundi(cap * 0.02), "plenty of gates: hardly anyone late")
