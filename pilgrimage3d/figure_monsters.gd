extends RefCounted
## Corruption bestiary. Each rigid part is a single vertex-coloured mesh.
## Coordinates are relative to the animated socket, with +Z facing forward.
const Mammal = preload("res://pilgrimage3d/beast_anatomy.gd")
const Ink = preload("res://pilgrimage3d/figure_mesh.gd")
const DARK := "1e1831"
const IVORY := "ffe7ba"
const FIRE := "ff7136"
const MOSS := "91c55f"
const SEA := "61dec1"
const GOLD := "f1b351"
const ROSE := "ff6285"
const ICE := "9bdcea"
const LILAC := "b69aea"
const FORMS := {
	"Green Slime":["slime","57a052",SEA], "Corrupted Rabbit":["rabbit","929bba",ROSE],
	"Wild Wolf":["wolf","6d819a","464367"], "Corrupted Deer":["deer","9e553f",ROSE],
	"Night Crawler":["crawler","46385f",ROSE], "Fungal Crawler":["crawler","538470",LILAC],
	"Spore Sprite":["spore","6ba770",ROSE], "Rot Wolf":["wolf","514768",MOSS],
	"Corrupted Ent":["guardian","895141",MOSS], "Poison Toad":["toad","648847",LILAC],
	"Blighted Bear":["bear","4a3c51",MOSS], "Mycelium Network":["guardian","755a9d",ROSE],
	"The Hollow":["guardian","382b47",MOSS], "Fire Imp":["imp","c24428",GOLD],
	"Magma Slime":["slime","cb3424",FIRE], "Ash Wraith":["wraith","48364d",FIRE],
	"Lava Crawler":["crawler","412e46",FIRE], "Ember Wolf":["wolf","824434",FIRE],
	"Corrupted Phoenix":["bird","dc3b28",GOLD], "Molten Behemoth":["golem","57434d",FIRE],
	"Drowned One":["knight","306474",MOSS], "Coral Golem":["golem","33747e",ROSE],
	"Siren Singer":["siren","387f8f",LILAC], "Depth Lurker":["crawler","327275",ICE],
	"Abyssal Jellyfish":["jelly","4e9cc0",LILAC], "Leviathan Spawn":["wyrm","689fbe",SEA],
	"Deep Mother":["jelly","725291",SEA], "Skeleton Warrior":["knight","d7cca7","996355"],
	"Sand Wraith":["wraith","ae7241",IVORY], "Bone Construct":["golem","d3c5a3","9c5842"],
	"Temporal Anomaly":["clock","e7dbaa",ICE], "Mummy Lord":["wraith","c3b8a5",GOLD],
	"Death Knight":["knight","473648",ROSE], "Time Devourer":["wraith","48325f",GOLD],
	"Phase Stalker":["wolf","7559a8",SEA], "Void Wraith":["wraith","684398","b465d0"],
	"Dimension Crawler":["crawler","442b63",LILAC], "Reality Eater":["guardian","432b55",ROSE],
	"Echo Copy":["knight","7451a0",SEA], "Null Being":["golem","47355b",ICE],
	"Reality Breaker":["guardian","634b98",ICE], "Garden Guardian":["guardian","bfbe97",MOSS],
	"Shepherd Sentinel":["knight","eadbb0",GOLD], "Architect Construct":["golem","cec1ab",GOLD]
}

# Carry the last part of the lunge on the countdown. The first frame after
# resolution is already at contact, with only the recovery left to play.
static func field_pose(actor: Node3D, mob: Dictionary, clock: float, pace: float,
		action: String, phase: float, reduced: bool, travel := -1.) -> void:
	if action == "windup":
		var release := minf(.105,float(mob.tell_total)*.19)
		# Stay braced if the pin lasts past the end of the charge.
		if mob.tell < release and not (mob.line and mob.root>mob.tell):
			phase = .30*(1.0-mob.tell/release)
			action = "attack"
		else:
			phase = clampf(phase*mob.tell_total/(mob.tell_total-release),0.,1.)
	elif action == "attack":
		phase = .30+.70*phase
	var impact: Dictionary = mob.get("recoil",{})
	var age := float(mob.age)-float(impact.get("age",-1.))
	var reacting := age>=0. and age<.23 and not impact.is_empty()
	# The generic hit pose always reels backwards. A weapon contact has
	# a real incoming vector, even when the creature turns on that tick.
	if reacting and action=="hit":
		action = "idle"
	actor.pose(clock,pace,action,phase,travel)
	if not reacting:
		return
	var body: MeshInstance3D = actor._body
	var axis: Vector2 = impact.axis
	var push: Vector2 = impact.push
	var local := actor.basis.inverse()
	var incoming := (local*Vector3(axis.x,0,axis.y)).normalized()
	var load := smoothstep(.0,.045,age)*(1.-smoothstep(.045,.23,age))
	var weight := float(impact.force)*load
	if mob.titan or mob.elite=="Juggernaut":
		weight *= .36
	if reduced or mob.tell>0. or action=="attack":
		weight *= .26
	# Smooth only the rendered displacement. Never shift the simulation,
	# its aiming direction, the shadow anchor or the threat footprint.
	if not reduced and mob.tell<=0. and age<.105:
		body.position -= local*Vector3(push.x,0,push.y)*(1.-smoothstep(0.,.105,age))
	body.position += incoming*.15*weight
	body.rotation.y += incoming.x*.115*weight
	var gel: bool = actor._kind in ["slime","toad","jelly"]
	var squash := (.19 if gel else .056)*weight
	body.scale *= Vector3(1.+.48*squash,1.-squash,1.+.48*squash)
	body.position.y *= 1.-squash
	if actor._head:
		# Preserve the moving jaw socket while the head lags behind the
		# shoulder and catches up on the way out of the stagger.
		var head: MeshInstance3D = actor._head
		var jaw: MeshInstance3D = actor._joints.get("jaw")
		var hinge := head.transform.affine_inverse()*jaw.transform if jaw else Transform3D.IDENTITY
		head.rotation += Vector3(incoming.z*.28,incoming.x*.24,-incoming.x*.12)*weight
		if jaw:
			jaw.transform = head.transform*hinge

static func build(id: String, species: String = "") -> Dictionary:
	var def: Array = FORMS.get(species,FORMS.get(id,[id,"5e507b",ROSE]))
	var form: String = def[0]
	var coat: String = def[1]
	var trim: String = def[2]
	match form:
		"wolf","rabbit","bear","deer": return Mammal.build(form,coat,trim)
		"wyrm": return _wyrm(coat,trim)
		"slime","toad","jelly": return _gel(form,coat,trim)
		"crawler": return _crawler(coat,trim)
		"imp","spore","siren","bird","clock","sprite": return _fae(form,coat,trim)
		_: return _warden(form,coat,trim,species)

static func v(x:float,y:float,z:float) -> Vector3:
	return Vector3(x,y,z)

static func _shade(tone:String, shade:float) -> String:
	var c := Color(tone)
	return (c.darkened(-shade) if shade<0 else c.lightened(shade)).to_html(false)

static func _eyes(m:Ink, spread:float, y:float, z:float, r:float, glow:String) -> void:
	for side: int in [-1,1]:
		var p := v(spread*side,y,z)
		var slant := v(0,side*0.25,side*0.25)
		m.oval(p,v(1.45,1,0.72)*r,DARK,7,4,slant)
		m.oval(p+v(0,0,r*.39),v(.94,.58,.46)*r,glow,6,4,slant)
		m.oval(p+v(0,r*.08,r*.75),v(.24,.38,.15)*r,IVORY,5,3)

static func _spore(m:Ink, base:Vector3, h:float, color:String) -> void:
	var top := base + Vector3.UP*h
	m.rod(base,top,h*.16,h*.10,IVORY,5)
	m.oval(top,v(.59,.32,.59)*h,color,7,4)
	m.oval(top+v(.15,.24,.16)*h,Vector3.ONE*h*.13,IVORY,5,3)

static func _wyrm(c:String,t:String) -> Dictionary:
	# A squat, finned tide runner. Its tail and paired flukes share a
	# single sweep, with a low snout and horns rooted behind the eye.
	var parts := {}
	var under := _shade(c,-.35)
	var m := Ink.new()
	Mammal._length(m,[[-.52,.066,.09,.102],[-.43,.037,.18,.167],[-.24,0,.231,.216],
		[-.02,-.019,.238,.221],[.26,.008,.237,.261],[.419,.052,.163,.188],
		[.526,.113,.132,.15],[.597,.151,.119,.115]],c,_shade(c,.55),14,.24)
	for i:int in 7:
		var p:=v(0,.209+.035*cos(i),.38-.13*i)
		var q:=p+v(0,.17+.054*cos(.72*i),-.134)
		m.tube([p,p.lerp(q,.4),q],[.051,.031,.003],Color(t),7)
		m.tri(p+v(0,0,-.154),p,q,Color(_shade(t,-.3)))
	for side:int in [-1,1]:
		for i:int in 6:
			var p:=v(side*.151,.131,.288-.121*i)
			m.oval(p,v(.061,.044,.092),_shade(c,.08+.1*(i%2)),7,3,v(.29,-.27*side,.4*side))
	parts.body = [v(0,.574,0),m.finish()]
	Mammal._length(m,[[-.153,.01,.082,.136],[-.034,.019,.183,.197],[.126,-.02,.191,.157],
		[.223,-.049,.131,.093],[.345,-.08,.127,.066],[.401,-.08,.081,.048]],c,IVORY,12,.26)
	for side:int in [-1,1]:
		var p:=v(.135*side,.105,-.053)
		var q:=p+v(side*.141,.136,-.24)
		m.tube([p,p.lerp(q,.56)+Vector3.UP*.041,q],[.059,.039,.002],Color(ICE),8)
		m.oval(v(.073*side,-.027,.34),v(.018,.011,.034),DARK,7,4)
		for i in 3:
			var rear:=v(.132*side,.048-.042*i,.075)
			var tip:=v(side*(.352-.014*i),.125-.117*i,-.164)
			m.rod(rear,tip,.038,.002,t)
			m.tri(rear,tip,tip-v(side*.019,.112,0),Color(under))
		m.tube([v(side*.142,-.076,.18),v(side*.131,-.098,.26),v(side*.104,-.101,.374)],[.003,.009,.004],Color(DARK),6)
		m.rod(v(side*.108,-.096,.315),v(side*.091,-.176,.298),.019,.002,IVORY,6)
	_eyes(m,.132,.036,.145,.048,t)
	parts.head = [v(0,.142,.565),m.finish()]
	for side:int in [-1,1]:
		var suffix := "_l" if side<0 else "_r"
		for front:bool in [true,false]:
			var knee:=v(.098*side,-.23,-.12 if front else .093)
			var hock:=v(.096*side,-.413,.02 if front else -.102)
			var foot:=v(.11*side,-.506,.03)
			m.tube([v(0,.046,0),knee,hock,foot],[.127,.079,.051,.039],Color(c),9)
			m.oval(foot,v(.074,.061,.099),under,8,4)
			for i:int in [-1,0,1]:
				m.rod(foot+v(i*.039,0,.049),foot+v(i*.076,-.053,.167),.028,.003,IVORY,6)
			parts[("arm" if front else "leg")+suffix]=[v(side*.164,0,.314 if front else -.353),m.finish()]
	Mammal._length(m,[[-.739,-.11,.007,.018],[-.47,-.17,.079,.086],[-.252,-.13,.089,.131],
		[-.061,-.049,.116,.119],[.072,0,.101,.097]],c,_shade(c,.3),10,.23)
	for side:int in [-1,1]:
		m.tri(v(0,-.139,-.413),v(.251*side,-.024,-.779),v(0,-.11,-.731),Color(t))
		m.rod(v(0,-.158,-.469),v(.251*side,-.024,-.779),.029,.002,ICE)
	parts.tail=[v(0,.071,-.449),m.finish()]
	return parts

static func _gel(form:String,c:String,t:String) -> Dictionary:
	var m := Ink.new()
	var jelly := form=="jelly"
	var toad := form=="toad"
	m.oval(Vector3.ZERO,v(.48,.36,.432),c,12,7)
	m.oval(v(0,-.158,0),v(.548,.178,.476),_shade(c,-.26),11,5)
	for i: int in 9:
		var a := TAU*i/9
		var p := v(sin(a)*.409,-.201,cos(a)*.376)
		if jelly:
			m.rod(p,p+v(.08*sin(2*a),-.59+.14*cos(i),.085*cos(2*a)),.068,.011,t)
			if t==SEA:
				var end := p+v(.241*sin(a),-.358,.21*cos(a))
				m.rod(p,end,.076,.018,ICE,5)
				m.oval(end,Vector3.ONE*.051,IVORY,5,3)
		else:
			m.oval(p,v(.148,.124,.135),_shade(c,-.10),7,4)
		if t==FIRE:
			var crag := v(.293*sin(a),.253,.251*cos(a))
			m.rod(crag,crag+v(.09*sin(a),.13+.108*cos(2*a),.08*cos(a)),.095,.025,"543240",5)
	if toad:
		for side: int in [-1,1]:
			m.oval(v(.226*side,.189,.219),v(.17,.157,.154),t)
			m.oval(v(side*.46,-.093,-.182),v(.18,.154,.3),c)
		_eyes(m,.235,.216,.341,.102,FIRE)
	else:
		_eyes(m,.171,.036,.40,.085,GOLD)
	m.oval(v(.158,.247,.245),v(.105,.036,.086),_shade(c,.72),7,4,v(.65,0,.2))
	m.oval(v(-.012,.287,.213),Vector3.ONE*.036,IVORY,5,4)
	m.oval(v(0,-.101,.431),v(.121,.044,.036),DARK,8,4)
	for side: int in [-1,1]:
		var p := v(.067*side,-.08,.459)
		m.rod(p,p+v(0,-.074,.012),.024,.004,IVORY,5)
		if not jelly:
			m.rod(v(0,.308,0),v(.217*side,.482,-.062),.082,.012,t,6)
	return {"body":[v(0,1.05 if jelly else .36,0),m.finish()]}

static func _crawler(c:String,t:String) -> Dictionary:
	var parts := {}
	var body := Ink.new()
	body.oval(v(0,.066,-.25),v(.366,.31,.401),c,9,6)
	body.oval(v(0,0,.15),v(.256,.21,.263),_shade(c,-.18))
	for i:int in 4:
		var n := float(i)
		var ridge := v(0,.33+.045*sin(n),-.474+.134*n)
		for side:int in [-1,1]:
			body.rod(ridge,ridge+v(side*.32,-.217,-.067),.045,.015,t,5)
		if t==LILAC and c=="538470":
			_spore(body,ridge,.26-.027*n,t)
		elif t==ICE:
			for side:int in [-1,1]:
				body.rod(ridge,ridge+v(.215*side,.187,-.109),.05,.01,t,5)
		else:
			body.rod(ridge,ridge+v(0,.172,-.06),.078,.004,t)
	parts.body = [v(0,.351,0),body.finish()]
	var head := Ink.new()
	head.oval(Vector3.ZERO,v(.272,.202,.225),c)
	_eyes(head,.1,.04,.199,.073,ROSE if t!=FIRE else GOLD)
	for side:int in [-1,1]:
		head.oval(v(.204*side,.061,.145),Vector3.ONE*.043,t,6,4)
		var fang := v(side*.16,-.155,.236)
		head.rod(v(side*.156,-.07,.117),fang,.083,.05,IVORY)
		head.rod(fang,fang+v(-side*.083,-.055,.082),.053,.004,IVORY)
		for front: bool in [true,false]:
			var leg := Ink.new()
			for i:int in 2:
				var spread := (1 if front else -1)*(.14+.19*i)
				var bend := v(side*(.437-.064*i),.216-.071*i,spread)
				var toe := v(side*(.552-.038*i),-.35,spread*1.61)
				leg.rod(Vector3.ZERO,bend,.081,.064,c,6)
				leg.rod(bend,toe,.071,.009,DARK,6)
				leg.oval(bend,Vector3.ONE*.089,t,6,4)
			parts[("arm" if front else "leg")+("_l" if side<0 else "_r")] = [v(side*.17,0,.17 if front else -.115),leg.finish()]
	parts.head = [v(0,-.01,.39),head.finish()]
	return parts

static func _fae(form:String,c:String,t:String) -> Dictionary:
	var parts := {}
	var body := Ink.new()
	body.oval(Vector3.ZERO,v(.165,.237,.189),c)
	body.rod(v(0,-.089,0),v(0,-.39,-.09),.176,.03,t)
	if form=="clock":
		body.ring(v(0,.09,-.07),Vector2(.428,.428),.028,GOLD)
		for n: int in 12:
			var p := v(sin(n*PI/6),cos(n*PI/6),0)
			body.rod(p*.34+v(0,.09,-.07),p*.48+v(0,.09,-.07),.015,.021,GOLD,4)
	elif form=="bird" or form=="siren":
		for i: int in 5:
			var p := v((i-2)*.094,-.354,-.351)
			body.rod(v(0,-.104,0),p,.05,.084,c)
			body.rod(p,p+v(p.x*.75,-.265,-.31),.087,.006,t)
	else:
		for i: int in 6:
			var p := v(.13*sin(i*PI/3),-.19,.13*cos(i*PI/3))
			body.rod(p,p*1.7,.058,.006,_shade(c,.36),5)
	parts.body = [v(0,1.028,0),body.finish()]
	var head := Ink.new()
	head.oval(Vector3.ZERO,v(.234,.242,.23),DARK,9,6)
	_eyes(head,.104,.03,.199,.078,t)
	if form=="spore":
		head.oval(v(0,.194,0),v(.419,.162,.392),_shade(c,-.15),10,5)
		head.oval(v(0,.25,0),v(.387,.185,.351),c,10,5)
		for i: int in 6:
			var p := v(sin(i*PI/3)*.224,.387,cos(i*PI/3)*.19)
			head.oval(p,v(.064,.027,.064),IVORY,5,3)
		_spore(head,v(.044,.402,-.04),.216,t)
	else:
		if form=="bird":
			head.rod(v(0,-.05,.167),v(0,-.104,.367),.105,.003,GOLD)
		if form=="siren":
			for i: int in 7:
				var a := (i-3)*.458
				var p := v(sin(a)*.19,.065,-cos(a)*.18)
				head.rod(p,p+v(.29*sin(a),-.529,-.31*cos(a)),.094,.021,_shade(c,.34),6)
		for side:int in [-1,1]:
			head.rod(v(.13*side,.133,.02),v(.247*side,.412,-.098),.095,.006,t)
			head.rod(v(.16*side,.04,0),v(.329*side,.162,-.14),.085,.003,c)
	parts.head = [v(0,.242,.065),head.finish()]
	for side:int in [-1,1]:
		var wing := Ink.new()
		var n := 6 if form=="bird" else 4
		for i:int in n:
			var u := float(i)/(n-1)
			var knee := v(.289*side,.267-u*.247,-.18-u*.26)
			var end := v((.77-u*.27)*side,.47-.585*u,-.353-.417*u)
			if form=="bird":
				end *= 1.39
			wing.rod(Vector3.ZERO,knee,.052,.098,c,6)
			wing.rod(knee,end,.098,.005,t if i%2==0 else _shade(c,.52),6)
		parts["arm_l" if side<0 else "arm_r"] = [v(.12*side,.119,-.04),wing.finish()]
	return parts

static func _warden(form:String,c:String,t:String,species:String) -> Dictionary:
	var parts := {}
	var knight := form=="knight"
	var ghost := form=="wraith"
	var tree := form=="guardian"
	var size := 1.0 if knight or ghost else 1.19
	var shade := _shade(c,-.33)
	var light := _shade(c,.21)
	var body := Ink.new()
	body.rod(v(0,-.255,0),v(0,.206,0),.241,.349,c,9)
	body.rod(v(0,.149,0),v(0,.332,0),.351,.181,light,9)
	body.rod(v(0,-.201,0),v(0,-.098,0),.284,.283,shade,9)
	body.rod(v(0,-.18,0),v(0,-.153,0),.287,.289,t,9)
	body.ring(v(0,.1,.321),Vector2(.11,.116),.025,shade)
	body.oval(v(0,.106,.321),v(.084,.128,.075),t,5,4)
	body.oval(v(0,.118,.39),v(.02,.068,.01),IVORY,5,3)
	if ghost:
		body.rod(v(0,-.12,0),v(0,-.71,-.16),.235,.311,c)
		for i: int in 8:
			var p := v(.24*sin(i*PI/4),-.51,.24*cos(i*PI/4)-.091)
			body.rod(p,p+v(p.x*.44,-.443+.13*cos(i),-.303),.129,.008,shade if i%2==1 else c,5)
	elif knight:
		for i:int in 8:
			var radial := v(sin(i*PI/4),0,cos(i*PI/4))
			body.box(radial*.259+v(0,-.326,0),v(.19,.277,.068),shade,v(-.21,i*PI/4,0))
	else:
		for side:int in [-1,1]:
			for i:int in 3:
				var p := v(.142*side,-.07+i*.116,.241)
				body.rod(p,p+v(.223*side,.064,-.16),.075,.071,light,5)
	_relic(body,species,c,t)
	parts.body = [v(0,1.174 if ghost else 1.067,0),body.finish()]
	var head := Ink.new()
	head.oval(Vector3.ZERO,v(.235,.264,.229),c,9,6)
	head.oval(v(0,-.025,.135),v(.191,.185,.141),DARK)
	_eyes(head,.082,.003,.266,.055,ROSE if t==ROSE else GOLD)
	if knight:
		head.oval(v(0,.109,.015),v(.267,.172,.26),light)
		head.rod(v(0,.038,0),v(0,.081,0),.289,.274,t,10)
		head.box(v(0,-.038,.279),v(.045,.208,.049),light)
		for x:int in [-1,1]:
			head.rod(v(.174*x,.135,.014),v(.29*x,.382,-.144),.087,.003,IVORY)
	elif tree:
		for side:int in [-1,1]:
			var joint := v(.315*side,.338,-.04)
			head.rod(v(.142*side,.081,-.027),joint,.106,.054,c)
			head.rod(joint,joint+v(.16*side,.185,-.093),.057,.004,t)
			head.rod(joint,joint+v(-.063*side,.169,.058),.048,.004,t)
			if species=="Mycelium Network":
				_spore(head,joint,.304,t)
			elif t==MOSS and species!="The Hollow":
				head.oval(joint,v(.214,.141,.202),t,7,4)
	else:
		head.rod(v(0,.156,0),v(0,.352,-.123),.222,.033,c)
		for i:int in 5:
			var p := v((i-2)*.073,.149,.157)
			head.rod(p,p+v(p.x*.41,.229-.05*abs(i-2),-.084),.049,.004,t)
	if species in ["Time Devourer","Shepherd Sentinel","Architect Construct","Reality Breaker"]:
		head.ring(v(0,.12,-.136),Vector2(.423,.423),.024,t)
	if species in ["Skeleton Warrior","Bone Construct","Death Knight"]:
		for i:int in 5:
			head.box(v((i-2)*.043,-.102,.262),v(.035,.069,.033),IVORY)
		for side:int in [-1,1]:
			head.rod(v(side*.041,.027,.296),v(side*.162,.086,.264),.023,.037,IVORY,5)
	elif species=="Mummy Lord":
		for i:int in 4:
			var y := -.155+i*.026
			head.box(v(0,y,.232),v(.357,.038,.098),IVORY if i%2==0 else "bb9e84",v(0,0,.122*sin(i)))
	elif species=="Molten Behemoth":
		for s:int in [-1,1]:
			var p := v(.312*s,.23,0)
			head.rod(v(.13*s,.069,.041),p,.129,.072,"633637")
			head.rod(p,p+v(.02*s,.233,-.045),.075,.003,FIRE)
	parts.head = [v(0,.492,.042),head.finish()]
	for side:int in [-1,1]:
		var suffix := "_l" if side<0 else "_r"
		if not ghost:
			var leg := Ink.new()
			var r := .118 if knight else .161
			leg.rod(Vector3.ZERO,v(0,-.39,.05),r,r*.82,shade)
			leg.rod(v(0,-.323,.05),v(0,-.703,0),r*1.17,r*.859,c)
			leg.rod(v(0,-.342,.05),v(0,-.403,.05),r*1.18,r*1.17,t)
			leg.oval(v(0,-.662,.067),v(r*1.07,.117,r*1.56),shade,8,5)
			parts["leg"+suffix] = [v(.179*side,-.291,0),leg.finish()]
		var arm := Ink.new()
		var elbow := v(.11*side,-.334,.045)
		var hand := v(.071*side,-.601,.23)
		arm.oval(Vector3.ZERO,v(.174,.189,.196)*size,light)
		arm.rod(Vector3.ZERO,elbow,.128*size,.092*size,shade)
		arm.rod(elbow,hand,.159*size,.108*size,c)
		arm.rod(elbow,elbow.lerp(hand,.15),.171*size,.159*size,t)
		arm.oval(hand,v(.117,.143,.139)*size,shade)
		if knight and side==1:
			arm.rod(hand+v(0,-.193,-.083),hand+v(0,.189,.118),.038,.038,shade)
			arm.rod(hand+v(-.211,.175,.097),hand+v(.211,.175,.097),.031,.038,t)
			arm.rod(hand+v(0,.17,.097),hand+v(.104,.922,.49),.097,.004,"cce1e9",4)
		elif knight:
			arm.oval(hand+v(0,.104,.122),v(.306,.368,.074),c,10,5)
			arm.ring(hand+v(0,.104,.146),Vector2(.27,.323),.031,t)
			arm.oval(hand+v(0,.104,.187),Vector3.ONE*.098,t)
		else:
			arm.rod(v(side*.027,.119,0),v(side*.192,.36,-.126),.116,.005,t,5)
			for k:int in 3:
				var p := hand+v((k-1)*.067,-.051,.049)
				arm.rod(p,p+v(0,-.189,.091),.041,.005,IVORY,5)
		parts["arm"+suffix] = [v(.372*side,.18,0),arm.finish()]
	return parts

# Breathing with the torso keeps each regional silhouette legible from behind.
static func _relic(body:Ink, species:String, c:String, t:String) -> void:
	for side:int in [-1,1]:
		var shoulder := v(side*.283,.246,-.109)
		match species:
			"Coral Golem":
				var coral := shoulder+v(.239*side,.29,-.073)
				body.rod(shoulder,coral,.063,.04,t,6)
				for k:int in 3:
					var end := coral+v(side*(k-1)*.144,.152,.129*cos(k*PI))
					body.rod(coral,end,.048,.024,t,5)
					body.oval(end,Vector3.ONE*.043,IVORY,5,3)
			"Skeleton Warrior","Bone Construct","Death Knight":
				for i:int in 3:
					var p := v(side*.096,.21-.095*i,.315)
					body.rod(p,p+v(.17*side,.027,-.063),.026,.043,IVORY)
			"Null Being","The Hollow","Reality Eater":
				var tip := shoulder+v(.219*side,.4,-.325)
				body.rod(shoulder,tip,.138,.008,t,5)
				body.ring(shoulder+v(side*.197,.269,-.168),Vector2(.151,.23),.023,t,v(0,0,-side*.58))
			"Drowned One","Garden Guardian":
				for i:int in 4:
					var p := shoulder+v(.066*side*i,.054,-.053*i)
					body.oval(p,v(.082,.21,.077),t if i%2==0 else _shade(t,-.25),6,4,v(-.636,0,-side*(.31+i*.33)))
			"Void Wraith","Echo Copy","Reality Breaker":
				for i:int in 3:
					var point := shoulder+v(i*.059*side,.02,-.219)
					var edge := v(.15*side,.26-.1*i,-.17)
					body.rod(point,point+edge,.024,.083,_shade(c,.28),4)
					body.rod(point+edge,point+edge*1.68,.083,.002,t,4)
			"Sand Wraith","Mummy Lord":
				body.rod(shoulder,shoulder+v(.241*side,.159,-.142),.092,.006,t)
				body.rod(shoulder,shoulder+v(.242*side,-.328,-.487),.055,.035,c,5)
