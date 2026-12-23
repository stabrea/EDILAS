extends RefCounted
## Draw ten hearts against the current HP cap. Bread shows fullness, never damage.
## The unrounded remainder is drawn by clipping the last bright icon.
const State = preload("res://core/state.gd")
const Stock = preload("res://craft/stock.gd")
const Nutrition = preload("res://journey/nutrition.gd")
const GOLD := Color("#ffda90")
const IVORY := Color("#ffefd7")
const AQUA := Color("#7ce1d2")
const DANGER := Color("#ff9679")
const DIM := Color("#bad1d5")
const HEARTS := 10
const LOAVES := 8
const SEASONS := ["Spring","Summer","Autumn","Winter"]
const ROLL := [
	"       aaaa    ",
	"     aabbcca   ",
	"   aabbdecdda  ",
	"  abbbedcddda  ",
	" abbdecddddea  ",
	"abbedcddddeea  ",
	"abcddddeeeefa  ",
	"acdddeeefffa   ",
	"aeeefffffaa    ",
	"affaafaaa      ",
	" aaaa          "
]
var _bread: Texture2D
var _heart: Texture2D
var _stamina: Texture2D
var _coin: Texture2D
var _idle: StyleBoxFlat
var _ready: StyleBoxFlat
var _hot: StyleBoxFlat
var _font: Font

func _init(font: Font, icons: RefCounted) -> void:
	_font = font
	_heart = icons.get_icon("heart")
	_stamina = icons.get_icon("lightning")
	_coin = icons.get_icon("gold")
	# One tiny, hand-pixelled golden roll. Upload once, then reuse every frame.
	var ink := {"a":Color("#905331"),"b":Color("#fff3bc"),"c":Color("#ffd589"),
		"d":Color("#f2ac55"),"e":Color("#bf713d"),"f":Color("#844234")}
	var art := Image.create_empty(15,11,false,Image.FORMAT_RGBA8)
	for y: int in ROLL.size():
		for x: int in ROLL[y].length():
			var key: String = ROLL[y][x]
			if ink.has(key):
				art.set_pixel(x,y,ink[key])
	_bread = ImageTexture.create_from_image(art)
	_idle = _style(Color("#142d37"),Color("#405459"))
	_ready = _style(Color("#233938"),Color("#b59052"))
	_hot = _style(Color("#2e4945"),GOLD)

static func _style(bg: Color, edge: Color) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = edge
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(5)
	return shape

static func fraction(value: float, capacity: float, index: int, total: int) -> float:
	return clampf(value*total/maxf(capacity,1.0)-index,0.0,1.0)

static func hp_text(value: float, cap: float) -> String:
	return "%d/%d" % [ceili(maxf(0,value)),ceili(cap)]

func _label(c: CanvasItem, box: Rect2, text: String, pixels: float, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var px := maxi(1,roundi(pixels))
	var actual := _font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if actual > box.size.x:
		px = maxi(1,floori(px*box.size.x/actual))
	var base := box.get_center().y+(_font.get_ascent(px)-_font.get_descent(px))*0.5
	c.draw_string(_font,Vector2(box.position.x,base).round(),text,align,box.size.x,px,color)

func _pips(c: CanvasItem, box: Rect2, icon: Texture2D, value: float, capacity: float, total: int) -> void:
	var pitch := box.size.x/total
	var unit := minf(pitch*0.98,box.size.y*icon.get_width()/icon.get_height())
	var dimensions := Vector2(unit,unit*icon.get_height()/icon.get_width()).round()
	for n: int in total:
		var fill := fraction(value,capacity,n,total)
		var dest := Rect2((box.position+Vector2(pitch*(n+0.5),box.size.y*0.5)-dimensions*0.5).round(),dimensions)
		if fill < 1.0:
			c.draw_texture_rect(icon,dest,false,Color(0.46,0.52,0.60,0.73))
		if fill >= 1.0:
			c.draw_texture_rect(icon,dest,false)
		elif fill > 0.0:
			# Do not lose a living player's last sliver of health to transparent padding.
			var portion := 0.10+fill*0.80
			dest.size.x *= portion
			c.draw_texture_rect_region(icon,dest,Rect2(0,0,icon.get_width()*portion,icon.get_height()))

func _energy(c: CanvasItem, box: Rect2, s: State) -> void:
	var bar := Rect2(box.position,Vector2(roundf(box.size.x),maxf(2,roundf(box.size.y))))
	c.draw_rect(bar,Color("#32444c"))
	bar.size.x = roundf(bar.size.x*fraction(s.stamina,s.max_stamina,0,1))
	if bar.size.x > 0:
		c.draw_rect(bar,Color("#3ba99e"))
		c.draw_rect(Rect2(bar.position,Vector2(bar.size.x,ceilf(bar.size.y*0.45))),AQUA)

func _snack(c: CanvasItem, area: Rect2, button: Button, food: String, icon: Texture2D, count: int, status: String, compact: bool) -> void:
	var box := area.grow(-minf(6.0,area.size.y*0.042))
	var hot := button.is_hovered() or button.button_pressed
	c.draw_style_box(_hot if hot else (_ready if status=="Eat" else _idle),box)
	var w := box.size.x
	var h := box.size.y
	var at := box.position
	var side := minf(w*0.78,h*(0.54 if compact else 0.43))
	var tint := DIM
	if status == "Eat":
		tint = GOLD
	elif status == "No snack":
		tint = DANGER
	var end_label := 0.68 if not compact and not food.is_empty() else 0.79
	var image_y := end_label*0.49
	if icon:
		var origin := at+Vector2(w*0.5,h*image_y)-Vector2.ONE*side*0.5
		c.draw_texture_rect(icon,Rect2(origin.round(),(Vector2.ONE*side).round()),false,Color.WHITE if not food.is_empty() else Color(0.82,0.85,0.87,0.72))
	var font_px := minf(w*0.24,h*(0.25 if compact else 0.16))
	_label(c,Rect2(at+Vector2(3,h*(end_label-0.1)),Vector2(w-6,h*0.2)),status,font_px,tint,HORIZONTAL_ALIGNMENT_CENTER)
	if not compact and not food.is_empty():
		_label(c,Rect2(at+Vector2(3,h*0.77),Vector2(w-6,h*0.19)),Stock.title(food)+" ×%d" % count,font_px*0.78,IVORY,HORIZONTAL_ALIGNMENT_CENTER)

func paint(c: CanvasItem, s: State, held: Rect2, weapon: Texture2D, button: Button, fullness: float, food: String, icon: Texture2D, experience: float, compact: bool, cue: String) -> void:
	var w := held.size.x
	var h := held.size.y
	var a := held.position
	var thin := compact and not cue.is_empty()
	var hp := hp_text(s.hp,s.max_hp)
	var sp := hp_text(s.stamina,s.max_stamina)
	var hp_tint := DANGER if s.hp <= s.max_hp*0.25 else IVORY
	var food_tint := DANGER if fullness <= 25.0 else GOLD
	var status := "Full" if s.hp>=s.max_hp and fullness>95.0 else "No snack"
	var preview := Nutrition.future_item(s) if food.is_empty() else food
	if Nutrition.eat_phase(s)>=0.0:
		status = "Eating"
	elif not food.is_empty():
		status = "Eat"
	_snack(c,button.get_rect(),button,preview,icon,s.count(preview),status,compact)
	if compact:
		var offset := h*0.1
		var span := w-2*offset
		var pts := h*0.22
		var symbol := h*0.30
		if weapon:
			c.draw_texture_rect(weapon,Rect2(a+Vector2(offset,h*0.04),Vector2.ONE*symbol),false)
		_label(c,Rect2(a+Vector2(offset+symbol,0),Vector2(span*0.60-symbol,h*0.33)),cue if thin else "Lv. %d" % s.level,pts,GOLD)
		_label(c,Rect2(a+Vector2(offset+span*0.60,0),Vector2(span*0.40,h*0.33)),hp,pts,hp_tint,HORIZONTAL_ALIGNMENT_RIGHT)
		_pips(c,Rect2(a+Vector2(offset,h*0.34),Vector2(span,h*0.22)),_heart,s.hp,s.max_hp,HEARTS)
		_energy(c,Rect2(a+Vector2(offset,h*0.595),Vector2(span,h*0.08)),s)
		_pips(c,Rect2(a+Vector2(offset,h*0.73),Vector2(span,h*0.19)),_bread,fullness,100,LOAVES)
		return
	var margin := w*0.043
	var unit := minf(w*0.058,h*0.145)
	var wide := w-2*margin
	var emblem := minf(h*0.235,w*0.12)
	if weapon:
		c.draw_texture_rect(weapon,Rect2(a+Vector2(margin,h*0.025),Vector2.ONE*emblem),false)
	_label(c,Rect2(a+Vector2(margin+emblem+5,0),Vector2(wide*0.69-emblem-5,h*0.29)),"Lv. %d  ·  %s" % [s.level,Stock.title(s.weapon)],unit,IVORY)
	var coin := emblem*0.73
	c.draw_texture_rect(_coin,Rect2(a+Vector2(w-margin-coin,h*0.145-coin*0.5),Vector2.ONE*coin),false)
	_label(c,Rect2(a+Vector2(w*0.68,0),Vector2(w*0.32-margin-coin-4,h*0.29)),str(s.gold),unit,GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var span := wide*0.69
	_pips(c,Rect2(a+Vector2(margin,h*0.29),Vector2(span,h*0.2)),_heart,s.hp,s.max_hp,HEARTS)
	_label(c,Rect2(a+Vector2(margin+span+3,h*0.29),Vector2(wide-span-3,h*0.2)),hp,unit*0.95,hp_tint,HORIZONTAL_ALIGNMENT_RIGHT)
	var flash := h*0.175
	c.draw_texture_rect(_stamina,Rect2(a+Vector2(margin,h*0.519),Vector2.ONE*flash),false)
	_energy(c,Rect2(a+Vector2(margin+flash+3,h*0.57),Vector2(span-flash-4,h*0.077)),s)
	_label(c,Rect2(a+Vector2(margin+span+3,h*0.50),Vector2(wide-span-3,h*0.20)),sp,unit*0.95,AQUA,HORIZONTAL_ALIGNMENT_RIGHT)
	_pips(c,Rect2(a+Vector2(margin,h*0.725),Vector2(span,h*0.14)),_bread,fullness,100,LOAVES)
	_label(c,Rect2(a+Vector2(margin+span+3,h*0.695),Vector2(wide-span-3,h*0.20)),str(ceili(fullness))+"%",unit*0.95,food_tint,HORIZONTAL_ALIGNMENT_RIGHT)
	var xp := Rect2(a+Vector2(margin,h*0.928),Vector2(wide,3))
	c.draw_rect(xp,Color("#3c4746"))
	xp.size.x *= clampf(experience,0.0,1.0)
	c.draw_rect(xp,GOLD)

static func daylight(minute: int) -> bool:
	return minute >= 360 and minute < 1080

# A moon lasts four seven-day seasons. Midnight never changes the visible phase.
static func lunar_phase(day: int, minute: int) -> float:
	var evening := day - 1 if minute < 360 else day
	return posmod(evening+5,28)/28.0

func _sky(c: CanvasItem, center: Vector2, radius: float, day: int, minute: int) -> void:
	var sun := daylight(minute)
	var tone := GOLD if sun else Color("#acd3ff")
	var sky := Color("#252f36") if sun else Color("#0b1730")
	c.draw_circle(center,radius,sky,true,-1,true)
	c.draw_arc(center,radius,0,TAU,48,Color(tone,0.5),1.25,true)
	# Dawn at left, noon at top, sunset at right, midnight below.
	var bearing := Vector2.from_angle(PI*0.5+minute*TAU/1440.0)
	var tip := center+bearing*radius
	c.draw_circle(tip,radius*0.17,Color("#0d1920"),true,-1,true)
	c.draw_circle(tip,radius*0.115,tone,true,-1,true)
	if sun:
		for i: int in 8:
			var ray := Vector2.from_angle(TAU*i/8.0)*radius
			c.draw_line(center+ray*0.53,center+ray*(0.79 if i%2==0 else 0.69),tone,radius*0.09,true)
		c.draw_circle(center,radius*0.40,Color("#eb9b40"),true,-1,true)
		c.draw_circle(center-Vector2.ONE*radius*0.05,radius*0.32,Color("#ffe6a3"),true,-1,true)
		return
	var phase := lunar_phase(day,minute)
	var r := radius*0.61
	c.draw_circle(center,r,Color("#294867"),true,-1,true)
	c.draw_arc(center,r,0,TAU,32,Color(tone,0.7),1.0,true)
	if is_zero_approx(phase):
		return
	var side := 1.0 if phase <= 0.5 else -1.0
	var lit := PackedVector2Array()
	for i: int in 21:
		var arc := Vector2.from_angle(-PI*0.5+PI*i/20.0)
		lit.append(center+Vector2(arc.x*side,arc.y)*r)
	for i: int in range(19,0,-1):
		var arc := Vector2.from_angle(-PI*0.5+PI*i/20.0)
		lit.append(center+Vector2(arc.x*side*cos(TAU*phase),arc.y)*r)
	c.draw_colored_polygon(lit,Color("#daedff"))

func clock(c: CanvasItem, s: State, box: Rect2, heading: String, scale_ui: float) -> void:
	var edge := minf(box.size.y,box.size.x*0.23)
	var r := edge*0.34
	var center := box.get_center()
	if r >= 10:
		_sky(c,Vector2(box.position.x+edge*0.5,center.y),r,s.day,s.minute)
	else:
		edge = 0.0
	var span := box.size.x-edge-10
	_label(c,Rect2(box.position+Vector2(edge,0),Vector2(span,box.size.y*0.56)),heading,17*scale_ui,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	var time := "%s %d  ·  %02d:%02d  ·  %s" % [SEASONS[((s.day-1)/7)%4],(s.day-1)%7+1,s.minute/60,s.minute%60,s.weather.capitalize()]
	_label(c,Rect2(box.position+Vector2(edge,box.size.y*0.48),Vector2(span,box.size.y*0.46)),time,15*scale_ui,DIM,HORIZONTAL_ALIGNMENT_CENTER)
