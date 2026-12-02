extends GutTest
## The famous grounds shipped with the game (data/famous) keep loading, at
## about their real size.

var config: SimConfig


func before_all() -> void:
	config = SimConfig.load_default()


func test_every_famous_ground_loads_at_a_real_size() -> void:
	var real := { "celtic": 60411, "marseille": 67394, "bilbao": 53331 }
	for key in real:
		var g := Season.load_file(config, "res://data/famous/%s.json" % key)
		assert_not_null(g, key)
		if g == null:
			continue
		var cap := g.layout.capacity_total(config)
		assert_almost_eq(float(cap), float(real[key]), real[key] * 0.12, "%s holds about its real crowd" % key)
		assert_true(g.layout.placed_voms and g.layout.tunnel(config) != null, "%s has its tunnel" % key)
