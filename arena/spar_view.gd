extends RefCounted

const Frames = preload("res://arena/spar_frames.gd")
const Cloak = preload("res://actors/cloak.gd")
const Atlas = preload("res://actors/atlas.gd")
static var _hero: Texture2D
static var _marcus: Texture2D
static var _gear: Texture2D

static func boss_clip(a: Dictionary) -> String:
	if a.state == "death": return "down"
	if a.hit > 0.18 and a.state not in ["tell","strike"]: return "hurt"
	if a.state in ["tell","strike","rest"] and not str(a.move).is_empty():
		return "thrust" if a.move == "lunge" else ("high" if a.move == "highcut" else "cut")
	if a.boss_step: return "walk"
	return "guard" if a.state == "shift" else "idle"

static func boss_phase(a: Dictionary, clip: String) -> float:
	var phase := clampf(1.0 - float(a.until)/maxf(a.span,0.001),0,1)
	match clip:
		"walk": return fposmod(float(a.bx)*int(a.face_boss)/48.0,1)
		"idle","guard": return fposmod(float(a.time)*0.8,1)
		"hurt": return clampf((0.34-float(a.hit))/0.16,0,1)
		"down": return phase
	match a.state:
		"tell": return wind(phase)
		"strike": return lerpf(0.5,0.73,phase)
		_: return lerpf(0.73,1.0,smoothstep(0.0,0.76,phase))

static func wind(phase: float) -> float:
	# Hold the loaded shoulder before the last two accelerating drawings.
	return lerpf(0.0,0.33,smoothstep(0,0.48,phase)) + 0.17*smoothstep(0.78,1,phase)

static func hero_clip(a: Dictionary, weapon: String) -> String:
	if a.dash > 0: return "dodge"
	if a.hurt > 0: return "hurt"
	if a.action != "":
		if weapon in ["spear","bow","crossbow","gun","wand","fists","claws","throwing"]: return "thrust"
		return "heavy" if a.action == "heavy" else "cut"
	if a.duck: return "duck"
	if a.guard: return "guard"
	if not a.grounded: return "jump"
	return "walk" if a.moving else "idle"

static func hero_phase(a: Dictionary, clip: String) -> float:
	match clip:
		"walk": return fposmod(float(a.x)*int(a.facing)/48.0,1)
		"dodge": return 1.0-float(a.dash)/0.235
		"hurt": return 1.0-float(a.hurt)/0.22
		"jump": return clampf((float(a.vy)+425)/850,0,1)
		"guard","duck": return 0.55 if a.parry > 0.0 or (a.connected and a.state == "strike") else 0
		"idle": return fposmod(float(a.time)*0.88,1)
		_:
			if not a.struck: return wind(clampf(float(a.t_action)/maxf(a.windup,0.001),0,1))
			return 0.5 + 0.5*clampf((a.t_action-a.windup)/maxf(0.001,a.duration-a.windup),0,1)

static func fighter(c: CanvasItem, feet: Vector2, facing: int, clip: String, phase: float, weapon: String,
		hero: bool, base: Vector2, scale: float, contact: bool, style: int = 0) -> void:
	var row: int = Frames.ROWS[clip]
	if _hero == null:
		_hero = load("res://arena/spar_hero.png")
		_marcus = load("res://arena/spar_marcus.png")
		_gear = load("res://arena/spar_gear.png")
	var frame := roundi(clampf(phase,0,1)*12)
	var grip: Array = Frames.HANDS[row][frame]
	var flip := Vector2(facing,1)*scale
	var anchor := (base + feet*scale).round()
	var tint := Color("#ffcfb7") if contact else Color.WHITE
	c.draw_set_transform(anchor,0,flip)
	var body := _hero if hero else _marcus
	if hero and style>=Cloak.PINS.size(): body=Cloak.fabric("spar_hero",style)
	c.draw_texture_rect_region(body,Rect2(-38,-62,80,80),Rect2(frame*80,row*80,80,80),tint)
	if hero: Cloak.pin(c,Vector2(grip[3],grip[4]),style,tint)
	var gear := maxi(0,Atlas.WEAPONS.find(weapon))
	var hand := anchor + Vector2(grip[0]*facing,grip[1])*scale
	c.draw_set_transform(hand,deg_to_rad(float(grip[2])*facing),flip)
	c.draw_texture_rect_region(_gear,Rect2(-22,-24,48,48),Rect2(gear%6*48,floori(gear/6.0)*48,48,48),tint)
	c.draw_rect(Rect2(-2,-2,4,4),Color("#593749"))
	c.draw_rect(Rect2(-1,-2,3,2),Color("#f1b977"))
	c.draw_set_transform(base,0,Vector2.ONE*scale)
