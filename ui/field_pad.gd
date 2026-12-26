extends RefCounted
## The live pad and handedness preview share geometry, ink and sizing.
const Ink=preload("res://ui/hearth_ink.gd")
const COMBAT:=["attack","dodge","guard","heavy","page"]
const SKILLS:=["switch","imprint","sheathe","close"]
const ACTIONS:={
	"attack":Vector2(156,150), "interact":Vector2(156,150),
	"dodge":Vector2(298,131), "next":Vector2(295,135),
	"page":Vector2(336,248), "guard":Vector2(219,288),
	"draw":Vector2(102,288), "heavy":Vector2(102,288),
}
const DARK:=Color("#040e18")
const CREAM:=Color("#fff4cf")
const MAIN:=Color("#ffe196")
const FLYOUT:={
	"switch":["Swap weapon","Switch weapons in your pack","swap"],
	"imprint":["Cast Mark","Use your active spell","mark"],
	"sheathe":["Sheathe sword","Return to exploring","sword"],
	"close":["Close","Back to combat","close"],
	"next":["Nearby","Choose an object or person","next"],
}
const CARDINAL:={"up":Vector2.UP,"left":Vector2.LEFT,"down":Vector2.DOWN,"right":Vector2.RIGHT}

static func scale_for(bounds:Rect2,compact:bool,percent:int)->float:
	# Keep 108 logical pixels per normal touch surface (192 on 320 px compact).
	# A smaller visual preference never shrinks the hit target below this.
	var base:=192./108. if compact else clampf(bounds.size.y/720.,1.,1.12)
	var ceiling:=minf(bounds.size.x/(716. if compact else 744.),bounds.size.y/397.)
	return maxf(.001,minf(ceiling,base*maxf(1.,float(percent)*.01)))

static func box(bounds:Rect2,point:Vector2,side:Vector2,left:bool)->Rect2:
	var center:=Vector2(bounds.position.x+point.x if left else bounds.end.x-point.x,bounds.end.y-point.y)
	return Rect2(center-side*.5,side)

static func action_box(id:String,bounds:Rect2,left:bool,unit:float,compact:bool=false)->Rect2:
	var point:Vector2=ACTIONS[id]
	if compact:point.x-=26.
	var side:=150. if id in ["attack","interact"] else 108.
	return box(bounds,point*unit,Vector2.ONE*(side*unit),left)

static func movement_box(id:String,bounds:Rect2,left:bool,unit:float,compact:bool)->Rect2:
	var center:=Vector2(171 if compact else 176,171)
	var direction:Vector2=CARDINAL[id]
	center+=Vector2(direction.x if not left else -direction.x,-direction.y)*116.
	return box(bounds,center*unit,Vector2.ONE*108.*unit,not left)

static func flyout_box(id:String,bounds:Rect2,left:bool,unit:float,extra:bool)->Rect2:
	# Leave a physical gap between neighboring actions. On the shortest
	# compact screens, Next and Close share the final row so both targets
	# still have at least 48 physical pixels and a dead zone between them.
	var desired:=108.*unit
	var gap:=minf(8.,8.*unit)
	var split:=extra and bounds.size.y<5.*desired+4.*gap
	var count:=5 if extra and not split else 4
	var index:=count-1 if id=="next" else 3-SKILLS.find(id)
	var height:=floorf(minf(desired,(bounds.size.y-(count-1)*gap)/count))
	var width:=minf(434.*unit,bounds.size.x*.463)
	var x:=minf(62.*unit,bounds.size.x*.05)+width*.5
	var bottom:=minf(bounds.size.y*.05,(bounds.size.y-height*count-gap*(count-1))*.5)
	if split and id in ["next","close"]:
		if id=="next":index=0
		width=(width-gap)*.5
		x+=(width+gap)*(.5 if id=="next" else -.5)
	return box(bounds,Vector2(x,bottom+height*.5+(height+gap)*index),Vector2(width,height),left)

static func _ring(c:Control,at:Vector2,r:float,col:Color,w:float)->void:
	c.draw_arc(at,maxf(0.1,r),0.,TAU,64,col,maxf(.8,w),true)

static func _diamond(c:Control,at:Vector2,r:float,col:Color)->void:
	c.draw_colored_polygon(PackedVector2Array([at+Vector2.UP*r,at+Vector2.RIGHT*r,at+Vector2.DOWN*r,at+Vector2.LEFT*r]),col)

static func stick(c:Control,origin:Vector2,reach:float,axis:Vector2,alpha:float,contrast:bool)->void:
	var u:=reach/108.
	var r:=101.*u
	c.draw_circle(origin,r,Color(DARK,alpha*(.67 if contrast else .21)),true,-1.,true)
	_ring(c,origin,r+2.*u,Color(DARK,.30*alpha),4.*u)
	_ring(c,origin,r,Color(CREAM,(1. if contrast else .66)*alpha),2.*u)
	_ring(c,origin,r-9.*u,Color(CREAM,.21*alpha),u)
	for d:Vector2 in CARDINAL.values():
		var tip:=origin+d*r
		var edge:=d.orthogonal()*8.*u
		c.draw_colored_polygon(PackedVector2Array([tip-edge-d*5.*u,tip+d*6.*u,tip+edge-d*5.*u,tip-d*2.*u]),Color(MAIN if axis.dot(d)>.35 else CREAM,alpha))
	var held:=not axis.is_zero_approx()
	var thumb:=origin+axis*(56.*u)
	c.draw_circle(thumb,43.*u,Color(DARK,.32*alpha),true,-1.,true)
	c.draw_circle(thumb+Vector2.UP*2.*u,41.*u,Color(Color("#ead8a6"),(.50 if held else .28)*alpha),true,-1.,true)
	_ring(c,thumb,43.*u,Color(CREAM,.9*alpha),2.*u)
	_ring(c,thumb,37.*u,Color(CREAM,.15*alpha),6.*u)
	_diamond(c,thumb,8.*u,Color(CREAM,alpha))

static func _text(c:Control,label:String,rect:Rect2,px:int,color:Color,center:bool=false)->void:
	var face:=c.get_theme_default_font()
	var weight:=maxi(9,px)
	var text:=label
	while face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,weight).x>rect.size.x and weight>maxi(9,floori(px*.83)):
		weight-=1
	if face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,weight).x>rect.size.x:
		while text.length()>1 and face.get_string_size(text+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,weight).x>rect.size.x:
			text=text.left(text.length()-1)
		text=text.strip_edges()+"…"
	var a:=HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	var p:=rect.position+Vector2(0,(rect.size.y-face.get_height(weight))*.5+face.get_ascent(weight))
	c.draw_string_outline(face,p.round(),text,a,rect.size.x,weight,4 if center else 2,Color(DARK,color.a*.85))
	c.draw_string(face,p.round(),text,a,rect.size.x,weight,color)

static func key(c:Control,id:String,rect:Rect2,pic:String,label:String,alpha:float,held:bool,contrast:bool,unit:float)->void:
	var prime:=id in ["attack","interact"]
	var at:=rect.get_center().round()
	var u:=unit*(.935 if held else 1.)
	var r:float=(66. if prime else 43.)*u
	var rim:=Color(MAIN,alpha*(1. if prime or held or contrast else .79))
	var base:=Color("#0c202a") if prime else Color("#08191e")
	var fill:=Color("#28565b") if held else base
	c.draw_circle(at+Vector2.DOWN*u,r+3.*u,Color(DARK,alpha*.37),true,-1.,true)
	c.draw_circle(at,r,Color(fill,alpha*(1. if contrast else .89)),true,-1.,true)
	c.draw_circle(at+Vector2.DOWN*r*.11,.84*r,Color("#387173",alpha*(.24 if prime else .12)),true,-1.,true)
	_ring(c,at,r,rim,(2.6 if held or contrast else 1.6)*u)
	_ring(c,at,r-5.*u,Color(MAIN,alpha*(.39 if prime else .17)),1.2*u)
	if prime:
		_ring(c,at,r+4.*u,Color(DARK,.6*alpha),4.*u)
		_ring(c,at,r+6.*u,Color(MAIN,.72*alpha),1.8*u)
		for sign_:int in [-1,1]:
			var gem:=at+Vector2.DOWN*sign_*(r+1.5*u)
			_diamond(c,gem,12.*u,Color(CREAM,alpha))
			_diamond(c,gem,9.*u,Color("#b3873b",alpha))
	var edge:=Vector2.ONE*((69. if prime else 44.)*u)
	Ink.draw(c,pic,Rect2(at-edge*.5,edge),Color(CREAM,alpha))
	if prime:
		var width:=minf(286.*unit,2.*minf(at.x,c.size.x-at.x)-2.)
		_text(c,label,Rect2(at+Vector2(-width*.5,79.*unit),Vector2(width,43.*unit)),roundi(26.*unit),Color(CREAM,alpha),true)

static func flyout(c:Control,bounds:Rect2,rects:Dictionary,rows:Array,weapon:String,pressed:Array)->void:
	var panel:Rect2=rects.close
	for id:String in rows:panel=panel.merge(rects[id])
	var curve:=StyleBoxFlat.new()
	curve.bg_color=Color("#0c1f26fa")
	curve.set_corner_radius_all(roundi(panel.size.x*.045))
	curve.set_border_width_all(1)
	curve.border_color=Ink.RULE
	curve.shadow_color=Color("#030c1380")
	curve.shadow_size=13
	c.draw_rect(Rect2(Vector2.ZERO,c.size),Color("#020c1499"))
	c.draw_style_box(curve,panel)
	for id:String in rows:
		var r:Rect2=rects[id]
		var u:=minf(r.size.y/104.,r.size.x/420.)
		var inset:=25.*u
		var row:Array=FLYOUT[id]
		if id=="sheathe" and weapon!="sword":
			row=["Put weapon away",row[1],row[2]]
		if pressed.has(id):
			c.draw_rect(r.grow(-10.*u),Color("#ffffff10"))
		if id!="close":
			c.draw_line(r.position+Vector2(inset,r.size.y),r.end-Vector2(inset,0.),Color("#ffda802b"),maxf(1.,u))
		var icon_size:=Vector2.ONE*35.*u
		var icon_at:=r.position+Vector2(48.*u,r.size.y*.5)
		Ink.draw(c,row[2],Rect2(icon_at-icon_size*.5,icon_size),Ink.GOLD)
		var line:=Rect2(r.position+Vector2(86.*u,r.size.y*.5-33.*u),Vector2(r.size.x-96.*u,33.*u))
		_text(c,row[0],line,roundi(25.*u),Ink.PEARL)
		line.position.y+=31.*u
		_text(c,row[1],line,roundi(22.*u),Ink.QUIET)

func preview(canvas:Control,bounds:Rect2,left:bool,size_percent:int,opacity:int)->void:
	var fit:=minf(bounds.size.x/424.,bounds.size.y/376.)
	var u:=fit*clampf(size_percent*.01,.95,1.20)/1.2
	for id:String in COMBAT:
		key(canvas,id,action_box(id,bounds,left,u),id,"Strike",opacity*.01,false,false,u)
