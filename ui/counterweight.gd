extends Control

var load_value := 0
var target_value := 3

func _ready() -> void:
	custom_minimum_size.y = 54
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var left := 22.0
	var span := maxf(8,size.x-2*left)
	var chain := Color("#cfb58b")
	draw_line(Vector2(left,27),Vector2(left+span,27),chain,2)
	for notch in 9:
		var x := roundf(left+span*notch/8)
		draw_line(Vector2(x,23),Vector2(x,31),chain,2)
		if notch == target_value:
			draw_colored_polygon(PackedVector2Array([Vector2(x-7,5),Vector2(x+7,5),Vector2(x,16)]),Color("#ffcc71"))
		if notch == load_value:
			draw_line(Vector2(x,26),Vector2(x,37),chain,2)
			draw_rect(Rect2(x-9,35,18,12),Color("#7a929d"))
			draw_rect(Rect2(x-9,35,18,12),Color("#e1e7da"),false,2)
