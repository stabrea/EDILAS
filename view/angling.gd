extends RefCounted

const Grid = preload("res://view/grid.gd")
const State = preload("res://core/state.gd")
const REED := Color("#d0a165")
const FOAM := Color("#b1eee0")
const SCALES := {"trout":Color("#d6986a"), "pike":Color("#7ca77c"), "lantern":Color("#f4ad54"), "glass":Color("#a3d6e2"), "sun":Color("#f4ce69")}
var active := false
var pool := Vector2i.ZERO
var species := ""
var tension := 4
var age := 0.0
var landing := 0.0
var _turn := -1
var _serial := -1
var _casting := false

func landed(point: Vector2i, fish: String) -> void:
	pool = point
	species = fish
	landing = 1.2

func update(s: State, open: bool, dt: float) -> void:
	var cast: Dictionary = s.flags.get("eco",{}).get("cast",{})
	active = open and cast.has("p") and s.mode == "field"
	if active:
		landing = 0.0
		pool = cast.p
		species = cast.species
		tension = cast.line
		if cast.serial != _serial or cast.turn != _turn:
			_casting = _serial == cast.serial and _turn == 0 and cast.turn == 1
			age = 0.0
		_serial = cast.serial
		_turn = cast.turn
		age += dt
	else:
		_turn = -1
		landing = maxf(0,landing-dt) if s.mode == "field" and s.pos.distance_to(Vector2(pool)) < 5 else 0.0

func paint(c: CanvasItem, grid: Grid, hero: Vector2, reduced: bool) -> void:
	if not active and landing <= 0: return
	var water := grid.to_canvas(Vector2(pool))
	var outward := hero.direction_to(water)
	water += outward*(7 if species not in ["","trout"] else -3)
	var facing := 1.0 if water.x >= hero.x else -1.0
	var hand := hero + Vector2(6*facing,-14)
	var cast := smoothstep(0,0.52,age) if _casting and not reduced and landing<=0 else 1.0
	var bend := (tension-4)*0.9 if species != "" else 0.0
	var tip := hand + Vector2(facing*lerpf(-5,22,cast),-27+bend)
	var tug := (1.0-smoothstep(0.0,0.4,age)) if _turn>1 and not reduced else 0.0
	tip += Vector2(-6*facing,-5)*tug
	var joint := hand + Vector2(9*facing,-20)
	c.draw_polyline(PackedVector2Array([hand.round(),joint.round(),tip.round()]),Color("#302b32"),3.0)
	c.draw_polyline(PackedVector2Array([hand.round(),joint.round(),tip.round()]),REED,1.3)
	if species == "" and landing <= 0: return
	var ripple := Vector2.ZERO if reduced else Vector2(sin(age*2.8)*4,cos(age*4)*1.5)
	var bobber := tip.lerp(water+ripple,cast)-Vector2(0,15*sin(PI*cast))
	var bite := _casting and age>=0.52 and age<1.07 and not reduced
	if bite: bobber.y += 5.0*sin((age-0.52)*PI/0.55)
	bobber -= outward*tug*8
	if landing > 0:
		var lift := 1.0-landing/1.2
		var raised := hand+Vector2(12*facing,-20)
		bobber = water.lerp(raised,smoothstep(0.0,0.82,lift))-Vector2(0,34*sin(lift*PI)) if not reduced else raised
	var sag := tip.lerp(bobber,0.48)+Vector2(0,maxf(1,8-tension))
	c.draw_polyline(PackedVector2Array([tip.round(),sag.round(),bobber.round()]),Color("#f3e1ba"),1)
	if landing > 0:
		c.draw_set_transform(bobber.round(),0,Vector2.ONE*1.6)
		_fish(c,Vector2.ZERO,facing,SCALES.get(species,FOAM))
		c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		return
	c.draw_rect(Rect2(bobber.round()-Vector2(2,4),Vector2(4,5)),Color("#733d37"))
	c.draw_rect(Rect2(bobber.round()-Vector2(1,5),Vector2(2,3)),Color("#ffab62"))
	c.draw_rect(Rect2(bobber.round()-Vector2(1,2),Vector2(2,2)),Color.WHITE)
	if cast >= 0.98:
		var radius := 7.0 if reduced else 4.0+fmod(age*10,14)
		_ring(c,water,radius,FOAM)
		if bite:
			c.draw_line(water+Vector2(-5,-4),water+Vector2(-8,-9),FOAM,2)
			c.draw_line(water+Vector2(4,-4),water+Vector2(7,-11),FOAM,2)
		_fish(c,water+Vector2(-8*facing,3)+ripple,-facing,Color("#407679"))

static func _fish(c: CanvasItem, position: Vector2, facing: float, ink: Color) -> void:
	var p := position.round()
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-4*facing,0),p+Vector2(-8*facing,-3),p+Vector2(-8*facing,3)]),ink.darkened(.22))
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(-5*facing,0),p+Vector2(0,-3),p+Vector2(5*facing,-1),p+Vector2(6*facing,0),p+Vector2(2*facing,3)]),ink)
	c.draw_line(p+Vector2(-2*facing,-1),p+Vector2(2*facing,-2),ink.lightened(.34),1)
	c.draw_rect(Rect2(p+Vector2(3*facing,-1),Vector2.ONE),Color("#15252e"))

static func _ring(c: CanvasItem, center: Vector2, radius: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 13:
		var dir := Vector2.from_angle(i*TAU/12)
		points.append((center+dir*Vector2(radius,radius*0.35)).round())
	c.draw_polyline(points,Color(ink,0.65),1)
