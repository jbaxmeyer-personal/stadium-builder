extends GutTest
## Curved stands: square to the pitch at the front, the back sweeping round
## (fewer rows towards the ends), capacity counting only the rows there.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func _season() -> Season:
	var s := Season.create(config, Layout.create(config, "c"), 1)
	s.club.cash = 1e9
	s.club.peak_fanbase = 1e9
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, Stand.side_length("N", s.layout.pitch), 10)), "")
	return s


func test_curve_loses_rows_at_the_ends_not_the_middle() -> void:
	var s := _season()
	var st := s.layout.stands[0]
	var cap := st.capacity(config.stand_type("seated"))
	assert_eq(s.set_curve(0, 4), "")
	assert_eq(st.depth_at(st.length / 2), st.depth, "full depth in the middle")
	assert_eq(st.depth_at(0), st.depth - 4, "shallower at the ends")
	assert_lt(st.capacity(config.stand_type("seated")), cap)
	assert_eq(st.tiles(s.layout.pitch).size(), st.lower_tiles(s.layout.pitch).size(), "single tier: footprint is the lower tier")


func test_front_row_stays_full_length() -> void:
	var s := _season()
	assert_eq(s.set_curve(0, 4), "")
	var st := s.layout.stands[0]
	assert_eq(st.row_tiles(s.layout.pitch, 0).size(), st.length)
	assert_lt(st.row_tiles(s.layout.pitch, st.depth - 1).size(), st.length, "the back row is shorter")


func test_upper_tiers_and_concourse_follow_the_curve() -> void:
	var s := _season()
	for k in 3:
		s.buy_land("N")
	assert_eq(s.set_tiers(0, 2), "")
	assert_eq(s.set_curve(0, 3), "")
	var st := s.layout.stands[0]
	var cap1 := st.tier_capacity(config.stand_type("seated"))
	assert_eq(st.capacity(config.stand_type("seated")), cap1 * 2)
	var tiles := {}
	for t in st.tiles(s.layout.pitch):
		assert_false(tiles.has(t), "no tile twice")
		tiles[t] = true
	for t in st.concourse_tiles(s.layout.pitch, 2):
		assert_false(tiles.has(t), "the concourse is behind the stand, not under it")
	var row: Array[Vector2i] = st.tier_row_tiles(s.layout.pitch, 1, st.depth - 1)
	assert_lt(row.size(), st.length)


func test_curve_limits_and_saves() -> void:
	var s := _season()
	assert_ne(s.set_curve(0, 99), "")
	assert_eq(s.set_curve(0, 2), "")
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save())))
	assert_eq(t.layout.stands[0].curve, 2)
	var old := s.to_save()
	(old["layout"]["stands"][0] as Dictionary).erase("curve")
	assert_eq(Season.from_save(config, JSON.parse_string(JSON.stringify(old))).layout.stands[0].curve, 0, "old saves: straight")


func test_a_corner_matches_its_neighbours() -> void:
	var s := _season()
	for side in ["N", "E"]:
		for k in 3:
			s.buy_land(side)
	assert_eq(s.build_stand(Stand.make("E", "seated", 0, Stand.side_length("E", s.layout.pitch), 10)), "")
	assert_eq(s.set_curve(0, 4), "")
	var cs := Stand.make_corner("NE", "seated", 3)
	assert_eq(s.build_stand(cs), "")
	var ci := s.layout.stands.size() - 1
	assert_eq(s.restyle_stand(0, "cantilever", "123456"), "")
	assert_eq(s.match_corner(ci), "")
	var c := s.layout.stands[ci]
	assert_eq(c.depth, 6, "as deep as the curved stand's end (10 - 4)")
	assert_eq(c.roof, "cantilever", "and its look")
	assert_ne(s.match_corner(0), "", "side stands don't")


func test_the_smooth_shell_is_saved_and_old_saves_have_none() -> void:
	var s := _season()
	s.layout.roof_ring = true
	s.layout.roof_shell = true
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save())))
	assert_true(t.layout.roof_shell)
	var old := s.to_save()
	(old["layout"] as Dictionary).erase("roof_shell")
	assert_false(Season.from_save(config, JSON.parse_string(JSON.stringify(old))).layout.roof_shell)


func test_shell_settings_save_and_old_saves_get_defaults() -> void:
	var s := _season()
	s.layout.roof_shell = true
	s.layout.shell["wave"] = 6.0
	s.layout.shell["name_on"] = true
	s.layout.shell["name"] = "VELODROME"
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save())))
	assert_eq(float(t.layout.shell["wave"]), 6.0)
	assert_eq(String(t.layout.shell["name"]), "VELODROME")
	assert_true(bool(t.layout.shell["arches"]), "defaults filled in")


func test_join_bowl_rounds_and_matches_corners_but_builds_none() -> void:
	var s := _season()
	for side in ["N", "E"]:
		for k in 3:
			s.buy_land(side)
	assert_eq(s.build_stand(Stand.make("E", "seated", 0, Stand.side_length("E", s.layout.pitch), 10)), "")
	assert_eq(s.build_stand(Stand.make_corner("NE", "seated", 3)), "")
	var n := s.layout.stands.size()
	var r := s.join_bowl()
	assert_eq(String(r["error"]), "")
	assert_eq(int(r["corners"]), 1)
	assert_eq((r["missing"] as Array).size(), 3)
	assert_eq(s.layout.stands.size(), n, "nothing new built")
	var c := s.layout.stands[n - 1]
	assert_eq(c.shape, "rounded")
	assert_eq(c.depth, 10)
	assert_true(s.layout.roof_ring)


func test_cosmetic_ground_settings_save_and_default() -> void:
	var s := _season()
	s.layout.sunken = 2.0
	s.layout.ad_height = 1.5
	s.layout.ad_runs = "goals"
	s.layout.tifo_side = "N"
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(s.to_save())))
	assert_eq(t.layout.sunken, 2.0)
	assert_eq(t.layout.ad_runs, "goals")
	assert_eq(t.layout.tifo_side, "N")
	var old := s.to_save()
	for k in ["sunken", "ad_height", "ad_runs", "tifo_side"]:
		(old["layout"] as Dictionary).erase(k)
	var u := Season.from_save(config, JSON.parse_string(JSON.stringify(old)))
	assert_eq(u.layout.sunken, 0.0)
	assert_eq(u.layout.ad_runs, "all")
	assert_true(config.site_items.has("bank") and config.site_items.has("bank_high"), "grass banks are landscaping")


func test_with_build_time_a_new_stand_opens_after_some_home_matches() -> void:
	var s := Season.create(config, Layout.create(config, "c"), 1)
	s.club.cash = 1e9
	s.club.fanbase = 30000.0
	s.layout.build_time = true
	assert_eq(s.build_stand(Stand.make("N", "seated", 0, Stand.side_length("N", s.layout.pitch), 6)), "")
	var st := s.layout.stands[0]
	assert_gt(st.building, 0)
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	assert_eq(r.attendance, 0, "nobody in while it's being built")
	while st.building > 0 and not s.is_over():
		s.play_next()
	assert_eq(st.building, 0, "it opens")
	s.layout.build_time = false
	assert_eq(s.build_stand(Stand.make("S", "seated", 0, Stand.side_length("S", s.layout.pitch), 4)), "")
	assert_eq(s.layout.stands[1].building, 0, "instant when build time is off")
