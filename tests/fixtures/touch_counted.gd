extends "res://ui/touch.gd"
var layout_calls := 0
func layout_for(bounds: Rect2, compact: bool = false) -> void:
	layout_calls += 1
	super.layout_for(bounds,compact)
