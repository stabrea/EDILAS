extends RefCounted
## The training square's rear street. Keep the central road and the sparring lane clear.
const WOOD := Color("#53372e")
const EDGE := Color("#936043")
const SHADE := Color("#34232a")
const ASH := Color("#807366")
const BRASS := Color("#dda052")
const CLOTH := Color("#933738")
const GLASS := Color("#ffbe60")
const CREAM := Color("#f3d298")

static func build(batch: RefCounted) -> void:
	# Courtyard, inn, weaver, forge. Positions mark the base of each front wall.
	_house(batch, Vector3(2.0, 0, -7.8), 3.64, 4.18, Color("#c79770"), Color("#a7583b"), 0)
	_house(batch, Vector3(10.8, 0, -7.1), 4.15, 5.12, Color("#e2b074"), Color("#99442e"), 1)
	_house(batch, Vector3(24.8, 0, -7.6), 3.85, 4.65, Color("#d7ad7a"), Color("#366463"), 2)
	_house(batch, Vector3(33.55, 0, -7.2), 3.70, 3.95, Color("#bd8455"), Color("#4c5163"), 3)

static func _house(b: RefCounted, p: Vector3, r: float, eave: float, plaster: Color, tile: Color, lot: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 914+lot
	var rise := r*0.64
	b.box(p+Vector3(0,eave*.5,-2.43),Vector3(r*2,eave,4.86),plaster)
	b.tri(p+Vector3(-r,eave,0),p+Vector3(r,eave,0),p+Vector3(0,eave+rise,0),plaster.lightened(.05))
	# Cut stone plinth, sill, overhanging upper floor and exposed trusses.
	for i in 10:
		b.box(p+Vector3((i-4.5)*r*.2,.21,.03),Vector3(r*.198,.42,.24),ASH.darkened(rng.randf_range(.0,.23)))
	for h: float in [.49,2.61,eave]:
		b.box(p+Vector3(0,h,.05),Vector3(r*2+.22,.17,.26),WOOD)
		b.box(p+Vector3(0,h+.08,.17),Vector3(r*2+.27,.045,.07),EDGE)
	for side: float in [-1.0,1.0]:
		for d: float in [1.08,r]:
			b.box(p+Vector3(side*d,eave*.5,.05),Vector3(.19,eave,.23),WOOD)
		for h: float in [.49,2.61,eave]:
			b.box(p+Vector3(side*r,h,-2.44),Vector3(.18,.17,5.1),WOOD)
		for z: float in [-2.43,-4.8]:
			b.box(p+Vector3(side*r,eave*.5,z),Vector3(.16,eave,.2),WOOD)
		b.beam(p+Vector3(side*r,1.72,.11),p+Vector3(side*(r-.93),2.61,.11),.09,WOOD)
		b.beam(p+Vector3(side*1.02,eave,.11),p+Vector3(side*2.17,eave+rise*.41,.11),.088,WOOD)
		b.box(p+Vector3(side*2.17,eave+rise*.20,.08),Vector3(.15,rise*.41,.16),WOOD)
		_window(b,p+Vector3(side*(r+.97)*.5,1.54,.08),1.03,1.26,lot!=3)
		if lot==1 or lot==2:
			_window(b,p+Vector3(side*(r+.97)*.5,3.65,.08),.88,1.18,side<0)
	b.box(p+Vector3(0,eave+.5*rise,.01),Vector3(.19,rise,.14),WOOD)
	_window(b,p+Vector3(0,eave+.39*rise,.12),.84,1.02,true)
	_door(b,p,lot)
	_roof(b,p+Vector3(0,eave,0),r+.37,rise+.23,tile,rng)
	var chimney := p+Vector3((1.0 if lot%2 else -1.0)*r*.63,eave+rise*.36,-2.6)
	b.box(chimney+Vector3(0,1,0),Vector3(.69,2.55,.72),ASH.darkened(.27))
	for i in 6:
		b.box(chimney+Vector3(0,.4+i*.33,0),Vector3(.72,.045,.75),ASH)
	b.box(chimney+Vector3(0,2.27,0),Vector3(.87,.21,.9),Color("#68524a"))
	b.box(chimney+Vector3(0,2.38,0),Vector3(.53,.04,.55),SHADE)

static func _window(b: RefCounted, p: Vector3, w: float, h: float, lit: bool) -> void:
	b.box(p,Vector3(w+.22,h+.22,.20),SHADE)
	if lit:
		b.glow(p+Vector3(0,0,.11),Vector3(w,h,.04),GLASS)
	else:
		b.box(p+Vector3(0,0,.11),Vector3(w,h,.04),Color("#4e5960"))
	b.box(p+Vector3(0,0,.15),Vector3(.069,h,.09),WOOD)
	b.box(p+Vector3(0,.11*h,.15),Vector3(w,.07,.09),WOOD)
	b.box(p+Vector3(0,-h*.5-.06,.18),Vector3(w+.42,.14,.37),EDGE)
	for k: float in [-1.0,1.0]:
		b.box(p+Vector3((w*.5+.19)*k,0,.05),Vector3(.19,h+.12,.11),EDGE)

static func _roof(b: RefCounted, p: Vector3, r: float, h: float, base: Color, rng: RandomNumberGenerator) -> void:
	var peak := p+Vector3(0,h,0)
	for side: float in [-1.,1.]:
		var slope := Vector3(side*r,-h-.23,0)
		b.box(peak+slope+Vector3(0,0,-2.43),Vector3(.24,.22,5.99),WOOD)
		b.beam(peak+Vector3(0,0,.53),peak+slope+Vector3(0,0,.53),.145,EDGE)
		b.beam(peak+Vector3(0,-.10,.08),peak+slope+Vector3(0,-.10,.08),.15,WOOD)
		# Staggered slate courses, each overlapping the next. The short leading
		# edge returns under the tile so the roof reads in grazing light.
		for row in 8:
			var a := peak+slope*(row*.125)
			var d := a+slope*.125+Vector3.UP*.055
			for j in 11:
				var z := .52-j*.59+(row%2)*.295
				var front := Vector3(0,0,minf(z,.52))
				var rear := Vector3(0,0,maxf(z-.59,-5.38))
				if front.z<=rear.z:
					continue
				var c := base.lightened(rng.randf_range(.0,.12)).darkened(rng.randf_range(.0,.22))
				if side>0:
					b.quad(a+front,d+front,d+rear,a+rear,c)
				else:
					b.quad(a+rear,d+rear,d+front,a+front,c)
			b.box(d+Vector3(0,-.035,-2.43),Vector3(.038,.07,5.9),base.darkened(.3))
	for j in 10:
		b.box(peak+Vector3(0,.056,.25-j*.59),Vector3(.33,.18,.577),base.lightened(.18))

static func _door(b: RefCounted, p: Vector3, lot: int) -> void:
	b.box(p+Vector3(0,1.28,.1),Vector3(1.84,2.56,.30),SHADE)
	for i in 6:
		b.box(p+Vector3((i-2.5)*.238,1.24,.25),Vector3(.222,2.06,.09),EDGE.darkened(.19+(i%2)*.07))
	for y: float in [.52,1.85]:
		b.box(p+Vector3(0,y,.314),Vector3(1.49,.12,.06),WOOD)
	b.box(p+Vector3(.5,1.17,.37),Vector3(.14,.19,.11),BRASS)
	b.box(p+Vector3(0,.12,.51),Vector3(2.12,.24,.87),ASH)
	# Lantern cage, hung clear of the plaster on a short iron bracket.
	var lamp := p+Vector3(1.18,1.89,.43)
	b.box(lamp+Vector3(0,.35,-.18),Vector3(.07,.065,.59),SHADE)
	b.box(lamp+Vector3(0,.26,0),Vector3(.055,.2,.055),SHADE)
	b.glow(lamp,Vector3(.23,.34,.23),Color("#ffe697"))
	for side: float in [-1.0,1.0]:
		b.box(lamp+Vector3(0,.18*side,0),Vector3(.33,.056,.33),SHADE)
		b.box(lamp+Vector3(.119*side,0,.116),Vector3(.038,.38,.038),SHADE)
	if lot==2:
		for i in 12:
			b.box(p+Vector3((i-5.5)*.43,2.45,.73),Vector3(.43,.085,1.43),CLOTH if i%2 else CREAM,Vector3(.22,0,0))
			b.box(p+Vector3((i-5.5)*.43,2.18,1.41),Vector3(.426,.22,.07),CLOTH if i%2 else CREAM)
		for x: float in [-2.48,2.48]:
			b.box(p+Vector3(x,1.15,1.31),Vector3(.11,2.3,.11),WOOD)
		var counter := p+Vector3(0,.75,1.3)
		b.box(counter+Vector3(0,-.34,0),Vector3(4.68,.82,.68),WOOD)
		b.box(counter,Vector3(4.9,.12,.82),EDGE)
		for roll in 7:
			var fabric: Color = [CLOTH,CREAM,Color("#398178"),Color("#c98a36")][roll%4]
			var bolt := counter+Vector3(.62*(roll-3),.15,0)
			b.box(bolt,Vector3(.55,.18,.73),fabric)
			b.box(bolt+Vector3(0,0,.37),Vector3(.56,.046,.03),BRASS)
	if lot==1 or lot==3:
		var signpost := p+Vector3(-1.32,3.16,0)
		b.box(signpost+Vector3(0,0,.85),Vector3(.13,.14,1.72),WOOD)
		b.beam(signpost+Vector3(0,-.5,0),signpost+Vector3(0,0,.78),.065,EDGE)
		for z: float in [.58,1.42]:
			b.box(signpost+Vector3(0,-.22,z),Vector3(.05,.44,.05),BRASS)
		b.box(signpost+Vector3(0,-.74,1),Vector3(.13,.91,1.15),WOOD)
		b.box(signpost+Vector3(0,-.74,1),Vector3(.16,.72,.98),CLOTH if lot==1 else SHADE)
		b.box(signpost+Vector3(0,-.74,1),Vector3(.18,.41,.41),BRASS,Vector3(.785,0,0))
	# Hearth pennants shelter the inn door. Two visible folds per pennant.
	if lot==1:
		for x: float in [-.58,.58]:
			var crest := p+Vector3(x,4.48,.27)
			b.box(crest,Vector3(.94,.054,.15),BRASS)
			var tip := crest+Vector3(0,-1.49,.09)
			for side: float in [1.,-1.]:
				var edge := crest+Vector3(side*.36,0,.04)
				var hem := edge+Vector3(0,-1.17,.02)
				if side>0:
					b.quad(crest,tip,hem,edge,CLOTH)
				else:
					b.quad(crest,edge,hem,tip,CLOTH.darkened(.24))
				b.beam(tip,hem,.022,BRASS)
			b.box(crest+Vector3(0,-.68,.088),Vector3(.36,.36,.045),BRASS,Vector3(0,0,.785))
			b.box(crest+Vector3(0,-.68,.118),Vector3(.18,.18,.03),CLOTH,Vector3(0,0,.785))
