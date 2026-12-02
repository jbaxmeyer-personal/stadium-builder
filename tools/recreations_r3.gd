extends SceneTree
## Round 3 recreations: Celtic Park, Stade Vélodrome, San Mamés.
## --ground=celtic|marseille|bilbao  --shot=aerial|inside|outside
var main
var g: Season
var p: Rect2i
var c: Vector3


func _init() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


var _cam_args: Array = []
var _tifo_close := false


func _cam(yaw: float, pitch: float, dist: float, target: Vector3) -> void:
	_cam_args = [yaw, pitch, dist, target]
	main.camera.yaw = deg_to_rad(yaw); main.camera.pitch = deg_to_rad(pitch)
	main.camera.distance = dist; main.camera.target = target; main.camera.snap()


func _shot(name: String) -> void:
	for i in 12:
		main.ui.hover_tip("")
		main.renderer.clear_overlay()   # no hover highlight under the (virtual) mouse
		if i == 6:
			print("  cam before re-apply: ", rad_to_deg(main.camera.yaw), " ", main.camera.distance, " view ", main.get("view_mode"))
			_cam(_cam_args[0], _cam_args[1], _cam_args[2], _cam_args[3])
		await process_frame
	root.get_texture().get_image().save_png("/tmp/claude-0/recreate/%s.png" % name)
	print("shot ", name)


func _err(e: String, what: String) -> void:
	if e != "":
		print("  ! ", what, ": ", e)


func _fresh(name: String, c1: Color, c2: Color, surroundings: String) -> void:
	main._set_game(main._new_game())
	g = main.game
	g.club.cash = 1e10
	g.club.peak_fanbase = 1e9
	g.club.club_name = name
	g.club.primary_color = c1
	g.club.secondary_color = c2
	g.layout.surroundings = surroundings
	g.layout.placed_gates = false   # automatic entrances: the gates aren't what these shots are about
	for side in ["N", "S", "E", "W"]:
		for k in 3:
			g.buy_land(side)
	p = g.layout.pitch
	c = Vector3(p.get_center().x, 0, p.get_center().y)


func _stand(side: String, type: String, depth: int, tiers: int, roof: String, seat: String, o := {}) -> int:
	var L := Stand.side_length(side, p)
	_err(g.build_stand(Stand.make(side, type, 0, L, depth)), "build " + side)
	var i := g.layout.stands.size() - 1
	if tiers > 1:
		_err(g.set_tiers(i, tiers), "tiers " + side)
	_err(g.restyle_stand(i, roof, seat), "roof " + side)
	if o.has("rake"):
		_err(g.set_stand_shape(i, o["rake"], o.get("plinth", 0.35), o.get("concourse", 0)), "shape " + side)
	if o.has("overhang"):
		_err(g.set_overhang(i, o["overhang"]), "overhang " + side)
	if o.has("curve"):
		_err(g.set_curve(i, o["curve"]), "curve " + side)
	if o.has("facade"):
		g.layout.stands[i].facade = o["facade"]
	for k in ["paint", "roof_shape", "name", "detail", "seats", "logo", "tier_front", "uplight", "windows", "split", "entrances", "display", "flags", "banners"]:
		if o.has(k):
			_err(g.set_stand_extra(i, k, o[k]), k + " " + side)
	for sg in o.get("signs", []):
		_err(g.add_stand_sign(i, sg), "sign " + side)
	return i


func _corners(type: String, depth: int, roof: String, seat: String, o := {}) -> void:
	for cn in Stand.CORNERS:
		var cs := Stand.make_corner(cn, type, depth)
		cs.shape = "rounded"
		_err(g.build_stand(cs), "corner " + cn)
		var i := g.layout.stands.size() - 1
		if o.has("facade"):
			g.layout.stands[i].facade = o["facade"]
		_err(g.set_corner_roundness(i, o.get("roundness", 1.0)), "roundness")
		if int(o.get("tiers", 1)) > 1:
			_err(g.set_tiers(i, o["tiers"]), "corner tiers " + cn)
			if int(o.get("overhang", 0)) > 0:
				_err(g.set_overhang(i, o["overhang"]), "corner overhang " + cn)
		_err(g.restyle_stand(i, roof, seat), "corner roof")
		if bool(o.get("match", false)):
			_err(g.match_corner(i), "match " + cn)
		for k in ["paint", "roof_shape", "seats", "uplight", "detail"]:
			if o.has(k):
				_err(g.set_stand_extra(i, k, o[k]), "corner " + k)


## Vomitories spread along every stand's front row, about one per 1,200 places,
## and the players' tunnel in the middle of the given stand.
func _voms_and_tunnel(tunnel_stand: int) -> void:
	var lay := g.layout
	var cfg: SimConfig = main.config
	var mid: Array[Vector2i] = lay.stands[tunnel_stand].row_tiles(p, 0)
	var t := mid[mid.size() / 2]
	_err(g.build_facility(Facility.make("tunnel", t)), "tunnel")
	for i in lay.stands.size():
		var s := lay.stands[i]
		var want := clampi(ceili(s.capacity(cfg.stand_type(s.type_id)) / 1200.0), 2, 12)
		_err(g.spread_voms(i, want), "voms " + s.side)


## A bowl piece on a stand (video board, ribbon, press box...): first tile that takes it.
func _bowl(id: String, stand: int, row := 0, at := 0.5) -> void:
	var st: Stand = g.layout.stands[stand]
	row = mini(row, st.footprint_depth() - 1)   # the back of shallower stands
	var tiles: Array[Vector2i] = st.row_tiles(p, row)
	var n := tiles.size()
	var order: Array[int] = []
	for k in n:
		order.append(k)
	var mid := int(at * (n - 1))
	order.sort_custom(func(a: int, b: int) -> bool: return absi(a - mid) < absi(b - mid))
	var last := ""
	for k in order:
		last = g.build_facility(Facility.make(id, tiles[k]))
		if last == "":
			return
	print("  ! ", id, " on ", g.layout.stands[stand].side, ": ", last)


## Something outside, near a point: the first free tile in a spiral.
func _outside(id: String, near: Vector2i) -> int:
	for r in 14:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				if g.build_facility(Facility.make(id, near + Vector2i(dx, dy))) == "":
					return g.layout.facilities.size() - 1
	print("  ! no room for ", id)
	return -1


func _full_house() -> void:
	g.club.division = main.config.divisions.size() - 1   # top flight: no division cap on the crowd
	g.club.fanbase = 2e6
	main.config.tuning["transport"]["walk_pool"] = 1e7   # transport isn't what these shots are about
	main.config.tuning["transport"]["switch_share"] = 1.0
	var r: MatchdayReport = g.play_next()
	while not r.home:
		r = g.play_next()
	print("  attendance ", r.attendance, " late ", r.ingress.get("late", 0))
	main.last_report = r
	main._matchday_show(r)
	main._md_kill()   # no matchday camera sweep: the shots set their own camera
	main.md_saved_cam = {}
	main._refresh()
	main.ui.md_panel.visible = false
	main.ui.result_card.visible = false


func _run() -> void:
	await process_frame
	if main.ui.menu:
		main.ui.menu.queue_free()
	main.ui._guide_finish()
	var which := "celtic"
	var shot := "aerial"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ground="):
			which = a.get_slice("=", 1)
		if a.begins_with("--shot="):
			shot = a.get_slice("=", 1)
	var main_stand := 0
	var night := false
	match which:
		"celtic":
			_fresh("Glasgow Celts", Color(0.0, 0.5, 0.25), Color(0.97, 0.97, 0.97), "town")
			# white roofs on green steel, pale grey cladding behind
			var ce := { "roof": "e2e4e5", "roof_mat": "metal_sheet", "fascia": "f4f4f2", "steel": "8a9096", "wall_mat": "cladding", "wall": "1f8a4c", "trim_mat": "cladding", "trim": "1f8a4c", "band": "f2f2f2" }
			# the grey steel frame stands up over the white roofs
			var crs := { "reach": 1.1, "columns": "none", "fascia_h": 0.9, "back": "closed", "top_truss": "space_frame", "truss_h": 1.6 }
			var det := { "seat_style": "tipup", "rail": "1d6b3a", "front_style": "wall" }
			# the big two-tier North stand with the club's name along the roof
			_stand("N", "seated", 10, 2, "cantilever", "0f6b37", { "paint": ce, "roof_shape": crs, "overhang": 3, "rake": 34.0, "detail": det,
				"name": { "on": true, "text": "CELTIC FOOTBALL CLUB 1888", "where": "roof", "color": "1d6b3a", "font": "classic", "size": "L" },
				"seats": { "pattern": "text", "text": "CELTIC", "color2": "f2f2f2", "scale": 1.4, "tier": -1 },
				"signs": [{ "kind": "text", "surface": "back", "text": "CELTIC PARK", "u": 0.5, "v": 0.6, "scale": 3.2, "mount": "letters", "font": "classic", "color": "ffffff" }], "tier_front": { "style": "led" },
				"facade": "panels" })
			# Lisbon Lions (east) and Jock Stein (west) ends
			_stand("E", "seated", 9, 2, "cantilever", "0f6b37", { "paint": ce, "roof_shape": crs, "overhang": 2, "rake": 33.0, "detail": det, "facade": "panels",
				"seats": { "pattern": "text", "text": "LIONS 67", "color2": "f2f2f2" } })
			_stand("W", "seated", 9, 2, "cantilever", "0f6b37", { "paint": ce, "roof_shape": crs, "overhang": 2, "rake": 33.0, "detail": det, "facade": "panels",
				"seats": { "pattern": "stripes", "color2": "f2f2f2" } })
			# the older single-tier main stand: red-brick frontage, glass entrance, statues outside
			main_stand = _stand("S", "seated", 7, 1, "cantilever", "0f6b37", { "paint": { "roof": "e2e4e5", "roof_mat": "metal_sheet", "steel": "1d6b3a", "wall_mat": "brick", "trim_mat": "sandstone", "trim": "e8dcc0", "band": "1d6b3a" },
				"roof_shape": { "reach": 1.05, "columns": "none", "top_truss": "long", "truss_h": 0.8, "back": "open", "own_height": true },
				"facade": "heritage", "detail": det,
				"seats": { "pattern": "stripes", "color2": "f2f2f2" },
				"name": { "on": true, "text": "CELTIC FOOTBALL CLUB", "where": "wall", "color": "e8dcc0", "font": "classic", "mount": "letters", "light": "halo" },
				"logo": { "on": true, "where": "centre", "mount": "solid" },
				"windows": { "style": "tall", "lit": true } })
			_corners("seated", 8, "cantilever", "0f6b37", { "paint": ce.merged({ "wall_mat": "glass", "wall": "4a6a5a" }, true), "tiers": 2, "overhang": 2, "roundness": 0.45, "roof_shape": crs, "facade": "glass", "detail": det, "match": true })
			g.layout.roof_ring = true
			g.set_ring_reach(1.05)
			g.set_floodlights("roof")
			g.set_sky("cloudy")
			g.set_pitch_pattern("wide_stripes")
			g.set_crowd_culture("british")
			g.layout.tifo = "bands"
			_voms_and_tunnel(main_stand)
			_bowl("ribbon_board", 0, 6)
			_bowl("press_box", main_stand, 7)
			_bowl("directors_box", main_stand, 6, 0.4)
			_bowl("video_board", 4, 8)
			_bowl("video_board", 7, 8)
			var front := Vector2i(int(c.x), p.end.y + 22)
			_outside("statue", front + Vector2i(-6, 0))
			_outside("statue", front + Vector2i(6, 0))
			_outside("club_gates", front)
			_outside("megastore", front + Vector2i(-18, 0))
		"marseille":
			_fresh("Olympique Phoceen", Color(0.2, 0.62, 0.86), Color(0.98, 0.98, 0.98), "city")
			# the white membrane roof rolling round the bowl in waves
			var om := { "roof": "f2f3f3", "roof_mat": "paint", "fascia": "f4f5f5", "steel": "f0f0f0", "wall_mat": "paint", "wall": "f2f2f0", "trim_mat": "paint", "trim": "f2f2f0", "band": "f2f2f0" }
			# the roof's white skin comes down over the outside of every stand
			var ors := { "reach": 1.2, "columns": "none", "fascia_h": 0.25, "back": "drape", "top_truss": "none" }
			var det := { "seat_style": "bucket", "front_style": "glass" }
			# the Virages: steep single-tier ends where the ultras stand
			_stand("E", "seated", 17, 1, "cantilever", "2a9fd8", { "paint": om, "roof_shape": ors, "rake": 36.0, "facade": "panels", "detail": det, "curve": 6,
				"seats": { "pattern": "text", "text": "MARSEILLE", "color2": "f8f8f8", "scale": 1.2 }, "banners": { "on": true }, "flags": { "on": true } })
			_stand("W", "seated", 17, 1, "cantilever", "2a9fd8", { "paint": om, "roof_shape": ors, "rake": 36.0, "facade": "panels", "detail": det, "curve": 6,
				"seats": { "pattern": "stripes", "color2": "f8f8f8" }, "banners": { "on": true }, "flags": { "on": true } })
			# Jean-Bouin and Ganay: the two-tier sides
			main_stand = _stand("S", "seated", 12, 2, "cantilever", "f8f8f8", { "paint": om, "roof_shape": ors, "overhang": 2, "rake": 32.0, "facade": "panels", "detail": det, "curve": 4,
				"seats": { "pattern": "text", "text": "MASSILIA", "u": 0.3, "color2": "2a9fd8" }, "tier_front": { "style": "led" } })
			_stand("N", "seated", 12, 2, "cantilever", "2a9fd8", { "paint": om, "roof_shape": ors, "overhang": 2, "rake": 32.0, "facade": "panels", "detail": det, "curve": 4,
				"seats": { "pattern": "blocks", "color2": "f8f8f8" }, "tier_front": { "style": "led" },
				"name": { "on": true, "text": "STADE VELODROME", "where": "wall", "color": "2a9fd8", "font": "future", "mount": "letters", "light": "halo" } })
			_corners("seated", 12, "cantilever", "2a9fd8", { "paint": om, "tiers": 1, "roundness": 1.0, "roof_shape": ors, "facade": "panels", "detail": det, "match": true })
			g.layout.roof_ring = true
			g.layout.roof_shell = true   # one smooth white shell over the whole bowl
			# high over the long sides, dipping behind the goals; the name across the outside
			g.layout.shell = { "square": 2.8, "wave": 6.0, "hem": 0.4, "cushion": 1.4, "color": "", "arches": true,
				"name_on": true, "name": "STADE VELODROME", "name_color": "5a5f66" }
			g.set_ring_reach(0.85)
			g.set_floodlights("roof")
			g.set_sky("clear")
			g.set_pitch_pattern("stripes")
			g.set_crowd_culture("ultras")
			# the big card mosaic: crest and star on the Virage, the whole ground in stripes
			g.layout.tifo = "mosaic_crest"
			g.layout.tifo_text = "OLYMPIQUE MARSEILLE"
			g.layout.tifo_ground = true
			g.layout.tifo_side = "W"   # the Virage Sud
			g.layout.pyro_color = "ff3a1a"
			_voms_and_tunnel(main_stand)
			_bowl("ribbon_board", main_stand, 6)
			_bowl("press_box", main_stand, 8)
			_bowl("video_board", 4, 6)
			_bowl("video_board", 7, 6)
			_outside("fan_park", Vector2i(int(c.x), p.position.y - 26))
		"bilbao":
			_fresh("Bizkaia Lions", Color(0.8, 0.06, 0.13), Color(0.98, 0.98, 0.98), "city")
			# a white ETFE skin all round, lit red on match nights
			var sm := { "roof": "eef0f2", "roof_mat": "metal_sheet", "fascia": "ffffff", "steel": "e8eaec", "wall_mat": "etfe_ribs", "wall": "f6f6f6", "trim_mat": "etfe_ribs", "trim": "f6f6f6", "band": "f6f6f6", "glow": "ff2a3a" }
			var srs := { "reach": 1.15, "columns": "none", "fascia_h": 0.5, "back": "closed", "ends": "closed" }
			var det := { "seat_style": "bucket", "front_style": "wall", "rail": "e8eaec" }
			var up := { "on": true, "color": "ff1a2a", "spacing": 3.0 }
			main_stand = _stand("N", "seated", 5, 3, "cantilever", "c8102e", { "paint": sm, "roof_shape": srs, "overhang": 1, "rake": 34.0, "facade": "panels", "detail": det, "uplight": up,
				"seats": { "pattern": "text", "text": "ATHLETIC", "color2": "f6f6f6", "u": 0.28 }, "tier_front": { "style": "led" } })
			_stand("S", "seated", 5, 3, "cantilever", "c8102e", { "paint": sm, "roof_shape": srs, "overhang": 1, "rake": 34.0, "facade": "panels", "detail": det, "uplight": up,
				"seats": { "pattern": "stripes", "color2": "f6f6f6" }, "tier_front": { "style": "led" } })
			for side in ["E", "W"]:
				_stand(side, "seated", 5, 3, "cantilever", "c8102e", { "paint": sm, "roof_shape": srs, "overhang": 1, "rake": 34.0, "facade": "panels", "detail": det, "uplight": up,
					"seats": { "pattern": "text" if side == "S" else "plain", "text": "LEHOIAK", "color2": "f6f6f6" } })
			_corners("seated", 5, "cantilever", "c8102e", { "paint": sm, "tiers": 3, "overhang": 1, "roundness": 0.5, "roof_shape": srs, "facade": "panels", "detail": det, "uplight": up, "match": true })
			g.layout.roof_ring = true
			g.set_ring_reach(1.15)
			g.set_floodlights("roof")
			g.set_sky("clear")
			g.set_pitch_pattern("stripes")
			g.set_crowd_culture("british")
			g.layout.tifo = "stripes"
			_voms_and_tunnel(main_stand)
			_bowl("ribbon_board", main_stand, 12)
			_bowl("press_box", main_stand, 13)
			_bowl("video_board", 4, 8)
			_bowl("video_board", 7, 8)
			night = true
	if shot == "save":
		# a famous ground to open in the game (Main menu > Famous grounds): sane
		# money and crowd, everything the build set up kept
		g.club.cash = 3e6
		g.club.division = main.config.divisions.size() - 1
		g.club.fanbase = float(g.layout.capacity_total(main.config)) * 1.15
		g.club.peak_fanbase = g.club.fanbase
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/famous"))
		var path := ProjectSettings.globalize_path("res://data/famous/%s.json" % which)
		print("save ", g.save_file(path), " ", path, " places ", g.layout.capacity_total(main.config))
		quit(0)
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tifo="):
			g.layout.tifo = a.get_slice("=", 1)
	main._plan_base = {}   # as if the plan was confirmed: no blueprint marks
	main._refresh()
	main._show_plan()
	main.ui._close_tray()
	_full_house()
	main._set_night(night or shot.ends_with("night"))
	main._set_weather("clear")
	main.renderer.set_surroundings_visible(shot != "inside")
	main.renderer.matchday_live = true
	main.renderer.set_crowd_moment(1.0, 0.0)
	main.renderer.show_stand_labels = false
	main.hover = Vector2i(-99, -99)
	main.ui.visible = false
	var ms: Stand = g.layout.stands[main_stand]
	if shot == "tifo":
		# look at the stand holding up the cards
		var ti: int = main.renderer.tifo_stand(g.layout, main.config, main.last_report)
		print("  tifo stand ", ti, " kind ", g.layout.tifo)
		if ti >= 0:
			ms = g.layout.stands[ti]
		shot = "inside"
		_tifo_close = true
	match shot:
		"aerial":
			_cam(35, -36, 115, c)
		"inside", "inside_night":
			# from the front of the stand opposite the main stand, looking across at it
			var yaw_of := { "S": 0.0, "E": 90.0, "N": 180.0, "W": 270.0 }
			var opp := { "S": "N", "N": "S", "E": "W", "W": "E" }
			var dir := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(float(yaw_of[ms.side])))
			var half := p.size.y / 2.0 if ms.side in ["N", "S"] else p.size.x / 2.0
			_cam(float(yaw_of[opp[ms.side]]) + (4.0 if _tifo_close else 12.0), -9 if not _tifo_close else -20, (half * 2.0 + 1.0) * (1.25 if _tifo_close else 1.0), c + dir * (half - 2.0) + Vector3(0, 4, 0))
		"outside", "night":
			var ext := { "N": 180.0, "S": 0.0, "E": 90.0, "W": 270.0 }
			_cam(float(ext.get(ms.side, 0.0)) + 20.0, -9, 95, c + Vector3(0, 6, 0))
	await process_frame
	for st in g.layout.stands: print("  stand ", st.side, " roof ", st.roof, " tiers ", st.tiers)
	print("  cam at ", main.camera.global_position, " target ", main.camera.target, " pitch centre ", c, " main stand ", ms.side, " aabb ", main.renderer.stand_aabb(ms, p))
	await _shot("R3_%s_%s" % [which, "tifo" if OS.get_cmdline_user_args().has("--shot=tifo") else shot])
	quit(0)
