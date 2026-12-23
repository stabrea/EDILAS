extends Node3D
## Work is a presentation of the resident's duty, never an inventory producer.
## Tool origins live in the same coordinate frame as the worker's feet.
const Tools = preload("res://pilgrimage3d/job_tools.gd")
const Routes = preload("res://world/terrain.gd").ROUTINES
const DAY := {
	"marcus":"watch","lily":"flowers","martha":"market","elena":"medicine","thomas":"ledger",
	"rosalind":"ledger","silas":"fishing","eldric":"ward","garrett":"smith","harold":"polish"
}
const NIGHT := {
	"marcus":"lamp","lily":"market","martha":"ledger","elena":"medicine","thomas":"lamp",
	"rosalind":"ledger","silas":"mending","eldric":"ward","garrett":"lamp","harold":"ledger"
}
const KITS := {
	"polish":["tankard","towel"], "mending":["net","towel"],
	"watch":["spear"], "flowers":["flowers"], "market":["satchel"], "medicine":["mortar","flask"],
	"ledger":["book","quill"], "fishing":["net"], "ward":["book","orb"], "lamp":["lantern"],
	"smith":["anvil","hammer","tongs","spark"]
}
const SMITH_FACE := Vector2(0.9486833,-0.3162278)
const ANVIL := Vector3(0.092,0,0.607)
const STRIKE := ANVIL+Vector3.UP*0.825
const HEAD := Vector3(0,0.37,0.09)
const POINT := Vector3(0,0,0.32)
var _tools: Dictionary[String,MeshInstance3D] = {}
var duty := ""

static func night(minute: int) -> bool:
	return minute<360 or minute>=1080

static func work(id: String, minute: int) -> String:
	return (NIGHT if night(minute) else DAY).get(id,"")

static func stand(id: String, p: Vector2, hero: Vector2, elapsed: float, minute: int) -> Vector2:
	# Use a small part of the same protected pavement for individual steps.
	# Settle on the exact interaction tile before a player is in reach.
	if hero.distance_squared_to(p)<6.25 or (id=="garrett" and not night(minute)):
		return p
	var u := fposmod(elapsed+posmod(id.hash(),41)*0.3,11.5)
	if u>3.6: return p
	var offset := (smoothstep(0.0,0.52,u)-smoothstep(3.08,3.6,u))*0.43
	if id=="harold": return p+Vector2.RIGHT*offset
	if not Routes.has(id): return p
	var path: Array = Routes[id]
	var index := 1 if night(minute) else 0
	if p!=Vector2(path[index]): return p
	return p+p.direction_to(Vector2(path[1-index]))*offset

static func facing(id: String, role: String, t: float) -> Vector2:
	if role=="smith": return SMITH_FACE
	if id=="harold": return Vector2.DOWN
	var angle := 0.25+0.115*sin(0.67*t)
	if role in ["watch","lamp"]:
		angle += 0.82*sin(0.77*t)
	elif role=="ward":
		angle += 0.84
	elif role=="fishing":
		angle += 0.32
	elif role=="market" or id=="rosalind":
		angle += 0.65
	return Vector2(sin(angle),cos(angle))

func _equip(role: String) -> void:
	if duty==role: return
	for item: MeshInstance3D in _tools.values(): item.hide()
	duty = role
	for id: String in KITS[role]:
		if not _tools.has(id):
			var item := MeshInstance3D.new()
			item.name = id
			item.mesh = Tools.mesh(id)
			if id not in ["anvil","book","satchel"]:
				item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_tools[id] = item
			add_child(item)
		_tools[id].show()

func act(actor: Node3D, role: String, t: float, still: bool) -> void:
	_equip(role)
	var body: MeshInstance3D = actor._body
	var head: MeshInstance3D = actor._head
	var bob := 0.02*sin(2.41*t)
	var u := 0.5+0.5*sin(2.86*t)
	match role:
		"smith":
			_forge(actor,body,head,0.22 if still else fposmod(t,1.32)/1.32,still)
		"ledger","ward":
			_study(actor,head,t,role=="ward")
		"medicine":
			# Pour a measured dose into the mortar and check the bottle.
			var tilt := smoothstep(0.22,0.84,u)
			head.rotation.x = 0.68-tilt*0.34
			var mug := Vector3(-0.105,0.991+bob,0.37)
			_hold(actor,-1,"mortar",mug,Vector3.ZERO,Vector3(-0.04,-0.055,0))
			_hold(actor,1,"flask",Vector3(0.29-0.16*tilt,1.4-0.107*tilt,0.33),Vector3(0,0,2.0*tilt))
		"flowers":
			var stoop := smoothstep(0.04,0.93,0.5+0.5*sin(t*1.53))
			body.rotation.x = 0.63*stoop
			head.rotation.x = 0.28
			_hold(actor,-1,"flowers",Vector3(-0.28,1.03-stoop*0.35,0.36),Vector3(0.34,0,0.33))
			_reach(actor,1,Vector3(0.21,1.16-0.61*stoop,0.43+0.11*stoop))
		"market":
			head.rotation.x = 0.32+0.18*u
			var grasp := Vector3(-0.06,1.015+bob,0.388)
			_hold(actor,-1,"satchel",grasp,Vector3(0,0.1,0))
			_reach(actor,1,grasp+Vector3(0.152,0.23*sin(t*1.89)+0.086,0.064))
		"watch":
			# The heel of the spear plants just outside the right boot.
			var rot := Vector3(0.12+0.18*u,0,-0.08)
			var foot := Vector3(0.402,0.015,0.082)
			_hold(actor,1,"spear",foot+Basis.from_euler(rot)*Vector3.UP*0.88,rot)
			var scout := smoothstep(0.45,0.93,sin(1.57*t))
			head.rotation.y = 0.75*sin(0.93*t)
			_reach(actor,-1,Vector3(-0.263,0.69,0.13).lerp(Vector3(-0.112,1.61,0.214),scout))
		"lamp":
			head.rotation.y = 0.74*sin(t*1.14)
			_hold(actor,1,"lantern",Vector3(0.3,1.1+0.23*u,0.405),Vector3(0.13*sin(t*2.22),0,0.06))
		"polish":
			head.rotation.x = 0.36
			var center := Vector3(-0.035,1.054+bob,0.347)
			var twist := 0.28*sin(t*3.0)
			_hold(actor,-1,"tankard",center,Vector3(0,twist,0),Vector3(-0.157,0,0))
			var rub := Vector3(0.094,0.163,0.074)+Vector3(0.048*cos(t*7),0.021*cos(t*3),0.041*sin(t*7))
			_hold(actor,1,"towel",center+rub,Vector3(0,twist,-0.61))
		"mending":
			head.rotation.x = 0.42
			var grip := Vector3(-0.238,1.087+bob,0.367)
			_hold(actor,-1,"net",grip,Vector3(0,PI/2,0))
			_hold(actor,1,"towel",grip+Vector3(0.415,0.022+u*0.076,0.045),Vector3(-0.42,0.0,-0.2))
		"fishing":
			body.rotation.x = 0.22*u
			head.rotation.x = 0.28
			_hold(actor,1,"net",Vector3(0.22,1.15-0.39*u,0.32),Vector3(-0.29+0.68*u,-0.22,0.37))
			_reach(actor,-1,Vector3(-0.126,1.19-0.31*u,0.421))

func _forge(actor: Node3D, body: MeshInstance3D, head: MeshInstance3D, u: float, still: bool) -> void:
	var draw := smoothstep(0.045,0.36,u)*(1.0-smoothstep(0.42,0.515,u))
	var rebound := smoothstep(0.527,0.581,u)*(1.0-smoothstep(0.58,0.81,u))
	var lift := draw+0.21*rebound
	var inspect := smoothstep(0.78,0.98,u)+1.0-smoothstep(0,0.08,u)
	body.rotation.x = 0.14-0.2*draw
	body.rotation.y = 0.18*draw
	head.rotation.x = 0.29+0.12*draw+0.08*inspect
	_tools.anvil.position = ANVIL
	var hand := STRIKE-Basis.from_euler(Vector3(PI/2,0,0))*HEAD
	hand = hand.lerp(Vector3(0.352,1.51,0.31),lift)+Vector3(0.028,0.066,-0.007)*inspect
	_hold(actor,1,"hammer",hand,Vector3(PI/2-1.49*lift,0,-0.16*lift))
	var grip := Vector3(-0.203,0.922,0.344)
	var tip := STRIKE+Vector3(-0.144,0,0.002)
	var turn := Quaternion(Vector3.BACK,grip.direction_to(tip))
	grip = tip-turn*POINT
	_hold(actor,-1,"tongs",grip,Basis(turn).get_euler())
	var time := (u-0.515)*1.32
	var plume: MeshInstance3D = _tools.spark
	plume.visible = not still and time>=0.0 and time<0.29
	if plume.visible:
		plume.position = STRIKE+Vector3(0.11*time,2.05*time-5.7*time*time,0.18*time)
		plume.rotation.y = 1.92*time
		plume.scale = Vector3.ONE*(0.42+smoothstep(0,0.095,time))*(1.0-0.98*smoothstep(0.13,0.29,time))

func _study(actor: Node3D, head: MeshInstance3D, t: float, magic: bool) -> void:
	head.rotation.x = 0.51+0.031*sin(t*2.32)
	head.rotation.y = 0.142*sin(1.71*t)
	var spine := Vector3(-0.08,1.079+0.017*sin(t*1.93),0.367)
	var angle := Vector3(-0.33,0.06,-0.076)
	_hold(actor,-1,"book",spine,angle,Vector3(-0.063,-0.041,0.008))
	if magic:
		var sweep := 0.5+0.5*sin(1.67*t)
		var ward := Vector3(0.33+0.104*sin(t*2.3),1.43+0.34*sweep,0.34)
		_tools.orb.position = ward
		_tools.orb.rotation = Vector3(0.36+0.26*sin(t*2.11),1.36*t,0.47+0.39*cos(2.52*t))
		head.rotation.x -= sweep*0.71
		head.rotation.y += sweep*0.59
		_reach(actor,1,ward+Vector3(0,-0.277,0))
	else:
		var pen := Vector3(0.12+0.067*sin(t*4.0),0.045+0.025*cos(10*t),0.063*sin(t*1.42))
		_hold(actor,1,"quill",spine+Basis.from_euler(angle)*pen,Vector3(-0.25,0,-0.44),Vector3(0,-0.09,0))

func _reach(actor: Node3D, side: int, grip: Vector3) -> void:
	actor._reach(actor._body.transform.affine_inverse()*grip,side)

func _hold(actor: Node3D, side: int, id: String, origin: Vector3, angle: Vector3, grasp: Vector3 = Vector3.ZERO) -> void:
	var held := _tools[id]
	held.rotation = angle
	held.position = origin
	_reach(actor,side,held.transform*grasp)
