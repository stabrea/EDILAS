extends RefCounted
## Weapons worn by the pilgrim, built in wrist space. Local +Z runs
## through the grasp. The striking knuckle faces local -Y.
const Hands = preload("res://pilgrimage3d/hero_hands.gd")
const G = preload("res://pilgrimage3d/hero_mesh.gd")
const P = Hands.GRIP
const DARK := Color("#21334b")
const BLUE := Color("#6a92b0")
const SILVER := Color("#e3f5ff")
const LEATHER := Color("#4c252c")
const GEM := Color("#30cdb7")

# Cross-grind along the spine. Each section has a full thickness and
# two bevels, so the edge still reads against a bright scene.
static func _blade(g:G, points:Array, widths:Array, thickness:float)->void:
	var row:Array[Vector3]=[]
	for i in points.size():
		var p:Vector3=points[i]
		var delta:Vector3=points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]
		var r:=delta.normalized().cross(Vector3.RIGHT)*float(widths[i])
		var t:=Vector3.RIGHT*thickness*(.025 if i==points.size()-1 else 1.)
		var next:Array[Vector3]=[p+r,p+t*.55+r*.69,p+t,p+t*.55-r*.74,p-r,
				p-t*.55-r*.74,p-t,p-t*.55+r*.69]
		if not row.is_empty():
			for k in 8:
				var j:=(k+1)%8
				var edge:=k in [0,3,4,7]
				g.finish_type=G.HONED if edge else G.IRON
				g.quad(row[k],row[j],next[j],next[k],SILVER if edge else (BLUE if k in [1,5] else DARK))
		row=next

static func _knife(g:G,pair:bool,detail:bool)->void:
	var n:=8 if detail else 6
	g.finish_type=G.HIDE
	g.tube([P-Vector3.BACK*.105,P,P+Vector3.BACK*.096],[.014,.018,.013],LEATHER,n)
	for i in (7 if detail else 3):
		var z:=lerpf(-.072,.069,float(i)/(6. if detail else 2.))
		var v:=P+Vector3.BACK*z
		g.tube([v-.005*Vector3.BACK,v,v+.006*Vector3.BACK],[.016,.019,.016],g.trim,n)
	g.finish_type=G.BRASS
	g.ell(P-.105*Vector3.BACK,Vector3(.019,.019,.032),g.gold,Vector3.ZERO,n)
	var guard:=P+.087*Vector3.BACK
	for sign_y:float in [-1.,1.]:
		var tip:=guard+Vector3(0,.074*sign_y,.041 if pair else -.013)
		g.tube([guard,guard+Vector3(0,.042*sign_y,-.008),tip],[.019,.013,.004],g.gold,n)
	g.finish_type=G.GLASS
	g.ell(guard,Vector3(.026,.028,.022),GEM,Vector3.ZERO,n)
	if pair:
		_blade(g,[guard,P+Vector3(0,.014,.182),P+Vector3(0,.025,.285),P+Vector3(0,.011,.378),
			P+Vector3(0,-.045,.473),P+Vector3(0,-.135,.514)],[.024,.036,.046,.049,.035,.0004],.011)
	else:
		_blade(g,[guard,P+Vector3(0,0,.139),P+Vector3(0,.014,.201),
			P+Vector3(0,.009,.294),P+Vector3(0,-.019,.376)],[.024,.038,.025,.022,.0004],.009)
	if detail:
		for side:float in [-1.,1.]:
			g.finish_type=G.BRASS
			g.tube([P+Vector3(side*.012,.0,.121),P+Vector3(side*.012,.017,.217),
				P+Vector3(side*.010,.013,.28)],[.003,.003,.0005],g.gold,4)

static func _gauntlet(g:G,claw:bool,detail:bool)->void:
	var n:=10 if detail else 7
	g.finish_type=G.HIDE
	g.loft([[-.057,.036,.046,0,0],[-.027,.033,.041,0,0],[.038,.038,.04,0,0]],LEATHER,n,false)
	g.finish_type=G.IRON
	for y:float in [-.043,.021]:
		g.loft([[y-.008,.038,.046,0,0],[y,.041,.048,0,0],[y+.008,.037,.046,0,0]],g.gold,n,false)
	g.ell(P-Vector3.UP*.019,Vector3(.037,.021,.052),DARK,Vector3.ZERO,n)
	for i in 4:
		var base:=P+Vector3(0,-.034,.033-float(i)*.022)
		var r:=.014 if claw else .017
		g.finish_type=G.BRASS
		g.ell(base,Vector3(.028,r,r*.88),g.gold if i in [0,3] else BLUE,Vector3.ZERO,n)
		if claw:
			var spread:float=(1.5-i)*.025
			var tip:=base+Vector3(0,-.207-.03*sin(i*PI/3.),spread+.044)
			_blade(g,[base,base+Vector3(0,-.045,.34*spread),base+Vector3(0,-.157,.75*spread+.008),tip],
				[.007,.011,.009,.0001],.009)
		elif detail:
			g.ell(base-Vector3.UP*.011,Vector3(.013,.010,.008),SILVER,Vector3.ZERO,6)
	for side:float in [-1.,1.]:
		g.finish_type=G.GLASS
		g.ell(Vector3(side*.038,-.009,0),Vector3(.005,.018,.016),GEM,Vector3.ZERO,n)

static func make(g:G,id:String,detail:bool)->void:
	match id:
		"dagger","dual":_knife(g,id=="dual",detail)
		"claws","fists":_gauntlet(g,id=="claws",detail)
