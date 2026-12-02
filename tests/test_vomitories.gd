extends GutTest
## Vomitories, the players' tunnel and the press box: placed into a stand's
## seating, they take seats; vomitories decide how fast fans reach their seats.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	var l := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	l.placed_voms = true
	var s := Season.create(config, l, 5)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	s.club.fanbase = 60000.0
	return s


func _on(s: Season, i: int, k := 0) -> Vector2i:
	var tiles: Array[Vector2i] = s.layout.stands[i].tiles(s.layout.pitch)
	return tiles[(k * 7 + 3) % tiles.size()]


func test_a_stand_without_vomitories_gets_nobody() -> void:
	var s := _season()
	var r := MatchdaySim.run(config, s.layout, s.club, Fixture.make("X"), 3)
	assert_eq(int(r.stands[0]["attendance"]), 0)
	assert_true(r.stands[0].get("no_voms", false))
	assert_eq(s.build_facility(Facility.make("vomitory", _on(s, 0))), "")
	var r2 := MatchdaySim.run(config, s.layout, s.club, Fixture.make("X"), 3)
	assert_gt(int(r2.stands[0]["attendance"]), 0, "one vomitory: fans can reach their seats")


func test_vomitories_and_the_tunnel_take_seats() -> void:
	var s := _season()
	var cap := s.layout.capacity_total(config)
	assert_eq(s.build_facility(Facility.make("vomitory", _on(s, 0))), "")
	assert_eq(s.layout.capacity_total(config), cap - config.facility_type("vomitory").seats_taken)
	var side := -1
	for i in s.layout.stands.size():
		if not s.layout.stands[i].is_corner():
			side = i
			break
	assert_eq(s.build_facility(Facility.make("tunnel", _on(s, side, 2))), "")
	assert_ne(s.build_facility(Facility.make("tunnel", _on(s, side, 4))), "", "one tunnel for the whole ground")
	assert_eq(s.layout.capacity_total(config), cap - config.facility_type("vomitory").seats_taken - config.facility_type("tunnel").seats_taken)


func test_more_vomitories_mean_fewer_late_fans() -> void:
	var one := _season()
	var many := _season()
	for i in one.layout.stands.size():
		one.build_facility(Facility.make("vomitory", _on(one, i)))
		for k in 6:
			many.build_facility(Facility.make("vomitory", _on(many, i, k)))
	var full := func(l: Layout) -> Array[Dictionary]:
		var out: Array[Dictionary] = []
		for i in l.stands.size():
			var c := l.stand_capacity(i, config) * 3   # a crowd big enough to swamp one vomitory
			out.append({ "attendance": c, "capacity": c })
		return out
	var a: Dictionary = MatchdaySim.simulate_ingress(config, one.layout, full.call(one.layout))
	var b: Dictionary = MatchdaySim.simulate_ingress(config, many.layout, full.call(many.layout))
	assert_gt(int(a["late"]), int(b["late"]))


func test_ribbon_board_is_one_ring_and_needs_an_upper_tier() -> void:
	var s := _season()
	for st in s.layout.stands:
		st.tiers = 1
	assert_ne(s.build_facility(Facility.make("ribbon_board", _on(s, 0))), "", "no upper tier anywhere")
	s.layout.stands[0].tiers = 2
	assert_eq(s.build_facility(Facility.make("ribbon_board", _on(s, 0))), "")
	s.layout.stands[1].tiers = 2
	assert_ne(s.build_facility(Facility.make("ribbon_board", _on(s, 1))), "", "one ring for the whole ground")


func test_old_grounds_keep_automatic_vomitories() -> void:
	var l := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	assert_false(l.placed_voms)
	var s := Season.create(config, l, 5)
	var r := MatchdaySim.run(config, s.layout, s.club, Fixture.make("X"), 3)
	assert_gt(r.attendance, 0)
