class_name NeedBar
extends Control
## A stacked bar: met (green), gave up queueing (amber), went without (red).

const C_MET := Color(0.42, 0.78, 0.45)
const C_QUEUE := Color(0.95, 0.68, 0.25)
const C_NONE := Color(0.92, 0.36, 0.3)

var met := 0
var queue := 0
var none := 0


func _init(p_met := 0, p_queue := 0, p_none := 0, w := 240.0) -> void:
	met = p_met
	queue = p_queue
	none = p_none
	custom_minimum_size = Vector2(w, 14)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(1, 1, 1, 0.08))
	var total := float(met + queue + none)
	if total <= 0.0:
		return
	var x := 0.0
	for seg in [[met, C_MET], [queue, C_QUEUE], [none, C_NONE]]:
		var w := size.x * float(seg[0]) / total
		if w > 0.0:
			draw_rect(Rect2(x, 0, w, size.y), seg[1])
		x += w
