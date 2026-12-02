extends SceneTree
## Does every look setting change what's on screen? Renders the Celtic Park
## save, changes one setting at a time, and compares the pictures.
var main
func _init() -> void:
	main = load("res://view/main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()
func _grab() -> Image:
	main._world_sig = 0
	main._refresh()
	for i in 6:
		await process_frame
	return root.get_texture().get_image()
func _diff(a: Image, b: Image) -> float:
	var n := 0.0
	var tot := 0
	for y in range(0, a.get_height(), 8):
		for x in range(0, a.get_width(), 8):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			n += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			tot += 1
	return n / tot
func _run() -> void:
	for i in 5:
		await process_frame
	if main.ui.menu:
		main.ui.menu.queue_free()
	main.ui._guide_finish()
	main.load_named("res://data/famous/celtic.json")
	main.renderer.set_surroundings_visible(false)
	main.set_photo_mode(true)
	var p: Rect2i = main.game.layout.pitch
	var cam = main.camera
	cam.target = Vector3(p.get_center().x, 0, p.get_center().y)
	# over the pitch, looking at the corner by the near touchline: lines, goal,
	# boards, dugouts and the surround all in view
	cam.target = Vector3(p.end.x - 1, 0.5, p.get_center().y)
	cam.distance = 9.0; cam.yaw = deg_to_rad(270); cam.pitch = deg_to_rad(-25); cam.snap()
	var lay: Layout = main.game.layout
	lay.ad_boards = "club"
	var checks := {
		"line_width": [2.0], "line_color": ["ff3030"], "goal_style": ["box"], "net_color": ["ff0000"],
		"ad_height": [2.0], "ad_runs": ["goals"], "centre_crest": [true],
	}
	var base: Image = await _grab()
	base.save_png("/tmp/claude-0/opt_base.png")

	var flat: Array[String] = []
	for key in checks:
		var old: Variant = lay.get(key)
		for v in checks[key]:
			lay.set(key, v)
			var img: Image = await _grab()
			var d := _diff(base, img)
			print("%-18s -> %-12s  change %.4f%s" % [key, str(v), d, "   <-- NO VISIBLE CHANGE" if d < 0.002 else ""])
			if d < 0.002:
				flat.append(key)
		lay.set(key, old)
	print("OPTCHECK flat: ", flat)
	quit(0)
