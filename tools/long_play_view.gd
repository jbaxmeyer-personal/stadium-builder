extends SceneTree
## Long play with the view running (godot --rendering-driver vulkan -s tools/long_play_view.gd -- --seasons=N): the growth bot plays seasons in the real
## game scene, the world rebuilt after every home match, and any script error
## or crash shows in the log.
var main
func _init() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()
func _run() -> void:
	for i in 5:
		await process_frame
	if main.ui.menu:
		main.ui.menu.queue_free()
	main.ui._guide_finish()
	var bot = load("res://tools/autoplay.gd")
	var seasons := 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seasons="):
			seasons = int(a.get_slice("=", 1))
	main._set_game(main._new_game())
	var g: Season = main.game
	var rounds := 0
	for k in seasons:
		while not g.is_over():
			# a little building every match, like a player
			if g.club.cash > 300000.0 and g.layout.stands.size() < 4:
				for side in ["N", "S", "E", "W"]:
					g.build_stand(Stand.make(side, "seated", 0, Stand.side_length(side, g.layout.pitch), 4))
				g.layout.placed_voms = false
				g.layout.placed_gates = false
			var r: MatchdayReport = g.play_next()
			main.last_report = r
			if r.home:
				main._world_sig = 0
				main._refresh()
				await process_frame
			rounds += 1
		print("season ", g.season_number, " ok, fans ", int(g.club.fanbase), " stands ", g.layout.stands.size(), " frames ", rounds)
		g.start_next_season()
		main._autosave()
	print("LONGVIEW DONE")
	quit(0)
