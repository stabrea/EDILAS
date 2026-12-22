extends Control
const Actors = preload("res://actors/actors.gd")
const Cloak = preload("res://actors/cloak.gd")
var style := 0
var heading := 1
var _actor := Actors.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var center := Vector2(size.x*0.5,size.y*0.9).round()
	var scale_factor := minf(3.4,size.y/46.0)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#10252d"))
	draw_arc(center,scale_factor*17,PI,TAU,20,Color("#46616a"),2)
	draw_set_transform(center,0,Vector2.ONE*scale_factor)
	_actor.pilgrim_style = style
	_actor.draw_actor(self,Vector2.ZERO,"hero",Vector2.DOWN.rotated(-heading*PI/4),"idle",0.2,"sword")
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in Cloak.DYES.size():
		var box := Rect2(10+i*18,size.y-18,12,11)
		draw_rect(box,Cloak.COLORS[i])
		if i==floori(style/float(Cloak.PINS.size())):
			draw_rect(box.grow(2),Color("#fff0ca"),false,2)
