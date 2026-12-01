extends GutTest
## Sponsor deals: automatic shirt/kit/partner deals, naming-rights offers the
## player picks from, lengths, clauses, renewal at the club's new worth.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func _season(seed := 1) -> Season:
	var l := Layout.load_json("res://data/layouts/seated_bowl.json", config)
	var s := Season.create(config, l, seed)
	s.club.cash = 1e8
	return s


func _kinds(s: Season) -> Array:
	var out: Array = []
	for d in s.club.deals:
		out.append(String(d["kind"]))
	return out


func test_a_new_club_has_its_automatic_deals() -> void:
	var s := _season()
	for a in config.value("sponsorship/auto"):
		assert_has(_kinds(s), String(a["kind"]))
	assert_false("naming" in _kinds(s), "naming rights are the player's call")


func test_deals_are_worth_more_higher_up_and_with_bigger_crowds() -> void:
	assert_gt(Sponsorship.value(config, 1, 3000.0, 1.0), Sponsorship.value(config, 0, 3000.0, 1.0))
	assert_gt(Sponsorship.value(config, 0, 3000.0, 1.0), Sponsorship.value(config, 0, 300.0, 1.0))
	assert_eq(Sponsorship.crowd_factor(config, 0, 1e9), config.num("sponsorship/crowd_cap"), "capped")


func test_deals_pay_every_league_match_home_and_away() -> void:
	var s := _season()
	var home := false
	var away := false
	for i in 6:
		var r := s.play_next()
		if r.competition != "league":
			continue
		assert_gt(float(r.revenue["sponsorship"]), 0.0)
		home = home or r.home
		away = away or not r.home
	assert_true(home and away)


func test_naming_offers_wait_for_the_milestone_and_differ_in_length() -> void:
	var s := _season()
	assert_eq(s.naming_offers().size(), 0, "locked at first")
	assert_ne(s.sign_naming(0), "")
	s.club.peak_fanbase = 1e9
	var offers := s.naming_offers()
	assert_eq(offers.size(), config.integer("sponsorship/offers"))
	assert_eq(s.naming_offers(), offers, "the same offers every time they're asked")
	var lens := {}
	for o in offers:
		lens[int(o["seasons"])] = true
	assert_gt(lens.size(), 1, "short and long deals to choose between")


func test_signing_names_the_ground_and_cannot_be_broken() -> void:
	var s := _season()
	s.club.peak_fanbase = 1e9
	var o: Dictionary = s.naming_offers()[0]
	assert_eq(s.sign_naming(0), "")
	var sp: Dictionary = config.sponsors[String(o["sponsor"])]
	assert_eq(s.club.ground_name(config), "%s %s" % [sp["name"], sp["suffix"]])
	assert_eq(s.naming_offers().size(), 0, "no more offers while it runs")
	assert_ne(s.sign_naming(0), "", "one deal at a time")
	var r := s.play_next()
	while r.competition != "league":
		r = s.play_next()
	assert_gt(float(r.revenue["naming"]), 0.0)


func test_fans_grumble_only_in_the_first_season_of_a_new_name() -> void:
	var s := _season()
	s.club.peak_fanbase = 1e9
	var offers := s.naming_offers()
	var longest := 0
	for k in offers.size():
		if int(offers[k]["seasons"]) > int(offers[longest]["seasons"]):
			longest = k
	assert_eq(s.sign_naming(longest), "")
	assert_gt(int(Sponsorship.naming_deal(s.club.deals)["seasons"]), 1)
	var r := s.play_next()
	while not r.home:
		r = s.play_next()
	assert_true(r.naming_fresh)
	assert_lt(MatchdaySim.naming_penalty(config, r) * -1.0, 0.0)
	s.play_all()
	s.start_next_season()
	r = s.play_next()
	while not r.home:
		r = s.play_next()
	assert_false(r.naming_fresh, "used to it by the second season")
	assert_eq(MatchdaySim.naming_penalty(config, r), 0.0)


func test_deals_run_down_and_renew_at_the_new_worth() -> void:
	var s := _season()
	var before := {}
	for d in s.club.deals:
		before[String(d["kind"])] = int(d["left"])
	s.play_all()
	s.club.division = 1   # as if promoted: bigger deals when they're re-signed
	s.start_next_season()
	for d in s.club.deals:
		var k := String(d["kind"])
		if int(before[k]) == 1:
			assert_eq(int(d["left"]), int(d["seasons"]), "%s re-signed" % k)
		else:
			assert_eq(int(d["left"]), int(before[k]) - 1, "%s a season less to run" % k)
	assert_eq(_kinds(s).size(), (config.value("sponsorship/auto") as Array).size())


func test_a_promotion_clause_pays_more_after_going_up() -> void:
	var deals: Array = [{ "kind": "naming", "sponsor": "voltline", "fee": 100000.0, "seasons": 3, "left": 3, "clause": "promo", "fresh": true }]
	Sponsorship.end_season(config, deals, true, false)
	assert_almost_eq(float(deals[0]["fee"]), 100000.0 * (1.0 + config.num("sponsorship/promo_bonus")), 1.0)
	assert_eq(int(deals[0]["left"]), 2)
	var cut: Array = [{ "kind": "naming", "sponsor": "voltline", "fee": 100000.0, "seasons": 2, "left": 2, "clause": "releg", "fresh": false }]
	Sponsorship.end_season(config, cut, false, true)
	assert_almost_eq(float(cut[0]["fee"]), 100000.0 * (1.0 - config.num("sponsorship/releg_cut")), 1.0)


func test_old_saves_get_deals_and_keep_their_naming_sponsor() -> void:
	var s := _season()
	var d := s.to_save()
	d["club"].erase("deals")
	d["club"]["sponsor"] = "brightbank"
	var t := Season.from_save(config, JSON.parse_string(JSON.stringify(d)))
	assert_eq(String(Sponsorship.naming_deal(t.club.deals).get("sponsor", "")), "brightbank")
	assert_gt(t.club.deals.size(), 1)
