extends GutTest
## Vomitories, the players' tunnel and the press box: placed into a stand's
## seating, they take seats; vomitories decide how fast fans reach their seats.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	# four side stands deep enough to have their concourse inside (only those
	# need vomitories); built before vomitories are switched on, so none yet
	var s := Season.create(config, Layout.create(config, "v"), 5)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	s.club.fanbase = 60000.0
	for side in ["N", "S", "E", "W"]:
		for k in 2:
			s.buy_land(side)
	var depth := config.integer("layout/internal_concourse_min_depth") + 1
	for side in ["N", "S", "E", "W"]:
		assert(s.build_stand(Stand.make(side, "seated", 0, Stand.side_length(side, s.layout.pitch), depth)) == "")
	s.layout.placed_voms = true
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


func test_oval_fit_finds_an_oval_that_clears_the_pitch() -> void:
	var s := _season()
	var fit := s.oval_fit(6, 4, 1.6)
	assert_true(Stand.oval_clears(s.layout.pitch, Vector2(s.layout.pitch.size) / 2.0 + Vector2(int(fit["ends"]), int(fit["sides"])), float(fit["n"])))
	assert_true(bool(fit["changed"]))
	assert_eq(s.set_oval(true, int(fit["ends"]), int(fit["sides"]), float(fit["n"])), "")


func test_spread_voms_places_and_replaces_them_evenly() -> void:
	var s := _season()
	assert_eq(s.spread_voms(0, 4), "")
	assert_eq(s.layout.vom_counts(config)[0], 4)
	assert_eq(s.spread_voms(0, 2), "")
	assert_eq(s.layout.vom_counts(config)[0], 2, "replaces, not adds")
	assert_ne(s.spread_voms(0, 999), "")


func test_late_fans_say_what_held_them_up() -> void:
	var s := _season()
	for i in s.layout.stands.size():
		s.spread_voms(i, 1)
	var per: Array[Dictionary] = []
	for i in s.layout.stands.size():
		var c := s.layout.stand_capacity(i, config) * 3
		per.append({ "attendance": c, "capacity": c })
	var r: Dictionary = MatchdaySim.simulate_ingress(config, s.layout, per)
	for st in r["stands"]:
		if int(st["late"]) > 0:
			assert_true(String(st["cause"]) in ["gates", "voms", "stairs"])


func test_a_new_stand_gets_its_vomitories_beside_its_aisles() -> void:
	var s := Season.create(config, Layout.create(config, "v"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	s.layout.placed_voms = true
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, Stand.side_length("N", s.layout.pitch), 8)), "")
	var st := s.layout.stands[0]
	var want := s.voms_wanted(0)
	assert_eq(s.layout.vom_counts(config)[0], want, "cut in automatically, about one per 1,500 places")
	# each sits in a tile that holds an aisle-side spot
	var tiles: Array[Vector2i] = st.row_tiles(s.layout.pitch, 0)
	var ok_tiles := {}
	for u in st.vom_slots(float(tiles.size())):
		ok_tiles[tiles[clampi(int(u), 0, tiles.size() - 1)]] = true
	var st_map := s.layout.stand_tile_map()
	for f in s.layout.facilities:
		if config.facility_type(f.type_id).kind == "vom" and int(st_map.get(f.pos, -1)) == 0:
			assert_true(ok_tiles.has(f.pos), "beside an aisle")
	assert_ne(s.spread_voms(0, 999), "", "no more than the aisles have sides")


func test_a_small_stand_needs_no_vomitories() -> void:
	var s := Season.create(config, Layout.create(config, "v"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	s.club.fanbase = 30000.0
	s.layout.placed_voms = true
	s.layout.placed_gates = false
	assert_eq(s.build_stand(Stand.make("N", "terrace", 0, Stand.side_length("N", s.layout.pitch), 1)), "")
	assert_eq(s.layout.vom_counts(config)[0], -1, "none needed")
	assert_ne(s.build_facility(Facility.make("vomitory", s.layout.stands[0].row_tiles(s.layout.pitch, 0)[3])), "", "and none can be cut in")
	var r := MatchdaySim.run(config, s.layout, s.club, Fixture.make("X"), 3)
	assert_gt(r.attendance, 0, "fans walk straight up it")
