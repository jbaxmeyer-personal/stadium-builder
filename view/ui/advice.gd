class_name Advice
extends RefCounted
## What the fans wanted on a matchday and whether they got it, plus short tips on
## what to build and where. Reads a MatchdayReport only; never builds anything.

const KIND_NAMES := { "food": "Food", "drink": "Drinks", "restroom": "Toilets", "merch": "Club shop" }
const KIND_FIX := { "food": "a kiosk", "drink": "a bar", "restroom": "toilets", "merch": "a club shop" }


## One row per need: { id, name, wanted, met, queue (gave up queueing),
## none (nothing in reach / no room / no way in), map (kind for the needs map or "") }.
static func needs(r: MatchdayReport) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r == null or not r.home:
		return out
	var demand := 0
	for t in r.demand:
		demand += int(r.demand[t])
	var got := r.attendance + r.transport_turned_away
	out.append({ "id": "seats", "name": "A ticket", "wanted": maxi(demand, got), "met": got, "queue": 0, "none": maxi(0, demand - got), "map": "" })
	var reached := r.attendance + r.transport_turned_away
	out.append({ "id": "transport", "name": "Getting here", "wanted": reached, "met": r.attendance, "queue": 0, "none": r.transport_turned_away, "map": "" })
	var late := int(r.ingress.get("late", 0))
	out.append({ "id": "gates", "name": "In by kick-off", "wanted": r.attendance, "met": r.attendance - late, "queue": late, "none": 0, "map": "gates" })
	for kind in KIND_NAMES:
		if not r.halftime.has(kind):
			continue
		var h: Dictionary = r.halftime[kind]
		var w := int(h.get("wanting", 0))
		var unreach := int(h.get("unreachable", 0))
		var lost := int(h.get("lost", 0))
		out.append({ "id": kind, "name": KIND_NAMES[kind], "wanted": w, "met": maxi(0, w - lost), "queue": maxi(0, lost - unreach), "none": unreach, "map": kind })
	return out


## Ticket demand by kind of place: [{ type, name, wanted, sold, places, short }],
## the most turned away first. "short" = fans who wanted that kind of ticket and
## didn't get one (no room left, or the view/price put them off).
static func ticket_types(r: MatchdayReport) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r == null or not r.home:
		return out
	var sold := {}
	var places := {}
	for e in r.stands:
		var mix: Array = e.get("mix", [{ "type": e.get("type", ""), "capacity": e.get("capacity", 0), "attendance": e.get("attendance", 0) }])
		for mx in mix:
			var id := String((mx as Dictionary)["type"])
			sold[id] = int(sold.get(id, 0)) + int(mx["attendance"])
			places[id] = int(places.get(id, 0)) + int(mx["capacity"])
	for id in r.demand:
		var w := int(r.demand[id])
		var s := int(sold.get(id, 0))
		if w <= 0 and int(places.get(id, 0)) <= 0:
			continue
		out.append({ "type": String(id), "name": String(id).capitalize(), "wanted": maxi(w, s), "sold": s,
			"places": int(places.get(id, 0)), "short": maxi(0, w - s) })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["short"]) > int(b["short"]))
	return out


## Unmet share (0..1) of each stand for a need kind, from the report's needs map.
## Returns stand index -> { wanted, unmet }.
static func by_stand(r: MatchdayReport, kind: String) -> Dictionary:
	var out := {}
	if r == null:
		return out
	if kind == "gates":
		var per: Array = r.ingress.get("stands", [])
		for i in mini(per.size(), r.stands.size()):
			out[i] = { "wanted": int(r.stands[i].get("attendance", 0)), "unmet": int((per[i] as Dictionary).get("late", 0)) }
		return out
	for sec in r.needs_map:
		var k: Dictionary = sec["kinds"]
		if not k.has(kind):
			continue
		var si := int(sec["stand"])
		if not out.has(si):
			out[si] = { "wanted": 0, "unmet": 0 }
		out[si]["wanted"] = int(out[si]["wanted"]) + int(k[kind][0])
		out[si]["unmet"] = int(out[si]["unmet"]) + int(k[kind][1])
	return out


## Short tips, worst first: { text, need, stand (index or -1), weight (fans affected) }.
static func tips(r: MatchdayReport, layout: Layout) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if r == null or not r.home:
		return out
	for n in needs(r):
		var short := int(n["queue"]) + int(n["none"])
		if short <= maxi(20, roundi(0.03 * float(n["wanted"]))):
			continue
		var id := String(n["id"])
		var text := ""
		var stand := -1
		match id:
			"seats":
				var most := PackedStringArray()
				for tt in ticket_types(r):
					if int(tt["short"]) > maxi(20, roundi(0.1 * float(n["none"]))) and most.size() < 2:
						most.append("%s (%s)" % [String(tt["name"]).to_lower(), _n(int(tt["short"]))])
				if most.is_empty():
					text = "%s more fans wanted tickets. Build more seats: a new stand, extra rows or another tier." % _n(int(n["none"]))
				else:
					text = "%s more fans wanted tickets, mostly %s places. Build more of those: a new stand, extra rows, another tier or a stand changed over." % [_n(int(n["none"])), " and ".join(most)]
			"transport":
				text = "%s fans couldn't get here. Add a car park, bus stop or station." % _n(int(n["none"]))
			_:
				# the stand whose fans went without most
				var worst := 0
				var bs := by_stand(r, id)
				for si in bs:
					if int(bs[si]["unmet"]) > worst:
						worst = int(bs[si]["unmet"])
						stand = int(si)
				var where := (" behind the %s" % _side(layout, stand)) if stand >= 0 else ""
				if id == "gates":
					# say what actually held them up in the worst stand
					var cause := "gates"
					var per: Array = r.ingress.get("stands", [])
					if stand >= 0 and stand < per.size():
						cause = String((per[stand] as Dictionary).get("cause", "gates"))
					var at := " at the " + _side(layout, stand) if stand >= 0 else ""
					match cause:
						"stairs": text = "%s fans missed kick-off climbing to the upper tiers. Add stairs, escalators or a ramp%s." % [_n(short), at]
						"voms": text = "%s fans missed kick-off squeezing through the vomitories. Cut more vomitories into the %s." % [_n(short), _side(layout, stand) if stand >= 0 else "stands"]
						_: text = "%s fans missed kick-off. Add gates%s." % [_n(short), at]
				elif int(n["none"]) > int(n["queue"]):
					text = "%s fans had no %s near them. Put %s%s." % [_n(short), String(KIND_NAMES[id]).to_lower(), KIND_FIX[id], where]
				else:
					text = "%s fans gave up queueing for %s. Add %s%s." % [_n(short), String(KIND_NAMES[id]).to_lower(), KIND_FIX[id], where]
		out.append({ "text": text, "need": id, "stand": stand, "weight": short })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["weight"]) > int(b["weight"]))
	return out


static func _side(layout: Layout, i: int) -> String:
	if i < 0 or i >= layout.stands.size():
		return "ground"
	var names := { "N": "North stand", "S": "South stand", "E": "East stand", "W": "West stand",
		"NE": "NE corner", "NW": "NW corner", "SE": "SE corner", "SW": "SW corner" }
	return String(names.get(layout.stands[i].side, layout.stands[i].side))


static func _n(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


## Tips about the ground as it stands now (no match needed), most urgent first.
static func ground_tips(g: Season, config: SimConfig, cash: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var lay := g.layout
	if not lay.pitch_placed:
		out.append({ "text": "Place your pitch first: Stands > Pitch.", "need": "", "stand": -1, "weight": 1000000 })
		return out
	if lay.stands.is_empty():
		out.append({ "text": "Build a stand: nobody comes to watch an empty field.", "need": "", "stand": -1, "weight": 900000 })
		return out
	if lay.placed_gates:
		var gc := lay.gate_counts(config)
		for i in lay.stands.size():
			if gc[i] <= 0:
				out.append({ "text": "No gate reaches the %s, so nobody can get in. Place a Turnstile gate against its wall, or pave a path to it from a gate." % _side(lay, i), "need": "gates", "stand": i, "weight": 800000 })
	if lay.placed_voms:
		var vc := lay.vom_counts(config)
		for i in lay.stands.size():
			if vc[i] == 0:
				out.append({ "text": "The %s has no vomitories, so fans can't get from the concourse to their seats. Cut one in (Stands > Vomitory), about one per 3,500 places." % _side(lay, i), "need": "", "stand": i, "weight": 790000 })
		if lay.tunnel(config) == null and not lay.stands.is_empty():
			out.append({ "text": "No players' tunnel yet: place one in a side stand (Stands > Players' tunnel).", "need": "", "stand": -1, "weight": 600000 })
	var have := {}
	for f in lay.facilities:
		have[config.facility_type(f.type_id).kind] = true
	for kind in ["food", "restroom", "drink"]:
		if not have.has(kind):
			out.append({ "text": "No %s anywhere yet. Put %s on a concourse." % [String(KIND_NAMES[kind]).to_lower(), KIND_FIX[kind]], "need": kind, "stand": -1, "weight": 500000 })
	if lay.placed_gates:
		var acc := lay.gate_access(config)
		var speed := config.num("halftime/walk_tiles_per_minute")
		for i in lay.stands.size():
			if int(acc[i]["nearest"]) >= 0 and float(acc[i]["dist"]) / speed >= config.num("ingress/long_walk_min"):
				out.append({ "text": "Fans for the %s walk a long way from the nearest gate. A gate closer to it gets them in on time." % _side(lay, i), "need": "gates", "stand": i, "weight": 300000 })
	# a full house, travelling this division's way: which way runs out?
	var cap := lay.capacity_total(config)
	var tr := MatchdaySim.travel(config, lay.transport_modes(config), g.club.division, cap)
	var fix := { "walk": "Walkers are all used up: more fans must come by car, bus or rail.", "car": "Add a car park, multi-storey, taxi rank or garage.",
		"bus": "Add a bus stop.", "rail": "Add a subway or train station." }
	var name := { "walk": "walk in", "car": "drive", "bus": "come by bus", "rail": "come by train or subway" }
	for mo in ["car", "bus", "rail", "walk"]:
		var md: Dictionary = tr["modes"][mo]
		var short := int(md["want"]) - int(md["cap"])
		if short > maxi(50, roundi(0.05 * float(md["want"]))):
			out.append({ "text": "At a full house %s fans would %s but there's room for %s. %s" % [_n(int(md["want"])), name[mo], _n(int(md["cap"])), fix[mo]],
				"need": "transport", "stand": -1, "weight": short })
	# promotion needs the ground to meet the next division's grading
	var up := g.grading(g.club.division + 1)
	if not up.is_empty() and not g.grading_ok(g.club.division + 1) and g.league != null and (g.promotion_on_hold() or g.position() <= g.promoted_places() + 3):
		var miss := PackedStringArray()
		for it in up:
			if not bool(it["met"]):
				miss.append(String(it["text"]))
		out.append({ "text": "%s: the %s needs %s." % ["Promotion on hold until the ground is ready" if g.promotion_on_hold() else "You're in the promotion race, but to go up", String(config.division(g.club.division + 1)["name"]), "; ".join(miss)],
			"need": "", "stand": -1, "weight": 700000 if g.promotion_on_hold() else 350000 })
	if cash < 0.0:
		out.append({ "text": "The club is in debt and pays interest every match. Build less for a while, or raise ticket prices.", "need": "", "stand": -1, "weight": 400000 })
	return out


## Everything the advisor has to say: the ground now, then the last home match.
static func all_tips(g: Season, config: SimConfig, cash: float, last_home: MatchdayReport) -> Array[Dictionary]:
	var out := ground_tips(g, config, cash)
	var seen := {}
	for t in out:
		seen[String(t["need"])] = true
	for t in tips(last_home, g.layout):
		if not (String(t["need"]) in ["transport"] and seen.has("transport")):
			out.append(t)
	return out
