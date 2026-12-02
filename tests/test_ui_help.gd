extends GutTest
## Every labelled slider and choice row in the HUD has a help tip (shown in the
## status line), so no setting is a mystery.

func test_every_labelled_control_has_help() -> void:
	var src := FileAccess.get_file_as_string("res://view/ui/game_ui.gd")
	var help_start := src.find("const HELP := {")
	var help_end := src.find("\n}\n", help_start)
	var help := src.substr(help_start, help_end - help_start)
	var re := RegEx.new()
	re.compile("_(slider|chips)\\(\"([^\"]+)\"")
	var missing: Array[String] = []
	for m in re.search_all(src):
		var label := m.get_string(2)
		if not help.contains("\"%s\":" % label) and not missing.has(label):
			missing.append(label)
	assert_eq(missing.size(), 0, "no help for: %s" % ", ".join(missing))
