extends RefCounted
## Rain changes the working end of each existing protected pavement.
## Every pair starts at the usual night station. A weather change at
## midnight therefore keeps the resident on the same patch of ground.
const State=preload("res://core/state.gd")
const RIDGE_HEIGHT:=2.91
const EAVE_HEIGHT:=2.45
const POSTS := {
	"marcus":[Vector2i(-1,3),Vector2i(-1,2),"watch"],
	"lily":[Vector2i(-3,2),Vector2i(-3,3),"flowers"],
	"thomas":[Vector2i(-7,-4),Vector2i(-8,-4),"ledger"],
	"eldric":[Vector2i(-3,-4),Vector2i(-4,-4),"ward"],
	"elena":[Vector2i(-1,-2),Vector2i(-2,-2),"medicine"],
	"martha":[Vector2i(2,-2),Vector2i(3,-2),"market"],
	"rosalind":[Vector2i(2,-4),Vector2i(2,-5),"ledger"],
	"garrett":[Vector2i(5,0),Vector2i(6,0),"lamp"],
	"silas":[Vector2i(3,3),Vector2i(3,4),"mending"]
}
# Rest by the night shelter. When Aven uses the same pavement, step
# aside at dawn and return at dusk along the protected walk.
const QUIET := {
	"garrett":[Vector2i(5,0),Vector2i(6,0),Vector2i(6,-1)],
	"eldric":[Vector2i(-3,-4),Vector2i(-4,-4),Vector2i(-4,-3),Vector2i(-4,-2)]
}
# Ground footprint, mast(s) mounted on existing solid fixtures, dye.
# No tent pole costs a walkable cell or a player building site.
const COVERS := [
	[Rect2(-4.04,1.13,4.07,2.59),[Vector2(-3.72,3.74),Vector2(.76,2.21)],"905037"],
	[Rect2(-9.43,-4.94,3.49,1.83),[Vector2(-9.73,-5.21),Vector2(-6.21,-4.76)],"85503c"],
	[Rect2(-4.87,-4.92,4.88,3.85),[Vector2(-3.23,-3.21),Vector2(-5.76,-4.78)],"51766c"],
	[Rect2(1.08,-5.96,2.96,4.85),[Vector2(1.22,-5.79),Vector2(4.77,-1.24)],"436474"],
	[Rect2(4.17,-.99,2.88,1.94),[Vector2(5.22,-.79),Vector2(6.74,-.77)],"64473c"],
	[Rect2(1.94,2.14,2.15,2.83),[Vector2(1.24,2.20),Vector2(2.79,1.22)],"587867"]
]

static func recovery(s:State,id:String,minute:int)->Vector2i:
	if s==null or not POSTS.has(id) or not preload("res://community/voices.gd").resting(s,id):
		return Vector2i.MAX
	if QUIET.has(id) and preload("res://community/daily_lives.gd").forge_day(s):
		var walk:Array=QUIET[id]
		return walk[clampi(mini(minute-360,1080-minute),0,walk.size()-1)]
	return POSTS[id][0]

static func active(s:State)->bool:
	return s!=null and s.flags.get("southbank",false)==true and s.flags.get("northgate_life",false)==true and s.weather in ["rain","storm"]

static func post(id:String,minute:int)->Vector2i:
	var pair:Array=POSTS[id]
	var stagger:=posmod(id.hash(),19)
	var work:=minute>=360+stagger and minute<1080+stagger
	# Short trips to the other side of the counter while it rains.
	var near_edge:=posmod(minute-360-stagger,58+stagger)<12
	return pair[1 if work and not near_edge else 0]

static func duty(s:State,id:String,normal:String)->String:
	if s.mode!="field" or not active(s) or not POSTS.has(id):return normal
	if s.minute<360 or s.minute>=1080:return "lamp" if id in ["garrett","marcus","thomas"] else normal
	return POSTS[id][2]

static func covered(s:State,p:Vector3)->bool:
	if p.y>RIDGE_HEIGHT or s.mode!="field" or not active(s):return false
	# The market canvas and cottage porch are at a lower pitch than
	# the green. Test only the nearest frontage on that street.
	if p.z<-9.:
		if p.y>2.23 or absf(p.z+22.)>.61 and absf(p.z+17.)>.54 and absf(p.z+11.)>.54:return false
		var x:=p.x+.23*(2.23-p.y)
		if absf(p.z+22.)<=.61:
			return absf(absf(x)-3.)<=.84 or absf(absf(x)-8.)<=.84
		var shop:=5.*clampf(roundf(x/5.),-2.,2.)
		return x-shop>=-1.62 and x-shop<=.68
	var ground:=Vector2(p.x+.23*(2.65-p.y),p.z)
	if not Rect2(-10,-6,18,12).has_point(ground):return false
	for cover:Array in COVERS:
		var area:Rect2=cover[0]
		if area.has_point(ground):
			var offset:=absf(ground.y-area.get_center().y)/(area.size.y*.5)
			return p.y<=lerpf(RIDGE_HEIGHT,EAVE_HEIGHT,offset)
	return false
