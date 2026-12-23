extends Control
## Marks are read from the live cast. The simulation handles every pull.
var tension := 4
var landed := 0
var needed := 3
var unit := 1.0

func setup(values: Array, factor: float) -> void:
	name = "Reel"
	mouse_filter = MOUSE_FILTER_IGNORE
	tension = values[0]
	landed = values[1]
	needed = values[2]
	unit = factor
	custom_minimum_size.y = 92*unit
	accessibility_name = "Line %d of 8. Catch %d of %d." % [tension,landed,needed]

func _draw() -> void:
	var font := get_theme_default_font()
	var px := mini(roundi(17*unit),floori(size.x/12))
	var gold := Color("#ffda90")
	var mint := Color("#79d2be")
	var warning := Color("#ff987a")
	var center := Vector2(0,47*unit)
	var step := size.x/9.0
	var height := 10.0*unit
	draw_string(font,Vector2(0,19*unit),"Line %d/8"%tension,HORIZONTAL_ALIGNMENT_LEFT,size.x,px,gold)
	draw_string(font,Vector2(0,19*unit),"Catch %d/%d"%[landed,needed],HORIZONTAL_ALIGNMENT_RIGHT,size.x,px,mint)
	for i: int in 9:
		center.x = step*(i+0.5)
		var danger := i==0 or i==8
		var color := warning if danger else mint
		if i==tension: color = gold
		var half := Vector2(step*0.46,height*0.65)
		draw_rect(Rect2(center-half,half*2),Color(color,1.0 if i==tension else 0.46))
		if danger:
			for sign_x: int in [-1,1]:
				var diagonal := Vector2(1.0,sign_x)*minf(half.y*0.67,half.x*0.6)
				draw_line(center-diagonal,center+diagonal,Color("#301b22"),2.0*unit,true)
		if i==tension:
			var tip := center-Vector2(0,height*0.72)
			draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-0.64,-0.9)*height,tip+Vector2(0.64,-0.9)*height]),gold)
	for i: int in needed:
		var span := size.x/needed
		var box := Rect2(i*span+2,70*unit,span-4,7*unit)
		draw_rect(box,mint if i<landed else Color("#314853"))
