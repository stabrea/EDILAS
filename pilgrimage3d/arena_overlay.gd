extends "res://arena/stage.gd"
## Draw the same duel rules on a restrained, camera-independent interface.
const Icons = preload("res://icons/icons.gd")
const Vitals = preload("res://ui/vitals.gd")
var _eye: Camera3D
var _ratio := Vector2.ONE
var _icons := Icons.new()
var _vitals := Vitals.new(ThemeDB.fallback_font,_icons)
var _glass := StyleBoxFlat.new()

func _init() -> void:
	_glass.bg_color = Color("#091925ed")
	_glass.border_color = Color("#cd975a9a")
	_glass.set_corner_radius_all(5)
	_glass.set_border_width_all(1)
	_glass.shadow_color = Color("#00081270")
	_glass.shadow_size = 7

func _shade(c: CanvasItem, viewport: Vector2, downward: bool) -> void:
	var top := 0.0 if downward else viewport.y
	var end := top+viewport.y*(0.26 if downward else -0.26)
	var alpha := Color("#090e1c8c") if downward else Color("#090d18ba")
	var none := Color(alpha,0.0)
	c.draw_polygon(PackedVector2Array([Vector2(0,top),Vector2(viewport.x,top),Vector2(viewport.x,end),Vector2(0,end)]),
		PackedColorArray([alpha,alpha,none,none]))

func _bounds(x: float,y: float,w: float,h: float) -> Rect2:
	return Rect2((_base+Vector2(x,y)*_scale).round(),(Vector2(w,h)*_scale).round())

func _screen(p: Vector3) -> Vector2:
	return (_eye.unproject_position(p)*_ratio-_base)/_scale

func _tag(c: CanvasItem, value: String, at: Vector2, color: Color, rise: float) -> void:
	_label(c,value,clampf(at.x-80,-_base.x/_scale,480+_base.x/_scale),clampf(at.y-rise,73.0,285.0),160,17,color,HORIZONTAL_ALIGNMENT_CENTER)

func paint(c: CanvasItem, s: State, viewport: Vector2, quiet: bool, factor: float,
		keys: Dictionary, eye: Camera3D, player: Vector3, enemy: Vector3) -> void:
	_eye = eye
	_ratio = viewport/Vector2(eye.get_viewport().size)
	_scale = minf(viewport.x/STAGE.x,viewport.y/STAGE.y)
	_base = ((viewport-STAGE*_scale)*0.5).floor()
	_font_scale = factor
	_keys = keys
	var a := s.arena
	_id = a.id
	_accent = Color(Patterns.FOES[_id][5])
	_shade(c,viewport,true)
	_shade(c,viewport,false)
	var top := enemy+Vector3.UP*(float(Patterns.FOES[_id][4])/22.0+0.45)
	var foe := _screen(top)
	var lead := _screen(player+Vector3.UP*2.12)
	var mark := _base+foe*_scale
	if Patterns.exposed(a):
		var weak := Patterns.weak_point(a)
		var world := Vector3(weak.x/22.0,(GROUND-weak.y)/22.0,enemy.z)
		var core := eye.unproject_position(world)*_ratio
		for j in 4:
			var angle := j*PI*0.5
			c.draw_arc(core,11*_scale,angle-0.63,angle+0.63,10,DARK,4*_scale,true)
			c.draw_arc(core,11*_scale,angle-0.63,angle+0.63,10,LIGHT,1.5*_scale,true)
		_diamond(c,core,3*_scale,LIGHT)
	if Patterns.reflected(a):
		var crown := PackedVector2Array()
		for v: Vector2 in [Vector2(-10,-6),Vector2(-6,2),Vector2(6,2),Vector2(10,-6),Vector2(4,-2),Vector2(0,-10),Vector2(-4,-2)]:
			crown.append(mark+v*_scale)
		c.draw_colored_polygon(crown,LIGHT)
	if a.stunned>0.0:
		for i: int in 3:
			_diamond(c,mark+Vector2(i-1,0)*10*_scale,3.0*_scale,LIGHT)
	if a.bleeding>0.0:
		for i: int in a.wounds:
			_diamond(c,mark+Vector2(-13+i*9,8)*_scale,3.25*_scale,RUST)
	if _id=="source" and a.phase==4:
		for i: int in 5:
			var spot := _base+Vector2(320+(i-2)*12,39)*_scale
			_diamond(c,spot,5*_scale,DARK)
			_diamond(c,spot,3.7*_scale,Patterns.SIGILS[i] if i<a.seals else Color("#5f656a"))
	if a.hit>0:
		_tag(c,a.hit_text,foe,LIGHT,7.0 if quiet else 6.0+(0.34-a.hit)*58)
	if a.tip>0 and a.state not in ["shift","death"]:
		if absf(lead.x-foe.x)<65 and a.hit>0:
			lead.y += 35
		_tag(c,a.hint,lead,MINT if a.hurt<=0 else TELL,5)
	_interface(c,s,viewport)

func _interface(c: CanvasItem, s: State, viewport: Vector2) -> void:
	var a := s.arena
	var large := clampf(_font_scale-1.0,0,1)
	_base.y = 0.0
	var x := 12.0
	var w := 190.0+26.0*large
	var right := 640.0-x-w
	var label_y := 23.0+7.0*large
	var h := label_y+18.0
	for edge: float in [x,right]:
		c.draw_style_box(_glass,_bounds(edge,8,w,h))
		var at := _base+Vector2(edge,8+h*0.5)*_scale
		_diamond(c,at,3.2*_scale,GOLD)
	var caption := "Guard" if a.duel else s.weapon.capitalize()
	var value := "%d / 100" % ceili(a.posture) if a.duel else Vitals.hp_text(s.hp,s.max_hp)
	_label(c,caption,x+9,label_y,w*0.56,18,GOLD)
	_label(c,value,x+w*0.56,label_y,w*0.44-9,17,PAPER,HORIZONTAL_ALIGNMENT_RIGHT)
	if a.duel:
		_meter(c,x+9,label_y+6,w-18,6,a.posture/100.0,GOLD)
	else:
		_vitals._pips(c,_bounds(x+6,label_y+1,w-12,15),_vitals._heart,s.hp,s.max_hp,10)
	_vitals._energy(c,_bounds(x+9,label_y+16,w-18,3),s)
	var name: String = Patterns.FOES[_id][0]
	_label(c,name,right+9,label_y,w*0.70,19,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	_label(c,"%d" % ceili(a.life),right+w*0.71,label_y,w*0.29-9,17,_accent,HORIZONTAL_ALIGNMENT_RIGHT)
	_meter(c,right+9,label_y+7,w-18,8,float(a.life)/float(a.maximum),_accent,true)
	if not a.duel:
		for mark: float in ([0.25,0.5,0.75] if _id=="source" else [0.3,0.7]):
			c.draw_rect(_bounds(right+9+mark*(w-18),label_y+6,1,10),DARK)
	var middle := "Round %d" % a.phase if a.duel else "Phase %d" % a.phase
	var mid_width := 94.0+large*28
	c.draw_style_box(_glass,_bounds(320-mid_width*0.5,8,mid_width,20+large*7))
	_label(c,middle,322-mid_width*0.5,label_y,mid_width-4,17,GOLD,HORIZONTAL_ALIGNMENT_CENTER,true)
	if a.duel:
		for i: int in 4:
			var dot := _base+Vector2(320+[-24,-12,12,24][i],label_y+13)*_scale
			var lit: bool = (i<a.rounds) if i<2 else ((3-i)<a.foe_rounds)
			_diamond(c,dot,5*_scale,DARK)
			_diamond(c,dot,3.5*_scale,TEAL_COLOR if lit and i<2 else (TELL if lit else Color("#827567")))
	var rule := ""
	if _id=="source" and a.phase==4 and a.seals<5:
		rule = "%s   Unite five   ·   %d/5" % [_keys.get("imprint","R"),a.seals]
	elif Patterns.reflected(a):
		rule = "Strike the crowned body"
	elif a.ward:
		rule = "Ward  ·  Break with one hit"
	if rule:
		_label(c,rule,right,24+h+5*large,w,16,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
	if not a.duel and Catalog.IMPRINTS.has(s.mark.get("imprint","")):
		var cd := ceili(float(s.battle.get("imprint_cd",0)))
		var imprint := "%s  %s  ·  %s" % [_keys.get("imprint","R"),Catalog.IMPRINTS[s.mark.imprint].name,"%ds" % cd if cd else "Ready"]
		_label(c,imprint,x,24+h+5*large,w+12,16,MINT if not cd else PAPER)
	_cue(c,s,viewport)

const TEAL_COLOR := Color("#77ffdc")

func _cue(c: CanvasItem, s: State, viewport: Vector2) -> void:
	var a := s.arena
	var label := ""
	var tone := GOLD
	var timer := false
	var touch: bool = _keys.get("attack","")=="Strike"
	match a.state:
		"tell", "strike":
			var def: Array = Patterns.MOVES[a.move]
			label = "%s  ·  %s" % [def[0],def[5]]
			tone = LIGHT if a.state=="strike" else TELL
			timer = true
		"rest":
			label = "Strike now"
			if Patterns.exposed(a):
				label = "Aim at the ring"
			elif _id=="source" and a.phase==4 and a.seals<5:
				label = "Unite the five  ·  Strike or use the Mark"
			tone = MINT
			timer = true
		"death":
			label = "Duel won" if a.duel else "The path opens"
		"shift":
			label = "%s   ·   %d to %d" % [a.round_label,a.rounds,a.foe_rounds] if a.duel else "The rhythm changes"
			if _id=="source":
				label = ["","","The old wounds open","The Mark  ·  I am still here.","Five Imprints  ·  One voice"][a.phase]
			elif Patterns.reflected(a):
				label = "Follow the crown"
		_:
			if s.difficulty==0:
				label = "Hold %s to close in" % _keys.get("attack","F")
			elif a.duel:
				label = "Break their guard twice"
			else:
				label = "Watch the ground"
	var w := 270.0 if touch else 340.0
	var x := 320.0-w*0.5
	var large := _font_scale-1.0
	_base.y = viewport.y-360.0*_scale
	var y := 313.0-large*12.0
	c.draw_style_box(_glass,_bounds(x,y,w,39+large*12))
	_label(c,label,x+8,y+15+4*large,w-16,20,tone,HORIZONTAL_ALIGNMENT_CENTER)
	if timer and a.span>0:
		var elapsed := clampf(a.until/a.span,0,1)
		_meter(c,x+16,y+19+5*large,w-32,2,1.0-elapsed if a.state=="tell" else elapsed,tone)
	var key_guard := "%s Guard" % _keys.get("guard","V") if s.weapon!="dual" else "No guard"
	var help := "%s Jump    %s Duck    %s Strike    %s Heavy    %s    %s Roll" % [
		_keys.get("jump","W"),_keys.get("down","S"),_keys.get("attack","F"),_keys.get("heavy","G"),key_guard,_keys.get("dodge","Space")]
	if touch:
		help = "Up jumps    ·    Down ducks    ·    Tap Guard to parry" if s.weapon!="dual" else "Up jumps    ·    Down ducks    ·    Roll to evade"
	elif _keys.get("jump","")=="Stick up":
		help = "Stick moves, jumps and ducks   ·   X Strike   ·   Y Heavy   ·   %s   ·   B Roll" % key_guard
	if large>0.35 and not touch:
		help = "%s Strike    %s    %s Roll" % [_keys.get("attack","F"),key_guard,_keys.get("dodge","Space")]
	_label(c,help,x+8,y+33+10*large,w-16,15,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
