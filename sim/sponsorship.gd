class_name Sponsorship
extends RefCounted
## Sponsor deals. Each pays a fee per season, split over the league matches,
## for a number of seasons. What a sponsor offers depends on the division and
## the average home crowd. The shirt sponsor, kit supplier and official partners
## sign themselves; the stadium's naming rights are the player's choice among a
## few offers (longer deals pay a little more a season, some carry a clause).
## Deal: { kind, sponsor, fee, seasons, left, clause ("", "promo", "releg"), fresh }

## Average home crowd against what the division expects: floor .. cap.
static func crowd_factor(config: SimConfig, division: int, avg_crowd: float) -> float:
	var ref := float(config.division(division).get("sponsor_crowd", 1000.0))
	var fl := config.num("sponsorship/crowd_floor")
	return clampf(fl + (1.0 - fl) * avg_crowd / maxf(1.0, ref), fl, config.num("sponsorship/crowd_cap"))


## What a deal of this share is worth a season now.
static func value(config: SimConfig, division: int, avg_crowd: float, share: float) -> float:
	return float(config.division(division).get("sponsor_value", 0.0)) * share * crowd_factor(config, division, avg_crowd)


static func _rng(seed: int, season: int, salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, season, salt])
	return r


## A sponsor company not already on one of these deals.
static func _pick_company(config: SimConfig, rng: RandomNumberGenerator, taken: Array) -> String:
	var free: Array = []
	for id in config.sponsors:
		if not id in taken:
			free.append(id)
	if free.is_empty():
		free = config.sponsors.keys()
	return String(free[rng.randi_range(0, free.size() - 1)])


static func _taken(deals: Array) -> Array:
	var out: Array = []
	for d in deals:
		out.append(String((d as Dictionary)["sponsor"]))
	return out


## Signs an automatic deal (shirt, kit, partners) for each kind that has none.
static func fill_auto(config: SimConfig, deals: Array, seed: int, season: int, division: int, avg_crowd: float) -> void:
	for a in config.value("sponsorship/auto"):
		var ad: Dictionary = a
		var kind := String(ad["kind"])
		var have := false
		for d in deals:
			if String((d as Dictionary)["kind"]) == kind:
				have = true
		if have:
			continue
		var rng := _rng(seed, season, kind)
		var n := rng.randi_range(int(ad["min_len"]), int(ad["max_len"]))
		var fee := roundf(value(config, division, avg_crowd, float(ad["share"])) * (1.0 + rng.randf_range(-1.0, 1.0) * config.num("sponsorship/spread")) / 100.0) * 100.0
		deals.append({ "kind": kind, "sponsor": _pick_company(config, rng, _taken(deals)), "fee": fee, "seasons": n, "left": n, "clause": "", "fresh": false })


## This season's naming-rights offers (the same every time it's asked): fee a
## season, length, and maybe a clause. Longer deals pay a little more a season.
static func naming_offers(config: SimConfig, deals: Array, seed: int, season: int, division: int, avg_crowd: float, can_go_up: bool, can_go_down: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := _rng(seed, season, "naming")
	var base := value(config, division, avg_crowd, config.num("sponsorship/naming_share"))
	var taken := _taken(deals)
	var lo := config.integer("sponsorship/offer_min_len")
	var hi := config.integer("sponsorship/offer_max_len")
	for k in config.integer("sponsorship/offers"):
		# spread the lengths out: a short, a middling and a long one
		var span := hi - lo
		var n := clampi(lo + roundi(span * float(k) / maxf(1.0, config.integer("sponsorship/offers") - 1.0)) + rng.randi_range(-1, 1), lo, hi)
		var fee := base * (1.0 + config.num("sponsorship/length_bonus") * (n - 1)) * (1.0 + rng.randf_range(-1.0, 1.0) * config.num("sponsorship/spread"))
		var clause := ""
		if rng.randf() < config.num("sponsorship/clause_chance"):
			clause = "promo" if (can_go_up and (not can_go_down or rng.randf() < 0.6)) else ("releg" if can_go_down else "")
		if clause == "promo":
			fee *= config.num("sponsorship/promo_base")
		elif clause == "releg":
			fee *= config.num("sponsorship/releg_base")
		var id := _pick_company(config, rng, taken)
		taken.append(id)
		out.append({ "kind": "naming", "sponsor": id, "fee": roundf(fee / 100.0) * 100.0, "seasons": n, "left": n, "clause": clause, "fresh": true })
	return out


## A season has ended: clauses kick in on promotion or relegation, every deal
## has a season less to run, finished ones go. Returns the deals that ended.
static func end_season(config: SimConfig, deals: Array, promoted: bool, relegated: bool) -> Array:
	var ended: Array = []
	for d in deals.duplicate():
		var dd: Dictionary = d
		if promoted and String(dd["clause"]) == "promo":
			dd["fee"] = roundf(float(dd["fee"]) * (1.0 + config.num("sponsorship/promo_bonus")))
			dd["clause"] = ""
		elif relegated and String(dd["clause"]) == "releg":
			dd["fee"] = roundf(float(dd["fee"]) * (1.0 - config.num("sponsorship/releg_cut")))
			dd["clause"] = ""
		dd["left"] = int(dd["left"]) - 1
		dd["fresh"] = false
		if int(dd["left"]) <= 0:
			deals.erase(d)
			ended.append(dd)
	return ended


static func naming_deal(deals: Array) -> Dictionary:
	for d in deals:
		if String((d as Dictionary)["kind"]) == "naming":
			return d
	return {}


## Money per league match from all deals: { naming, deals }.
static func per_match(config: SimConfig, deals: Array) -> Dictionary:
	var matches := 2.0 * (config.integer("league/teams") - 1)
	var out := { "naming": 0.0, "deals": 0.0 }
	for d in deals:
		var dd: Dictionary = d
		var key := "naming" if String(dd["kind"]) == "naming" else "deals"
		out[key] = float(out[key]) + float(dd["fee"]) / matches
	return out


static func kind_name(config: SimConfig, kind: String) -> String:
	if kind == "naming":
		return "Stadium naming rights"
	for a in config.value("sponsorship/auto"):
		if String((a as Dictionary)["kind"]) == kind:
			return String((a as Dictionary)["name"])
	return kind


static func clause_text(clause: String, config: SimConfig) -> String:
	match clause:
		"promo": return "+%d%% if promoted" % roundi(config.num("sponsorship/promo_bonus") * 100.0)
		"releg": return "−%d%% if relegated" % roundi(config.num("sponsorship/releg_cut") * 100.0)
	return ""
