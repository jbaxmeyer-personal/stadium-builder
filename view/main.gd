extends Node3D
## Playable 3D view. Reads sim state, sends player commands to Season.
## No game rules live here; StadiumRenderer draws, OrbitCamera moves.

const NEW_STAND_LENGTH := 6
const EXTEND_STEP := 2
const SNAP_GAP := 4
const AUTOSAVE := "user://autosave.json"
const SAVE_SLOT := "user://save1.json"
const StadiumRenderer := preload("res://view/stadium_renderer.gd")
const OrbitCamera := preload("res://view/orbit_camera.gd")
const CrowdAudio := preload("res://view/crowd_audio.gd")
const GameUI := preload("res://view/ui/game_ui.gd")

var config: SimConfig
var game: Season
var tool := "select"   # nothing happens on a click until you pick something to build
var moving := -1        # with tool "move": the facility being carried to a new spot
var selected := -1            # selected stand index
var selected_fac := -1        # selected facility index
var layer := "stadium"        # stadium / concourse / underground
var level := 0                # concourse level being viewed (0 = ground)
var hover := Vector2i(-1, -1)
var last_report: MatchdayReport
var show_details := false

var renderer: StadiumRenderer
var camera: Camera3D
var crowd_audio: CrowdAudio
var sfx: Sfx
var music: Music
var env: Environment
var sky_mat: ProceduralSkyMaterial
var day_sky: PanoramaSkyMaterial
var sun: DirectionalLight3D
var md_tween: Tween
var ui: GameUI
var md_saved_cam := {}
var _world_sig := 0
var _static_plot := Rect2i()
var _static_sig := ""


func _ready() -> void:
	config = SimConfig.load_default()
	var saved := Season.load_file(config, AUTOSAVE)
	game = saved if saved != null else _new_game()
	_build_world()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	ui = GameUI.new(self)
	canvas.add_child(ui)
	_refresh()
	has_autosave = saved != null
	apply_settings()
	ui.open_menu(false)
	if saved != null:
		_say("Welcome back! Season %d, %s fans." % [game.season_number, _n(game.club.fanbase)])


func _new_game() -> Season:
	var l := Layout.create(config, "My Stadium")   # the pitch starts in the middle; it can be moved
	l.placed_gates = true   # fans get in through the gates the player puts down
	l.placed_voms = true    # and reach their seats through the vomitories the player cuts in
	l.net_pattern = "square"   # goals come with nets (old saves keep theirs)
	return Season.create(config, l, int(Time.get_unix_time_from_system()))


func _move_pitch(at: Vector2i) -> void:
	var was := game.layout.pitch_placed
	var err := game.place_pitch(at)
	_report_err(err)
	if err == "":
		_say("The pitch is down! Now pick a stand and drag out from the touchline." if not was else "Pitch moved.")
		_set_tool("select")
		ui.tool_dropped()
		_autosave()
	_refresh()


func _set_game(g: Season) -> void:
	game = g
	_plan_base = {}
	if ui.mode == "build":
		plan_begin()
	selected = -1
	last_report = game.reports[-1] if not game.reports.is_empty() else null
	selected_fac = -1
	_world_sig = 0
	ui.rebuild_dock()
	_refresh()


var _backup_round := -1


func _autosave() -> void:
	save_game(AUTOSAVE)
	# after each match, keep the last three games' worth of saves as backups
	var r := game.reports.size() + game.season_number * 1000
	if r != _backup_round:
		_backup_round = r
		var dir := AUTOSAVE.get_base_dir()
		for k in [2, 1]:
			var a := dir.path_join("autosave_backup_%d.json" % k)
			var b := dir.path_join("autosave_backup_%d.json" % (k + 1))
			if FileAccess.file_exists(a):
				DirAccess.copy_absolute(a, b)
		DirAccess.copy_absolute(AUTOSAVE, dir.path_join("autosave_backup_1.json"))


## F12: save a screenshot (in the user folder, screenshots/).
func screenshot() -> void:
	var dir := "user://screenshots"
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("stadium_%s.png" % Time.get_datetime_string_from_system().replace(":", "-"))
	get_viewport().get_texture().get_image().save_png(path)
	_say("Screenshot saved: %s" % ProjectSettings.globalize_path(path))


var _bookmarks := {}


## Ctrl+1..4 remembers the view; 1..4 flies back to it.
func bookmark(slot: int, save: bool) -> void:
	if save:
		_bookmarks[slot] = { "yaw": camera.yaw, "pitch": camera.pitch, "distance": camera.distance, "target": camera.target }
		_say("View %d saved. Press %d to come back to it." % [slot, slot])
	elif _bookmarks.has(slot):
		var b: Dictionary = _bookmarks[slot]
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		tw.tween_property(camera, "yaw", float(b["yaw"]), 0.6)
		tw.tween_property(camera, "pitch", float(b["pitch"]), 0.6)
		tw.tween_property(camera, "distance", float(b["distance"]), 0.6)
		tw.tween_property(camera, "target", b["target"], 0.6)


# --- World ------------------------------------------------------------------

## Daytime sky presets: an HDRI (Poly Haven, CC0) that also lights the scene,
## and a sun that matches it. "haze" is how thick the far haze ring gets (0-1). Night and bad weather override these.
const SKIES := {
	"sunny": { "hdri": "partly_cloudy_1k", "sun_rot": Vector3(-38, -135, 0), "sun_col": Color(1.0, 0.92, 0.8), "sun": 1.35,
		"ambient": 0.45, "exposure": 0.8, "fog": Color(0.68, 0.74, 0.82), "haze": 0.75, "sky": 0.8, "shadow": 1.0 },
	"cloudy": { "hdri": "farm_field_puresky", "sun_rot": Vector3(-45, -125, 0), "sun_col": Color(1.0, 0.95, 0.88), "sun": 0.95,
		"ambient": 0.55, "exposure": 0.85, "fog": Color(0.7, 0.74, 0.78), "haze": 0.82, "sky": 0.9, "shadow": 0.8 },
	"overcast": { "hdri": "kloofendal_overcast_puresky", "sun_rot": Vector3(-60, -120, 0), "sun_col": Color(0.92, 0.94, 1.0), "sun": 0.35,
		"ambient": 0.85, "exposure": 0.95, "fog": Color(0.66, 0.68, 0.7), "haze": 0.9, "sky": 1.0, "shadow": 0.45 },
	"golden": { "hdri": "belfast_sunset_puresky", "sun_rot": Vector3(-14, -105, 0), "sun_col": Color(1.0, 0.72, 0.45), "sun": 1.6,
		"ambient": 0.4, "exposure": 0.75, "fog": Color(0.7, 0.62, 0.55), "haze": 0.7, "sky": 0.9, "shadow": 1.0 },
	"dusk": { "hdri": "belfast_sunset_puresky", "sun_rot": Vector3(-2, -100, 0), "sun_col": Color(1.0, 0.5, 0.38), "sun": 0.18,
		"ambient": 0.12, "exposure": 0.7, "fog": Color(0.32, 0.26, 0.34), "haze": 0.8, "sky": 0.22, "shadow": 0.5 },
}

var sky_name := "sunny"


func _build_world() -> void:
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.16, 0.24, 0.45)
	sky_mat.sky_horizon_color = Color(0.85, 0.62, 0.45)
	sky_mat.ground_horizon_color = Color(0.35, 0.33, 0.3)
	sky_mat.ground_bottom_color = Color(0.12, 0.12, 0.12)
	sky_mat.sun_angle_max = 20.0
	day_sky = PanoramaSkyMaterial.new()
	var sky := Sky.new()
	sky.sky_material = day_sky
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# filmic look: ACES, slightly lower saturation so nothing looks like plastic
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.adjustment_enabled = true
	# a crisp, slightly rich grade like Cities: Skylines (not washed out)
	env.adjustment_contrast = 1.14
	env.adjustment_saturation = 1.08
	env.adjustment_brightness = 0.98
	# contact shadows and bounce light: everything sits in its own soft shadow
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.8
	env.ssao_power = 1.6
	env.ssao_detail = 0.8
	env.ssao_light_affect = 0.15
	env.ssil_enabled = true
	env.ssil_radius = 2.0       # a wide radius smears and swims across big walls as the view moves
	env.ssil_intensity = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	# haze as a ring: none around the ground, building up toward the horizon
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_curve = 1.6
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 220.0
	sun.directional_shadow_split_1 = 0.06
	sun.directional_shadow_split_2 = 0.16
	sun.directional_shadow_split_3 = 0.4
	sun.directional_shadow_blend_splits = true
	# enough bias that the coarser cascades don't speckle walls (shadow acne
	# crawls across them while the camera moves)
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 2.0
	sun.shadow_blur = 1.6
	sun.light_angular_distance = 0.8   # soft penumbra
	add_child(sun)
	_apply_sky(game.layout.sky)

	camera = OrbitCamera.new()
	camera.target = Vector3(config.integer("plot/width") / 2.0, 0, config.integer("plot/height") / 2.0)
	camera.bounds = Rect2(game.layout.plot)
	add_child(camera)

	crowd_audio = CrowdAudio.new()
	add_child(crowd_audio)
	sfx = Sfx.new()
	add_child(sfx)
	music = Music.new()
	var mcfg := ConfigFile.new()
	mcfg.load("user://settings.cfg")
	music.muted = not bool(mcfg.get_value("audio", "music", true))
	add_child(music)
	crowd_audio.ambient(0.3)

	renderer = StadiumRenderer.new()
	add_child(renderer)
	renderer.build_static(game.layout)
	camera.ground = renderer.terrain_h
	camera.snap()


# --- Views, matchday ------------------------------------------------------

const KITS := [
	["Reds", Color(0.75, 0.08, 0.10), Color(0.97, 0.97, 0.97)],
	["Blues", Color(0.08, 0.25, 0.70), Color(0.97, 0.97, 0.97)],
	["Claret & Blue", Color(0.48, 0.08, 0.20), Color(0.45, 0.70, 0.90)],
	["Black & White", Color(0.08, 0.08, 0.08), Color(0.97, 0.97, 0.97)],
	["Yellow & Black", Color(0.98, 0.80, 0.10), Color(0.08, 0.08, 0.08)],
	["Greens", Color(0.05, 0.50, 0.25), Color(0.97, 0.97, 0.97)],
	["Tangerine", Color(0.96, 0.45, 0.08), Color(0.08, 0.08, 0.08)],
	["Sky Blue", Color(0.42, 0.68, 0.90), Color(0.97, 0.97, 0.97)],
]


func _max_tiers() -> int:
	var m := 1
	for s in game.layout.stands:
		m = maxi(m, s.tiers)
	return m


func _set_level(lv: int) -> void:
	level = lv
	renderer.set_layer(layer, level)
	_follow_level()
	_say("Concourse: %s" % ("ground level" if lv == 0 else "level %d" % lv))
	_refresh()


## Keep the camera orbiting the floor being worked on.


## Keep the camera orbiting the floor being worked on.
func _follow_level() -> void:
	var y := -2.5 if layer == "underground" else (StadiumRenderer.level_height(game.layout, level) if layer == "concourse" else 0.0)
	camera.set_height(y)


func _set_layer(id: String) -> void:
	layer = id
	ui.set_layer_button(id)
	tool = "select"
	renderer.show_grid(false, game.layout.plot)
	selected = -1
	selected_fac = -1
	if id != "concourse":
		level = 0
	renderer.set_layer(id, level)
	_follow_level()
	ui.rebuild_dock()
	_say({ "stadium": "Stadium view", "concourse": "Concourse view: place food, bars, shops and restrooms on the paving", "underground": "Underground view: parking garages and the subway" }[id])
	_refresh()


func _matchday_show(r: MatchdayReport) -> void:
	if layer != "stadium":
		_set_layer("stadium")   # the full ground, walls up, for the match
	if music:
		music.duck(true)
	renderer.matchday_live = true
	_world_sig = 0
	crowd_audio.play_match(r)
	_set_night(r.evening)
	_set_weather(r.weather)
	if r.evening:
		renderer.warm_up_floodlights()
	if md_saved_cam.is_empty():
		md_saved_cam = { "yaw": camera.yaw, "pitch": camera.pitch, "distance": camera.distance, "target": camera.target }
	_md_kill()
	_md_report = r
	md_running = true
	# 1. the fans arriving: three shots (different each match) while the ground fills
	var rng := RandomNumberGenerator.new()
	rng.seed = r.seed
	var shots := ["street", "aerial", "corner", "goal", "high_side", "gate"]
	for i in shots.size():
		var j := rng.randi_range(i, shots.size() - 1)
		var tmp: String = shots[i]
		shots[i] = shots[j]
		shots[j] = tmp
	renderer.set_crowd_fill(0.12)
	renderer.set_crowd_moment(0.0, 0.0)
	var fill_t := create_tween()
	fill_t.tween_method(func(v: float): renderer.set_crowd_fill(v), 0.12, 1.0, ARRIVE_SHOT * 3.0).set_trans(Tween.TRANS_SINE)
	_md_tweens.append(fill_t)
	var seq := create_tween()
	_md_tweens.append(seq)
	for k in 3:
		var shot: String = shots[k]
		seq.tween_callback(func(): _md_shot(shot, rng.randf()))
		seq.tween_interval(ARRIVE_SHOT)
	# 2. the teams walk out: scarves up
	seq.tween_callback(func():
		ui.md_ticker("The teams are out!", "")
		_md_cam(0.0, -14.0, 38.0, _pitch_centre())
		_md_scarves = 1.0
		renderer.set_crowd_moment(1.0, 0.0))
	seq.tween_interval(2.2)
	# 3. the match: a ticker from 0' to 90', the crowd up for each of our goals
	seq.tween_callback(func():
		_md_scarves = 0.0
		renderer.set_crowd_moment(0.0, 0.0)
		camera.pitch = deg_to_rad(-24.0)
		camera.distance = 48.0
		var sw := create_tween()
		sw.tween_method(_sweep, camera.yaw, camera.yaw + deg_to_rad(100.0), MATCH_SECS)
		_md_tweens.append(sw))
	var goals: Array = r.events.get("goals", [])
	var ours := 0
	var theirs := 0
	var last_t := 0.0
	var half_done := false
	var disp: Object = renderer._display
	# half time: the ticker stops at 45', the teams go off, the groundstaff come out
	var half := func(o: int, t: int, from_t: float) -> void:
		seq.tween_method(func(v: float): ui.md_ticker("%d'" % roundi(v), _md_score_text(o, t)), from_t / MATCH_SECS * 90.0, 45.0, maxf(0.01, MATCH_SECS * 0.5 - from_t))
		seq.tween_callback(func():
			ui.md_ticker("HT", _md_score_text(o, t))
			if disp:
				disp.call("half_time"))
		seq.tween_interval(HALF_SECS)
		seq.tween_callback(func():
			if disp:
				disp.call("second_half"))
	for gl in goals:
		var gd: Dictionary = gl
		var at := clampf(float(gd["min"]) / 90.0, 0.0, 1.0) * MATCH_SECS
		if not half_done and float(gd["min"]) > 45.0:
			half.call(ours, theirs, last_t)
			half_done = true
			last_t = MATCH_SECS * 0.5
		seq.tween_method(func(v: float): ui.md_ticker("%d'" % roundi(v), _md_score_text(ours, theirs)), last_t / MATCH_SECS * 90.0, at / MATCH_SECS * 90.0, maxf(0.01, at - last_t))
		var us: bool = gd["side"] == "us"
		if us == r.home:
			ours += 1
		else:
			theirs += 1
		var o2 := ours
		var t2 := theirs
		var who := String(gd["name"])
		var minute := int(gd["min"])
		var team := 0 if us == r.home else 1   # the home side is team 0 on the pitch
		seq.tween_callback(func():
			ui.md_ticker("%d'  GOAL! %s" % [minute, who], _md_score_text(o2, t2))
			if disp:
				disp.call("goal", team)
			if us:
				_md_goal())
		last_t = at
	if not half_done:
		half.call(ours, theirs, last_t)
		last_t = MATCH_SECS * 0.5
	seq.tween_method(func(v: float): ui.md_ticker("%d'" % roundi(v), _md_score_text(ours, theirs)), last_t / MATCH_SECS * 90.0, 90.0, maxf(0.01, MATCH_SECS - last_t))
	# 4. full time: the result
	seq.tween_callback(_md_full_time)


const ARRIVE_SHOT := 2.4   # seconds per arrival shot
const MATCH_SECS := 9.0    # the 90 minutes, on the ticker
const HALF_SECS := 3.0     # the half-time break
var md_running := false
var _md_report: MatchdayReport
var _md_tweens: Array[Tween] = []


func _md_kill() -> void:
	for t in _md_tweens:
		if t and t.is_valid():
			t.kill()
	_md_tweens.clear()
	if md_tween:
		md_tween.kill()


func _pitch_centre() -> Vector3:
	var p := game.layout.pitch
	return Vector3(p.position.x + p.size.x / 2.0, 0.0, p.position.y + p.size.y / 2.0)


func _md_cam(yaw_deg: float, pitch_deg: float, dist: float, target: Vector3) -> void:
	camera.yaw = deg_to_rad(yaw_deg)
	camera.pitch = deg_to_rad(pitch_deg)
	camera.distance = dist
	camera.target = target
	camera.snap()


## One arrival shot, drifting slowly. `u` (0..1) varies it from match to match.
func _md_shot(kind: String, u: float) -> void:
	ui.md_ticker("Fans arriving…", "")
	var c := _pitch_centre()
	var yaw := u * 360.0
	match kind:
		"street", "gate":
			# outside the biggest stand, looking up at it
			var best := -1
			var cap := -1
			for i in game.layout.stands.size():
				var s := game.layout.stands[i]
				var n := s.capacity(config.stand_type(s.type_id))
				if n > cap and not s.is_corner():
					cap = n
					best = i
			if best >= 0:
				var s := game.layout.stands[best]
				var back: float = { "N": 180.0, "S": 0.0, "E": 90.0, "W": -90.0 }.get(s.side, 0.0)
				var at := stand_centre(best)
				_md_cam(back + (u - 0.5) * 40.0, -6.0 if kind == "gate" else -12.0, 14.0 if kind == "gate" else 24.0, Vector3(at.x, 2.0, at.z))
			else:
				_md_cam(yaw, -12.0, 40.0, c)
		"aerial":
			_md_cam(yaw, -55.0, 78.0, c)
		"corner":
			_md_cam(45.0 + 90.0 * floorf(u * 4.0), -16.0, 40.0, c)
		"goal":
			_md_cam(90.0 if u < 0.5 else -90.0, -12.0, 30.0, c)
		_:
			_md_cam(0.0 if u < 0.5 else 180.0, -30.0, 46.0, c)
	var drift := create_tween()
	drift.tween_method(_sweep, camera.yaw, camera.yaw + deg_to_rad(14.0), ARRIVE_SHOT)
	_md_tweens.append(drift)


func _md_score_text(ours: int, theirs: int) -> String:
	var r := _md_report
	var home_g := ours if r.home else theirs
	var away_g := theirs if r.home else ours
	return "%s %d – %d %s" % [game.club.short_name if game.club.short_name != "" else game.club.club_name, home_g, away_g, r.opponent]


## A home goal: everyone up.
func _md_goal() -> void:
	var t := create_tween()
	t.tween_method(func(v: float):
		_md_surge = v
		renderer.set_crowd_moment(_md_scarves, v), 1.0, 0.0, 1.4)
	_md_tweens.append(t)


## Full time (or skipped to it): the result and what to do next.
func _md_full_time() -> void:
	if not md_running:
		return
	md_running = false
	_md_kill()
	renderer.set_crowd_moment(0.0, 0.0)
	# full time: the players walk off and the crowd streams out
	if renderer._display:
		renderer._display.call("full_time")
	var drain := create_tween()
	drain.tween_method(func(v: float): renderer.set_crowd_fill(v), 1.0, 0.2, 9.0).set_trans(Tween.TRANS_SINE)
	_md_tweens.append(drain)
	_md_cam(rad_to_deg(camera.yaw), -24.0, 48.0, _pitch_centre())
	ui.md_ticker("", "")
	ui.show_matchday(_md_report)
	ui.refresh()   # the result card, now the score is known
	# the advisor speaks up once when something went badly wrong
	var tips := Advice.tips(_md_report, game.layout)
	if not tips.is_empty() and int(tips[0]["weight"]) >= roundi(0.1 * maxf(1.0, float(_md_report.attendance))):
		ui.toast("Advisor: " + String(tips[0]["text"]))


## One click anywhere skips the build-up and the ticker.
func skip_match() -> void:
	if md_running:
		_md_full_time()


var _md_scarves := 0.0
var _md_surge := 0.0


func _sweep(yaw: float) -> void:
	camera.yaw = yaw
	camera._apply()


func _matchday_end() -> void:
	if music:
		music.duck(false)
	md_running = false
	_md_kill()
	renderer.set_crowd_fill(1.0)
	ui.md_ticker("", "")
	ui.hide_matchday()
	renderer.set_crowd_moment(0.0, 0.0)
	if renderer.matchday_live:
		renderer.matchday_live = false
		_world_sig = 0
		_sync_world()
	crowd_audio.stop_match()
	_set_night(false)
	_set_weather("clear")
	if not md_saved_cam.is_empty():
		camera.yaw = md_saved_cam["yaw"]
		camera.pitch = md_saved_cam["pitch"]
		camera.distance = md_saved_cam["distance"]
		camera.target = md_saved_cam["target"]
		camera._apply()
		md_saved_cam = {}


## Daylight preset (see SKIES).
func _apply_sky(name: String) -> void:
	sky_name = name if SKIES.has(name) else "sunny"
	var k: Dictionary = SKIES[sky_name]
	day_sky.panorama = load("res://assets/polyhaven/sky/%s.hdr" % k["hdri"])
	day_sky.energy_multiplier = k["sky"]
	env.sky.sky_material = day_sky
	env.background_energy_multiplier = 1.0
	sun.rotation_degrees = k["sun_rot"]
	sun.light_color = k["sun_col"]
	sun.light_energy = k["sun"]
	sun.shadow_opacity = k["shadow"]
	env.ambient_light_energy = k["ambient"]
	env.tonemap_exposure = k["exposure"]
	env.fog_light_color = k["fog"]
	env.fog_density = k["haze"]   # depth fog: how thick the haze gets at the horizon
	env.fog_depth_begin = 170.0
	env.fog_depth_end = 720.0
	env.glow_intensity = 0.35


func _set_weather(w: String) -> void:
	renderer.set_weather(w, game.layout)
	if w != "clear" and env.sky.sky_material == day_sky:
		_apply_sky("overcast")
		sky_name = game.layout.sky
		env.fog_density = 1.0
		env.fog_depth_begin = 50.0
		env.fog_depth_end = 420.0
	elif w == "clear" and env.sky.sky_material == day_sky:
		_apply_sky(game.layout.sky)


func _set_night(on: bool) -> void:
	if not on:
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		_apply_sky(game.layout.sky)
		# dusk: the sky still glows but every light in the ground is on
		renderer.set_night(game.layout.sky == "dusk")
		return
	# moonlight: a cool blue ambient so the land and buildings still read
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.38, 0.55)
	env.sky.sky_material = sky_mat
	sky_mat.sky_top_color = Color(0.02, 0.03, 0.08) if on else Color(0.16, 0.24, 0.45)
	sky_mat.sky_horizon_color = Color(0.12, 0.1, 0.18) if on else Color(0.85, 0.62, 0.45)
	sky_mat.ground_horizon_color = Color(0.05, 0.05, 0.06) if on else Color(0.35, 0.33, 0.3)
	sun.light_energy = 0.25 if on else 1.1
	sun.light_color = Color(0.6, 0.7, 1.0)
	env.ambient_light_energy = 0.55 if on else 0.6
	env.glow_intensity = 0.65 if on else 0.6
	env.glow_hdr_threshold = 1.6 if on else 1.2   # at night only the lamps and screens bloom, not floodlit grass
	env.fog_light_color = Color(0.02, 0.02, 0.04) if on else Color(0.6, 0.55, 0.55)
	env.background_energy_multiplier = 0.35 if on else 1.0
	renderer.set_night(on)


# --- Commands -------------------------------------------------------------

func _set_tool(id: String) -> void:
	tool = id
	renderer.show_grid(id != "select" and id != "pitch", game.layout.plot)
	_refresh()


func _change_price(type_id: String, dir: int) -> void:
	var step: float = maxf(1.0, roundf(config.stand_type(type_id).reference_price * 0.1))
	var p: float = game.club.price(type_id) + dir * step
	_report_err(game.set_ticket_price(type_id, max(0.0, p)))
	_refresh()


## roof "" = keep; seat "" = keep, "-" = reset to default.
func _restyle(roof: String, seat: String) -> void:
	if selected < 0 or selected >= game.layout.stands.size():
		return
	var s := game.layout.stands[selected]
	var new_seat := s.seat_color if seat == "" else ("" if seat == "-" else "#" + seat)
	_report_err(game.restyle_stand(selected, s.roof if roof == "" else roof, new_seat))
	_refresh()


func _set_colors(primary: Color, secondary: Color) -> void:
	game.club.primary_color = primary
	game.club.secondary_color = secondary
	_refresh()


func _set_stadium_name(text: String) -> void:
	var t := text.strip_edges()
	if t != "" and t != game.club.stadium_name:
		game.club.stadium_name = t
		_refresh()


func _set_club_name(text: String) -> void:
	var t := text.strip_edges()
	if t != "" and t != game.club.club_name:
		game.club.club_name = t
		_refresh()


func _stand_action(action: String) -> void:
	if selected < 0 or selected >= game.layout.stands.size():
		return
	var s := game.layout.stands[selected]
	var side_len := Stand.side_length(s.side, game.layout.pitch)
	var err := ""
	match action:
		"row":
			err = game.set_rows(selected, s.rows() + 1)   # one real row of seats
		"unrow":
			err = "a stand needs at least one row" if s.rows() <= 1 else game.set_rows(selected, s.rows() - 1)
		"left":
			var new_off: int = max(0, s.offset - EXTEND_STEP)
			err = "already at the corner" if new_off == s.offset else game.resize_stand(selected, new_off, s.length + s.offset - new_off, s.depth)
		"right":
			var new_len: int = min(side_len - s.offset, s.length + EXTEND_STEP)
			err = "already at the corner" if new_len == s.length else game.resize_stand(selected, s.offset, new_len, s.depth)
		"trim_left":
			var cut: int = mini(EXTEND_STEP, s.length - 1)
			err = "a stand needs at least one tile" if cut <= 0 else game.resize_stand(selected, s.offset + cut, s.length - cut, s.depth)
		"trim_right":
			var cut: int = mini(EXTEND_STEP, s.length - 1)
			err = "a stand needs at least one tile" if cut <= 0 else game.resize_stand(selected, s.offset, s.length - cut, s.depth)
		"tier":
			err = game.set_tiers(selected, s.tiers + 1)
		"untier":
			err = "already a single tier" if s.tiers <= 1 else game.set_tiers(selected, s.tiers - 1)
		"demolish":
			err = game.demolish_stand(selected)
			if err == "":
				selected = -1
	_report_err(err)
	_refresh()


var _stay_down_ok := false


func _on_play() -> void:
	if plan_open():
		_say("Confirm or cancel your building plan first.")
		return
	plan_end()
	_matchday_end()
	if renderer.show_problems:
		renderer.show_problems = false   # the last report's markers
		_world_sig = 0
	if game.is_over() and game.promotion_on_hold() and not _stay_down_ok:
		var miss := PackedStringArray()
		for it in game.grading(game.club.division + 1):
			if not bool(it["met"]):
				miss.append("• " + String(it["text"]))
		ui.confirm("Start without promotion?", "The ground isn't up to the %s yet:\n%s\n\nStart now and you stay in the %s. Or go back and build first." % [
			config.division(game.club.division + 1)["name"], "\n".join(miss), config.division(game.club.division)["name"]], "Stay down and start", func():
				_stay_down_ok = true
				_on_play()
				_stay_down_ok = false)
		return
	if game.is_over():
		var promoted := game.is_over() and game.promotion_earned() and game.grading_ok(game.club.division + 1)
		var relegated := game.relegated()
		game.start_next_season()
		last_report = null
		if game.history[-1].promotion_refused:
			_say("No promotion this time: the ground wasn't up to the next division. Get it ready and go again.")
		elif promoted:
			_say("★ PROMOTED! Welcome to the %s: bigger crowds, TV money and tougher opponents." % config.division(game.club.division)["name"])
		elif relegated:
			_say("Relegated to the %s. Smaller crowds and less TV money, but a chance to bounce back." % config.division(game.club.division)["name"])
		else:
			_say("Season %d kicks off. Keep building!" % game.season_number)
		_autosave()
		_refresh()
		ui._toggle_window("board")   # the board meets: this season's squad budget
		return
	if not game.layout.pitch_placed and game.next_fixture().home:
		_say("Place your pitch first: Stands > Pitch.")
		return
	if game.layout.stands.is_empty() and game.next_fixture().home:
		_say("Build a stand first. Nobody comes to watch an empty field.")
		return
	last_report = game.play_next()
	_autosave()
	_say("")
	if last_report.home:
		_matchday_show(last_report)   # the crowd, the noise, the lights
	_refresh()
	ui.result_card.visible = not md_running


func _click(tile: Vector2i) -> void:
	if ui.md_panel.visible:
		_matchday_end()
	var stand_tiles := game.layout.stand_tile_map()
	var concourse := game.layout.concourse_tile_map(config)
	if tool == "move" and moving >= 0 and moving < game.layout.facilities.size():
		var err := game.move_facility(moving, tile)
		_report_err(err)
		if err == "":
			selected_fac = moving
			selected = -1
			moving = -1
			tool = "select"
		_refresh()
		return
	if config.facility_types.has(tool):
		var nf := Facility.make(tool, tile)
		nf.rot = place_rot if can_turn_tool() else 0
		if config.facility_type(tool).layer == "concourse":
			nf.level = level
		var err := game.build_facility(nf)
		_report_err(err)
		if err == "":
			selected_fac = game.layout.facilities.size() - 1
			selected = -1
			var st: Dictionary = game.layout.transport_status(config).get(game.layout.facilities[-1], {})
			if not st.is_empty() and not bool(st["connected"]):
				_say("No road to it yet: open Roads & paths and drag an access road from the street.")
		_refresh()
		return
	if config.site_items.has(tool):
		_report_err(game.paint_site([tile], tool))
		_refresh()
		return
	match tool:
		"pitch":
			var at := _pitch_at(tile)
			var plan := game.pitch_move_plan(at)
			var gone: Array = plan["stands"]
			if plan["error"] == "" and not gone.is_empty():
				var names := PackedStringArray()
				for i in gone:
					var st := game.layout.stands[i]
					names.append("• %s (%s)" % [renderer.stand_title(st, false).capitalize(), config.stand_type(st.type_id).display_name])
				ui.confirm("Move the pitch?", "These stands won't fit any more and will be demolished:\n%s\n\n(Demolition refunds part of the cost.)" % "\n".join(names), "Move & demolish", func(): _move_pitch(at))
				return
			_move_pitch(at)
		"select":
			var pick := _pick_at(tile)
			# a sign or crest on a wall under the mouse: open its stand's Signs tab on it
			var mp := get_viewport().get_mouse_position()
			var sg: Dictionary = renderer.sign_at(camera.project_ray_origin(mp), camera.project_ray_normal(mp), game.layout) if layer == "stadium" else {}
			if not sg.is_empty():
				pick = { "stand": int(sg["stand"]) }
				ui.card_tab = "signs"
				ui.sign_open = int(sg["sign"])
			selected_fac = int(pick.get("fac", -1))
			selected = int(pick.get("stand", -1))
			if selected >= 0:
				# glide the view over to the stand you picked
				var foot := StadiumRenderer.tiles_xz(game.layout.stands[selected].tiles(game.layout.pitch))
				var tw := create_tween().set_trans(Tween.TRANS_SINE)
				tw.tween_property(camera, "target", Vector3(foot.get_center().x, 0, foot.get_center().y), 0.5)
		"demolish":
			var fi := _facility_at(tile)
			if fi < 0 and game.layout.site.has(tile) and layer == "stadium":
				_report_err(game.paint_site([tile], ""))
			elif fi >= 0:
				_report_err(game.demolish_facility(fi))
				selected_fac = -1
			elif layer == "stadium":
				var si := _stand_at(tile, stand_tiles, {})
				if si >= 0:
					_report_err(game.demolish_stand(si))
					selected = -1
		_:  # a stand type
			var existing := _stand_at(tile, stand_tiles, concourse)
			if existing >= 0:
				selected = existing
			else:
				var s := _placement(tile)
				if s == null:
					_say("Stands go right beside the pitch, on one of its four sides.")
				else:
					var join := _neighbour(s)
					if join >= 0:
						# Building next to a stand of the same type extends it into one bigger stand.
						var n := game.layout.stands[join]
						var lo: int = mini(n.offset, s.offset)
						var hi: int = maxi(n.offset + n.length, s.offset + s.length)
						var err := game.resize_stand(join, lo, hi - lo, n.depth)
						_report_err(err)
						if err == "":
							selected = join
					else:
						var err := game.build_stand(s)
						_report_err(err)
						if err == "":
							selected = game.layout.stands.size() - 1
	_refresh()


## Plays every match left this season at once (no matchday show), then opens
## the season report. Once the season is over it just opens the report.
func sim_season() -> void:
	if game.is_over():
		ui._toggle_window("season_report")
		return
	if plan_open():
		_say("Confirm or cancel your building plan first.")
		return
	if not game.layout.pitch_placed or game.layout.stands.is_empty():
		_say("Build your pitch and a stand first.")
		return
	var left := game.fixtures.size() - game.reports.size()
	ui.confirm("Sim the rest of the season?", "%d matches will be played at once. You can't build between them." % left, "Sim season", func():
		plan_end()
		_matchday_end()
		while not game.is_over():
			last_report = game.play_next()
		_autosave()
		_say("Season over: here's how it went.")
		_world_sig = 0
		_refresh()
		ui._toggle_window("season_report"))


## Top-left tile for a pitch centred on `tile`.
func _pitch_at(tile: Vector2i) -> Vector2i:
	return tile - game.layout.pitch.size / 2


func _report_err(err: String) -> void:
	_say("" if err == "" else "Can't do that: " + err)
	if sfx:
		sfx.play("error" if err != "" else "build")


func _say(text: String) -> void:
	ui.toast(text)


func _deselect() -> void:
	selected = -1
	selected_fac = -1
	tool = "select"
	renderer.show_grid(false, game.layout.plot)
	_refresh()


func _reset_camera() -> void:
	camera.reset(Vector3(config.integer("plot/width") / 2.0, 0, config.integer("plot/height") / 2.0))
	_follow_level()


## Hover preview while dragging a tile from the build bar.
func _hover_at(pos: Vector2) -> void:
	var t := _mouse_tile(pos)
	if t != hover:
		hover = t
		_update_hover()


## Short hover info for whatever is under the mouse (stand or facility).
func _info_at(tile: Vector2i) -> String:
	var fi := _facility_at(tile)
	if fi >= 0:
		var f := game.layout.facilities[fi]
		var nm := config.facility_type(f.type_id).display_name
		var st: Dictionary = game.layout.transport_status(config).get(f, {})
		if not st.is_empty():
			if not bool(st["connected"]):
				return "%s\n⚠ No road: build an access road to the street" % nm
			if float(st["factor"]) < 0.99:
				return "%s\nLong walk to the stands: %d%% come. Paths help." % [nm, roundi(float(st["factor"]) * 100.0)]
			return "%s\nConnected · easy walk" % nm
		return nm
	if layer != "stadium":
		return ""
	if game.layout.site.has(tile):
		return String(config.site_items[game.layout.site[tile]]["name"])
	var si := _stand_at(tile, game.layout.stand_tile_map(), {})
	if si < 0:
		return ""
	var s := game.layout.stands[si]
	var t := config.stand_type(s.type_id)
	var cap := s.capacity(t)
	var crowd := ""
	if last_report != null and si < last_report.stands.size() and last_report.stands[si]["capacity"] == cap:
		crowd = "%s / " % _n(last_report.stands[si]["attendance"])
	return "%s stand\n%s%s places · click to edit" % [t.display_name, crowd, _n(cap)]


func _buy_land(side: String) -> void:
	var err := game.buy_land(side)
	_report_err(err)
	if err == "":
		_say("Bought land to the %s. The plot is now %d × %d." % [{ "N": "north", "S": "south", "E": "east", "W": "west" }[side], game.layout.plot.size.x, game.layout.plot.size.y])
	_refresh()


var has_autosave := false


## Save slots: one JSON file per named save in user://saves.
func list_saves() -> Array:
	var out := []
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	var d := DirAccess.open("user://saves")
	if d == null:
		return out
	for f in d.get_files():
		if not f.ends_with(".json"):
			continue
		var path := "user://saves/" + f
		var info := ""
		var g := Season.load_file(config, path)
		if g != null:
			info = "%s · Season %d · %s" % [g.club.club_name, g.season_number, config.division(g.club.division)["name"]]
		var when := Time.get_datetime_string_from_unix_time(FileAccess.get_modified_time(path)).replace("T", " ").substr(0, 16)
		out.append({ "name": f.get_basename(), "info": "%s · %s" % [info, when], "path": path, "time": FileAccess.get_modified_time(path), "thumb": path.get_basename() + ".png" })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["time"]) > int(b["time"]))
	return out


## The famous grounds shipped with the game (data/famous/*.json, each with a
## .png picture): { name, info, path, thumb }, by name.
const FAMOUS_DIR := "res://data/famous"
const FAMOUS_NAMES := { "celtic": "Celtic Park", "marseille": "Stade Vélodrome", "bilbao": "San Mamés" }


func list_famous() -> Array:
	var out := []
	var d := DirAccess.open(FAMOUS_DIR)
	if d == null:
		return out
	for f in d.get_files():
		if not f.ends_with(".json"):
			continue
		var path := FAMOUS_DIR + "/" + f
		var key := f.get_basename()
		var g := Season.load_file(config, path)
		var info := ""
		if g != null:
			info = "%s · %s places" % [g.club.club_name, Advice._n(g.layout.capacity_total(config))]
		out.append({ "name": String(FAMOUS_NAMES.get(key, key.capitalize())), "info": info, "path": path, "thumb": FAMOUS_DIR + "/" + key + ".png" })
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return String(a["name"]) < String(b["name"]))
	return out


func save_named(name: String) -> String:
	var clean := name.strip_edges().validate_filename()
	if clean == "":
		return "Give the save a name."
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://saves"))
	return "" if save_to("user://saves/%s.json" % clean) else "Couldn't write the save file."


var thumb_img: Image


func save_to(path: String) -> bool:
	var ok := save_game(path) == OK
	if ok and path.begins_with("user://saves/"):
		# a small picture of the ground for the load screen
		var img: Image = thumb_img.duplicate() if thumb_img else get_viewport().get_texture().get_image()
		if img:
			img.resize(160, 90, Image.INTERPOLATE_BILINEAR)
			img.save_png(path.get_basename() + ".png")
	return ok


func load_named(path: String) -> bool:
	var g := Season.load_file(config, path)
	if g == null:
		_say("That save couldn't be read.")
		return false
	_set_game(g)
	_autosave()
	has_autosave = true
	_say("Loaded %s, season %d." % [g.club.club_name, g.season_number])
	return true


## Graphics quality, fullscreen and volume from user://settings.cfg.
func apply_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	var q := int(cfg.get_value("video", "quality", 2))
	env.ssao_enabled = q >= 1
	env.ssil_enabled = q >= 2
	env.glow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 220.0 if q >= 1 else 120.0
	get_viewport().msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(q, 0, 2)]
	get_viewport().scaling_3d_scale = 0.7 if q == 0 else 1.0
	env.sdfgi_enabled = false
	env.ssr_enabled = q >= 2
	env.volumetric_fog_enabled = env.volumetric_fog_enabled and q >= 1
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 0 else 4096, true)
	sun.shadow_blur = 1.5 if q == 0 else 1.0
	if renderer and renderer.quality != q:
		renderer.quality = q
		_static_sig = ""   # rebuild the town at the new detail
		_world_sig = 0
		if game:
			_refresh()
	var fs := bool(cfg.get_value("video", "fullscreen", false))
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want and (fs or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN):
			DisplayServer.window_set_mode(want)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(cfg.get_value("audio", "volume", 0.8)))))
	get_tree().root.content_scale_factor = float(cfg.get_value("video", "ui_scale", 1.0))
	camera.depth_of_field = bool(cfg.get_value("video", "dof", false))
	Season.currency = String(cfg.get_value("format", "currency", "£"))
	Season.thousands = String(cfg.get_value("format", "thousands", ","))


func _save_slot() -> void:
	_say("Saved." if save_game(SAVE_SLOT) == OK else "Couldn't write the save file.")


func _load_slot() -> void:
	var g := Season.load_file(config, SAVE_SLOT)
	if g == null:
		_say("No saved game yet.")
	else:
		_set_game(g)
		_say("Loaded.")


func _new_game_clicked() -> void:
	ui.confirm("Start a new game?", "Your current club will be replaced. Save it first (Settings > Save) if you want to come back to it.", "New game", func():
		_set_game(_new_game())
		ui.open_new_game())


## The new-game screen is done: save and point the player at the first stand.
func _kick_off() -> void:
	has_autosave = true
	_autosave()
	_refresh()
	_say("Welcome to %s! Pick a stand type and drag it out from the touchline." % game.club.stadium_name)
	_autosave()
	_say("New club, empty plot. Build your first stand!")
	ui._toggle_window("board")   # the board meets before the first season too


# --- Geometry helpers (view-side; read-only on sim state) -----------------

## Which side/u a tile falls on, or {} for corners and the pitch itself.
func _side_of(tile: Vector2i) -> Dictionary:
	var p := game.layout.pitch
	if tile.x >= p.position.x and tile.x < p.end.x:
		if tile.y < p.position.y:
			return { "side": "N", "u": tile.x - p.position.x }
		if tile.y >= p.end.y:
			return { "side": "S", "u": tile.x - p.position.x }
	if tile.y >= p.position.y and tile.y < p.end.y:
		if tile.x < p.position.x:
			return { "side": "W", "u": tile.y - p.position.y }
		if tile.x >= p.end.x:
			return { "side": "E", "u": tile.y - p.position.y }
	return {}


## The new stand a click would build at this tile (largest free run up to
## NEW_STAND_LENGTH, centred on the click), or null.
func _placement(tile: Vector2i) -> Stand:
	if not game.layout.in_plot(tile):
		return null
	var at := _side_of(tile)
	if at.is_empty():
		return _corner_placement(tile)
	var side: String = at["side"]
	var u: int = at["u"]
	var side_len := Stand.side_length(side, game.layout.pitch)
	var taken := game.layout.stand_tile_map()
	if taken.has(Stand.local_to_grid(side, game.layout.pitch, u, 0)):
		return null
	var lo := u
	var hi := u
	while hi - lo + 1 < NEW_STAND_LENGTH:
		var grew := false
		if hi + 1 < side_len and not taken.has(Stand.local_to_grid(side, game.layout.pitch, hi + 1, 0)):
			hi += 1
			grew = true
		if hi - lo + 1 < NEW_STAND_LENGTH and lo - 1 >= 0 and not taken.has(Stand.local_to_grid(side, game.layout.pitch, lo - 1, 0)):
			lo -= 1
			grew = true
		if not grew:
			break
	# Snap across a small gap to a same-type stand on this side, so clicking
	# a little past the end of a stand extends it instead of starting another.
	for n in game.layout.stands:
		if n.side != side or n.type_id != tool:
			continue
		var gap_lo := n.offset + n.length          # gap between n and us, if n is to our left
		var gap_hi := n.offset - 1                 # ... if n is to our right
		if gap_lo <= lo and lo - gap_lo <= SNAP_GAP and _free_run(side, gap_lo, lo - 1, taken):
			lo = gap_lo
		elif gap_hi >= hi and gap_hi - hi <= SNAP_GAP and _free_run(side, hi + 1, gap_hi, taken):
			hi = gap_hi
	return Stand.make(side, tool, lo, hi - lo + 1, 1)


func _free_run(side: String, from_u: int, to_u: int, taken: Dictionary) -> bool:
	for u in range(from_u, to_u + 1):
		if taken.has(Stand.local_to_grid(side, game.layout.pitch, u, 0)):
			return false
	return true


## A corner stand for a click in a corner gap, as deep as the deepest
## neighbouring side stand (at least 2), or null.
func _corner_placement(tile: Vector2i) -> Stand:
	var p := game.layout.pitch
	if p.has_point(tile):
		return null
	var corner := ("N" if tile.y < p.position.y else "S") + ("W" if tile.x < p.position.x else "E")
	for s in game.layout.stands:
		if s.side == corner:
			return null
	var depth := 2
	for s in game.layout.stands:
		if not s.is_corner() and corner.contains(s.side):
			depth = maxi(depth, s.depth)
	var c := Stand.make_corner(corner, tool, mini(depth, config.integer("layout/max_depth")))
	c.shape = "rounded"
	return c


## Index of an existing stand of the same type, side and setback that touches s end-to-end, or -1.
func _neighbour(s: Stand) -> int:
	if s.is_corner():
		return -1
	for i in game.layout.stands.size():
		var n := game.layout.stands[i]
		if n.side == s.side and n.type_id == s.type_id and n.setback == s.setback \
				and (n.offset + n.length == s.offset or s.offset + s.length == n.offset):
			return i
	return -1


func _stand_at(tile: Vector2i, stand_tiles: Dictionary, concourse: Dictionary) -> int:
	if stand_tiles.has(tile):
		return stand_tiles[tile]
	if concourse.has(tile):
		return concourse[tile]
	return -1


## What Select picks under this tile, as you see it in this view: a facility
## ({"fac": i}) before the stand round it ({"stand": i}), or {}. From the
## Stadium view, concourse items out in the open (not under a stand) count.
func _pick_at(tile: Vector2i) -> Dictionary:
	var lay := game.layout
	var stand_tiles := lay.stand_tile_map()
	for i in range(lay.facilities.size() - 1, -1, -1):
		var f := lay.facilities[i]
		var ft := config.facility_type(f.type_id)
		if not tile in f.tiles(ft):
			continue
		match ft.layer:
			"underground":
				if layer == "underground":
					return { "fac": i }
			"outside":
				if layer != "underground":
					return { "fac": i }
			"concourse":
				if layer == "concourse" and f.level == level:
					return { "fac": i }
				if layer == "stadium" and f.level == 0 and not stand_tiles.has(tile):
					return { "fac": i }
	if layer != "underground":
		var si := _stand_at(tile, stand_tiles, lay.concourse_tile_map(config))
		if si >= 0:
			return { "stand": si }
	return {}


## The facility under this tile in the current layer (bowl items count when
## clicking anywhere on their stand), or -1.
func _facility_at(tile: Vector2i) -> int:
	var layers: Array = { "stadium": ["bowl", "outside"], "concourse": ["concourse"], "underground": ["underground"] }[layer]
	var stand_tiles := game.layout.stand_tile_map()
	for i in range(game.layout.facilities.size() - 1, -1, -1):
		var f := game.layout.facilities[i]
		var ft := config.facility_type(f.type_id)
		if not ft.layer in layers:
			continue
		if ft.layer == "bowl":
			continue  # managed from the stand's editor
		if ft.layer == "concourse" and f.level != level:
			continue
		if tile in f.tiles(ft):
			return i
	return -1


# --- Input -----------------------------------------------------------------

# Mouse: a click (press and release without moving) uses the tool; a left-drag
# from a stand spot draws a stand (length along the pitch, depth outward);
# any other left-drag grabs and pans the map. Right-click or Esc drops the tool.
var _lmb := false
var _press_pos := Vector2.ZERO
var _press_tile := Vector2i(-1, -1)
var _drag := ""             # "", "pan", "build"
var _drag_ok := false       # the press was on a spot where a stand can start
var _ghost: Stand = null


## Quarter turns for the next building put down (R or Shift+wheel while holding it).
var place_rot := 0


## Is the tool in hand a building that can be turned before it goes down?
func can_turn_tool() -> bool:
	return config.facility_types.has(tool) and config.facility_type(tool).layer in ["outside", "concourse", "underground"]


func turn_tool(dir: int) -> void:
	place_rot = (place_rot + dir + 4) % 4
	_update_hover()
	_say("Turned: %d°" % (place_rot * 90))


func _unhandled_input(event: InputEvent) -> void:
	if md_running and ((event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or (event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE])):
		skip_match()
		get_viewport().set_input_as_handled()
		return
	if can_turn_tool():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R and not event.ctrl_pressed:
			turn_tool(1)
			return
		if event is InputEventMouseButton and event.pressed and event.shift_pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			turn_tool(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
			return
	if event is InputEventMouseMotion:
		if _lmb:
			if _drag == "" and event.position.distance_to(_press_pos) > 6.0:
				_drag = "build" if _drag_ok else "pan"
			if _drag == "pan":
				camera.grab_pan(event.position - event.relative, event.position)
				return
			if _drag == "build":
				if config.facility_types.has(tool):
					_drag_row(_mouse_tile(event.position))
				elif config.site_items.has(tool) or tool == "demolish":
					_drag_site(_mouse_tile(event.position), Input.is_key_pressed(KEY_SHIFT))
				else:
					_drag_stand(_mouse_tile(event.position))
				return
		var t := _mouse_tile(event.position)
		if t != hover:
			hover = t
			_update_hover()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_lmb = true
			_press_pos = event.position
			_press_tile = _mouse_tile(event.position)
			_drag = ""
			_drag_ok = config.stand_types.has(tool) and _stand_at(_press_tile, game.layout.stand_tile_map(), {}) < 0 \
				and not _side_of(_press_tile).is_empty() and _placement(_press_tile) != null
			# painting roads, paths and landscaping (or bulldozing them) drags too
			if config.site_items.has(tool) and game.layout.in_plot(_press_tile):
				_drag_ok = true
			if tool == "demolish" and game.layout.site.has(_press_tile):
				_drag_ok = true
			# a row of the same piece: drag out from the first one
			if config.facility_types.has(tool) and config.facility_type(tool).layer != "bowl" and game.layout.in_plot(_press_tile):
				_drag_ok = true
			_site_tiles = []
			_row = []
			_ghost = null
		elif _lmb:
			_lmb = false
			match _drag:
				"":
					if game.layout.in_plot(_press_tile):
						_click(_press_tile)
				"build":
					if config.facility_types.has(tool):
						_build_row()
					elif config.site_items.has(tool) or tool == "demolish":
						_paint_site()
					else:
						_build_ghost()
			_drag = ""
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		if camera.right_was_click():
			_drop_tool()
	elif event is InputEventKey and event.pressed and ((event.keycode == KEY_Z and event.ctrl_pressed and event.shift_pressed) or (event.keycode == KEY_Y and event.ctrl_pressed)):
		redo()
	elif event is InputEventKey and event.pressed and event.keycode == KEY_Z and event.ctrl_pressed:
		undo()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12:
		screenshot()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		bookmark(event.keycode - KEY_1 + 1, event.ctrl_pressed)
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H and not event.ctrl_pressed:
		set_photo_mode(not photo_mode)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and photo_mode:
		set_photo_mode(false)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if tool == "select" and selected < 0 and selected_fac < 0:
			ui.open_menu(true)   # nothing in hand: the pause menu
		else:
			_drop_tool()


## Right-click / Esc: put the tool down first; a second press clears the selection.
func _drop_tool() -> void:
	if tool != "select":
		_set_tool("select")
		ui.tool_dropped()
		renderer.clear_overlay()
		ui.hover_tip("")
	else:
		_deselect()


## While dragging out a new stand: along the pitch sets its length, outward its depth.
func _drag_stand(cur: Vector2i) -> void:
	var at := _side_of(_press_tile)
	if at.is_empty():
		return
	var side: String = at["side"]
	var p := game.layout.pitch
	var side_len := Stand.side_length(side, p)
	var u0: int = at["u"]
	var u1: int = (cur.x - p.position.x) if side in ["N", "S"] else (cur.y - p.position.y)
	u1 = clampi(u1, 0, side_len - 1)
	var out := 1
	match side:
		"N": out = p.position.y - cur.y
		"S": out = cur.y - p.end.y + 1
		"W": out = p.position.x - cur.x
		"E": out = cur.x - p.end.x + 1
	var depth := clampi(out, 1, config.integer("layout/max_depth"))
	# stop at the first tile that's already built on
	var taken := game.layout.stand_tile_map()
	var step := 1 if u1 >= u0 else -1
	var u := u0
	while u != u1 and not taken.has(Stand.local_to_grid(side, p, u + step, 0)):
		u += step
	var lo := mini(u0, u)
	var hi := maxi(u0, u)
	_ghost = Stand.make(side, tool, lo, hi - lo + 1, depth)
	var t := config.stand_type(tool)
	var cost := Layout.stand_cost(_ghost, config)
	renderer.show_ghost_stand(_ghost, p, cost <= budget_left())
	ui.hover_tip("%d long x %d rows · %s places · %s" % [_ghost.length, _ghost.depth, _n(_ghost.capacity(t)), Season.money(cost)])


var _site_tiles: Array[Vector2i] = []


## Tiles from the press to the cursor: an L-shaped line (along x, then y), or
## with Shift (and always for the bulldozer) the whole rectangle. Trees and
## other green items go in a straight row along the longer axis.
func _site_span(a: Vector2i, b: Vector2i, area: bool) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if area or tool == "demolish":
		for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
			for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
				out.append(Vector2i(x, y))
		return out
	if config.site_items.has(tool) and config.site_items[tool]["group"] == "green":
		if absi(b.x - a.x) >= absi(b.y - a.y):
			b.y = a.y
		else:
			b.x = a.x
	var sx := 1 if b.x >= a.x else -1
	for x in range(a.x, b.x + sx, sx):
		out.append(Vector2i(x, a.y))
	var sy := 1 if b.y >= a.y else -1
	for y in range(a.y + sy, b.y + sy, sy):
		out.append(Vector2i(b.x, y))
	return out


func _drag_site(cur: Vector2i, area: bool) -> void:
	_site_tiles = _site_span(_press_tile, cur, area)
	var solid := game.layout.solid_tiles(config)
	var ok: Array[Vector2i] = []
	var bad: Array[Vector2i] = []
	var cost := 0.0
	for t in _site_tiles:
		if tool == "demolish":
			if game.layout.site.has(t):
				ok.append(t)
		elif game.layout.in_plot(t) and not solid.has(t):
			ok.append(t)
			if game.layout.site.get(t, "") != tool:
				cost += float(config.site_items[tool]["cost"])
		else:
			bad.append(t)
	renderer.show_site_ghost(ok, bad, tool == "demolish" or cost <= budget_left())
	if tool == "demolish":
		ui.hover_tip("Clear %d tiles" % ok.size())
	else:
		ui.hover_tip("%d tiles · %s%s" % [ok.size(), Season.money(cost), "" if bad.is_empty() else " · red tiles are taken"])


var _row: Array[Vector2i] = []   # where a dragged row of pieces will go


## While dragging a piece: copies of it, side by side along the drag's
## longer direction, one footprint apart.
func _drag_row(cur: Vector2i) -> void:
	var ft := config.facility_type(tool)
	var d := cur - _press_tile
	var along_x := absi(d.x) >= absi(d.y)
	var step := ft.size.x if along_x else ft.size.y
	var n := (absi(d.x) if along_x else absi(d.y)) / maxi(1, step) + 1
	var dir := Vector2i(signi(d.x), 0) if along_x else Vector2i(0, signi(d.y))
	_row = []
	var ok: Array[Vector2i] = []
	var bad: Array[Vector2i] = []
	var ctx := game.layout.placement_context(config)
	for f in game.layout.facilities:
		game.layout.facility_error(f, config, ctx)
	for i in mini(n, 40):
		var pos := _press_tile + dir * step * i
		_row.append(pos)
		var probe := Facility.make(tool, pos)
		probe.rot = place_rot if can_turn_tool() else 0
		if ft.layer == "concourse":
			probe.level = level
		var err := game.layout.facility_error(probe, config, ctx)
		for t in probe.tiles(ft):
			(ok if err == "" else bad).append(t)
	renderer.show_site_ghost(ok, bad, ft.build_cost * _row.size() <= budget_left())
	ui.hover_tip("%d × %s · %s" % [_row.size(), ft.display_name, Season.money(ft.build_cost * _row.size())])


func _build_row() -> void:
	var built := 0
	var last_err := ""
	for pos in _row:
		var nf := Facility.make(tool, pos)
		nf.rot = place_rot if can_turn_tool() else 0
		if config.facility_type(tool).layer == "concourse":
			nf.level = level
		var err := game.build_facility(nf)
		if err == "":
			built += 1
		else:
			last_err = err
	_row = []
	renderer.clear_overlay()
	if built > 0:
		selected_fac = game.layout.facilities.size() - 1
		selected = -1
		_say("Built %d." % built if last_err == "" else "Built %d; some spots were no good: %s" % [built, last_err])
		sfx.play("build")
	else:
		_report_err(last_err)
	_refresh()


func _paint_site() -> void:
	if _site_tiles.is_empty():
		return
	var arr: Array = []
	for t in _site_tiles:
		arr.append(t)
	_report_err(game.paint_site(arr, "" if tool == "demolish" else tool))
	_site_tiles = []
	renderer.clear_overlay()
	_refresh()


func _build_ghost() -> void:
	if _ghost == null:
		return
	var err := game.build_stand(_ghost)
	_report_err(err)
	if err == "":
		selected = game.layout.stands.size() - 1
		selected_fac = -1
	_ghost = null
	renderer.clear_overlay()
	_refresh()


## Tile under the mouse: stands are hit on their raised steps, everything else on the ground.
func _mouse_tile(pos: Vector2) -> Vector2i:
	var from := camera.project_ray_origin(pos)
	var dir := camera.project_ray_normal(pos)
	var best_t := INF
	var best := Vector2i(-1, -1)
	for s in game.layout.stands if layer == "stadium" else []:
		var hit: Variant = StadiumRenderer.stand_aabb(s, game.layout.pitch).intersects_ray(from, dir)
		if hit != null:
			var t: float = ((hit as Vector3) - from).length()
			if t < best_t:
				var p: Vector3 = (hit as Vector3) + dir * 0.01
				best_t = t
				best = Vector2i(floori(p.x), floori(p.z))
	var floor_y := StadiumRenderer.level_height(game.layout, level) if layer == "concourse" else 0.0
	if absf(dir.y) > 1e-5:
		var t := (floor_y - from.y) / dir.y
		if t > 0.0 and t < best_t:
			var p := from + dir * t
			best = Vector2i(floori(p.x), floori(p.z))
	return best


## Photo mode: no interface, labels, markers or hover highlights; H (or Esc)
## brings everything back as it was.
var photo_mode := false
var _photo_saved := {}


func set_photo_mode(on: bool) -> void:
	if on == photo_mode:
		return
	photo_mode = on
	if on:
		_photo_saved = { "labels": renderer.show_stand_labels, "problems": renderer.show_problems }
		renderer.show_stand_labels = false
		renderer.show_problems = false
		ui.visible = false
		renderer.clear_overlay()
	else:
		renderer.show_stand_labels = bool(_photo_saved.get("labels", false))
		renderer.show_problems = bool(_photo_saved.get("problems", false))
		ui.visible = true
	renderer.photo = on
	_world_sig = 0
	_refresh()
	_show_plan()


func _update_hover() -> void:
	if _drag != "":
		return
	if photo_mode:
		renderer.clear_overlay()   # a clean picture: no hover highlights
		return
	ui.hover_tip("")
	if not game.layout.in_plot(hover):
		renderer.clear_overlay()
		return
	var concourse := game.layout.concourse_tile_map(config)
	if tool == "move" and moving >= 0 and moving < game.layout.facilities.size():
		var mf: Facility = game.layout.facilities[moving]
		var mft := config.facility_type(mf.type_id)
		var probe := Facility.make(mf.type_id, hover, mf.style)
		probe.rot = mf.rot
		probe.level = mf.level
		var ctx := game.layout.placement_context(config)
		for k in game.layout.facilities.size():
			if k != moving:
				game.layout.facility_error(game.layout.facilities[k], config, ctx)
		var ok := game.layout.facility_error(probe, config, ctx) == ""
		renderer.show_ghost_tile(hover, ok, mf.size(mft), mft.layer == "underground", StadiumRenderer.level_height(game.layout, mf.level) if mft.layer == "concourse" else 0.0)
		ui.hover_tip("Move %s here" % mft.display_name if ok else "Can't go here")
		return
	if tool == "pitch":
		var at := _pitch_at(hover)
		var plan := game.pitch_move_plan(at)
		var gone: Array = plan["stands"]
		var ok: bool = plan["error"] == ""
		renderer.show_pitch_move(game.layout, at, ok, gone)
		if not ok:
			ui.hover_tip(String(plan["error"]).capitalize())
		elif not game.layout.pitch_placed:
			ui.hover_tip("Place the pitch · %s" % Season.money(config.num("plot/pitch_cost")))
		elif gone.is_empty():
			ui.hover_tip("Move the pitch here · stands move with it")
		else:
			ui.hover_tip("Move here · %d stand%s in red will be demolished" % [gone.size(), "" if gone.size() == 1 else "s"])
		return
	if config.site_items.has(tool):
		var free := not game.layout.solid_tiles(config).has(hover)
		renderer.show_site_ghost([hover] if free else [], [] if free else [hover], float(config.site_items[tool]["cost"]) <= budget_left())
		ui.hover_tip("%s · %s" % [config.site_items[tool]["name"], Season.money(float(config.site_items[tool]["cost"]))] if free else "Taken: pick open ground")
		return
	if config.stand_types.has(tool) and not game.layout.pitch_placed:
		renderer.clear_overlay()
		ui.hover_tip("Place the pitch first (Stands > Pitch)")
		return
	if config.stand_types.has(tool) and _stand_at(hover, game.layout.stand_tile_map(), concourse) < 0:
		var ghost := _placement(hover)
		if ghost != null:
			var t := config.stand_type(tool)
			var join := _neighbour(ghost)
			if join >= 0:
				ghost.depth = game.layout.stands[join].depth
			renderer.show_ghost_stand(ghost, game.layout.pitch, ghost.capacity(t) * t.build_cost_per_place <= budget_left())
			ui.hover_tip("%s+%s places · %s" % ["Extend · " if join >= 0 else "", _n(ghost.capacity(t)), Season.money(ghost.capacity(t) * t.build_cost_per_place)])
		else:
			renderer.show_ghost_tile(hover, false)
			ui.hover_tip("Stands go beside the pitch or in a corner")
	elif config.facility_types.has(tool):
		var ft := config.facility_type(tool)
		var probe := Facility.make(tool, hover)
		probe.rot = place_rot if can_turn_tool() else 0
		if ft.layer == "concourse":
			probe.level = level
		var ctx := game.layout.placement_context(config)
		for f in game.layout.facilities:
			game.layout.facility_error(f, config, ctx)
		var ok := game.layout.facility_error(probe, config, ctx) == "" and ft.build_cost <= budget_left()
		if ft.layer == "bowl":
			var si := _stand_at(hover, game.layout.stand_tile_map(), {})
			if si >= 0:
				var r := StadiumRenderer.stand_aabb(game.layout.stands[si], game.layout.pitch)
				renderer.show_ghost_tile(Vector2i(int(r.position.x), int(r.position.z)), ok, Vector2i(int(r.size.x), int(r.size.z)))
			else:
				renderer.clear_overlay()
		else:
			renderer.show_ghost_tile(hover, ok, ft.size, ft.layer == "underground", StadiumRenderer.level_height(game.layout, level) if ft.layer == "concourse" else 0.0)
		var note := "drop here" if ok else "can't go here"
		if ok and ft.layer == "outside" and ft.capacity > 0.0:
			var roads := game.layout.connected_roads(config)
			var linked := false
			for t in Layout.ring(Rect2i(hover, ft.size)):
				if not game.layout.in_plot(t) or roads.has(t):
					linked = true
			note = "on the street ✓" if linked else "needs an access road to the street"
		ui.hover_tip("%s · %s" % [Season.money(ft.build_cost), note])
	elif tool == "select" or tool == "":
		# light up whatever a click would pick, in any view
		var pick := _pick_at(hover)
		if pick.has("fac"):
			var f: Facility = game.layout.facilities[int(pick["fac"])]
			var ft := config.facility_type(f.type_id)
			var sz := f.size(ft)
			var y0 := StadiumRenderer.level_height(game.layout, f.level) if ft.layer == "concourse" else (-3.0 if ft.layer == "underground" else 0.0)
			renderer.show_pick(AABB(Vector3(f.pos.x, y0, f.pos.y), Vector3(sz.x, 2.6, sz.y)))
			ui.hover_tip("%s · click to select" % ft.display_name)
		elif pick.has("stand"):
			renderer.show_pick(StadiumRenderer.stand_aabb(game.layout.stands[int(pick["stand"])], game.layout.pitch))
			ui.hover_tip(_info_at(hover))
		else:
			renderer.show_hover_tile(hover)
			ui.hover_tip(_info_at(hover))
	else:
		renderer.show_hover_tile(hover)
		ui.hover_tip(_info_at(hover))


# --- Refresh / text --------------------------------------------------------

func _refresh() -> void:
	game.sandbox_top_up()
	_track_undo()
	ui.refresh()
	_sync_world()
	_show_plan()
	_autosave()  # cheap; keeps every build and setting safe


# --- Undo ---------------------------------------------------------------------
# Every change between matches can be undone (Ctrl+Z), up to UNDO_DEPTH steps.
# A snapshot of the layout and the club's money is taken whenever they change;
# playing a match draws a line under it.

const UNDO_DEPTH := 30
var _undo: Array = []
var _undo_last: Dictionary = {}
var _undo_sig := 0


func _undo_state() -> Dictionary:
	return { "layout": game.layout.to_dict(), "cash": game.club.cash, "club": game.club.to_dict() }


func _track_undo() -> void:
	var cur := _undo_state()
	var sig := hash(cur)
	if sig == _undo_sig:
		return
	_redo.clear()   # a new change: the redo trail is gone
	if not _undo_last.is_empty() and int(_undo_last.get("round", -1)) == game.reports.size() and int(_undo_last.get("season", -1)) == game.season_number:
		_undo.append(_undo_last)
		if _undo.size() > UNDO_DEPTH:
			_undo.pop_front()
	elif not _undo_last.is_empty():
		_undo.clear()   # a match was played: no going back past it
	cur["round"] = game.reports.size()
	cur["season"] = game.season_number
	_undo_last = cur
	_undo_sig = sig


var walk_info := false


## Where a stand is: the middle of its footprint, a little up.
func stand_centre(i: int) -> Vector3:
	var r := StadiumRenderer.stand_aabb(game.layout.stands[i], game.layout.pitch)
	return Vector3(r.position.x + r.size.x / 2.0, 2.0, r.position.z + r.size.z / 2.0)


## From the match report: fly the camera to a trouble spot, select the stand
## there and show the problem markers on the ground.
func fly_to(at: Vector3, stand := -1) -> void:
	camera.target = Vector3(at.x, 0.0, at.z)
	camera.distance = minf(camera.distance, 34.0)
	if stand >= 0 and stand < game.layout.stands.size():
		selected = stand
		selected_fac = -1
	if not renderer.show_problems:
		renderer.show_problems = true
		_world_sig = 0
	_refresh()


var needs_kind := ""   # the needs map on show ("" none)


## The latest home match this season (or the last report if it was at home).
func last_home_report() -> MatchdayReport:
	for i in range(game.reports.size() - 1, -1, -1):
		if game.reports[i].home:
			return game.reports[i]
	return last_report if last_report != null and last_report.home else null


## Needs map: where fans went without `kind` at the last home match ("" hides it).
func show_needs_map(kind: String) -> void:
	var r := last_home_report()
	if kind != "" and r == null:
		_say("Play a home match first: the needs map shows how the last one went.")
		kind = ""
	needs_kind = kind
	if kind != "" and layer != "concourse" and kind != "gates":
		_set_layer("concourse")
	renderer.show_needs_map(kind, game.layout, config, r)
	ui.show_needs_bar(kind)


## Info view on/off: how far fans walk to the stands from every tile.
func toggle_walk_info() -> void:
	walk_info = not walk_info
	renderer.show_walk_info(walk_info, game.layout, config)
	_say("Walk routes: how fans get from car parks, stops, stations and the town to the gates. Green a short walk, red a long one; paths make it quicker." if walk_info else "")


var _redo: Array = []


## Forget the undo trail (the money it holds is counted differently from here on).
func _undo_reset() -> void:
	_undo.clear()
	_redo.clear()
	var cur := _undo_state()
	_undo_sig = hash(cur)
	cur["round"] = game.reports.size()
	cur["season"] = game.season_number
	_undo_last = cur


func undo() -> void:
	if _undo.is_empty():
		_say("Nothing to undo.")
		return
	var now := _undo_state()
	now["round"] = game.reports.size()
	now["season"] = game.season_number
	_redo.append(now)
	_restore(_undo.pop_back())


## Put back what the last undo took away.
func redo() -> void:
	if _redo.is_empty():
		_say("Nothing to redo.")
		return
	var st: Dictionary = _redo.pop_back()
	if int(st.get("round", -1)) != game.reports.size() or int(st.get("season", -1)) != game.season_number:
		_redo.clear()
		_say("Nothing to redo.")
		return
	_undo.append(_undo_last)
	_restore(st)


func _restore(st: Dictionary) -> void:
	var sd: Dictionary = st["club"]
	game.layout = Layout.from_dict(st["layout"], config)
	var c := ClubState.from_dict(sd, config)
	# only the club's identity and money come back; results and fans stay as played
	for k in ["cash", "club_name", "stadium_name", "sponsor", "primary_color", "secondary_color", "third_color", "badge", "short_name", "founded", "ticket_prices", "squad_budget"]:
		game.club.set(k, c.get(k))
	selected = -1
	selected_fac = -1
	_world_sig = 0
	_undo_last = {}
	_undo_sig = 0
	var cur := _undo_state()
	_undo_sig = hash(cur)
	cur["round"] = game.reports.size()
	cur["season"] = game.season_number
	_undo_last = cur
	ui.refresh()
	_sync_world()
	_autosave()
	_say("Undone.")


func _sync_world() -> void:
	var c := game.club
	# (the pitch markings are drawn with the plot: their colour, width and the
	# centre crest redraw it too)
	var ssig := "%s|%s|%s|%s|%s|%s" % [game.layout.plot, game.layout.pitch, game.layout.pitch_placed, game.layout.line_color, game.layout.line_width, game.layout.centre_crest]
	if ssig != _static_sig or renderer.surroundings != game.layout.surroundings:
		_static_sig = ssig
		_static_plot = game.layout.plot
		renderer.pitch_pattern = game.layout.pitch_pattern
		renderer.surroundings = game.layout.surroundings
		renderer.build_static(game.layout)
		camera.bounds = Rect2(game.layout.plot)
	var prices := {}
	for side in Layout.LAND_SIDES:
		prices[side] = game.land_cost(side)
	renderer.show_land_offers(game.layout, prices)
	var sig := hash([game.layout.to_dict(), selected, last_report.seed if last_report else -1, game.reports.size(),
		c.club_name, c.primary_color, c.secondary_color, c.ground_name(config)])
	if sig != _world_sig:
		_world_sig = sig
		renderer.ground_name = c.ground_name(config)
		renderer.season_t = clampf(float(game.reports.size()) / 46.0, 0.0, 1.0)
		renderer.build_layout(game.layout, config, last_report, selected, c)
		if walk_info:
			renderer.show_walk_info(true, game.layout, config)
		if needs_kind != "":
			renderer.show_needs_map(needs_kind, game.layout, config, last_home_report())
	_update_hover()


func _facility_blurb(f: FacilityType) -> String:
	var bits := PackedStringArray()
	bits.append("%s: %s, upkeep %s/match." % [f.display_name, Season.money(f.build_cost), Season.money(f.upkeep_per_match)])
	var cs := MatchdaySim.crowd_served(config, f, game.club.staff_level("stewards") if game else 1.0)
	if int(cs["fans"]) > 0:
		bits.append("Serves about %s %s per match." % [_n(int(cs["fans"])), cs["what"]])
	if f.spend_per_customer > 0:
		bits.append("~%s a customer." % Season.money(f.spend_per_customer))
	if f.atmosphere_bonus > 0:
		bits.append("+%d atmosphere." % roundi(f.atmosphere_bonus))
	if f.sponsor_per_match > 0:
		bits.append("Sponsors ~%s/match." % Season.money(f.sponsor_per_match))
	if f.income_per_match > 0:
		bits.append("Earns ~%s/match." % Season.money(f.income_per_match))
	if f.box_price > 0:
		bits.append("Corporate boxes along the stand, ~%s each when sold." % Season.money(f.box_price))
	if f.kind == "lighting":
		bits.append("Lights the ground: put up %d or more and evening games are played under lights (without, they move to a weekday afternoon and fewer can come)." % config.integer("floodlights/min_masts"))
	if f.seats_taken > 0:
		bits.append("Takes %d seats." % f.seats_taken)
	if f.kind == "tunnel":
		bits.append("Where the teams walk out: every ground needs one, in a side stand.")
	if f.kind == "vom":
		bits.append("Click a stand to cut one in; a stand with none gets nobody in.")
	if f.per_ground and f.kind != "tunnel":
		bits.append("One for the whole ground.")
	if f.requires_tiers > 1:
		bits.append("Needs a stand with %d tiers." % f.requires_tiers)
	if f.mood_bonus > 0:
		bits.append("Happier fans (every fan in the ground)." if f.coverage >= 1e8 else "Happier fans (enough for %s)." % _n(f.coverage))
	if f.size != Vector2i.ONE:
		bits.append("%dx%d tiles." % [f.size.x, f.size.y])
	bits.append({ "concourse": "Place on the paving behind a stand.", "bowl": "Click a stand to mount it.",
		"outside": "Place on open ground.", "underground": "Dig anywhere except under the pitch." }[f.layer])
	return " ".join(bits)


static func _n(v: float) -> String:
	return Season.number(v)


# --- Plan, then confirm ----------------------------------------------------------
# In Build mode every costed change is a plan: the sim runs on borrowed money
# (PLAN_FLOAT on top of the real cash) so nothing is refused or really paid
# until Confirm. Cancel puts the ground back as it was. Cosmetic changes cost
# nothing, so they never open a plan and are kept as they are made.

const PLAN_FLOAT := 1.0e12
var _plan_base: Dictionary = {}
var _plan_cash := 0.0
var _plan_loan := 0.0


## Save the game as it really is: a plan in progress is left out (the ground
## as it was before the plan, with the real cash).
func save_game(path: String) -> int:
	if not planning():
		return game.save_file(path)
	var lay := game.layout
	var cash := game.club.cash
	game.layout = Layout.from_dict(_plan_base["layout"], config)
	game.club.cash = _plan_cash + (game.club.loan - _plan_loan)
	var err := game.save_file(path)
	game.layout = lay
	game.club.cash = cash
	return err


func planning() -> bool:
	return not _plan_base.is_empty()


## Start a plan from the ground as it is now (Build mode).
func plan_begin() -> void:
	if planning():
		return
	_plan_cash = game.club.cash
	_plan_loan = game.club.loan
	game.club.cash += PLAN_FLOAT
	game.cash_float = PLAN_FLOAT
	_plan_base = _undo_state()
	_undo_reset()


## Leave Build mode: the plan must be confirmed or cancelled first.
func plan_end() -> void:
	if not planning():
		return
	game.club.cash -= PLAN_FLOAT
	game.cash_float = 0.0
	_plan_base = {}
	_undo_reset()


## Money that comes in mid-plan (a concert) is real, not a refund on the plan.
func plan_income(amount: float) -> void:
	if planning():
		_plan_cash += amount


## What's left to spend: the cash, less what the plan already costs.
func budget_left() -> float:
	return plan_cash() - plan_cost() if planning() else game.club.cash


## The cash the club really has (also mid-plan).
func real_cash() -> float:
	return game.club.cash - PLAN_FLOAT if planning() else game.club.cash


## What the plan costs so far (negative = a refund). Loans taken mid-plan are not costs.
func plan_cost() -> float:
	if not planning():
		return 0.0
	return (_plan_cash + PLAN_FLOAT + (game.club.loan - _plan_loan)) - game.club.cash


## The money the plan can spend (cash before the plan, plus any new loan).
func plan_cash() -> float:
	return _plan_cash + (game.club.loan - _plan_loan) if planning() else game.club.cash


func plan_open() -> bool:
	return planning() and (absf(plan_cost()) >= 1.0 or not plan_lines().is_empty())


## Pay for the plan and keep it.
func plan_confirm() -> void:
	if not planning():
		return
	var cost := plan_cost()
	if cost > plan_cash() + 0.5 and not game.club.sandbox:
		_say("%s over budget: remove something first." % Season.money(cost - plan_cash()))
		return
	plan_end()
	game.sandbox_top_up()
	plan_begin()   # confirming draws a line under undo, like a match
	_say("Built! %s spent." % Season.money(cost) if cost >= 0.0 else "Done: %s back." % Season.money(-cost))
	_refresh()


## Throw the plan away: everything goes back to how it was.
func plan_cancel() -> void:
	if not planning():
		return
	game.club.loan = _plan_loan
	_restore(_plan_base)   # the snapshot holds the inflated cash
	_undo_reset()
	_say("Plan cancelled.")
	_refresh()


## Mark the plan on the ground: new and changed stands and buildings, and the
## outlines of what's coming down.
func _show_plan() -> void:
	var added: Array = []
	var removed: Array = []
	if plan_open():
		var was := Layout.from_dict(_plan_base["layout"], config)
		var old_by: Dictionary = {}
		for s in was.stands:
			old_by["%s:%d" % [s.side, s.offset]] = s
		var seen: Dictionary = {}
		for s in game.layout.stands:
			var key := "%s:%d" % [s.side, s.offset]
			seen[key] = true
			if not old_by.has(key) or JSON.stringify((old_by[key] as Stand).to_dict()) != JSON.stringify(s.to_dict()):
				if not old_by.has(key) or absf(Layout.stand_cost(old_by[key], config) - Layout.stand_cost(s, config)) >= 1.0:
					added.append(StadiumRenderer.stand_aabb(s, game.layout.pitch))
		for key in old_by:
			if not seen.has(key):
				removed.append(StadiumRenderer.stand_aabb(old_by[key], was.pitch))
		var old_f: Dictionary = {}
		for f in was.facilities:
			old_f["%s@%d,%d:%d" % [f.type_id, f.pos.x, f.pos.y, f.level]] = f
		var new_f: Dictionary = {}
		for f in game.layout.facilities:
			var k := "%s@%d,%d:%d" % [f.type_id, f.pos.x, f.pos.y, f.level]
			new_f[k] = true
			if not old_f.has(k):
				added.append(_fac_box(game.layout, f))
		for k in old_f:
			if not new_f.has(k):
				removed.append(_fac_box(was, old_f[k]))
	renderer.show_plan_marks(added, removed)


func _fac_box(l: Layout, f: Facility) -> AABB:
	var ft := config.facility_type(f.type_id)
	var sz := f.size(ft)
	var y := renderer.level_height(l, f.level) if ft.layer == "concourse" else 0.0
	return AABB(Vector3(f.pos.x, y, f.pos.y), Vector3(sz.x, 1.6, sz.y))


static func _side_name(side: String) -> String:
	var names := { "N": "North stand", "S": "South stand", "E": "East stand", "W": "West stand",
		"NE": "NE corner", "NW": "NW corner", "SE": "SE corner", "SW": "SW corner" }
	return String(names.get(side, side))


## The plan as lines of [text, cost], built by comparing the ground now with the
## ground when the plan started. Only things that cost money are listed.
var _plan_lines_key := 0
var _plan_lines_cache: Array = []


func plan_lines() -> Array:
	var out: Array = []
	if not planning():
		return out
	var key := hash([_undo_sig, game.club.cash, game.club.loan, _plan_cash])
	if key == _plan_lines_key and _undo_sig != 0:
		return _plan_lines_cache
	out = _plan_lines()
	_plan_lines_key = key
	_plan_lines_cache = out
	return out


func _plan_lines() -> Array:
	var out: Array = []
	var was := Layout.from_dict(_plan_base["layout"], config)
	var now := game.layout
	var listed := 0.0
	# stands: matched by where they stand
	var old_by: Dictionary = {}
	for s in was.stands:
		old_by["%s:%d" % [s.side, s.offset]] = s
	var seen: Dictionary = {}
	for s in now.stands:
		var key := "%s:%d" % [s.side, s.offset]
		var t := config.stand_type(s.type_id)
		var c := Layout.stand_cost(s, config)
		if not old_by.has(key):
			out.append(["New %s: %d places" % [_side_name(s.side).to_lower(), s.capacity(t)], c])
			listed += c
			continue
		seen[key] = true
		var o: Stand = old_by[key]
		var oc := Layout.stand_cost(o, config)
		if absf(c - oc) >= 1.0:
			var dcap := s.capacity(t) - o.capacity(config.stand_type(o.type_id))
			var what := "%+d places" % dcap if dcap != 0 else "changes"
			out.append(["%s: %s" % [_side_name(s.side), what], c - oc])
			listed += c - oc
	for key in old_by:
		if not seen.has(key):
			var o: Stand = old_by[key]
			out.append(["Knock down %s" % _side_name(o.side).to_lower(), 0.0])
	# facilities: counted per type
	var count := func(l: Layout) -> Dictionary:
		var d: Dictionary = {}
		for f in l.facilities:
			d[f.type_id] = int(d.get(f.type_id, 0)) + 1
		return d
	var a: Dictionary = count.call(was)
	var b: Dictionary = count.call(now)
	var ids: Dictionary = a.duplicate()
	ids.merge(b)
	for id in ids:
		var n := int(b.get(id, 0)) - int(a.get(id, 0))
		if n == 0:
			continue
		var ft := config.facility_type(id)
		if n > 0:
			out.append(["%s ×%d" % [ft.display_name, n], ft.build_cost * n])
			listed += ft.build_cost * n
		else:
			out.append(["Remove %s ×%d" % [ft.display_name, -n], 0.0])
	# buildings a bigger stand pushed out of the way
	var spots := func(l: Layout) -> Dictionary:
		var d: Dictionary = {}
		for f in l.facilities:
			if not d.has(f.type_id):
				d[f.type_id] = []
			(d[f.type_id] as Array).append(f.pos)
		return d
	var pa: Dictionary = spots.call(was)
	var pb: Dictionary = spots.call(now)
	for id in pb:
		if int(a.get(id, 0)) != int(b.get(id, 0)):
			continue   # added or removed: listed above
		var moved := 0
		for pos in pb[id]:
			if not (pa.get(id, []) as Array).has(pos):
				moved += 1
		if moved > 0:
			out.append(["Moved out of the way: %s ×%d" % [config.facility_type(id).display_name, moved], 0.0])
	# land and paths
	for side in ["N", "S", "E", "W"]:
		var n := int(now.land.get(side, 0)) - int(was.land.get(side, 0))
		if n > 0:
			out.append(["Land: %d strip%s %s" % [n, "s" if n > 1 else "", { "N": "north", "S": "south", "E": "east", "W": "west" }[side]], 0.0])
	var paths := now.site.size() - was.site.size()
	if paths != 0:
		out.append(["Paths and landscaping %+d" % paths, 0.0])
	# what's left (land prices, refunds on demolition, fees) in one line
	if not out.is_empty() or absf(plan_cost()) >= 1.0:
		var rest := plan_cost() - listed
		if absf(rest) >= 1.0:
			out.append(["Land, refunds and fees" if rest < 0.0 or now.land != was.land else "Other building work", rest])
	return out
