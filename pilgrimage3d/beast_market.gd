extends Node3D
## The beast court occupies a river terrace. The three posts are the only
## occupied cells. Arcade supports and stock sit beyond the northern rail.
const State = preload("res://core/state.gd")
const Signs = preload("res://pilgrimage3d/shop_signs.gd")
const Batch = preload("res://pilgrimage3d/figure_mesh.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DARK := "372738"
const BARK := "593635"
const CEDAR := "93543a"
const HONEY := "ce8251"
const BRASS := "db9749"
const SUN := "ffda7c"
const WHITE := "fff1ce"
const PINE := "104845"
const JADE := "16786e"
const CYAN := "59ded0"
const RED := "ab3443"
const WALL := "455455"
const COAT := ["267766","571d50","27476a"]
const TRIM := ["8fdec0","ad3565","ca753d"]
const FUR := ["f6e6c5","9b5432","d05524"]
const POSTS := [Vector3(-4,0,-2),Vector3(0,0,-3),Vector3(4,0,-2)]
const NAMES := ["Healer","Crown","Orchard"]
const BEARINGS := [0.93,0.56,0.64]
static var _parts: Dictionary[String,ArrayMesh] = {}
static var _radiant: StandardMaterial3D
var _m := Batch.new()
var _light := Batch.new()
var _rng := RandomNumberGenerator.new()
var _folk: Array[Node3D] = []
var _heads: Array[Node3D] = []
var _ears: Array[Node3D] = []
var _lids: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tail: Node3D
var _fruit: MeshInstance3D
const Family=preload("res://pilgrimage3d/briar_family.gd")
var _family: Family
var _opening := 0.0
const Council=preload("res://community/briar_council.gd")
var _sun: Node3D
var _owlet: Node3D
var _swallows: Node3D

func _part(host: Node3D, id: String, at: Vector3, light:=false) -> MeshInstance3D:
	if not _parts.has(id):
		var batch := _light if light else _m
		var geometry := batch.finish()
		if light:
			if not _radiant:
				_radiant = StandardMaterial3D.new()
				_radiant.vertex_color_use_as_albedo = true
				_radiant.vertex_color_is_srgb = true
				_radiant.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				_radiant.cull_mode = BaseMaterial3D.CULL_DISABLED
			geometry.surface_set_material(0,_radiant)
		_parts[id]=geometry
	var piece := MeshInstance3D.new()
	piece.mesh=_parts[id]
	piece.name=id
	piece.position=at
	if light or id=="Paving":
		piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(piece)
	return piece

func _assemble() -> void:
	_rng.seed = 449251
	if not _parts.has("Paving"):
		_plaza()
	_part(self,"Paving",Vector3.ZERO)
	if not _parts.has("Boughs"):
		_garden()
	_part(self,"Boughs",Vector3.ZERO)
	if not _parts.has("Arcade"):
		_stall(-4.0,true)
		_stall(4.0,false)
		_palace()
	_part(self,"Arcade",Vector3.ZERO)
	_part(self,"Lanterns",Vector3.ZERO,true)
	for i: int in 3:
		_figure(i)
	if not _parts.has("Swift"):
		for q: float in [-1.,1.]:
			var a := Vector3(q*0.32,0.04,-0.21)
			_m.tri(-Z*.08,a,X*q*.14+Z*.065,Color("253337"))
			_m.tri(-Z*.08,X*q*.14+Z*.065,Z*.105,Color("eee2b9"))
			_m.tri(Vector3.ZERO,-Z*.25+q*X*.11,Z*.08,Color("354758"))
	_swallows=_part(self,"Swift",Vector3.ZERO)
	_swallows.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func sync(s: State,reduced: bool) -> void:
	if _folk.is_empty():
		_assemble()
	var t := 0.0 if reduced else s.elapsed
	for i: int in 3:
		var p: Vector3 = POSTS[i]
		var d := s.pos-Vector2(p.x,p.z)
		var interest := 1.0-smoothstep(1.35,3.0,d.length())
		var clock := t*2.1+1.9*i
		var turn := wrapf(atan2(d.x,d.y)-BEARINGS[i],-PI,PI)
		var checking := 0.5+0.5*sin(1.94*t)
		_folk[i].rotation.y=BEARINGS[i]
		_folk[i].position.y=0.007*cos(clock)
		_heads[i].rotation=Vector3(-.14+.058*cos(clock)+(.48*checking if i==0 else 0.0)*(1.0-interest),clampf(turn,-.8,.8)*interest+.114*sin(.73*clock),.052*cos(clock*.71))
		_lids[i].visible=not reduced and fmod(t+i*1.28,4.17)>4.02
		_ears[i].rotation.x=.041*sin(clock)+(.22 if i==0 else .15)*pow(maxf(0,sin(clock*1.76)),14)
		_arms[i].rotation.y=0
		_arms[i].rotation.x=-.18*checking if i==0 else -.16*sin(t*1.72) if i==1 else -.1-.19*sin(3.7*t)
	_owlet.rotation=Vector3(0,.31*sin(t*2.2),0)
	_owlet.position.y=1.085+.015*sin(t*3.1)
	_sun.rotation.y=t*1.19
	_sun.position=Vector3(-.446,1.94+.035*sin(2.35*t),.279)
	var term:=Council.keeper(s)
	var ready:=false
	if term!="":
		var receiver:=0 if term=="healing" else 2
		var start:=_folk[1].transform*_sun.position
		var finish:Vector3=POSTS[receiver]+Vector3(0,2.48+.055*sin(1.85*t),0)
		if s.has_meta(Council.MOMENT):
			_opening=float(s.get_meta(Council.MOMENT))+2.3
		var u:=Council.flight(s,reduced)
		ready=u>=1.0
		var arc:=4*u*(1-u)
		_sun.position=_folk[1].transform.affine_inverse()*(start.lerp(finish,u)+Vector3(0,1.12,.65)*arc)
		_sun.rotation.y+=TAU*u
		_arms[1].rotation.x-=.92*arc
		_heads[1].rotation.y+=(-.65 if receiver==0 else .65)*arc
		_heads[receiver].rotation.x-=.38*arc
		if receiver==2:_arms[2].rotation.x-=.3*arc
	_tail.rotation.y=-.44+.25*sin(2.14*t)
	_tail.rotation.x=.12*sin(t*2.0)
	var arc := clampf((fmod(t,3.48)-.48)/.89,0,1)
	var toss := arc*(1-arc)*4
	_fruit.position=(_arms[2].transform*Vector3(.07,-.16,.40))+Y*(.117+.84*toss)+X*(.176*toss)
	_fruit.rotation=Vector3(0,0,arc*TAU)
	if ready:
		_market_day(term=="healing",7.28 if reduced else maxf(0,t-_opening),s.day)
	elif _family:
		_family.hide()
		if term.is_empty():_opening=0
		_fruit.mesh=_parts["Apple"]
	_swallows.visible=not reduced and not ready
	var glide := t*.66
	_swallows.position=Vector3(cos(glide)*7.4,3.6+.25*sin(glide*3.1),sin(glide)*5.2-1.8)
	_swallows.rotation=Vector3(0,atan2(-sin(glide)*7.4,cos(glide)*5.2),.32+.07*sin(glide*8.0))

func _market_day(healing:bool,t:float,day:int) -> void:
	if not _family:
		_family=Family.new()
		add_child(_family)
		if not _parts.has("Dressings"):
			# A folded linen packet with Jun's green cross on both visible faces.
			_m.box(Vector3.ZERO,Vector3(.39,.207,.29),WHITE)
			for size: Vector3 in [Vector3(.22,.01,.065),Vector3(.065,.01,.2)]:
				_m.box(Y*.104,size,JADE)
				_m.box(Z*.146,size,JADE,Vector3(PI*.5,0,0))
			_m.rod(Vector3(-.146,.115,-.12),Vector3(-.146,.115,.12),.055,.055,"b2edd6")
			_parts["Dressings"]=_m.finish()
			_m.rod(-Y*.103,Y*.019,.18,.229,CEDAR,10)
			_m.rod(-Y*.02,Y*.027,.233,.238,SUN,10)
			_apple(Vector3(-.113,.084,0),.132,"f63c32")
			_apple(Vector3(.116,.082,.015),.127,"fa6528")
			_parts["OrchardPair"]=_m.finish()
			_apple(Vector3(0,.12,0),.12,"ee4032")
			_m.rod(-Z*.13,-Z*.056,.116,.116,WHITE)
			_m.rod(-Z*.103,-Z*.084,.118,.118,JADE)
			_parts["BoundWrist"]=_m.finish()
	_family.show()
	var giver:=0 if healing else 2
	var phase:=fposmod(t,Family.PERIOD)
	var serve:=smoothstep(4.5,5.94,phase)-smoothstep(7.4,8.7,phase)
	_folk[giver].rotation.y=lerpf(BEARINGS[giver],.98 if healing else -1.24,serve)
	_heads[giver].rotation.y=lerpf(_heads[giver].rotation.y,.26,serve)
	_arms[giver].rotation.x=lerpf(-.21,-.035,serve)
	var hand:=_folk[giver].transform*(_arms[giver].transform*Vector3(.07,-.16,.4)+Y*.15)
	_family.visit(t,day,POSTS[giver],hand,_parts["Dressings" if healing else "OrchardPair"])
	var work:=.5-.5*cos(t*2.42)
	if healing:
		# Foxglove checks each fruit with her freshly bandaged wrist.
		_arms[2].rotation=Vector3(-.14-.65*work,-.7*work,0)
		_heads[2].rotation.x=.34-.19*work
		_fruit.mesh=_parts["BoundWrist"]
		_fruit.transform=_arms[2].transform*Transform3D(Basis.IDENTITY,Vector3(.07,-.16,.4))
	else:
		# Jun offers the owlet a bite from Foxglove's first basket.
		_arms[0].rotation=Vector3(-.1,-.35-.49*work,0)
		_heads[0].rotation.x=.43
		_owlet.rotation=Vector3(.32*work,1.1,.0)
		_owlet.position.y=1.17-.064*work
		_fruit.mesh=_parts["Apple"]
		_fruit.rotation=Vector3.ZERO
		_fruit.position=_folk[2].transform.affine_inverse()*(_folk[0].transform*(_arms[0].transform*Vector3(.07,-.16,.4)+Y*.112))

func _dial(at:Vector3,r:float,w:float,tint:String,n:=36) -> void:
	for i: int in n:
		var a:=TAU*i/n
		var b:=TAU*(i+1)/n
		var p:=Vector3(cos(a),0,sin(a))
		var q:=Vector3(cos(b),0,sin(b))
		_m.quad(at+p*r,at+p*(r+w),at+q*(r+w),at+q*r,Color(tint))

func _coin(at:Vector3,rx:float,rz:float,tint:String,n:=10) -> void:
	for i: int in n:
		var a:=TAU*i/n
		var b:=TAU*(i+1)/n
		_m.tri(at,at+Vector3(cos(b)*rx,0,sin(b)*rz),at+Vector3(cos(a)*rx,0,sin(a)*rz),Color(tint))

func _plaza() -> void:
	_m.box(Vector3(0,-.27,0),Vector3(13.4,.44,9.4),"473b38")
	var tiles:=["a37758","916549","957050","a07350","9d7352","a67d56"]
	# Broken corners and a narrow mortar bed turn the slab into limestone.
	for j: int in range(-9,10):
		for i: int in range(-8,9):
			var x:=.78*i+(.19 if j%2 else -.19)
			var z:=j*.493
			var c: String=tiles[_rng.randi_range(0,tiles.size()-1)]
			var p:=Vector3(x,-.001,z)
			var w:=X*.381
			var h:=Z*.238
			_m.quad(p-w-h,p-w+h,p+w+h,p+w-h,Color(c))
			_m.quad(p-w+h,p-w+h+Y*.003-Z*.022,p+w+h+Y*.003-Z*.022,p+w+h,Color(c).lightened(.14))
			if _rng.randf()<.26:
				var n:=p+Vector3(.2,.003,.15)
				_m.quad(n-X*.114,n-X*.114+Z*.014,n+X*.114+Z*.014,n+X*.114,Color("c09368"))
	for x: int in [-1,1]:
		var side := X*x
		for j: int in 19:
			_m.box(side*6.62+Z*(j-9)*.489,Vector3(.23,.091,.47),"8a8870")
	for j: int in range(-8,9):
		for side:int in [-1,1]:
			_m.box(Vector3(j*.778,-.009,side*4.59),Vector3(.759,.12,.26),"898670")
	# Weathered brass edging and stylised sprouting seed motifs. These
	# mark a continuous route around the square without raised obstacles.
	for q:int in [-1,1]:
		_m.box(Vector3(q*6.25,.008,0),Vector3(.034,.006,8.47),BRASS)
		_m.box(Vector3(q*6.13,.008,0),Vector3(.071,.006,8.31),PINE)
		for r:int in [-1,1]:
			_m.box(Vector3(q*3.628,.008,r*4.193),Vector3(5.24,.009,.042),BRASS)
			_m.box(Vector3(q*3.556,.009,r*4.084),Vector3(5.15,.009,.067),PINE)
			var corner:=Vector3(5.58*q,.018,3.5*r)
			var axis:=Vector3(-q,0,-r).normalized()
			var wide:=axis.cross(Y)
			for k:int in 6:
				var a:=corner+axis*(.181*k-.429)
				var h:=wide*(.37-.041*k)
				for j:int in [-1,1]:
					_m.quad(a,a+h*j+axis*.117,a+h*j+axis*.232,a+axis*.099,Color(BRASS if k%2==0 else PINE))
			var tip:=corner+axis*.952
			_m.quad(tip+wide*.136,tip+axis*.26,tip-wide*.136,tip-axis*.173,Color(PINE))
	for j:int in 34:
		var rad:=TAU*j/34
		var c:=Vector3(cos(rad)*_rng.randf_range(5.6,6.32),.021,sin(rad)*_rng.randf_range(3.7,4.3))
		if absf(c.x)<1.0: continue
		for z:int in 3:
			var dir:=Vector3(cos(rad+z*2.17),0,sin(rad+z*2.17))
			var h:=dir.cross(Y)*.033
			var base:=c+dir*_rng.randf_range(.03,.26)
			_m.quad(base-h,base+dir*.112,base+h,base-dir*.064,Color(["ac5533","bc813b","e0b04f"][z]))
	# Processional green carpet and a four-toed paw crest.
	_m.box(Vector3(0,.004,.12),Vector3(1.88,.01,8.49),PINE)
	for side:int in [-1,1]:
		_m.box(Vector3(side*.835,.012,.12),Vector3(.074,.01,8.43),BRASS)
		_m.box(Vector3(side*.689,.013,.12),Vector3(.024,.01,8.43),SUN)
		for i:int in 13:
			_m.box(Vector3(side*.549,.016,i*.637-3.68),Vector3(.111,.01,.111),JADE,Vector3(0,PI*.25,0))
	var middle:=Vector3(0,.028,.19)
	_coin(middle,1.88,1.88,DARK,48)
	_coin(middle+.002*Y,1.76,1.76,PINE,48)
	_dial(middle+Y*.005,1.78,.055,BRASS,48)
	_dial(middle+Y*.006,1.58,.022,SUN,48)
	_dial(middle+Y*.006,1.13,.033,BRASS)
	for i:int in 16:
		var d:=Vector3(cos(i*TAU/16),0,sin(i*TAU/16))
		var h:=d.cross(Y)
		var p:=middle+Y*.007+d*1.365
		_m.quad(p-h*.084,p-d*.17,p+h*.084,p+d*.17,Color(BRASS if i%2==0 else JADE))
	_coin(middle+Y*.008+Z*.225,.49,.405,BRASS,18)
	for side:int in [-1,1]:
		_coin(middle+Y*.009+Z*.41+X*.36*side,.231,.269,BRASS)
		_coin(middle+Y*.009-Z*.50+X*.22*side,.165,.267,SUN)
		_coin(middle+Y*.009-Z*.19+X*.659*side,.151,.236,SUN)
	for i:int in 3:
		var p:Vector3=POSTS[i]+Y*.023
		_coin(p,.705,.705,COAT[i],24)
		_dial(p+Y*.003,.64,.038,BRASS,24)
		_coin(p+.009*Y,.36,.28,"372834",18)
	# Twin brass exit chevrons, readable even without a glowing marker.
	for side: int in [-1,1]:
		for j: int in 2:
			_m.box(Vector3(side*.14,.036,3.89+.217*j),Vector3(.366,.022,.077),SUN,Vector3(0,side*.617,0))
	_dial(Vector3(0,.029,4),.475,.036,SUN,24)

func _spray(p:Vector3,scale:float,col:String) -> void:
	for j:int in 5:
		var a:=j*2.3999
		var d:=Vector3(cos(a),0,sin(a))*.34*scale
		var e:=d.cross(Y)*.295
		var b:=p+d*.6+Y*scale*.24
		var c:=p+d+Y*scale*(.28+.091*(j%3))
		var leaf:=Color(col).lightened(.091*(j%3))
		_m.tri(p,b+e,c,leaf)
		_m.tri(c,b-e,p,leaf.darkened(.22))

func _crown(p:Vector3,span:float,index:int) -> void:
	var trunk:=p+Y*span*1.4
	_m.rod(p,trunk,span*.196,span*.123,BARK,8)
	for j:int in 4:
		var d:=Vector3(cos(j*2.399),0,sin(j*2.399))
		var end:=trunk+(d*.68-Y*.16)*span
		_m.rod(p+Y*span*.68,end,span*.112,span*.07,CEDAR)
		var shade: String=["235d46","345d39","17614e","597937"][(index+j)%4]
		_m.oval(end,Vector3(.67,.56,.67)*span,shade,5,3)
		_m.oval(end+Y*span*.231,Vector3(.62,.458,.58)*span,Color(shade).lightened(.14).to_html(false),5,3)
		_spray(end+Y*.61*span,span*.74,"85ab4f")
	_m.oval(trunk+Y*.37*span,Vector3(.81,.53,.815)*span,"619449",7,4)

func _garden() -> void:
	_m.box(Vector3(0,-1.16,0),Vector3(46,.22,40),"155153")
	for j:int in 200:
		var p:=Vector3(_rng.randf_range(-15,15),-1.045,_rng.randf_range(-10,14))
		if absf(p.x)<6.5 and absf(p.z)<4.6:continue
		var line:=X*.41+Z*.11
		_m.quad(p-line,p+line,p+line+Z*.047,p-line+Z*.048,Color("398178"))
		if j%5==0:
			var dot:=p+Y*.002
			_coin(dot,.197,.16,"296a49",6)
			if j%10==0:_spray(dot,.248,"dfb376")
	for side:int in [-1,1]:
		_m.box(Vector3(0,-.69,4.41*side),Vector3(13.31,.9,.48),WALL)
		_m.box(Vector3(6.44*side,-.69,0),Vector3(.45,.9,9.16),WALL)
		for i:int in 16:
			var base:=Vector3(side*6.76,-.62,i*.593-4.4)
			_m.box(base,Vector3(.32,1.09,.577),"615d57" if i%2 else "56554c")
			_spray(base+Y*.47,.74,"658c45")
	for j:int in 20:
		var p:=Vector3(j*.671-6.36,-.661,4.69)
		_m.box(p,Vector3(.644,1.03,.41),"64584b")
		if absf(p.x)<1:continue
		_spray(p+Y*.45,.74,"96b866")
	# Low bridge out, with pile caps well below the hero's silhouette.
	for j:int in 12:
		_m.box(Vector3(0,-.079-j*.027,4.83+j*.281),Vector3(1.95,.15,.263),CEDAR if j%2 else HONEY)
		for i:int in [-1,1]:
			_m.box(Vector3(i*.8,-.002-j*.027,4.83+j*.281),Vector3(.066,.02,.046),DARK)
	# Walk bridge. Guide ropes stay below the floor at the rails.
	for side:int in [-1,1]:
		for j:int in 4:
			var cap:=Vector3(side*.989,.022-.086*j,4.908+j*1.014)
			_m.rod(cap-Y*1.1,cap,.081,.099,BARK)
			_m.rod(cap-Y*.044,cap+Y*.038,.106,.106,BRASS)
			if j<3:_m.rod(cap-Y*.039,cap+Z*1.014-Y*.125,.036,.036,HONEY)
	for axis:int in 2:
		var along:=Z if axis else X
		var outward:=-X if axis else -Z
		var foot:=outward*(7.17 if axis else 5.24)
		for j:int in 5:
			_m.box(foot+outward*(1.82+j*1.63)+Y*(j*.65-.21),Vector3(2.27,1.67,28) if axis else Vector3(28,1.67,2.27),"446351" if j%2 else "456353")
		for j:int in 24:
			var base:=foot+along*(j*.72-8.29)
			_m.box(base+Y*.037,Vector3(.82,.64,.707) if axis else Vector3(.707,.64,.82),WALL if j%2 else "56685a")
			_spray(base+Y*.318,1.18,"517446")
			if j%3==0:
				_lamp(base+Y*.34,.79)
		for j:int in 5:
			var site:=foot+along*(j*3.88-7.82)+outward*(3.96+1.45*(j%2))
			_crown(site+Y*1.16,_rng.randf_range(1.86,2.76),j)
		for j:int in 3:
			var site:=foot+along*(j*5.86-4.99)+outward*2.34
			_roost(site+Y*.76,j+axis)

func _lamp(p:Vector3,k:float) -> void:
	_m.rod(p,p+Y*.88*k,.062*k,.051*k,BARK)
	_m.rod(p+Y*.76*k,p+Y*.88*k,.22*k,.15*k,BRASS)
	_light.oval(p+Y*1.06*k,Vector3(.16,.254,.16)*k,"ffba52",7,4)
	_m.rod(p+Y*1.262*k,p+Y*1.375*k,.236*k,.069*k,BRASS)
	_m.rod(p+Y*1.371*k,p+Y*1.514*k,.039*k,.018*k,SUN)

func _roost(base:Vector3,index:int) -> void:
	_m.rod(base,base+Y*2.18,1.34,1.21,"8f6546",10)
	for y:float in [.46,1.81,2.10]:
		_m.rod(base+Y*y,base+Y*(y+.129),1.35,1.35,BARK,10)
	for i:int in 10:
		var a:=TAU*(i+.5)/10
		if sin(a)+cos(a)<-.44:continue
		var d:=Vector3(sin(a),0,cos(a))
		_m.box(base+d*1.23+Y*1.14,Vector3(.51,.972,.127),BARK,Vector3(0,a,0))
		for side:int in [-1,1]:
			_light.box(base+d*1.302+Y*1.15+d.cross(Y)*side*.105,Vector3(.169,.72,.031),"ffbf64",Vector3(0,a,0))
		_m.rod(base+d*1.31,base+d*1.31+Y*2.12,.079,.063,BARK,5)
	for j:int in 4:
		var tone:=Color("29695b" if index%2 else "9b4749").lightened(j*.08)
		var pos:=base+Y*(2.126+.309*j)
		_m.rod(pos,pos+Y*.398,1.68-.39*j,1.14-.37*j,tone.to_html(false),12)
		_m.rod(pos-Y*.065,pos,1.68-.39*j,1.68-.39*j,BRASS,12)
	_m.rod(base+Y*3.38,base+Y*4.01,.15,.02,SUN)

func _apple(at:Vector3,r:float,tint:String) -> void:
	_m.oval(at,Vector3(r,r*.918,r),tint,7 if r<.16 else 8,4)
	_m.rod(at+Y*.72*r,at+(Y*1.37+X*.12)*r,r*.107,r*.073,BARK,4)
	_m.oval(at+(X*.397+Y*1.147)*r,Vector3(.403,.099,.21)*r,"a7c85c",5,3,Vector3(.12,0,.48))
	_m.oval(at+Vector3(.44,.57,.564)*r,Vector3(.16,.177,.128)*r,"ffb979",5,3)

func _stall(x:float,clinic:bool) -> void:
	var p:=Vector3(x,0,Signs.BOOTH_Z)
	var rich:=JADE if clinic else RED
	var light:="c4ebba" if clinic else "ffca79"
	_m.box(p+Y*1.24-Z*.57,Vector3(3.65,2.43,.17),BARK)
	for j:int in 13:
		_m.box(p+Y*1.224-Z*.49+X*(j-6)*.275,Vector3(.262,2.39,.11),CEDAR if j%2==0 else HONEY)
	for sign_x:int in [-1,1]:
		var post:=p+X*1.776*sign_x+Z*.527
		_m.box(post+Y*1.233,Vector3(.174,2.47,.18),BARK)
		for high:float in [.251,.643,2.059,2.371]:
			_m.box(post+Y*high,Vector3(.23,.074,.23),BRASS)
		_m.rod(post+Y*1.73,post+Y*2.26-X*.53*sign_x,.064,.064,HONEY)
		_m.rod(post+Y*2.49,post+Y*2.928,.108,.017,SUN)
		_lamp(post+X*sign_x*.126+Z*.114,.973)
	_m.box(p+Y*2.275+Z*.594,Vector3(3.675,.133,.159),BARK)
	# Curved canvas bands with rolled edges and triangular valance points.
	for j:int in 11:
		var offset:=p+X*.335*(j-5)
		var hue:=Color(light if j%2 else rich)
		for k:int in 5:
			var h:=k*.2
			var f:=h+.2
			var back:=offset+Y*(2.354+.675*pow(1.-h,2))+Z*(-.782+1.495*h)
			var front:=offset+Y*(2.354+.675*pow(1.-f,2))+Z*(-.782+1.495*f)
			var fold:=X*.167
			_m.quad(back-fold,front-fold,front+fold,back+fold,hue.darkened(k*.032))
		var hem:=offset+Y*2.354+Z*.713
		_m.quad(hem-X*.167,hem-X*.167-Y*.225,hem+X*.167-Y*.225,hem+X*.167,hue)
		_m.tri(hem-X*.167-Y*.225,hem-Y*.357,hem+X*.167-Y*.225,hue)
		_m.rod(hem-Y*.344,hem-Y*.385,.024,.017,BRASS,5)
	# A standing board faces the approach road beneath the canopy.
	var sign_p:=p+Signs.BOARD
	_m.box(sign_p,Signs.SIZE,BRASS)
	_m.box(sign_p+.058*Z,Vector3(1.384,.638,.064),DARK)
	for sign_x:int in [-1,1]:
		_m.rod(sign_p+X*.488*sign_x+Y*.341,sign_p+X*.488*sign_x+Y*.692,.024,.024,BRASS)
		_m.box(sign_p+X*.556*sign_x+Z*.094,Vector3(.135,.135,.025),SUN,Vector3(0,0,PI*.25))
	if clinic:
		for sign_x:int in [-1,1]:
			_m.oval(sign_p+Vector3(.217*sign_x,.013,.109),Vector3(.137,.088,.031),"a6dd9b",7,4,Vector3(0,0,-.48*sign_x))
		_m.box(sign_p+Z*.131,Vector3(.122,.466,.054),WHITE)
		_m.box(sign_p+Z*.152,Vector3(.456,.12,.047),WHITE)
	else:
		_apple(sign_p+Z*.177,.222,"ed4843")
	_m.box(p+Y*.482+Z*.195,Vector3(3.49,.947,.786),CEDAR)
	_m.box(p+Y*.947+Z*.19,Vector3(3.56,.1,.883),HONEY)
	for i:int in 3:
		var crate:=p+X*(i-1)*1.078+Y*.977+Z*.18
		_m.box(crate+Z*.445-Y*.457,Vector3(.963,.77,.055),rich)
		for side:int in [-1,1]:
			_m.box(crate+Z*.447-Y*.457+X*side*.444,Vector3(.045,.755,.029),BRASS)
		_m.box(crate+Z*.47-Y*.47,Vector3(.32,.32,.036),light,Vector3(0,0,.785))
		_m.box(crate+Z*.489-Y*.47,Vector3(.212,.212,.039),rich,Vector3(0,0,.785))
		if clinic:
			for j:int in 3:
				var vial:=crate+X*.281*(j-1)
				var tincture:String=["75eee4","5873b4","fb9e6f"][(i+j)%3]
				_m.oval(vial+Y*.11,Vector3(.123,.122,.123),tincture,7,4)
				_m.rod(vial+Y*.164,vial+Y*.302,.046,.059,WHITE)
				_m.rod(vial+Y*.276,vial+Y*.353,.052,.05,BARK)
				_m.rod(vial+Y*.279,vial+Y*.303,.061,.061,BRASS)
			_spray(crate+X*.42,.675,"89bf65")
		else:
			_m.box(crate+Z*.351+Y*.1,Vector3(.997,.218,.045),BRASS)
			for j:int in 6:
				_apple(crate+Vector3((j%3-1)*.293,.139,-.165 if j<3 else .115),.15,["e33d37","f7bf38","a7c843"][i])
			_apple(crate+Y*.344,.142,["b62c34","f5a539","7aba39"][i])

func _palace() -> void:
	var throne:=Vector3(0,0,-5.32)
	for i:int in 4:
		_m.box(throne+Vector3(0,i*.201,-i*.249+.189),Vector3(3.72-i*.173,.344,1.045),WALL)
		_m.box(throne+Vector3(0,i*.201+.164,-i*.249+.715),Vector3(3.69-i*.176,.037,.061),BRASS)
	for side:int in [-1,1]:
		var q:=throne+X*side*1.657
		_m.rod(q,q+Y*3.174,.203,.132,PINE,9)
		for y:float in [.486,.665,2.272,2.901]:
			_m.rod(q+Y*y,q+Y*(y+.147),.228,.224,BRASS,9)
		_m.rod(q+Y*3.113,q+Y*3.854,.178,.012,SUN)
		_m.box(q+Y*1.875+Z*.206,Vector3(.529,2.157,.054),RED)
		_m.box(q+Y*1.754+Z*.251,Vector3(.329,.329,.051),SUN,Vector3(0,0,.785))
		_m.box(q+Y*1.754+Z*.283,Vector3(.207,.207,.049),RED,Vector3(0,0,.785))
		_m.tri(q-X*.263+Y*.8+Z*.233,q+Y*.463+Z*.233,q+X*.263+Y*.8+Z*.233,Color(RED))
	var halo:=throne+Y*2.535-Z*.278
	_m.rod(halo-Z*.213,halo,1.316,1.316,PINE,30)
	_m.ring(halo,Vector2.ONE*1.255,.068,BRASS)
	_light.ring(halo+Z*.04,Vector2.ONE*1.063,.016,SUN)
	_light.oval(halo+Z*.085,Vector3(.48,.48,.115),"ffb857",18,5)
	for j:int in 18:
		var dir:=Vector3(cos(j*TAU/18),sin(j*TAU/18),0)
		var normal:=dir.cross(Z)
		var source:=halo+dir*.55+Z*.071
		_m.tri(source-normal*.058,source+dir*(.42 if j%2 else .253),source+normal*.058,Color(SUN))
		_m.oval(halo+dir*1.254+Z*.014,Vector3.ONE*.072,SUN,6,3)
	for x:int in [-1,1]:
		for i:int in 6:
			var a:=Vector3(x*(1.679+i*.773),3.1-.405*sin(i*PI/6),-4.953)
			var b:=Vector3(x*(1.679+(i+1)*.773),3.1-.405*sin((i+1)*PI/6),-4.953)
			_m.rod(a,b,.017,.017,DARK,5)
			if i%2:
				_light.oval(a-Y*.164,Vector3(.095,.169,.095),SUN,6,4)
				_m.rod(a-Y*.314,a-Y*.456,.024,.021,RED,5)

func _figure(i:int) -> void:
	var unit:=Node3D.new()
	unit.name=NAMES[i]
	unit.position=POSTS[i]
	add_child(unit)
	_folk.append(unit)
	var id:String=NAMES[i]
	if not _parts.has(id+"Robe"):
		_coat(i)
	_part(unit,id+"Robe",Vector3.ZERO)
	if not _parts.has(id+"Face"):
		_face(i)
	var head:=_part(unit,id+"Face",Vector3(0,1.476,0))
	_heads.append(head)
	if not _parts.has(id+"Ears"):
		_ears_for(i)
	_ears.append(_part(head,id+"Ears",Vector3(0,.162,0)))
	if not _parts.has(id+"Blink"):
		for q:int in [-1,1]:
			_m.oval(Vector3(.143*q,.036,.229),Vector3(.083,.085,.037),FUR[i],7,4)
			_m.rod(Vector3(.108*q,.023,.263),Vector3(.191*q,.036,.254),.014,.009,DARK,5)
	_lids.append(_part(head,id+"Blink",Vector3.ZERO))
	if not _parts.has(id+"Arm"):
		_m.rod(Vector3.ZERO,Vector3(.079,-.303,.082),.108,.084,TRIM[i],8)
		_m.rod(Vector3(.079,-.303,.082),Vector3(.075,-.172,.349),.105,.082,COAT[i],8)
		_m.rod(Vector3(.077,-.213,.273),Vector3(.075,-.188,.332),.102,.102,BRASS,8)
		_m.oval(Vector3(.07,-.16,.4),Vector3(.095,.076,.113),FUR[i])
		for j:int in 3:
			_m.oval(Vector3(.07+(j-1)*.046,-.131,.46),Vector3(.029,.041,.053),WHITE,5,3)
	_arms.append(_part(unit,id+"Arm",Vector3(.273,1.166,0)))
	if i==0:
		if not _parts.has("Patient"):
			_patient()
		_owlet=_part(unit,"Patient",Vector3(-.102,1.086,.36))
	elif i==1:
		if not _parts.has("Sunseed"):
			_light.oval(Vector3.ZERO,Vector3(.083,.16,.079),CYAN,7,4)
			_light.ring(Vector3.ZERO,Vector2(.108,.176),.014,SUN)
			_light.ring(Vector3.ZERO,Vector2(.133,.186),.012,SUN,Vector3(0,PI*.5,0))
		_sun=_part(unit,"Sunseed",Vector3(-.446,1.94,.279),true)
	else:
		if not _parts.has("Brush"):
			var a:=Vector3.ZERO
			for j:int in 3:
				var b:Vector3=[Vector3(-.296,.094,-.32),Vector3(-.625,.319,-.316),Vector3(-.751,.61,-.1)][j]
				_m.rod(a,b,[.117,.204,.177][j],[.204,.177,.015][j],WHITE if j==2 else FUR[i],9)
				a=b
		_tail=_part(unit,"Brush",Vector3(0,.573,-.134))
		if not _parts.has("Apple"):
			_apple(Vector3.ZERO,.118,"f3383a")
		_fruit=_part(unit,"Apple",Vector3.ZERO)
	unit.scale=Vector3.ONE*[.91,1.15,1.01][i]

func _coat(i:int) -> void:
	for side:int in [-1,1]:
		_m.rod(Vector3(.163*side,.147,0),Vector3(.139*side,.661,0),.099,.124,DARK)
		_m.oval(Vector3(.164*side,.12,.077),Vector3(.128,.116,.188),BARK,8,4)
		_m.rod(Vector3(.162*side,.192,0),Vector3(.163*side,.242,0),.124,.119,HONEY)
	var bottom:float=.099 if i==1 else .486
	var flare:float=.433 if i==1 else .324
	_m.loft([[bottom,flare,flare*.826,0.,-.032],[bottom+.079,flare-.01,flare*.813,0.,-.025],[.88,.225,.203,0.,0.],[1.138,.291,.213,0.,0.],[1.284,.165,.137,0.,0.]],Color(COAT[i]),12)
	_m.loft([[bottom+.067,flare+.003,flare*.82,0.,-.023],[bottom+.126,flare-.019,flare*.802,0.,-.021]],Color(BRASS),12)
	_m.loft([[.798,.257,.219,0.,0.],[.912,.255,.221,0.,.001]],Color(BARK))
	_m.box(Vector3(0,.856,.23),Vector3(.127,.083,.033),BRASS)
	_m.oval(Vector3(0,1.187,0),Vector3(.365,.13,.253),TRIM[i],10,4)
	_m.oval(Vector3(0,1.241,.023),Vector3(.264,.088,.232),BRASS,10,4)
	_m.oval(Vector3(0,1.164,.238),Vector3(.087,.126,.053),BRASS)
	_m.oval(Vector3(0,1.164,.267),Vector3(.062,.085,.037),CYAN)
	var elbow:=Vector3(-.34,.881,.139)
	var wrist:=Vector3(-.138,.929,.335) if i==0 else Vector3(-.394,1.091,.264) if i==1 else Vector3(-.207,.858,.272)
	_m.rod(Vector3(-.283,1.168,0),elbow,.118,.102,TRIM[i])
	_m.rod(elbow,wrist,.108,.081,COAT[i])
	_m.rod(elbow.lerp(wrist,.624),elbow.lerp(wrist,.78),.106,.11,BRASS)
	_m.oval(wrist,Vector3(.103,.093,.097),FUR[i])
	match i:
		0:
			# A linen field apron and three rolled bandages for the patient.
			_m.box(Vector3(.067,.687,.234),Vector3(.319,.28,.022),WHITE,Vector3(-.158,0,0))
			_m.box(Vector3(.057,.68,.258),Vector3(.17,.051,.029),PINE)
			_m.box(Vector3(.057,.68,.262),Vector3(.051,.17,.028),PINE)
			for j:int in 3:
				_m.rod(Vector3(.216,.679,.118+j*.071),Vector3(.236,.825,.118+j*.071),.044,.043,"d7ded7")
			_m.box(Vector3(.225,.719,.188),Vector3(.105,.082,.227),CEDAR)
		1:
			# Pleated mantle and a royal sun staff. All the jewelry is geometry.
			_m.loft([[.132,.516,.309,0.,-.146],[.7,.418,.188,0.,-.176],[1.207,.317,.145,0.,-.1]],Color(TRIM[i]))
			for q:int in [-1,1]:
				_m.rod(Vector3(.33*q,.226,.171),Vector3(.159*q,.87,.177),.028,.018,BRASS)
				for j:int in 4:
					var at:=Vector3(q*(.054+j*.046),1.017+j*.034,.21-j*.013)
					_m.oval(at,Vector3.ONE*.027,SUN,5,3)
			_m.rod(Vector3(-.374,.05,.238),Vector3(-.446,1.739,.279),.039,.027,BRASS)
			_m.ring(Vector3(-.446,1.94,.279),Vector2(.153,.231),.026,SUN)
		2:
			# Diagonal leather fruit-seller's bag, with seeds sewn into the edge.
			_m.rod(Vector3(-.244,1.229,.161),Vector3(.167,.739,.218),.043,.039,HONEY)
			_m.box(Vector3(.165,.7,.231),Vector3(.262,.215,.123),CEDAR)
			_m.box(Vector3(.165,.755,.309),Vector3(.277,.117,.046),HONEY)
			_m.box(Vector3(.165,.708,.345),Vector3(.042,.078,.026),BRASS)
			for j:int in 5:
				_m.oval(Vector3(.064+j*.049,.621,.299),Vector3.ONE*.013,WHITE,5,3)

func _face(i:int) -> void:
	_m.oval(Vector3.ZERO,Vector3(.298,.281,.245),FUR[i],12,7)
	for q:int in [-1,1]:
		var cheek:=Vector3(.166*q,-.066,.091)
		_m.oval(cheek,Vector3(.144,.144,.153),WHITE,8,5)
		if i==2:
			for j:int in 3:
				var p:=cheek-Y*j*.047
				_m.rod(p,p+X*(q*(.211-j*.028))+Y*.043,.067,.004,WHITE,5)
		if i==0:
			_m.oval(Vector3(.163*q,.061,.167),Vector3(.121,.121,.073),CEDAR)
		if i==1:
			for j:int in 3:
				_m.oval(Vector3((.16+j*.041)*q,.129-j*.029,.166-j*.018),Vector3.ONE*.023,WHITE,5,3)
		_m.oval(Vector3(.143*q,.036,.214),Vector3(.051,.061,.034),DARK,8,5)
		_m.oval(Vector3(.143*q,.027,.238),Vector3(.032,.038,.014),"17605b" if i!=2 else "b06928",8,4)
		_m.oval(Vector3(.136*q,.036,.246),Vector3(.018,.033,.012),"181322",6,4)
		_m.oval(Vector3(.127*q,.054,.26),Vector3.ONE*.012,WHITE,6,3)
		_m.rod(Vector3(.095*q,.104,.22),Vector3(.176*q,.13,.178),.017,.009,DARK)
		_m.oval(Vector3(.073*q,-.099,.218),Vector3(.111,.079,.114),WHITE,7,4)
		_m.rod(Vector3(.001,-.121,.291),Vector3(.077*q,-.119,.303),.009,.005,DARK,5)
	if i==0:
		for q:int in [-1,1]:
			_m.ring(Vector3(.141*q,.034,.267),Vector2(.081,.086),.009,BRASS)
		_m.rod(Vector3(-.058,.017,.269),Vector3(.058,.017,.269),.01,.01,BRASS,5)
	elif i==1:
		_m.oval(Vector3(0,-.006,.186),Vector3(.084,.184,.115),HONEY)
		_m.rod(Vector3(0,.185,.19),Vector3(0,.254,.249),.099,.027,SUN)
		_m.oval(Vector3(0,.178,.221),Vector3(.038,.062,.022),CYAN)
	else:
		_m.oval(Vector3(0,.063,.21),Vector3(.048,.133,.043),WHITE)
	_m.oval(Vector3(0,-.053,.314),Vector3(.071,.046,.041),"9a4851" if i==0 else DARK,8,4)

func _ears_for(i:int) -> void:
	for q:int in [-1,1]:
		var root:=Vector3(.152*q,.009,0)
		if i==0:
			_m.oval(root+Vector3(.073*q,.267,-.031),Vector3(.094,.316,.086),FUR[i],9,5,Vector3(-.19,0,-q*.29))
			_m.oval(root+Vector3(.077*q,.277,.018),Vector3(.058,.257,.041),"e39587",8,5,Vector3(-.19,0,-q*.29))
		elif i==1:
			_m.oval(root+Vector3(.142*q,.041,.004),Vector3(.195,.084,.082),FUR[i],8,5,Vector3(0,0,q*.53))
			_m.oval(root+Vector3(.154*q,.039,.061),Vector3(.153,.05,.044),"f19f86",7,4,Vector3(0,0,q*.53))
			_m.ring(root+Vector3(.183*q,-.05,.089),Vector2(.056,.108),.013,SUN)
			_m.oval(root+Vector3(.183*q,-.146,.089),Vector3(.03,.049,.038),CYAN)
			var p:=root-X*.062*q
			var bend:=p+Vector3(.23*q,.335,-.092)
			_m.rod(p,bend,.045,.029,BRASS)
			_m.rod(bend,bend+Vector3(.036*q,.217,.046),.029,.003,SUN)
			_m.rod(bend,bend+Vector3(.191*q,.183,-.031),.028,.006,SUN)
			_m.rod(p.lerp(bend,.45),p.lerp(bend,.45)+Vector3(.017*q,.263,.022),.026,.003,SUN)
		else:
			_m.rod(root,root+Vector3(.147*q,.296,-.049),.143,.003,DARK)
			_m.rod(root+Z*.029,root+Vector3(.106*q,.221,.003),.121,.003,FUR[i])
			_m.rod(root+Z*.079,root+Vector3(.092*q,.162,.052),.077,.006,"e98578")

func _patient() -> void:
	_m.oval(Vector3.ZERO,Vector3(.161,.155,.132),"7b503a")
	for q:int in [-1,1]:
		_m.oval(Vector3(.069*q,.04,.084),Vector3(.077,.081,.055),WHITE,8,4)
		_m.oval(Vector3(.069*q,.047,.127),Vector3.ONE*.034,DARK,8,4)
		_m.oval(Vector3(.06*q,.057,.156),Vector3.ONE*.011,SUN,6,3)
		_m.rod(Vector3(.109*q,.073,.043),Vector3(.163*q,.164,.012),.052,.003,"875239",5)
	_m.rod(Vector3(0,.031,.14),Vector3(0,-.017,.176),.035,.001,SUN)
	_m.rod(Vector3(0,-.089,0),Vector3(0,-.052,0),.147,.157,WHITE,10)
